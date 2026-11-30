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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var timerSize: CGFloat = 56
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 170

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
        .sensoryFeedback(.success, trigger: engine?.isFinished == true) { _, finished in finished && model.settings.hapticsOn }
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
        // Alterna las dos fotos del dataset (posición inicial y final) cada 2 segundos.
        let frame = segment.kind == .hold ? engine.elapsed / 2 : 0
        return VStack(spacing: 0) {
            topBar(engine: engine, segment: segment)

            ZStack {
                StretchPhoto(stretch: stretch, index: frame, radius: Radius.hero)
                    .id(frame % max(1, stretch.images.count))
                    .transition(.opacity)
            }
            .frame(maxHeight: 232)
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .animation(.easeInOut(duration: 0.8), value: frame)
            .layoutPriority(-1)

            VStack(spacing: Space.xs) {
                Text(label(for: segment))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                Text(stretch.displayName)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, Space.xl)
            .padding(.top, Space.m)
            .accessibilityElement(children: .combine)

            sides(segment.side).padding(.top, Space.s)

            Spacer(minLength: Space.l)

            ZStack {
                ProgressRing(progress: engine.segmentProgress, lineWidth: 10,
                             animation: reduceMotion ? nil : .linear(duration: 1))
                Text(engine.remaining.clockText)
                    .font(.system(size: min(timerSize, 96), weight: .regular, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.horizontal, Space.l)
                    .contentTransition(.numericText(countsDown: true))
                    .motion(.snappy, value: engine.remaining, reduce: reduceMotion)
                    .opacity(engine.isPaused ? 0.35 : 1)
                    .motion(.smooth, value: engine.isPaused, reduce: reduceMotion)
                    .accessibilityLabel("Quedan \(engine.remaining.durationText)")
            }
            .frame(width: min(ringSize, 260), height: min(ringSize, 260))

            Spacer(minLength: Space.l)

            controls(engine: engine)

            upNext(engine: engine)
                .padding(.horizontal, Space.l)
                .padding(.top, Space.l)
                .padding(.bottom, Space.s)
        }
    }

    /// Los dos lados, con el actual resaltado. Sin lados ocupa el mismo sitio para que nada salte.
    private func sides(_ current: Side?) -> some View {
        HStack(spacing: Space.s) {
            ForEach([Side.left, .right], id: \.self) { side in
                let isOn = side == current
                Text(side.displayName)
                    .font(.subheadline.weight(isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? Theme.accent : Theme.secondaryText)
                    .padding(.horizontal, Space.l)
                    .frame(minHeight: 32)
                    .background(isOn ? Theme.accentSoft : .clear, in: Capsule())
                    .overlay { Capsule().strokeBorder(isOn ? Color.clear : Theme.tertiary.opacity(0.5), lineWidth: 1) }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, Space.l)
        .opacity(current == nil ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current?.displayName ?? "")
        .accessibilityHidden(current == nil)
    }

    @ViewBuilder
    private func upNext(engine: SessionEngine) -> some View {
        let next = engine.upNext.flatMap { model.library[$0.stretchID] }
        // Aunque sea el último, reserva el sitio.
        let shown = next ?? engine.current.flatMap { model.library[$0.stretchID] }
        if let shown {
            HStack(spacing: Space.m) {
                StretchPhoto(stretch: shown).frame(width: 60, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("A continuación").font(.caption.weight(.medium)).foregroundStyle(Theme.secondaryText)
                    Text(shown.displayName).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Space.s)
            .background(Color(.secondarySystemBackground), in: .continuous(Radius.tile))
            .opacity(next == nil ? 0 : 1)
            .accessibilityElement(children: .combine)
            .accessibilityHidden(next == nil)
        }
    }

    /// Cuánto va de un estiramiento, contando su preparación y ambos lados.
    private func progress(ofStep step: Int, engine: SessionEngine) -> Double {
        guard let current = engine.current else { return 1 }
        if step != current.stepIndex { return step < current.stepIndex ? 1 : 0 }
        let segments = engine.plan.segments
        let total = segments.reduce(0) { $0 + ($1.stepIndex == step ? $1.seconds : 0) }
        let done = segments.prefix(engine.index).reduce(0) { $0 + ($1.stepIndex == step ? $1.seconds : 0) }
            + current.seconds - engine.remaining
        return total > 0 ? Double(done) / Double(total) : 0
    }

    private func topBar(engine: SessionEngine, segment: Segment) -> some View {
        HStack(spacing: Space.m) {
            Button { close() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .background(Theme.fill, in: Circle())
                    .frame(width: minTapTarget, height: minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cerrar sesión")

            HStack(spacing: engine.plan.stepCount > 16 ? 1 : 4) {
                ForEach(0..<engine.plan.stepCount, id: \.self) { step in
                    GeometryReader { geo in
                        Theme.accentTrack
                            .overlay(alignment: .leading) {
                                Theme.accent.frame(width: geo.size.width * progress(ofStep: step, engine: engine))
                            }
                            .clipShape(Capsule())
                    }
                }
            }
            .frame(height: 6)
            .motion(.smooth, value: engine.overallProgress, reduce: reduceMotion)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Progreso de la rutina")
            .accessibilityValue("\(Int(engine.overallProgress * 100)) %")

            Text("\(segment.stepIndex + 1) de \(engine.plan.stepCount)")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.secondaryText)
                .contentTransition(.numericText())
                .frame(minWidth: minTapTarget, alignment: .trailing)
                .accessibilityLabel("Estiramiento \(segment.stepIndex + 1) de \(engine.plan.stepCount)")
        }
        .padding(.horizontal, Space.s)
        .padding(.trailing, Space.s)
    }

    private func controls(engine: SessionEngine) -> some View {
        HStack(spacing: Space.xxl) {
            Button { apply { $0.back() } } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
                    .frame(width: 60, height: 60)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Anterior")

            Button { apply { $0.setPaused(!$0.isPaused); return [] } } label: {
                Image(systemName: engine.isPaused ? "play.fill" : "pause.fill")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(Theme.onAccent)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 80, height: 80)
                    .background(Theme.accent, in: Circle())
            }
            .accessibilityLabel(engine.isPaused ? "Reanudar" : "Pausar")

            Button { apply { $0.skip() } } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
                    .frame(width: 60, height: 60)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Saltar")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .symbolRenderingMode(.hierarchical)
        .sensoryFeedback(.impact(weight: .light), trigger: engine.isPaused) { _, _ in model.settings.hapticsOn }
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let routine: Routine
    let seconds: Int
    let recorded: Bool
    let done: () -> Void
    @State private var appeared = false

    var body: some View {
        let streak = model.stats.currentStreak()
        ScrollView {
            VStack(spacing: Space.m) {
                emblem.padding(.top, Space.xxl * 2).padding(.bottom, Space.l)
                Text(recorded ? "¡Bien hecho!" : "Rutina terminada")
                    .font(.largeTitle.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("\(routine.title) · \(seconds.durationText)")
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.top, -Space.xs)
                    .padding(.bottom, Space.l)
                if recorded {
                    HStack(spacing: Space.l) {
                        Metric(value: max(1, (seconds + 30) / 60), unit: "min", label: "Estirando")
                        Divider()
                        Metric(value: streak, unit: dayUnit(streak), label: "Racha actual")
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .card()
                    WeekCard(stats: model.stats, title: "Últimos 7 días")
                } else {
                    Text("No se guardó en tu progreso: hace falta estirar al menos \(AppModel.minimumRecordedSeconds) segundos.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Space.l)
            .padding(.bottom, Space.l)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.canvas)
        .safeAreaInset(edge: .bottom) {
            Button("Terminar", action: done)
                .buttonStyle(.primary)
                .frame(maxWidth: 480)
                .padding(.horizontal, Space.xl)
                .padding(.bottom, Space.l)
        }
        .onAppear { appeared = true }
    }

    private var emblem: some View {
        ZStack {
            ProgressRing(progress: appeared && recorded ? 1 : 0, lineWidth: 10,
                         animation: reduceMotion ? nil : .smooth(duration: 0.8))
            Image(systemName: recorded ? "checkmark" : "flag.checkered")
                .font(.system(size: 64, weight: .medium))
                .foregroundStyle(Theme.accent)
        }
        .frame(width: 170, height: 170)
        .accessibilityHidden(true)
    }
}
