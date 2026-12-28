/// A figure to rank elements by, with the question for each end of it.
struct RankedFigure: Sendable {
    let field: String
    let highestKey: String
    let lowestKey: String

    init(_ field: String, _ highestKey: String, _ lowestKey: String) {
        self.field = field
        self.highestKey = highestKey
        self.lowestKey = lowestKey
    }

    static let basic = [
        RankedFigure("element_atomicmass", "question_highest_atomic_mass", "question_lowest_atomic_mass"),
        RankedFigure("element_density", "question_highest_density", "question_lowest_density"),
        RankedFigure("element_melting_kelvin", "question_highest_melting_point", "question_lowest_melting_point"),
        RankedFigure("element_boiling_kelvin", "question_highest_boiling_point", "question_lowest_boiling_point"),
        RankedFigure("element_electronegativty", "question_highest_electronegativity", "question_lowest_electronegativity"),
        RankedFigure("element_fusion_heat", "question_highest_fusion_heat", "question_lowest_fusion_heat"),
        RankedFigure("element_vaporization_heat", "question_highest_vaporization_heat", "question_lowest_vaporization_heat"),
        RankedFigure("thermal_conductivity", "question_highest_thermal_conductivity", "question_lowest_thermal_conductivity"),
        RankedFigure("molar_volume", "question_largest_molar_volume", "question_smallest_molar_volume"),
        RankedFigure("element_atomic_radius", "question_largest_atomic_radius", "question_smallest_atomic_radius"),
    ]

    /// These need PRO on the element page, so the game with them needs PRO+.
    static let advanced = [
        RankedFigure("mohs_hardness", "question_highest_mohs_hardness", "question_lowest_mohs_hardness"),
        RankedFigure("vickers_hardness", "question_highest_vickers_hardness", "question_lowest_vickers_hardness"),
        RankedFigure("brinell_hardness", "question_highest_brinell_hardness", "question_lowest_brinell_hardness"),
        RankedFigure("young_modulus", "question_highest_young_modulus", "question_lowest_young_modulus"),
        RankedFigure("bulk_modulus", "question_highest_bulk_modulus", "question_lowest_bulk_modulus"),
        RankedFigure("shear_modulus", "question_highest_shear_modulus", "question_lowest_shear_modulus"),
        RankedFigure("speed_of_sound_solid", "question_highest_speed_of_sound", "question_lowest_speed_of_sound"),
    ]

    private static let form = Pattern("^[A-Za-z][A-Za-z0-9]{0,7}\\s*:\\s*")
    private static let number = Pattern("^([0-9]+(?:\\.[0-9]+)?)(\\s*[-–—]\\s*[0-9])?")

    /// "Br2: 3.1028 (g/cm^3)" as 3.1028. Nil without a figure, for a range, and for one that is only approximate or
    /// that has several forms, "0.5 (graphite), 10.0 (diamond)", because those cannot be ranked fairly.
    static func value(_ text: String?) -> Double? {
        guard var text = text?.trimmed else { return nil }
        if let prefix = form.first(in: text) { text.removeSubrange(prefix.range) }
        guard !text.contains(","), let match = number.first(in: text), match.groups[2] == nil else { return nil }
        return match.groups[1].flatMap { Double($0) }
    }
}

extension QuizMaker {
    /// "Which of these has the highest density?" Asked of the elements drawn, not of the whole table, whose extremes
    /// are soon learned by heart.
    mutating func superlatives(
        _ category: String, _ count: Int, _ figures: [RankedFigure], highest: Bool?, options: Int = 4
    ) -> [QuizQuestion] {
        let pools = figures.map { figure in
            table.elements.compactMap { element in RankedFigure.value(element[field: figure.field]).map { (element.name, $0) } }
        }
        // Nobody can be expected to tell 7.85 from 7.87. The harder the game, the closer they may be.
        let margin = difficulty == .easy ? 0.25 : difficulty == .medium ? 0.12 : 0.05
        let text = self.text
        return collect(count, tries: 12) { random in
            guard let at = figures.indices.randomElement(using: &random), pools[at].count >= options else { return nil }
            let draw = pools[at].shuffled(using: &random).prefix(options)
            let wantsHighest = highest ?? Bool.random(using: &random)
            let order = draw.sorted { wantsHighest ? $0.1 > $1.1 : $0.1 < $1.1 }
            let (first, second) = (order[0].1, order[1].1)
            let scale = max(abs(first), abs(second))
            guard scale > 0, abs(first - second) / scale >= margin else { return nil }
            let key = wantsHighest ? figures[at].highestKey : figures[at].lowestKey
            return makeQuestion(category, text(key, []), order[0].0, draw.map(\.0))
        }
    }

    // MARK: Families

    /// By the name shown, because transition and post-transition metals share one: an element from one of them would
    /// not be the odd one out among the other.
    private var families: [String: [Element]] {
        Dictionary(grouping: table.elements) { text(ElementCategory(number: $0.number).nameKey, []) }
    }

    mutating func classifications(_ category: String, _ count: Int) -> [QuizQuestion] {
        let families = self.families
        let names = families.keys.sorted()
        let elements = table.elements
        let text = self.text
        var asked = Set<String>()
        return collect(count, tries: 8) { random in
            guard let element = elements.randomElement(using: &random), asked.insert(element.key).inserted else { return nil }
            let answer = text(ElementCategory(number: element.number).nameKey, [])
            let wrong = names.filter { $0 != answer }.shuffled(using: &random).prefix(3)
            return makeQuestion(
                category, text("question_element_group", [element.name]), answer, (wrong + [answer]).shuffled(using: &random)
            )
        }
    }

    /// "Which of these is NOT a noble gas?"
    mutating func oddOneOut(_ category: String, _ count: Int) -> [QuizQuestion] {
        let families = self.families
        let names = families.filter { $0.value.count >= 3 }.keys.sorted()
        let elements = table.elements
        let text = self.text
        return collect(count, tries: 12) { random in
            guard let name = names.randomElement(using: &random), let family = families[name] else { return nil }
            let numbers = Set(family.map(\.number))
            guard let odd = elements.filter({ !numbers.contains($0.number) }).randomElement(using: &random) else { return nil }
            let options = family.shuffled(using: &random).prefix(3).map(\.name) + [odd.name]
            return makeQuestion(category, text("question_not_a_series", [name]), odd.name, options.shuffled(using: &random))
        }
    }

    /// "Which period is titanium in?"
    mutating func positions(
        _ category: String, _ count: Int, _ key: String, _ value: (Int) -> Int?
    ) -> [QuizQuestion] {
        let pool = table.elements.compactMap { element in value(element.number).map { (element, $0) } }
        let values = Set(pool.map(\.1)).sorted()
        let text = self.text
        var asked = Set<String>()
        return collect(count, tries: 8) { random in
            guard let (element, answer) = pool.randomElement(using: &random), asked.insert(element.key).inserted else { return nil }
            // Near misses make a better question than values from the far end of the table.
            let near = values.filter { $0 != answer }.sorted { abs($0 - answer) < abs($1 - answer) }.prefix(6)
            let options = near.shuffled(using: &random).prefix(3) + [answer]
            return makeQuestion(category, text(key, [element.name]), String(answer), options.shuffled(using: &random).map { String($0) })
        }
    }
}

extension ElementCategory {
    /// String key of the family's name.
    public var nameKey: String {
        switch self {
        case .alkaliMetal: "ai_series_alkali_metal_label"
        case .alkalineEarthMetal: "ai_series_alkaline_earth_label"
        case .lanthanoid: "ai_series_lanthanide_label"
        case .actinoid: "ai_series_actinide_label"
        case .metalloid: "ai_series_metalloid_label"
        case .halogen: "ai_series_halogen_label"
        case .nobleGas: "ai_series_noble_gas_label"
        case .nonmetal: "ai_series_nonmetal_label"
        case .postTransitionMetal, .transitionMetal: "ai_series_transition_metal_label"
        }
    }
}
