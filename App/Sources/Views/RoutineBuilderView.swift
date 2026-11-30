import FlexoKit
import SwiftUI

/// Crear o editar una rutina propia.
struct RoutineBuilderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Routine
    @State private var isPicking = false
    private let isNew: Bool

    init(routine: Routine?) {
        isNew = routine == nil
        _draft = State(initialValue: routine ?? Routine(title: "", symbol: "star", category: .custom, steps: []))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre de la rutina", text: $draft.title)
                    TextField("Descripción (opcional)", text: $draft.summary)
                }
                Section {
                    ForEach($draft.steps) { $step in
                        if let s = model.library[step.stretchID] {
                            Stepper(value: $step.seconds, in: 10...180, step: 5) {
                                HStack(spacing: Space.s) {
                                    Image(systemName: "line.3.horizontal")
                                        .foregroundStyle(Theme.tertiary)
                                        .accessibilityHidden(true)
                                    StretchPhoto(stretch: s).frame(width: 56, height: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.displayName).lineLimit(2)
                                        Text(s.isUnilateral ? "\(step.seconds) s por lado" : "\(step.seconds) s")
                                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                                            .monospacedDigit()
                                            .contentTransition(.numericText(value: Double(step.seconds)))
                                    }
                                }
                            }
                            .accessibilityAction(named: "Subir") { move(step.id, by: -1) }
                            .accessibilityAction(named: "Bajar") { move(step.id, by: 1) }
                        }
                    }
                    .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { draft.steps.remove(atOffsets: $0) }
                    Button { isPicking = true } label: { Label("Añadir estiramientos", systemImage: "plus.circle.fill")
                            .symbolRenderingMode(.hierarchical) }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Estiramientos").font(.title3.weight(.semibold)).foregroundStyle(Color.primary)
                        Spacer()
                        if !draft.steps.isEmpty {
                            Text("Duración: \(model.duration(of: draft).durationText)")
                                .font(.subheadline).foregroundStyle(Theme.secondaryText).monospacedDigit()
                        }
                    }
                    .textCase(nil)
                } footer: {
                    if !draft.steps.isEmpty {
                        Text("Mantén pulsado y arrastra para ordenar. Desliza a la izquierda para eliminar.")
                    }
                }
            }
            .navigationTitle(isNew ? "Nueva rutina" : "Editar rutina")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        draft.title = draft.title.trimmingCharacters(in: .whitespaces)
                        draft.level = draft.steps.compactMap { model.library[$0.stretchID]?.level }.max() ?? .beginner
                        model.saveCustom(draft)
                        dismiss()
                    }
                    .disabled(draft.title.trimmingCharacters(in: .whitespaces).isEmpty || draft.steps.isEmpty)
                }
            }
            .sheet(isPresented: $isPicking) {
                StretchPicker { ids in draft.steps += ids.map { RoutineStep(stretchID: $0, seconds: 30) } }
            }
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let i = draft.steps.firstIndex(where: { $0.id == id }), draft.steps.indices.contains(i + offset) else { return }
        draft.steps.swapAt(i, i + offset)
    }
}

private struct StretchPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var area: BodyArea?
    @State private var selected: [String] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onAdd: ([String]) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    AreaChips(area: $area).listRowInsets(EdgeInsets())
                }
                ForEach(model.library.filter(search: search, areas: area.map { [$0] } ?? [])) { s in
                    Button {
                        if let i = selected.firstIndex(of: s.id) { selected.remove(at: i) } else { selected.append(s.id) }
                    } label: {
                        HStack {
                            StretchRow(stretch: s).foregroundStyle(.primary)
                            Spacer()
                            if let i = selected.firstIndex(of: s.id) {
                                Text("\(i + 1)").font(.footnote.weight(.semibold)).monospacedDigit()
                                    .foregroundStyle(Theme.onAccent)
                                    .frame(width: 26, height: 26).background(Theme.accent, in: Circle())
                                    .transition(.scale.combined(with: .opacity))
                                    .accessibilityLabel("Seleccionado, posición \(i + 1)")
                            }
                        }
                    }
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: selected)
            .sensoryFeedback(.selection, trigger: selected)
            .searchable(text: $search, prompt: "Buscar")
            .navigationTitle("Añadir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Añadir (\(selected.count))") { onAdd(selected); dismiss() }.disabled(selected.isEmpty)
                }
            }
        }
    }
}
