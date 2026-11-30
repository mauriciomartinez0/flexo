import FlexoKit
import SwiftUI

struct RoutinesView: View {
    @Environment(AppModel.self) private var model
    @Environment(TabBarState.self) private var tabs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var path: [Route] = []
    @State private var isBuilding = false
    @State private var playing: Routine?
    @State private var category: RoutineCategory?

    private var categories: [RoutineCategory] {
        RoutineCategory.allCases.filter { !model.routines(in: $0).isEmpty }
    }

    /// El filtro elegido, salvo que su categoría se haya quedado sin rutinas.
    private var activeCategory: RoutineCategory? { category.flatMap { categories.contains($0) ? $0 : nil } }

    private var visibleRoutines: [Routine] {
        (activeCategory.map { [$0] } ?? categories).flatMap(model.routines(in:))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    if let warning = model.dataWarning {
                        DataWarningBanner(text: warning) { model.dataWarning = nil }
                            .padding(.horizontal, Space.l)
                            .transition(.opacity)
                    }
                    forYou.padding(.horizontal, Space.l)
                    WeekCard(stats: model.stats)
                        .padding(.horizontal, Space.l)
                        .padding(.top, Space.xs)
                    SectionTitle("Todas las rutinas", prominent: true)
                        .padding(.horizontal, Space.l)
                        .padding(.top, Space.m)
                    VStack(spacing: Space.s) {
                        filters
                        CardRows(items: visibleRoutines, dividerInset: PhotoRow.dividerInset) { RoutineRow(routine: $0) }
                            .padding(.horizontal, Space.l)
                    }
                    .padding(.top, -Space.s)
                }
                .padding(.top, Space.s)
                .padding(.bottom, Space.l)
                .motion(.smooth, value: model.dataWarning, reduce: reduceMotion)
            }
            .background(Theme.canvas)
            .floatingTabBarInset()
            .navigationTitle("Rutinas")
            .routeDestinations()
            .toolbar {
                Button { isBuilding = true } label: { Label("Nueva rutina", systemImage: "plus") }
            }
            .sheet(isPresented: $isBuilding) { RoutineBuilderView(routine: nil) }
            .fullScreenCover(item: $playing) { SessionView(routine: $0) }
        }
        // El detalle de una rutina tiene su propio botón abajo.
        .onChange(of: path) {
            if case .routine = path.last { tabs.isHidden = true } else { tabs.isHidden = false }
        }
        .onChange(of: tabs.reselections[.routines]) { path = [] }
    }

    @ViewBuilder
    private var forYou: some View {
        if let first = model.recommended.first {
            SectionTitle("Para ti", prominent: true)
            FeaturedRoutine(routine: first) { playing = first }
            let others = Array(model.recommended.dropFirst())
            if !others.isEmpty {
                CardRows(items: others, dividerInset: PhotoRow.dividerInset) { RoutineRow(routine: $0) }
            }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                Chip(title: "Todas", isOn: activeCategory == nil) { category = nil }
                ForEach(categories) { c in
                    Chip(title: c.displayName, isOn: activeCategory == c) { category = activeCategory == c ? nil : c }
                }
            }
        }
        .contentMargins(.horizontal, Space.l, for: .scrollContent)
        .sensoryFeedback(.selection, trigger: category)
    }
}

private struct DataWarningBanner: View {
    let text: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(text).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: minTapTarget, height: minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cerrar aviso")
            .padding(.top, -Space.m)
            .padding(.trailing, -Space.m)
        }
        .card()
    }
}

/// Foto que representa a una rutina: la más reconocible de sus estiramientos.
private struct RoutineCover {
    let stretch: Stretch
    let index: Int

    private static let chosen: [String: (stretch: String, index: Int)] = [
        "despertar": ("Upward_Stretch", 1), "oficina": ("Chair_Upper_Body_Stretch", 1),
        "cuerpo-completo": ("Shoulder_Stretch", 1), "espalda-baja": ("Knee_Across_The_Body", 1),
        "caderas": ("Kneeling_Hip_Flexor", 1), "isquiotibiales": ("90_90_Hamstring", 1),
        "hombros-cuello": ("Side_Neck_Stretch", 1), "avanzado": ("Intermediate_Groin_Stretch", 1),
        "dormir": ("Side-Lying_Floor_Stretch", 1), "corredores": ("Runners_Stretch", 1),
        "calentamiento": ("Dynamic_Chest_Stretch", 0), "rodillo": ("Calves-SMR", 0),
    ]

    init?(_ routine: Routine, library: StretchLibrary) {
        if let pick = Self.chosen[routine.id], let s = library[pick.stretch] {
            stretch = s
            index = pick.index
        } else if let s = routine.steps.lazy.compactMap({ library[$0.stretchID] }).first {
            stretch = s
            index = 0
        } else {
            return nil
        }
    }
}

private extension AppModel {
    func shortSummary(of routine: Routine) -> String {
        let plan = plan(for: routine)
        let count = plan.stepCount
        return "\(max(1, (plan.totalSeconds + 30) / 60)) min · \(count) \(count == 1 ? "estiramiento" : "estiramientos")"
    }
}

private struct RoutineRow: View {
    @Environment(AppModel.self) private var model
    let routine: Routine

    var body: some View {
        let cover = RoutineCover(routine, library: model.library)
        NavigationLink(value: Route.routine(routine)) {
            PhotoRow(stretch: cover?.stretch, index: cover?.index ?? 0, title: routine.title,
                     detail: model.shortSummary(of: routine), bold: true, photoHeight: 56)
        }
        .buttonStyle(RowButtonStyle())
    }
}

/// La primera recomendación, en grande: se abre al tocarla y se empieza con el botón.
private struct FeaturedRoutine: View {
    @Environment(AppModel.self) private var model
    let routine: Routine
    let play: () -> Void

    var body: some View {
        NavigationLink(value: Route.routine(routine)) {
            VStack(spacing: 0) {
                if let cover = RoutineCover(routine, library: model.library) {
                    StretchPhoto(stretch: cover.stretch, index: cover.index, radius: 0).frame(height: 144)
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(routine.title).font(.title3.weight(.semibold)).foregroundStyle(.primary)
                    Text(model.shortSummary(of: routine)).font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .padding(Space.l)
                .padding(.trailing, 48 + Space.m)
            }
            .background(Theme.card)
            .clipShape(.continuous(Radius.card))
            .contentShape(.continuous(Radius.card))
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottomTrailing) {
            Button(action: play) {
                Image(systemName: "play.fill")
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 48, height: 48)
                    .background(Theme.accent, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(model.plan(for: routine).segments.isEmpty)
            .accessibilityLabel("Empezar \(routine.title)")
            .padding(Space.l + 2)
        }
    }
}

struct RoutineDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let routine: Routine
    @State private var isPlaying = false
    @State private var isEditing = false
    @State private var showsTitle = false

    /// La versión guardada, para reflejar ediciones.
    private var current: Routine { model.customRoutines.first { $0.id == routine.id } ?? routine }

    var body: some View {
        let r = current
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(r)
                VStack(alignment: .leading, spacing: Space.m) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(r.title)
                            .font(.title.weight(.bold))
                            .accessibilityAddTraits(.isHeader)
                            .onGeometryChange(for: Bool.self) { $0.frame(in: .global).maxY < 110 } action: { showsTitle = $0 }
                        if !r.summary.isEmpty { Text(r.summary).foregroundStyle(Theme.secondaryText) }
                    }
                    facts(r)
                    let areas = r.areas(in: model.library)
                    if !areas.isEmpty {
                        Text(areas.map(\.displayName).joined(separator: " · "))
                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                    SectionTitle("Estiramientos").padding(.top, Space.xs)
                    steps(r)
                    if r.isCustom {
                        Button("Eliminar rutina", role: .destructive) {
                            model.deleteCustom(r)
                            dismiss()
                        }
                        .frame(maxWidth: .infinity, minHeight: minTapTarget)
                        .background(Theme.card, in: .continuous(Radius.tile))
                        .padding(.top, Space.s)
                    }
                }
                .padding(Space.l)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(Theme.canvas)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button { isPlaying = true } label: { Label("Empezar", systemImage: "play.fill") }
                .buttonStyle(.primary)
                .disabled(model.plan(for: r).segments.isEmpty)
                .padding(.horizontal, Space.xl)
                .padding(.vertical, Space.m)
                .background(.bar)
        }
        .navigationTitle(r.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarRole(.editor)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(r.title).font(.headline).opacity(showsTitle ? 1 : 0).accessibilityHidden(!showsTitle)
            }
            if r.isCustom {
                ToolbarItem(placement: .primaryAction) { Button("Editar") { isEditing = true } }
            }
        }
        .sheet(isPresented: $isEditing) { RoutineBuilderView(routine: r) }
        .fullScreenCover(isPresented: $isPlaying) { SessionView(routine: r) }
    }

    @ViewBuilder
    private func header(_ r: Routine) -> some View {
        if let cover = RoutineCover(r, library: model.library) {
            StretchPhoto(stretch: cover.stretch, index: cover.index, radius: 0)
                .frame(height: 262)
                .overlay(alignment: .top) {
                    // Velo para que la hora y los botones se lean sobre cualquier foto.
                    Rectangle().fill(.regularMaterial)
                        .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                        .frame(height: 124)
                }
        } else {
            Color.clear.frame(height: 110)
        }
    }

    private func facts(_ r: Routine) -> some View {
        HStack(spacing: 0) {
            fact(model.duration(of: r).durationText, "Duración")
            Divider()
            fact("\(model.plan(for: r).stepCount)", "Estiramientos")
            Divider()
            fact(r.level.displayName, "Nivel")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, Space.m)
        .background(Theme.card, in: .continuous(Radius.card))
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.weight(.semibold))
            Text(label).font(.footnote).foregroundStyle(Theme.secondaryText)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, Space.xs)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }

    private func steps(_ r: Routine) -> some View {
        CardRows(items: r.steps.filter { model.library[$0.stretchID] != nil }, dividerInset: PhotoRow.dividerInset) { step in
            if let s = model.library[step.stretchID] {
                NavigationLink(value: Route.stretch(s)) {
                    PhotoRow(stretch: s, title: s.displayName,
                             detail: s.isUnilateral ? "\(step.seconds) s por lado" : "\(step.seconds) s")
                }
                .buttonStyle(RowButtonStyle())
            }
        }
    }
}
