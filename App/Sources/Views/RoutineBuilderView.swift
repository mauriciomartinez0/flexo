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
                                VStack(alignment: .leading) {
                                    Text(s.displayName)
                                    Text(s.isUnilateral ? "\(step.seconds) s por lado" : "\(step.seconds) s")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { draft.steps.remove(atOffsets: $0) }
                    Button { isPicking = true } label: { Label("Añadir estiramientos", systemImage: "plus.circle") }
                } header: {
                    Text("Estiramientos")
                } footer: {
                    if !draft.steps.isEmpty { Text("Duración: \(model.duration(of: draft).durationText)") }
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
                ToolbarItem(placement: .topBarLeading) { EditButton() }
            }
            .sheet(isPresented: $isPicking) {
                StretchPicker { ids in draft.steps += ids.map { RoutineStep(stretchID: $0, seconds: 30) } }
            }
        }
    }
}

private struct StretchPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var area: BodyArea?
    @State private var selected: [String] = []
    let onAdd: ([String]) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            Chip(title: "Todas", isOn: area == nil) { area = nil }
                            ForEach(BodyArea.allCases) { a in Chip(title: a.displayName, isOn: area == a) { area = area == a ? nil : a } }
                        }
                    }
                }
                ForEach(model.library.filter(search: search, areas: area.map { [$0] } ?? [])) { s in
                    Button {
                        if let i = selected.firstIndex(of: s.id) { selected.remove(at: i) } else { selected.append(s.id) }
                    } label: {
                        HStack {
                            StretchRow(stretch: s).foregroundStyle(.primary)
                            Spacer()
                            if let i = selected.firstIndex(of: s.id) {
                                Text("\(i + 1)").font(.caption.bold()).foregroundStyle(.white)
                                    .frame(width: 24, height: 24).background(.tint, in: Circle())
                            }
                        }
                    }
                }
            }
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
