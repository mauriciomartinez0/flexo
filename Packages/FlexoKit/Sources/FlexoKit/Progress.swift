import Foundation

public struct SessionRecord: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var routineID: String
    public var routineTitle: String
    public var seconds: Int
    public var areas: [BodyArea]

    public init(id: UUID = UUID(), date: Date, routineID: String, routineTitle: String, seconds: Int, areas: [BodyArea] = []) {
        self.id = id; self.date = date; self.routineID = routineID; self.routineTitle = routineTitle
        self.seconds = seconds; self.areas = areas
    }

    // Una zona que ya no exista no invalida el registro entero.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        routineID = try c.decode(String.self, forKey: .routineID)
        routineTitle = try c.decode(String.self, forKey: .routineTitle)
        seconds = try c.decode(Int.self, forKey: .seconds)
        areas = (try c.decodeIfPresent([String].self, forKey: .areas) ?? []).compactMap(BodyArea.init(rawValue:))
    }
}

public struct DayActivity: Hashable, Identifiable, Sendable {
    public let day: Date
    public let seconds: Int
    public var minutes: Double { Double(seconds) / 60 }
    public var id: Date { day }
}

/// Estadísticas calculadas a partir del historial. Todo es puro para poder probarlo.
///
/// Los días se comparan por su número de día en el calendario, no por la fecha de la medianoche:
/// en zonas con cambio de horario a las 00:00 (Chile, Cuba…) ese día no tiene medianoche.
public struct ProgressStats: Sendable {
    public let records: [SessionRecord]
    public let calendar: Calendar

    public init(records: [SessionRecord], calendar: Calendar = .current) {
        self.records = records.sorted { $0.date > $1.date }
        self.calendar = calendar
    }

    private func dayNumber(_ date: Date) -> Int { calendar.ordinality(of: .day, in: .era, for: date) ?? 0 }

    private var activeDays: Set<Int> { Set(records.map { dayNumber($0.date) }) }

    private func secondsByDay() -> [Int: Int] {
        records.reduce(into: [:]) { $0[dayNumber($1.date), default: 0] += $1.seconds }
    }

    /// Días seguidos con al menos una sesión. Hoy sin sesión aún no rompe la racha.
    public func currentStreak(today: Date = .now) -> Int {
        let days = activeDays
        var day = dayNumber(today)
        if !days.contains(day) { day -= 1 }
        var streak = 0
        while days.contains(day) {
            streak += 1
            day -= 1
        }
        return streak
    }

    public func longestStreak() -> Int {
        var best = 0, run = 0
        var previous: Int?
        for d in activeDays.sorted() {
            run = previous == d - 1 ? run + 1 : 1
            best = max(best, run)
            previous = d
        }
        return best
    }

    public var totalMinutes: Int { records.reduce(0) { $0 + $1.seconds } / 60 }

    /// Minutos de los últimos `days` días, hoy incluido.
    public func minutes(inLast days: Int, today: Date = .now) -> Int {
        let first = dayNumber(today) - (days - 1)
        return records.filter { dayNumber($0.date) >= first }.reduce(0) { $0 + $1.seconds } / 60
    }

    /// Flexómetro: de 0 a 100, cuánta constancia hubo en las últimas 3 semanas.
    /// Los días recientes pesan más. Igual que la racha, hoy solo cuenta si ya estiraste.
    public func flexometer(today: Date = .now) -> Int {
        let days = activeDays
        let todayNumber = dayNumber(today)
        let start = days.contains(todayNumber) ? 0 : 1
        var score = 0.0, maxScore = 0.0
        for offset in start..<(start + 21) {
            let weight = 1.0 - Double(offset - start) / 30.0
            maxScore += weight
            if days.contains(todayNumber - offset) { score += weight }
        }
        return Int((score / maxScore * 100).rounded())
    }

    /// Para la gráfica: los segundos estirados cada día de las últimas `weeks` semanas.
    public func activity(weeks: Int, today: Date = .now) -> [DayActivity] {
        let byDay = secondsByDay()
        let todayNumber = dayNumber(today)
        return (0..<(weeks * 7)).reversed().map { offset in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -offset, to: today)!)
            return DayActivity(day: date, seconds: byDay[todayNumber - offset] ?? 0)
        }
    }

    /// Zonas más trabajadas.
    public func topAreas(limit: Int = 3) -> [BodyArea] {
        var counts: [BodyArea: Int] = [:]
        for r in records { for a in r.areas { counts[a, default: 0] += 1 } }
        return counts.sorted { $0.value == $1.value ? $0.key.rawValue < $1.key.rawValue : $0.value > $1.value }
            .prefix(limit).map(\.key)
    }
}

/// Guarda datos de la app como JSON en disco.
public struct JSONStore<Value: Codable>: Sendable {
    public enum LoadResult {
        case missing
        case loaded(Value)
        /// El archivo existía pero no se pudo leer; se apartó en `backup` para no sobrescribirlo.
        case unreadable(backup: URL?, error: Error)
    }

    public let url: URL
    public init(url: URL) { self.url = url }

    public init(filename: String, directory: URL? = nil) {
        let dir = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.url = dir.appendingPathComponent(filename)
    }

    public func load() -> LoadResult {
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
        do {
            let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
            return .loaded(try decoder.decode(Value.self, from: Data(contentsOf: url)))
        } catch {
            // Se aparta el archivo dañado para que el siguiente guardado no borre los datos.
            let stamp = ISO8601DateFormatter().string(from: .now).replacingOccurrences(of: ":", with: "-")
            let backup = url.deletingPathExtension().appendingPathExtension("corrupt-\(stamp).json")
            let moved = (try? FileManager.default.moveItem(at: url, to: backup)) != nil
            return .unreadable(backup: moved ? backup : nil, error: error)
        }
    }

    /// El valor guardado, o `nil` si no existe o no se pudo leer.
    public var value: Value? {
        if case .loaded(let v) = load() { return v }
        return nil
    }

    public func save(_ value: Value) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(value).write(to: url, options: .atomic)
    }
}
