import FlexoKit
import SwiftUI

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @Environment(TabBarState.self) private var tabs
    @State private var path: [Route] = []
    @State private var search = ""
    @State private var area: BodyArea?
    @State private var level: Level?
    @State private var noEquipment = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $path) {
            let results = model.library.filter(search: search, areas: area.map { [$0] } ?? [],
                                               levels: level.map { [$0] } ?? [], withoutEquipmentOnly: noEquipment)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    AreaChips(area: $area)
                    moreFilters
                    Text("\(results.count) \(results.count == 1 ? "estiramiento" : "estiramientos")")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .contentTransition(.numericText(value: Double(results.count)))
                        .motion(.snappy, value: results.count, reduce: reduceMotion)
                        .padding(.horizontal, Space.xxl)
                        .padding(.vertical, Space.s)
                    if results.isEmpty {
                        ContentUnavailableView("Sin resultados", systemImage: "magnifyingglass",
                                               description: Text("Prueba con otra búsqueda o quita algún filtro."))
                    } else {
                        CardRows(items: results, dividerInset: PhotoRow.dividerInset) { s in
                            NavigationLink(value: Route.stretch(s)) {
                                PhotoRow(stretch: s, title: s.displayName, detail: StretchRow.detail(s))
                            }
                            .buttonStyle(RowButtonStyle())
                        }
                        .padding(.horizontal, Space.l)
                    }
                }
                .padding(.bottom, Space.l)
            }
            .background(Theme.canvas)
            .scrollDismissesKeyboard(.immediately)
            .floatingTabBarInset()
            .searchable(text: $search, prompt: "Buscar estiramiento")
            .navigationTitle("Biblioteca")
            .routeDestinations()
        }
        .onChange(of: tabs.reselections[.library]) { path = [] }
    }

    private var moreFilters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                Menu {
                    Picker("Nivel", selection: $level) {
                        Text("Todos").tag(Level?.none)
                        ForEach(Level.allCases, id: \.self) { Text($0.displayName).tag(Level?.some($0)) }
                    }
                } label: {
                    ChipLabel(title: "Nivel: \(level?.displayName ?? "Todos")", isOn: level != nil, symbol: "chevron.down")
                }
                Chip(title: "Sin material ni compañero", isOn: noEquipment) { noEquipment.toggle() }
            }
        }
        .contentMargins(.horizontal, Space.l, for: .scrollContent)
        .sensoryFeedback(.selection, trigger: noEquipment)
    }
}

struct ChipLabel: View {
    let title: String
    let isOn: Bool
    var symbol: String?

    var body: some View {
        HStack(spacing: Space.xs) {
            Text(title)
            if let symbol { Image(systemName: symbol).font(.caption.weight(.semibold)).accessibilityHidden(true) }
        }
        .font(.subheadline.weight(isOn ? .semibold : .regular))
        .foregroundStyle(isOn ? Theme.onAccent : Color.primary)
        .padding(.horizontal, Space.m + 2)
        .frame(minHeight: 34)
        .background(isOn ? Theme.accent : Theme.fill, in: Capsule())
        .padding(.vertical, (minTapTarget - 34) / 2)
        .contentShape(Rectangle())
    }
}

struct Chip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) { ChipLabel(title: title, isOn: isOn) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Fila desplazable de filtros por zona.
struct AreaChips: View {
    @Binding var area: BodyArea?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                Chip(title: "Todas", isOn: area == nil) { area = nil }
                ForEach(BodyArea.allCases) { a in Chip(title: a.displayName, isOn: area == a) { area = area == a ? nil : a } }
            }
        }
        .contentMargins(.horizontal, Space.l, for: .scrollContent)
        .sensoryFeedback(.selection, trigger: area)
    }
}

struct StretchRow: View {
    let stretch: Stretch

    static func detail(_ stretch: Stretch) -> String {
        [stretch.primaryArea?.displayName, stretch.level.displayName, stretch.needsPartner ? "Con compañero" : nil]
            .compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: Space.m) {
            StretchPhoto(stretch: stretch).frame(width: 64, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(stretch.displayName).font(.body)
                Text(Self.detail(stretch))
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.vertical, 2)
    }
}

struct StretchDetailView: View {
    let stretch: Stretch
    @State private var frame = 0
    @State private var showsTitle = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Detail: Identifiable {
        let label, value: String
        var id: String { label }
    }

    private struct Instruction: Identifiable {
        let id: Int
        let text: String
    }

    private var details: [Detail] {
        var out = [Detail(label: "Nivel", value: stretch.level.displayName),
                   Detail(label: "Zonas", value: stretch.areas.map(\.displayName).joined(separator: ", "))]
        if stretch.isUnilateral { out.append(Detail(label: "Lados", value: "Uno y luego el otro")) }
        if let eq = stretch.equipmentDisplayName { out.append(Detail(label: "Material", value: eq)) }
        if stretch.needsPartner { out.append(Detail(label: "Compañero", value: "Necesitas a otra persona")) }
        if stretch.nameEs != nil { out.append(Detail(label: "Nombre original", value: stretch.name)) }
        return out
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                photos
                VStack(alignment: .leading, spacing: 2) {
                    Text(stretch.displayName)
                        .font(.title.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).maxY < 110 } action: { showsTitle = $0 }
                    Text([stretch.primaryArea?.displayName, stretch.level.displayName].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                SectionTitle("Cómo hacerlo").padding(.top, Space.xs)
                CardRows(items: stretch.instructions.enumerated().map { Instruction(id: $0.offset, text: $0.element) },
                         dividerInset: 44) { step in
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text("\(step.id + 1)")
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.accent)
                            .frame(minWidth: 20, alignment: .leading)
                        Text(step.text).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, Space.l)
                    .padding(.vertical, Space.m)
                    .accessibilityElement(children: .combine)
                }
                notice
                SectionTitle("Detalles").padding(.top, Space.s)
                CardRows(items: details) { d in
                    LabeledContent(d.label) { Text(d.value).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.trailing) }
                        .padding(.horizontal, Space.l)
                        .padding(.vertical, Space.s)
                        .frame(minHeight: 52)
                }
            }
            .padding(Space.l)
        }
        .background(Theme.canvas)
        .floatingTabBarInset()
        .navigationTitle(stretch.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(stretch.displayName).font(.headline).opacity(showsTitle ? 1 : 0).accessibilityHidden(!showsTitle)
            }
        }
        .task {
            guard stretch.images.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.5))
                if !Task.isCancelled { frame += 1 }
            }
        }
    }

    /// Alterna la posición inicial y la final.
    private var photos: some View {
        let count = max(1, stretch.images.count)
        return VStack(spacing: Space.s) {
            ZStack {
                StretchPhoto(stretch: stretch, index: frame, radius: Radius.hero)
                    .id(frame % count)
                    .transition(.opacity)
            }
            .frame(height: 232)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: frame)
            if count > 1 {
                HStack(spacing: Space.s + 2) {
                    ForEach(0..<count, id: \.self) { i in
                        Circle().fill(i == frame % count ? Theme.accent : Theme.tertiary).frame(width: 8, height: 8)
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }

    private var notice: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text("Estira sin dolor: debes sentir tensión, nunca un pinchazo. Si tienes una lesión, consulta a un profesional antes.")
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Space.l)
        .background(Theme.accentSoft, in: .continuous(Radius.tile))
    }
}
