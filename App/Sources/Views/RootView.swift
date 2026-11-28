import FlexoKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.settings.hasOnboarded {
            TabView {
                RoutinesView().tabItem { Label("Rutinas", systemImage: "figure.flexibility") }
                LibraryView().tabItem { Label("Biblioteca", systemImage: "books.vertical") }
                ProgressScreen().tabItem { Label("Progreso", systemImage: "chart.bar") }
                SettingsView().tabItem { Label("Ajustes", systemImage: "gearshape") }
            }
        } else {
            OnboardingView(level: model.settings.level, areas: Set(model.settings.focusAreas))
        }
    }
}

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    // Empieza con lo que ya eligió, por si repite la bienvenida desde Ajustes.
    @State var level: Level
    @State var areas: Set<BodyArea>

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Unos minutos al día bastan para ganar flexibilidad. Cuéntanos por dónde empezar.")
                        .foregroundStyle(.secondary)
                }
                Section("Tu experiencia") {
                    Picker("Nivel", selection: $level) {
                        ForEach(Level.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("¿Qué zonas quieres mejorar?") {
                    ForEach(BodyArea.allCases) { area in
                        Button {
                            if areas.contains(area) { areas.remove(area) } else { areas.insert(area) }
                        } label: {
                            HStack {
                                Label(area.displayName, systemImage: area.symbol).foregroundStyle(.primary)
                                Spacer()
                                if areas.contains(area) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }
                    }
                }
                Section {
                    Button("Empezar") {
                        model.settings.level = level
                        model.settings.focusAreas = BodyArea.allCases.filter(areas.contains)
                        model.settings.hasOnboarded = true
                    }
                    .frame(maxWidth: .infinity)
                    .bold()
                }
            }
            .navigationTitle("Bienvenido a Flexo")
        }
    }
}
