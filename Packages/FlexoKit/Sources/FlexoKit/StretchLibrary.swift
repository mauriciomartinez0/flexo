import Foundation

public struct StretchLibrary: Sendable {
    public let stretches: [Stretch]
    private let byID: [String: Stretch]

    public init(stretches: [Stretch]) {
        self.stretches = stretches.sorted { $0.displayName.localizedCompare($1.displayName) == .orderedAscending }
        self.byID = Dictionary(stretches.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    public init(data: Data) throws {
        self.init(stretches: try JSONDecoder().decode([Stretch].self, from: data))
    }

    /// La biblioteca incluida en el paquete (free-exercise-db, dominio público).
    public static func bundled() throws -> StretchLibrary {
        guard let url = Bundle.module.url(forResource: "stretches", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try StretchLibrary(data: Data(contentsOf: url))
    }

    public subscript(id: String) -> Stretch? { byID[id] }

    public func filter(search: String = "", areas: Set<BodyArea> = [], levels: Set<Level> = [],
                       includeSelfMassage: Bool = true, withoutEquipmentOnly: Bool = false) -> [Stretch] {
        let query = search.trimmingCharacters(in: .whitespaces).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        return stretches.filter { s in
            if !areas.isEmpty, Set(s.areas).isDisjoint(with: areas) { return false }
            if !levels.isEmpty, !levels.contains(s.level) { return false }
            if !includeSelfMassage, s.isSelfMassage { return false }
            if withoutEquipmentOnly, s.needsEquipment || s.needsPartner { return false }
            if !query.isEmpty {
                let hay = (s.displayName + " " + s.name).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                if !hay.contains(query) { return false }
            }
            return true
        }
    }
}
