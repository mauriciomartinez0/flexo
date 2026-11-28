import Foundation

public struct RoutineStep: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var stretchID: String
    /// Segundos de mantenimiento (por lado si el estiramiento es unilateral).
    public var seconds: Int

    public init(id: UUID = UUID(), stretchID: String, seconds: Int) {
        self.id = id; self.stretchID = stretchID; self.seconds = seconds
    }
}

public enum RoutineCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case daily, focus, relax, sport, recovery, custom
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .daily: "Día a día"
        case .focus: "Por zona"
        case .relax: "Relajación"
        case .sport: "Deporte"
        case .recovery: "Recuperación"
        case .custom: "Mis rutinas"
        }
    }
}

public struct Routine: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var summary: String
    public var symbol: String
    public var category: RoutineCategory
    public var level: Level
    public var steps: [RoutineStep]

    public init(id: String = UUID().uuidString, title: String, summary: String = "", symbol: String = "figure.flexibility",
                category: RoutineCategory = .custom, level: Level = .beginner, steps: [RoutineStep]) {
        self.id = id; self.title = title; self.summary = summary; self.symbol = symbol
        self.category = category; self.level = level; self.steps = steps
    }

    public var isCustom: Bool { category == .custom }

    /// Duración total estimada, contando ambos lados y las transiciones.
    public func duration(in library: StretchLibrary, settings: SessionSettings = .init()) -> Int {
        SessionPlan(routine: self, library: library, settings: settings).totalSeconds
    }

    public func areas(in library: StretchLibrary) -> [BodyArea] {
        var seen: [BodyArea] = []
        for step in steps { if let a = library[step.stretchID]?.primaryArea, !seen.contains(a) { seen.append(a) } }
        return seen
    }
}
