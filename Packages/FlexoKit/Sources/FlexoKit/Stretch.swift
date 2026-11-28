import Foundation

public enum Level: String, Codable, CaseIterable, Comparable, Sendable {
    case beginner, intermediate, expert

    public var displayName: String {
        switch self {
        case .beginner: "Principiante"
        case .intermediate: "Intermedio"
        case .expert: "Avanzado"
        }
    }

    private var rank: Int { Level.allCases.firstIndex(of: self)! }
    public static func < (a: Level, b: Level) -> Bool { a.rank < b.rank }
}

/// Zonas del cuerpo que la app muestra al usuario, agrupando los músculos del dataset.
public enum BodyArea: String, Codable, CaseIterable, Identifiable, Sendable {
    case neck, shoulders, chest, arms, upperBack, lowerBack, core, hips, hamstrings, quads, calves

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .neck: "Cuello"
        case .shoulders: "Hombros"
        case .chest: "Pecho"
        case .arms: "Brazos"
        case .upperBack: "Espalda alta"
        case .lowerBack: "Espalda baja"
        case .core: "Abdomen"
        case .hips: "Caderas y glúteos"
        case .hamstrings: "Isquiotibiales"
        case .quads: "Cuádriceps"
        case .calves: "Pantorrillas"
        }
    }

    /// SF Symbol que representa la zona.
    public var symbol: String {
        switch self {
        case .neck: "person.bust"
        case .shoulders, .chest, .arms: "figure.arms.open"
        case .upperBack, .lowerBack: "figure.cooldown"
        case .core: "figure.core.training"
        case .hips: "figure.flexibility"
        case .hamstrings, .quads, .calves: "figure.walk"
        }
    }

    public static func of(muscle: String) -> BodyArea? {
        switch muscle {
        case "neck", "traps": .neck
        case "shoulders": .shoulders
        case "chest": .chest
        case "biceps", "triceps", "forearms": .arms
        case "lats", "middle back": .upperBack
        case "lower back": .lowerBack
        case "abdominals": .core
        case "glutes", "abductors", "adductors": .hips
        case "hamstrings": .hamstrings
        case "quadriceps": .quads
        case "calves": .calves
        default: nil
        }
    }
}

public struct Stretch: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let nameEs: String?
    /// Lado a lado, fijado a mano en Data/lados.json; si falta, se deduce de las instrucciones.
    public let unilateral: Bool?
    public let level: Level
    public let equipment: String?
    public let primaryMuscles: [String]
    public let secondaryMuscles: [String]
    public let instructions: [String]
    /// Nombres de archivo dentro de `Stretches/<id>/`.
    public let images: [String]

    public init(id: String, name: String, nameEs: String? = nil, unilateral: Bool? = nil, level: Level, equipment: String? = nil,
                primaryMuscles: [String], secondaryMuscles: [String] = [], instructions: [String], images: [String] = []) {
        self.id = id; self.name = name; self.nameEs = nameEs; self.unilateral = unilateral; self.level = level; self.equipment = equipment
        self.primaryMuscles = primaryMuscles; self.secondaryMuscles = secondaryMuscles
        self.instructions = instructions; self.images = images
    }

    public var displayName: String { nameEs ?? name }

    public var areas: [BodyArea] {
        var seen: [BodyArea] = []
        for a in (primaryMuscles + secondaryMuscles).compactMap(BodyArea.of) where !seen.contains(a) { seen.append(a) }
        return seen
    }

    public var primaryArea: BodyArea? { primaryMuscles.compactMap(BodyArea.of).first }

    /// Automasaje con rodillo u otro objeto (SMR en el dataset).
    public var isSelfMassage: Bool { id.hasSuffix("-SMR") || equipment == "foam roll" }

    public var needsEquipment: Bool {
        guard let equipment else { return false }
        return equipment != "body only"
    }

    public var equipmentDisplayName: String? {
        switch equipment {
        case nil, "body only": nil
        case "foam roll": "Rodillo de espuma"
        case "exercise ball": "Fitball"
        default: "Apoyo (silla, pared, banda…)"
        }
    }

    /// Necesita a otra persona para hacerlo.
    public var needsPartner: Bool { instructions.joined(separator: " ").lowercased().contains("partner") }

    /// Se hace primero de un lado y luego del otro.
    public var isUnilateral: Bool {
        if let unilateral { return unilateral }
        let text = instructions.joined(separator: " ").lowercased()
        let cues = ["other side", "other leg", "other arm", "other foot", "opposite side", "opposite leg", "opposite arm",
                    "switch sides", "switch legs", "switch arms", "each side", "each leg", "each arm", "alternate",
                    "one leg", "one arm", "one foot", "your left", "your right", "towards your shoulder"]
        return cues.contains { text.contains($0) }
    }
}
