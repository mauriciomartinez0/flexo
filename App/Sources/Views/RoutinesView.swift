import FlexoKit
import SwiftUI

struct RoutinesView: View {
    @Environment(AppModel.self) private var model
    @State private var isBuilding = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let warning = model.dataWarning {
                        HStack(alignment: .top) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                            Text(warning).font(.footnote)
                            Spacer()
                            Button { model.dataWarning = nil } label: { Image(systemName: "xmark") }
                        }
                        .padding()
                        .background(.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                    }
                    StreakBanner()
                    if !model.recommended.isEmpty {
                        RoutineRow(title: "Para ti", routines: model.recommended)
                    }
                    ForEach(RoutineCategory.allCases) { category in
                        let routines = model.routines(in: category)
                        if !routines.isEmpty { RoutineRow(title: category.displayName, routines: routines) }
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Flexo")
            .navigationDestination(for: Routine.self) { RoutineDetailView(routine: $0) }
            .toolbar {
                Button { isBuilding = true } label: { Label("Nueva rutina", systemImage: "plus") }
            }
            .sheet(isPresented: $isBuilding) { RoutineBuilderView(routine: nil) }
        }
    }
}

private struct StreakBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let stats = model.stats
        HStack(spacing: 16) {
            Image(systemName: "flame.fill").font(.title).foregroundStyle(.orange)
            VStack(alignment: .leading) {
                Text("\(stats.currentStreak()) días seguidos").font(.headline)
                Text("\(stats.minutes(inLast: 7)) min en los últimos 7 días").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }
}

private struct RoutineRow: View {
    let title: String
    let routines: [Routine]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title2.bold()).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(routines) { routine in
                        NavigationLink(value: routine) { RoutineCard(routine: routine) }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }
}

struct RoutineCard: View {
    @Environment(AppModel.self) private var model
    let routine: Routine

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: routine.symbol).font(.title).foregroundStyle(.tint)
            Spacer()
            Text(routine.title).font(.headline).lineLimit(2)
            let plan = model.plan(for: routine)
            Text("\(max(1, (plan.totalSeconds + 30) / 60)) min · \(plan.stepCount) estiramientos")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 170, height: 150, alignment: .leading)
        .background(.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct RoutineDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let routine: Routine
    @State private var isPlaying = false
    @State private var isEditing = false

    /// La versión guardada, para reflejar ediciones.
    private var current: Routine { model.customRoutines.first { $0.id == routine.id } ?? routine }

    var body: some View {
        let r = current
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    if !r.summary.isEmpty { Text(r.summary) }
                    Text("\(model.duration(of: r).durationText) · \(r.level.displayName)").foregroundStyle(.secondary)
                    Text(r.areas(in: model.library).map(\.displayName).joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button { isPlaying = true } label: {
                    Label("Empezar", systemImage: "play.fill").frame(maxWidth: .infinity).bold()
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.plan(for: r).segments.isEmpty)
            }
            Section("Estiramientos") {
                ForEach(r.steps) { step in
                    if let s = model.library[step.stretchID] {
                        NavigationLink { StretchDetailView(stretch: s) } label: {
                            HStack {
                                StretchImage(stretch: s).frame(width: 60, height: 44).clipShape(RoundedRectangle(cornerRadius: 6))
                                VStack(alignment: .leading) {
                                    Text(s.displayName)
                                    Text(s.isUnilateral ? "\(step.seconds) s por lado" : "\(step.seconds) s")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            if r.isCustom {
                Section {
                    Button("Eliminar rutina", role: .destructive) {
                        model.deleteCustom(r)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(r.title)
        .toolbar {
            if r.isCustom { Button("Editar") { isEditing = true } }
        }
        .sheet(isPresented: $isEditing) { RoutineBuilderView(routine: r) }
        .fullScreenCover(isPresented: $isPlaying) { SessionView(routine: r) }
    }
}
