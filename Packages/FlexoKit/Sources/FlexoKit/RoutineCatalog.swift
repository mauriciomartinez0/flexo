import Foundation

/// Rutinas predefinidas de Flexo, armadas a partir de la biblioteca abierta.
public enum RoutineCatalog {
    struct Template {
        let id, title, summary, symbol: String
        let category: RoutineCategory
        let level: Level
        let seconds: Int
        let stretches: [String]
    }

    static let templates: [Template] = [
        .init(id: "despertar", title: "Despertar", summary: "Movilidad suave para empezar el día.", symbol: "sunrise",
              category: .daily, level: .beginner, seconds: 30,
              stretches: ["Side_Neck_Stretch", "Shoulder_Circles", "Arm_Circles", "Cat_Stretch", "Standing_Lateral_Stretch",
                          "Standing_Hip_Circles", "Standing_Toe_Touches", "Upward_Stretch"]),
        .init(id: "oficina", title: "Pausa de oficina", summary: "Junto a tu escritorio: cuello, hombros y espalda.", symbol: "chair",
              category: .daily, level: .beginner, seconds: 30,
              stretches: ["Side_Neck_Stretch", "Shoulder_Raise", "Shoulder_Circles", "Upper_Back_Stretch", "Chair_Upper_Body_Stretch",
                          "Chair_Lower_Back_Stretch", "Chair_Leg_Extended_Stretch", "Elbows_Back"]),
        .init(id: "cuerpo-completo", title: "Cuerpo completo", summary: "Un repaso de la cabeza a los pies.", symbol: "figure.flexibility",
              category: .daily, level: .beginner, seconds: 30,
              stretches: ["Side_Neck_Stretch", "Shoulder_Stretch", "Triceps_Stretch", "Chest_And_Front_Of_Shoulder_Stretch",
                          "Cat_Stretch", "Childs_Pose", "Kneeling_Hip_Flexor", "Seated_Floor_Hamstring_Stretch",
                          "On_Your_Side_Quad_Stretch", "Calf_Stretch_Hands_Against_Wall"]),
        .init(id: "espalda-baja", title: "Alivio de espalda baja", summary: "Para la rigidez lumbar de estar sentado.", symbol: "figure.cooldown",
              category: .focus, level: .beginner, seconds: 40,
              stretches: ["Cat_Stretch", "Childs_Pose", "Hug_Knees_To_Chest", "One_Knee_To_Chest", "Knee_Across_The_Body",
                          "Standing_Pelvic_Tilt", "Spinal_Stretch"]),
        .init(id: "caderas", title: "Caderas abiertas", summary: "Flexores, glúteos e ingle.", symbol: "figure.mind.and.body",
              category: .focus, level: .intermediate, seconds: 40,
              stretches: ["Kneeling_Hip_Flexor", "Standing_Hip_Flexors", "Ankle_On_The_Knee", "Groin_and_Back_Stretch",
                          "Side_Lying_Groin_Stretch", "IT_Band_and_Glute_Stretch", "Worlds_Greatest_Stretch"]),
        .init(id: "isquiotibiales", title: "Isquiotibiales", summary: "Camino a tocarte los pies.", symbol: "figure.strengthtraining.functional",
              category: .focus, level: .beginner, seconds: 40,
              stretches: ["90_90_Hamstring", "Hamstring_Stretch", "Seated_Floor_Hamstring_Stretch", "Leg-Up_Hamstring_Stretch",
                          "Standing_Hamstring_and_Calf_Stretch", "The_Straddle"]),
        .init(id: "hombros-cuello", title: "Hombros y cuello", summary: "Suelta la tensión de pantallas y móvil.", symbol: "person.bust",
              category: .focus, level: .beginner, seconds: 30,
              stretches: ["Chin_To_Chest_Stretch", "Side_Neck_Stretch", "Looking_At_Ceiling", "Shoulder_Circles",
                          "Round_The_World_Shoulder_Stretch", "Shoulder_Stretch", "Elbows_Back", "Upper_Back_Stretch"]),
        .init(id: "dormir", title: "Antes de dormir", summary: "Posturas largas y tumbadas para relajarte.", symbol: "moon.stars",
              category: .relax, level: .beginner, seconds: 60,
              stretches: ["Childs_Pose", "Hug_Knees_To_Chest", "One_Knee_To_Chest", "Knee_Across_The_Body",
                          "Side-Lying_Floor_Stretch", "On-Your-Back_Quad_Stretch"]),
        .init(id: "corredores", title: "Después de correr", summary: "Pantorrillas, cuádriceps e isquiotibiales.", symbol: "figure.run",
              category: .sport, level: .beginner, seconds: 35,
              stretches: ["Standing_Gastrocnemius_Calf_Stretch", "Standing_Soleus_And_Achilles_Stretch", "Quad_Stretch",
                          "Runners_Stretch", "Standing_Hip_Flexors", "IT_Band_and_Glute_Stretch", "Hamstring_Stretch"]),
        .init(id: "calentamiento", title: "Calentamiento dinámico", summary: "Movimientos para preparar el cuerpo antes de entrenar.", symbol: "flame",
              category: .sport, level: .intermediate, seconds: 30,
              stretches: ["Arm_Circles", "Dynamic_Chest_Stretch", "Dynamic_Back_Stretch", "Standing_Hip_Circles",
                          "Front_Leg_Raises", "Side_Leg_Raises", "Inchworm", "Worlds_Greatest_Stretch"]),
        .init(id: "rodillo", title: "Rodillo de espuma", summary: "Automasaje para piernas y espalda.", symbol: "cylinder",
              category: .recovery, level: .intermediate, seconds: 45,
              stretches: ["Calves-SMR", "Hamstring-SMR", "Quadriceps-SMR", "Iliotibial_Tract-SMR", "Piriformis-SMR",
                          "Lower_Back-SMR", "Latissimus_Dorsi-SMR"]),
        .init(id: "avanzado", title: "Flexibilidad avanzada", summary: "Posturas exigentes. Necesitas una banda o un cinturón.", symbol: "star",
              category: .focus, level: .intermediate, seconds: 45,
              stretches: ["Worlds_Greatest_Stretch", "All_Fours_Quad_Stretch", "Intermediate_Hip_Flexor_and_Quad_Stretch",
                          "Intermediate_Groin_Stretch", "Seated_Hamstring_and_Calf_Stretch", "Groin_and_Back_Stretch",
                          "Iron_Crosses_stretch", "Looking_At_Ceiling"]),
    ]

    /// Rutinas predefinidas. Se omite cualquier estiramiento que no esté en la biblioteca.
    public static func presets(in library: StretchLibrary) -> [Routine] {
        templates.map { t in
            Routine(id: t.id, title: t.title, summary: t.summary, symbol: t.symbol, category: t.category, level: t.level,
                    steps: t.stretches.filter { library[$0] != nil }.map { RoutineStep(stretchID: $0, seconds: t.seconds) })
        }
    }

    /// Recomienda rutinas para las zonas y nivel elegidos en la bienvenida.
    public static func recommended(from routines: [Routine], areas: Set<BodyArea>, level: Level,
                                   library: StretchLibrary, limit: Int = 3) -> [Routine] {
        let scored = routines.enumerated().filter { $0.element.level <= level }.map { i, r -> (Routine, Double, Int) in
            // Cuánto se enfoca la rutina en las zonas elegidas: el músculo principal pesa más que el secundario.
            let weights = r.steps.compactMap { library[$0.stretchID] }.map { s -> Double in
                if let p = s.primaryArea, areas.contains(p) { return 1 }
                return Set(s.areas).isDisjoint(with: areas) ? 0 : 0.3
            }
            let focus = weights.isEmpty ? 0 : weights.reduce(0, +) / Double(weights.count)
            // Sin zonas elegidas, se prefieren las rutinas del día a día.
            let fallback = areas.isEmpty && r.category == .daily ? 1.0 : 0
            return (r, focus * 10 + fallback + (r.level == level ? 0.5 : 0), i)
        }
        // El índice del catálogo desempata, para que el orden sea siempre el mismo.
        return scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.2 < $1.2 }.prefix(limit).map(\.0)
    }
}
