import FlexoKit
import Foundation
import Observation
import os

struct ReminderTime: Codable, Hashable {
    var hour = 20
    var minute = 0
}

struct AppSettings: Codable, Hashable {
    var session = SessionSettings()
    var soundsOn = true
    var voiceOn = true
    var hapticsOn = true
    var reminderOn = false
    var reminderTime = ReminderTime()
    var healthOn = false
    var hasOnboarded = false
    var level: Level = .beginner
    var focusAreas: [BodyArea] = []

    init() {}

    // Un ajuste nuevo en una versión futura toma su valor por defecto en vez de reiniciar todos.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        session = try c.decodeIfPresent(SessionSettings.self, forKey: .session) ?? d.session
        soundsOn = try c.decodeIfPresent(Bool.self, forKey: .soundsOn) ?? d.soundsOn
        voiceOn = try c.decodeIfPresent(Bool.self, forKey: .voiceOn) ?? d.voiceOn
        hapticsOn = try c.decodeIfPresent(Bool.self, forKey: .hapticsOn) ?? d.hapticsOn
        reminderOn = try c.decodeIfPresent(Bool.self, forKey: .reminderOn) ?? d.reminderOn
        reminderTime = try c.decodeIfPresent(ReminderTime.self, forKey: .reminderTime) ?? d.reminderTime
        healthOn = try c.decodeIfPresent(Bool.self, forKey: .healthOn) ?? d.healthOn
        hasOnboarded = try c.decodeIfPresent(Bool.self, forKey: .hasOnboarded) ?? d.hasOnboarded
        level = (try? c.decodeIfPresent(Level.self, forKey: .level)) ?? d.level
        let rawAreas: [String]? = try? c.decodeIfPresent([String].self, forKey: .focusAreas)
        focusAreas = rawAreas?.compactMap(BodyArea.init(rawValue:)) ?? d.focusAreas
    }
}

@MainActor
@Observable
final class AppModel {
    let library: StretchLibrary
    let presets: [Routine]

    var customRoutines: [Routine] { didSet { persist(customRoutines, to: routineStore) } }
    var history: [SessionRecord] { didSet { persist(history, to: historyStore) } }
    var settings: AppSettings { didSet { persist(settings, to: settingsStore) } }

    /// Aviso para el usuario si algún archivo guardado no se pudo leer o escribir.
    var dataWarning: String? = nil

    @ObservationIgnored private let routineStore = JSONStore<[Routine]>(filename: "routines.json")
    @ObservationIgnored private let historyStore = JSONStore<[SessionRecord]>(filename: "history.json")
    @ObservationIgnored private let settingsStore = JSONStore<AppSettings>(filename: "settings.json")

    init() {
        let library = (try? StretchLibrary.bundled()) ?? StretchLibrary(stretches: [])
        self.library = library
        self.presets = RoutineCatalog.presets(in: library)
        var problems: [String] = []
        func read<T: Codable>(_ store: JSONStore<T>, _ fallback: T) -> T {
            switch store.load() {
            case .missing: return fallback
            case .loaded(let value): return value
            case .unreadable(let backup, let error):
                Self.log.error("No se pudo leer \(store.url.lastPathComponent): \(String(describing: error))")
                problems.append(backup?.lastPathComponent ?? store.url.lastPathComponent)
                return fallback
            }
        }
        // Las rutinas propias pierden los pasos cuyos estiramientos ya no existan.
        self.customRoutines = read(JSONStore<[Routine]>(filename: "routines.json"), []).map { r in
            var r = r
            r.steps = r.steps.filter { library[$0.stretchID] != nil }
            return r
        }
        self.history = read(JSONStore<[SessionRecord]>(filename: "history.json"), [])
        self.settings = read(JSONStore<AppSettings>(filename: "settings.json"), AppSettings())
        if !problems.isEmpty {
            dataWarning = "Algunos datos no se pudieron leer y se guardaron aparte: \(problems.joined(separator: ", "))."
        }
    }

    private static let log = Logger(subsystem: "Flexo", category: "datos")

    private func persist<T: Codable>(_ value: T, to store: JSONStore<T>) {
        do { try store.save(value) } catch {
            Self.log.error("No se pudo guardar \(store.url.lastPathComponent): \(String(describing: error))")
            dataWarning = "No se pudieron guardar tus datos. Revisa el espacio libre del iPhone."
        }
    }

    /// Si una sesión se guarda: al menos 30 segundos estirando.
    static let minimumRecordedSeconds = 30

    func plan(for routine: Routine) -> SessionPlan {
        SessionPlan(routine: routine, library: library, settings: settings.session)
    }

    var stats: ProgressStats { ProgressStats(records: history) }

    var recommended: [Routine] {
        RoutineCatalog.recommended(from: presets, areas: Set(settings.focusAreas), level: settings.level, library: library)
    }

    func routines(in category: RoutineCategory) -> [Routine] {
        category == .custom ? customRoutines : presets.filter { $0.category == category }
    }

    func duration(of routine: Routine) -> Int { routine.duration(in: library, settings: settings.session) }

    func saveCustom(_ routine: Routine) {
        var r = routine
        r.category = .custom
        if let i = customRoutines.firstIndex(where: { $0.id == r.id }) { customRoutines[i] = r } else { customRoutines.append(r) }
    }

    func deleteCustom(_ routine: Routine) { customRoutines.removeAll { $0.id == routine.id } }

    /// Devuelve si la sesión quedó guardada.
    @discardableResult
    func recordSession(routine: Routine, start: Date, seconds: Int) -> Bool {
        guard seconds >= Self.minimumRecordedSeconds else { return false }
        history.append(SessionRecord(date: start, routineID: routine.id, routineTitle: routine.title, seconds: seconds,
                                     areas: routine.areas(in: library)))
        if settings.healthOn {
            Task { await HealthService.shared.saveFlexibilitySession(start: start, seconds: seconds) }
        }
        return true
    }
}

extension Int {
    /// 95 → "1 min 35 s", 600 → "10 min"
    var durationText: String {
        let m = self / 60, s = self % 60
        if m == 0 { return "\(s) s" }
        return s == 0 ? "\(m) min" : "\(m) min \(s) s"
    }

    var clockText: String { String(format: "%d:%02d", self / 60, self % 60) }
}
