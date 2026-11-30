import FlexoKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.settings.hasOnboarded {
            MainTabs()
        } else {
            OnboardingView(level: model.settings.level, areas: Set(model.settings.focusAreas))
        }
    }
}

private struct MainTabs: View {
    @State private var tabs = TabBarState()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var tabs = tabs
        TabView(selection: $tabs.selection) {
            RoutinesView().toolbar(.hidden, for: .tabBar).tag(AppTab.routines)
            LibraryView().toolbar(.hidden, for: .tabBar).tag(AppTab.library)
            ProgressScreen().toolbar(.hidden, for: .tabBar).tag(AppTab.progress)
            SettingsView().toolbar(.hidden, for: .tabBar).tag(AppTab.settings)
        }
        .overlay {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    if !tabs.isHidden {
                        FloatingTabBar().transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity)
                // Se apoya justo encima del indicador de inicio.
                .padding(.bottom, max(Space.s, geo.safeAreaInsets.bottom - 11))
                .ignoresSafeArea(.container, edges: .bottom)
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .motion(.smooth(duration: 0.25), value: tabs.isHidden, reduce: reduceMotion)
        }
        .environment(tabs)
    }
}

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Empieza con lo que ya eligió, por si repite la bienvenida desde Ajustes.
    @State var level: Level
    @State var areas: Set<BodyArea>
    @State private var started = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: Space.s)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.m) {
                    Image(systemName: "figure.flexibility")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 56, height: 56)
                        .background(Theme.accentSoft, in: .continuous(Radius.tile))
                        .accessibilityHidden(true)
                    Text("Bienvenido a Flexo")
                        .font(.largeTitle.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Unos minutos al día bastan para ganar flexibilidad. Cuéntanos por dónde empezar.")
                        .font(.body).foregroundStyle(Theme.secondaryText)
                }
                .padding(.top, Space.s)

                VStack(alignment: .leading, spacing: Space.m) {
                    Text("Tu experiencia").font(.headline)
                    Picker("Nivel", selection: $level) {
                        ForEach(Level.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: Space.m) {
                    Text("¿Qué zonas quieres mejorar?").font(.headline)
                    LazyVGrid(columns: columns, spacing: Space.s) {
                        ForEach(BodyArea.allCases) { area in
                            AreaTile(area: area, isOn: areas.contains(area)) {
                                if areas.contains(area) { areas.remove(area) } else { areas.insert(area) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Space.xl)
            .padding(.bottom, Space.xl)
        }
        .background(Theme.canvas)
        .safeAreaInset(edge: .bottom) {
            Button("Empezar") {
                started = true
                model.settings.level = level
                model.settings.focusAreas = BodyArea.allCases.filter(areas.contains)
                model.settings.hasOnboarded = true
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.m)
            .background(.bar)
        }
        .sensoryFeedback(.selection, trigger: areas)
        .sensoryFeedback(.success, trigger: started)
    }
}

private struct AreaTile: View {
    let area: BodyArea
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                Text(area.displayName)
                    .font(.subheadline.weight(isOn ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn ? Theme.accent : Theme.tertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(maxWidth: .infinity, minHeight: minTapTarget, alignment: .leading)
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.s)
            .background(Theme.card, in: .continuous(Radius.tile))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
                    .strokeBorder(isOn ? Theme.accent : .clear, lineWidth: 1.5)
            }
            .contentShape(.continuous(Radius.tile))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(area.displayName)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
