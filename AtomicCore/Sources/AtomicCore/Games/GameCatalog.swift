public enum GameDifficulty: String, CaseIterable, Codable, Identifiable, Sendable {
    case easy, medium, hard
    public var id: String { rawValue }

    public var questionCount: Int { self == .easy ? 8 : self == .medium ? 16 : 24 }

    /// Seconds to answer in.
    public var timeLimit: Double { self == .easy ? 20 : self == .medium ? 12 : 7.5 }

    public var multiplier: Double { self == .easy ? 1 : self == .medium ? 1.3 : 1.5 }

    /// For a wrong answer or none.
    public var livesLost: Int { self == .hard ? 2 : 1 }
}

public struct GameCategory: Hashable, Identifiable, Sendable {
    public let key: String
    /// String key of its name.
    public let titleKey: String
    public let needsProPlus: Bool

    public var id: String { key }

    init(_ key: String, titleKey: String, proPlus: Bool = false) {
        self.key = key
        self.titleKey = titleKey
        needsProPlus = proPlus
    }
}

public struct LevelBox: Identifiable, Sendable {
    public let levels: ClosedRange<Int>
    public let categories: [GameCategory]
    public var id: Int { levels.lowerBound }
}

/// A mix of every category up to and including the box that starts at `unlockLevel`.
public struct GameExam: Identifiable, Hashable, Sendable {
    public let key: String
    public let unlockLevel: Int
    public var id: String { key }

    public var categories: [GameCategory] { boxes.flatMap(\.categories) }
    public var topLevel: Int { boxes.map(\.levels.upperBound).max() ?? 0 }
    private var boxes: [LevelBox] { GameCatalog.boxes.filter { $0.levels.lowerBound <= unlockLevel } }

    /// Longer than a game of one category, and longer the more categories it covers.
    public func questionCount(_ difficulty: GameDifficulty) -> Int {
        let base = difficulty == .easy ? 12 : difficulty == .medium ? 20 : 30
        let smallest = GameCatalog.exams[0].categories.count
        return base + base * max(0, categories.count - smallest) / 60
    }
}

/// The games by level. Exams sit after some of the boxes and need PRO+, because they mix in categories that do.
public enum GameCatalog {
    public static let completionXP = 25
    public static let perfectXP = 25
    public static let examXP = 75
    public static let examPassPercent = 60

    public static let boxes: [LevelBox] = [
        LevelBox(levels: 0...4, categories: [
            GameCategory("element_symbols", titleKey: "element_symbols"),
            GameCategory("element_names", titleKey: "element_names"),
            GameCategory("element_classifications", titleKey: "element_groups"),
            GameCategory("odd_one_out_series", titleKey: "game_odd_one_out"),
            GameCategory("discovered_by", titleKey: "discovered_by", proPlus: true),
            GameCategory("discovery_year", titleKey: "discovery_year", proPlus: true),
        ]),
        LevelBox(levels: 5...9, categories: [
            GameCategory("appearance", titleKey: "appearance"),
            GameCategory("atomic_number", titleKey: "atomic_number"),
            GameCategory("periodic_period", titleKey: "game_period"),
            GameCategory("electrical_type", titleKey: "electrical_type", proPlus: true),
            GameCategory("radioactive", titleKey: "radioactive", proPlus: true),
            GameCategory("periodic_group", titleKey: "game_group", proPlus: true),
        ]),
        LevelBox(levels: 10...14, categories: [
            GameCategory("atomic_mass", titleKey: "atomic_mass"),
            GameCategory("density", titleKey: "density"),
            GameCategory("compare_pair", titleKey: "game_compare_pair"),
            GameCategory("electronegativity", titleKey: "electronegativity", proPlus: true),
            GameCategory("block", titleKey: "block", proPlus: true),
            GameCategory("valence_electrons", titleKey: "game_valence_electrons", proPlus: true),
        ]),
        LevelBox(levels: 15...19, categories: [
            GameCategory("magnetic_type", titleKey: "magnetic_type"),
            GameCategory("phase_stp", titleKey: "phase_stp"),
            GameCategory("crystal_structure", titleKey: "crystal_structure", proPlus: true),
            GameCategory("superconducting_point", titleKey: "superconducting_point", proPlus: true),
        ]),
        LevelBox(levels: 20...24, categories: [
            GameCategory("neutron_cross_sectional", titleKey: "neutron_cross_sectional"),
            GameCategory("specific_heat_capacity", titleKey: "specific_heat_capacity"),
            GameCategory("molar_mass", titleKey: "game_molar_mass"),
            GameCategory("mohs_hardness", titleKey: "mohs_hardness", proPlus: true),
            GameCategory("vickers_hardness", titleKey: "vickers_hardness", proPlus: true),
            GameCategory("brinell_hardness", titleKey: "brinell_hardness", proPlus: true),
        ]),
        LevelBox(levels: 25...29, categories: [
            GameCategory("element_boiling_celsius", titleKey: "boiling_point_celsius"),
            GameCategory("element_boiling_fahrenheit", titleKey: "boiling_point_fahrenheit"),
            GameCategory("element_boiling_kelvin", titleKey: "boiling_point_kelvin"),
            GameCategory("isotope_neutrons", titleKey: "game_isotope_neutrons"),
            GameCategory("element_melting_celsius", titleKey: "melting_point_celsius", proPlus: true),
            GameCategory("element_melting_fahrenheit", titleKey: "melting_point_fahrenheit", proPlus: true),
            GameCategory("element_melting_kelvin", titleKey: "melting_point_kelvin", proPlus: true),
        ]),
        LevelBox(levels: 30...34, categories: [
            GameCategory("earth_crust", titleKey: "abundance_earth_crust"),
            GameCategory("earth_soils", titleKey: "abundance_earth_soils", proPlus: true),
        ]),
        LevelBox(levels: 35...39, categories: [
            GameCategory("nfpa_health", titleKey: "hazard_health"),
            GameCategory("nfpa_flammability", titleKey: "hazard_flammability"),
            GameCategory("nfpa_instability", titleKey: "hazard_instability", proPlus: true),
            GameCategory("nfpa_diamond", titleKey: "hazard_diamond", proPlus: true),
        ]),
        LevelBox(levels: 40...44, categories: [
            GameCategory("superlative_highest", titleKey: "game_highest"),
            GameCategory("superlative_lowest", titleKey: "game_lowest", proPlus: true),
            // Ranks figures that need PRO on the element page.
            GameCategory("superlative_advanced", titleKey: "game_extremes_advanced", proPlus: true),
        ]),
        LevelBox(levels: 45...49, categories: [
            GameCategory("isotope_stability", titleKey: "game_isotope_stability"),
            GameCategory("isotope_half_life", titleKey: "game_isotope_half_life", proPlus: true),
            GameCategory("isotope_decay", titleKey: "game_isotope_decay", proPlus: true),
        ]),
    ]

    public static let exams = [5, 15, 25, 35, 45].map { GameExam(key: "exam_\($0)", unlockLevel: $0) }

    /// The exam that comes after a box, if one does.
    public static func exam(after box: LevelBox) -> GameExam? { exams.first { $0.unlockLevel == box.levels.lowerBound } }

    public static func unlocked(level: Int, tier: Tier) -> [GameCategory] {
        boxes.filter { level >= $0.levels.lowerBound }.flatMap(\.categories).filter { !$0.needsProPlus || tier >= .proPlus }
    }

    /// XP for a right answer.
    static func baseXP(_ category: String) -> Int {
        switch category {
        case "element_symbols", "element_names": 10
        case "element_classifications": 13
        case "discovered_by", "discovery_year": 15
        case "appearance", "atomic_number", "odd_one_out_series": 20
        case "electrical_type", "radioactive": 25
        case "atomic_mass", "density": 30
        case "electronegativity", "block": 35
        case "magnetic_type", "phase_stp", "periodic_period": 40
        case "crystal_structure", "superconducting_point": 45
        case "neutron_cross_sectional", "specific_heat_capacity", "periodic_group": 50
        case "mohs_hardness", "vickers_hardness", "brinell_hardness": 55
        case "element_boiling_kelvin", "element_boiling_celsius", "element_boiling_fahrenheit",
             "element_melting_kelvin", "element_melting_celsius", "element_melting_fahrenheit",
             "compare_pair", "valence_electrons", "molar_mass": 60
        case "earth_crust", "earth_soils": 70
        case "isotope_neutrons": 75
        case "nfpa_health", "nfpa_flammability", "nfpa_instability": 80
        case "nfpa_diamond": 85
        case "superlative_highest", "superlative_lowest": 90
        case "isotope_stability": 100
        case "superlative_advanced", "isotope_half_life", "isotope_decay": 110
        default: 20
        }
    }
}
