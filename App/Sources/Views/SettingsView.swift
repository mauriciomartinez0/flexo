import FlexoKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var reminderDenied = false
    @State private var healthDenied = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section("Ritmo de la sesión") {
                    Stepper(value: $model.settings.session.prepareSeconds, in: 0...15) {
                        LabeledContent("Preparación", value: "\(model.settings.session.prepareSeconds) s").monospacedDigit()
                    }
                    Stepper(value: $model.settings.session.switchSideSeconds, in: 0...10) {
                        LabeledContent("Cambio de lado", value: "\(model.settings.session.switchSideSeconds) s").monospacedDigit()
                    }
                    VStack(alignment: .leading, spacing: Space.s) {
                        LabeledContent("Duración de cada estiramiento",
                                       value: "\(Int(model.settings.session.holdMultiplier * 100)) %")
                            .monospacedDigit()
                        Slider(value: $model.settings.session.holdMultiplier, in: 0.5...2, step: 0.25) {
                            Text("Duración de cada estiramiento")
                        }
                    }
                    .padding(.vertical, Space.xs)
                }
                Section("Guía durante la sesión") {
                    Toggle("Pitidos", isOn: $model.settings.soundsOn)
                    Toggle("Voz guía", isOn: $model.settings.voiceOn)
                    Toggle("Vibración", isOn: $model.settings.hapticsOn)
                }
                Section {
                    Toggle("Recordatorio diario", isOn: $model.settings.reminderOn)
                    if model.settings.reminderOn {
                        DatePicker("Hora", selection: reminderDate, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Recordatorio")
                } footer: {
                    if reminderDenied { Text("Activa las notificaciones de Flexo en Ajustes del iPhone.") }
                }
                .onChange(of: model.settings.reminderOn) { updateReminder() }
                .onChange(of: model.settings.reminderTime) { updateReminder() }
                if HealthService.shared.isAvailable {
                    Section {
                        Toggle("Guardar en Salud", isOn: $model.settings.healthOn)
                            .onChange(of: model.settings.healthOn) { _, on in
                                guard on else { healthDenied = false; return }
                                Task {
                                    let ok = await HealthService.shared.requestAccess()
                                    healthDenied = !ok
                                    if !ok { model.settings.healthOn = false }
                                }
                            }
                    } header: {
                        Text("Apple Salud")
                    } footer: {
                        if healthDenied {
                            Text("Flexo no tiene permiso para escribir en Salud. Actívalo en Salud › Compartir › Apps › Flexo.")
                        } else {
                            Text("Cada sesión se guarda como un entrenamiento de flexibilidad.")
                        }
                    }
                }
                Section("Tus objetivos") {
                    Picker("Nivel", selection: $model.settings.level) {
                        ForEach(Level.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    Button("Repetir la bienvenida") { model.settings.hasOnboarded = false }
                }
                Section("Créditos") {
                    Text("Ejercicios e imágenes de free-exercise-db (dominio público).")
                    Link("github.com/yuhonas/free-exercise-db", destination: URL(string: "https://github.com/yuhonas/free-exercise-db")!)
                }
            }
            .floatingTabBarInset()
            .navigationTitle("Ajustes")
        }
    }

    private var reminderDate: Binding<Date> {
        Binding {
            Calendar.current.date(from: DateComponents(hour: model.settings.reminderTime.hour,
                                                       minute: model.settings.reminderTime.minute)) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            model.settings.reminderTime = ReminderTime(hour: c.hour ?? 20, minute: c.minute ?? 0)
        }
    }

    private func updateReminder() {
        guard model.settings.reminderOn else {
            reminderDenied = false
            Reminders.cancel()
            return
        }
        Task {
            let ok = await Reminders.schedule(at: model.settings.reminderTime)
            // Si lo apagó mientras se pedía permiso, no se deja programado.
            guard model.settings.reminderOn else { Reminders.cancel(); return }
            reminderDenied = !ok
            if !ok { model.settings.reminderOn = false }
        }
    }
}
