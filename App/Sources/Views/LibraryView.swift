import FlexoKit
import SwiftUI

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""
    @State private var area: BodyArea?
    @State private var level: Level?
    @State private var noEquipment = false

    var body: some View {
        NavigationStack {
            let results = model.library.filter(search: search, areas: area.map { [$0] } ?? [],
                                               levels: level.map { [$0] } ?? [], withoutEquipmentOnly: noEquipment)
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            Chip(title: "Todas", isOn: area == nil) { area = nil }
                            ForEach(BodyArea.allCases) { a in Chip(title: a.displayName, isOn: area == a) { area = area == a ? nil : a } }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    Picker("Nivel", selection: $level) {
                        Text("Todos").tag(Level?.none)
                        ForEach(Level.allCases, id: \.self) { Text($0.displayName).tag(Level?.some($0)) }
                    }
                    Toggle("Sin material ni compañero", isOn: $noEquipment)
                }
                Section("\(results.count) estiramientos") {
                    ForEach(results) { s in
                        NavigationLink { StretchDetailView(stretch: s) } label: { StretchRow(stretch: s) }
                    }
                }
            }
            .searchable(text: $search, prompt: "Buscar estiramiento")
            .navigationTitle("Biblioteca")
        }
    }
}

struct Chip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), in: Capsule())
                .foregroundStyle(isOn ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

struct StretchRow: View {
    let stretch: Stretch

    var body: some View {
        HStack {
            StretchImage(stretch: stretch).frame(width: 64, height: 46).clipShape(RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading) {
                Text(stretch.displayName)
                Text([stretch.primaryArea?.displayName, stretch.level.displayName, stretch.needsPartner ? "Con compañero" : nil]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct StretchDetailView: View {
    let stretch: Stretch
    @State private var frame = 0

    var body: some View {
        List {
            Section {
                StretchImage(stretch: stretch, index: frame)
                    .frame(maxWidth: .infinity)
                    .animation(.easeInOut, value: frame)
                    .task {
                        while !Task.isCancelled {
                            try? await Task.sleep(for: .seconds(1.5))
                            frame += 1
                        }
                    }
            }
            Section("Cómo hacerlo") {
                ForEach(Array(stretch.instructions.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(i + 1).").bold().foregroundStyle(.tint)
                        Text(step)
                    }
                }
            }
            Section("Detalles") {
                LabeledContent("Nivel", value: stretch.level.displayName)
                LabeledContent("Zonas", value: stretch.areas.map(\.displayName).joined(separator: ", "))
                if stretch.isUnilateral { LabeledContent("Lados", value: "Uno y luego el otro") }
                if let eq = stretch.equipmentDisplayName { LabeledContent("Material", value: eq) }
                if stretch.needsPartner { LabeledContent("Compañero", value: "Necesitas a otra persona") }
                if stretch.nameEs != nil { LabeledContent("Nombre original", value: stretch.name) }
            }
            Section {
                Text("Estira sin dolor: debes sentir tensión, nunca un pinchazo. Si tienes una lesión, consulta a un profesional antes.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(stretch.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
