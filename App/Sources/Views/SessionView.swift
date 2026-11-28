import FlexoKit
import SwiftUI
import UIKit

struct SessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let routine: Routine

    @State private var engine: SessionEngine?
    @State private var coach: Coach?
    @State private var start = Date()
    @State private var saved = false
    @State private var recorded = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if let engine {
                if engine.isFinished {
                    FinishedView(routine: routine, seconds: engine.elapsed, recorded: recorded) { close() }
                } else if let segment = engine.current, let stretch = model.library[segment.stretchID] {
                    player(engine: engine, segment: segment, stretch: stretch)
                }
            }
        }
        .onAppear(perform: begin)
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            coach?.stop()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                apply { $0.tick() }
            }
        }
    }

    private func player(engine: SessionEngine, segment: Segment, stretch: Stretch) -> some View {
        VStack(spacing: 16) {
            HStack {
                Button { close() } label: { Image(systemName: "xmark").font(.title3) }
                ProgressView(value: engine.overallProgress).padding(.horizontal)
                Text("\(segment.stepIndex + 1)/\(engine.plan.stepCount)").monospacedDigit().foregroundStyle(.secondary)
            }
            .padding(.horizontal)

            // Alterna las dos fotos del dataset (posición inicial y final) cada 2 segundos.
            StretchImage(stretch: stretch, index: segment.kind == .hold ? engine.elapsed / 2 : 0)
                .frame(maxHeight: 280)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal)
                .animation(.easeInOut, value: engine.elapsed / 2)

            VStack(spacing: 4) {
                Text(label(for: segment)).font(.subheadline.bold()).foregroundStyle(.tint).textCase(.uppercase)
                Text(stretch.displayName).font(.title.bold()).multilineTextAlignment(.center)
                if let side = segment.side { Text(side.displayName).foregroundStyle(.secondary) }
            }
            .padding(.horizontal)

            ZStack {
                Circle().stroke(.quaternary, lineWidth: 12)
                Circle().trim(from: 0, to: engine.segmentProgress)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: engine.segmentProgress)
                Text(engine.remaining.clockText).font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
            }
            .frame(width: 160, height: 160)

            HStack(spacing: 48) {
                Button { apply { $0.back() } } label: { Image(systemName: "backward.fill") }
                Button { apply { $0.setPaused(!$0.isPaused); return [] } } label: {
                    Image(systemName: engine.isPaused ? "play.circle.fill" : "pause.circle.fill").font(.system(size: 64))
                }
                Button { apply { $0.skip() } } label: { Image(systemName: "forward.fill") }
            }
            .font(.title)

            if let next = engine.upNext, let s = model.library[next.stretchID] {
                Text("A continuación: \(s.displayName)").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.top)
    }

    private func label(for segment: Segment) -> String {
        switch segment.kind {
        case .prepare: "Prepárate"
        case .switchSide: "Cambia de lado"
        case .hold: "Mantén"
        }
    }

    private func begin() {
        guard engine == nil else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        start = .now
        coach = Coach()
        engine = SessionEngine(plan: SessionPlan(routine: routine, library: model.library, settings: model.settings.session))
        announce(engine?.current)
    }

    /// Cambia el motor y reacciona a sus eventos con sonido, voz y vibración.
    private func apply(_ change: (inout SessionEngine) -> [SessionEngine.Event]) {
        guard var e = engine else { return }
        let events = change(&e)
        engine = e
        for event in events {
            switch event {
            case .countdown: coach?.countdown(model.settings)
            case .segmentStarted: announce(e.current)
            case .finished: finish(seconds: e.elapsed)
            }
        }
    }

    private func announce(_ segment: Segment?) {
        guard let segment, let s = model.library[segment.stretchID] else { return }
        let text: String
        switch segment.kind {
        case .prepare: text = "Siguiente: \(s.displayName)"
        case .switchSide: text = "Cambia de lado"
        case .hold:
            let side = segment.side.map { $0 == .left ? "Lado izquierdo" : "Lado derecho" } ?? "Mantén"
            // Sin preparación nadie dijo aún el nombre: se dice al empezar el estiramiento.
            text = model.settings.session.prepareSeconds == 0 && segment.side != .right ? "\(s.displayName). \(side)" : side
        }
        coach?.start(text, settings: model.settings)
    }

    private func finish(seconds: Int) {
        guard !saved else { return }
        saved = true
        UIApplication.shared.isIdleTimerDisabled = false
        recorded = model.recordSession(routine: routine, start: start, seconds: seconds)
    }

    private func close() {
        // Si sale a mitad, se guarda lo que haya estirado (mínimo 30 s).
        if let e = engine, !e.isFinished { finish(seconds: e.elapsed) }
        dismiss()
    }
}

private struct FinishedView: View {
    @Environment(AppModel.self) private var model
    let routine: Routine
    let seconds: Int
    let recorded: Bool
    let done: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: recorded ? "checkmark.seal.fill" : "forward.end.circle").font(.system(size: 80)).foregroundStyle(.tint)
            Text(recorded ? "¡Bien hecho!" : "Rutina terminada").font(.largeTitle.bold())
            Text("\(routine.title) · \(seconds.durationText)").foregroundStyle(.secondary)
            if recorded {
                Label("\(model.stats.currentStreak()) días seguidos", systemImage: "flame.fill").foregroundStyle(.orange).font(.headline)
            } else {
                Text("No se guardó en tu progreso: hace falta estirar al menos \(AppModel.minimumRecordedSeconds) segundos.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Terminar", action: done).buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding()
    }
}
