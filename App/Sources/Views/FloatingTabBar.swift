import FlexoKit
import SwiftUI

enum AppTab: CaseIterable, Identifiable {
    case routines, library, progress, settings
    var id: Self { self }

    var title: String {
        switch self {
        case .routines: "Rutinas"
        case .library: "Biblioteca"
        case .progress: "Progreso"
        case .settings: "Ajustes"
        }
    }

    var symbol: String {
        switch self {
        case .routines: "figure.flexibility"
        case .library: "books.vertical"
        case .progress: "chart.bar"
        case .settings: "gearshape"
        }
    }
}

/// Pantallas a las que se navega dentro de una pestaña.
enum Route: Hashable {
    case routine(Routine)
    case stretch(Stretch)
}

extension View {
    func routeDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .routine(let r): RoutineDetailView(routine: r)
            case .stretch(let s): StretchDetailView(stretch: s)
            }
        }
    }

    /// Deja sitio al final del contenido para que la barra flotante no tape nada.
    func floatingTabBarInset() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 72).allowsHitTesting(false) }
            .toolbar(.hidden, for: .tabBar)
    }
}

@MainActor
@Observable
final class TabBarState {
    var selection: AppTab = .routines
    var isHidden = false
    /// Cuántas veces se tocó cada pestaña estando ya activa: vuelve a su pantalla inicial.
    private(set) var reselections: [AppTab: Int] = [:]

    func tap(_ tab: AppTab) {
        if selection == tab { reselections[tab, default: 0] += 1 } else { selection = tab }
    }
}

/// Barra de pestañas flotante y translúcida, solo con iconos. Los nombres quedan para VoiceOver
/// y para el visor de contenido grande.
struct FloatingTabBar: View {
    @Environment(TabBarState.self) private var tabs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isOn = tabs.selection == tab
                Button { tabs.tap(tab) } label: {
                    Image(systemName: tab.symbol)
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(isOn ? Theme.accent : Color.primary)
                        .frame(width: 72, height: 48)
                        .background {
                            if isOn {
                                Capsule().fill(Theme.accentSoft).matchedGeometryEffect(id: "activa", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.symbol) }
            }
        }
        .padding(Space.xs)
        .modifier(FloatingGlass())
        .motion(.snappy(duration: 0.3), value: tabs.selection, reduce: reduceMotion)
        .sensoryFeedback(.selection, trigger: tabs.selection)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

/// Cristal del sistema en iOS 26 o posterior; material translúcido en versiones anteriores.
private struct FloatingGlass: ViewModifier {
    func body(content: Content) -> some View {
        // glassEffect necesita el SDK de Xcode 26; con Xcode 16 se usa siempre el material.
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            material(content)
        }
        #else
        material(content)
        #endif
    }

    private func material(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: Capsule())
            .overlay { Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.14), radius: 10, y: 6)
    }
}
