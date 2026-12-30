/// A multiple choice question.
public struct QuizQuestion: Codable, Equatable, Sendable {
    public let text: String
    public let answer: String
    /// Two to four, the answer among them, in the order to show them.
    public let options: [String]
    public let baseXP: Int
    public let category: String
}

func makeQuestion(_ category: String, _ text: String, _ answer: String, _ options: [String]) -> QuizQuestion {
    QuizQuestion(text: text, answer: answer, options: options, baseXP: GameCatalog.baseXP(category), category: category)
}

/// Makes the questions for the games. The rules are those of the other Atomic apps.
public struct QuizMaker<Random: RandomNumberGenerator> {
    /// Gives the text of a string key, with its values filled in.
    public typealias Text = (_ key: String, _ values: [String]) -> String

    let table: ElementTable
    let difficulty: GameDifficulty
    let text: Text
    var random: Random

    public init(table: ElementTable, difficulty: GameDifficulty, random: Random, text: @escaping Text) {
        self.table = table
        self.difficulty = difficulty
        self.random = random
        self.text = text
    }

    /// Fewer than `count` when the data does not have enough to ask about.
    public mutating func questions(for kind: GameSession.Kind, count: Int) -> [QuizQuestion] {
        switch kind {
        case .category(let category): questions(category.key, count: count)
        case .exam(let exam): examQuestions(exam, count: count)
        }
    }

    /// Goes round all the categories in a shuffled order, so that every one of them gets asked about.
    private mutating func examQuestions(_ exam: GameExam, count: Int) -> [QuizQuestion] {
        var questions: [QuizQuestion] = []
        var asked = Set<String>()
        var order: [String] = []
        for _ in 0..<(count * 8) where questions.count < count {
            if order.isEmpty { order = exam.categories.map(\.key).shuffled(using: &random) }
            guard let question = self.questions(order.removeLast(), count: 1).first,
                  asked.insert(question.text + question.answer).inserted else { continue }
            questions.append(question)
        }
        return questions
    }

    mutating func questions(_ category: String, count: Int) -> [QuizQuestion] {
        switch category {
        case "superlative_highest": superlatives(category, count, RankedFigure.basic, highest: true)
        case "superlative_lowest": superlatives(category, count, RankedFigure.basic, highest: false)
        case "superlative_advanced": superlatives(category, count, RankedFigure.advanced, highest: nil)
        case "compare_pair": superlatives(category, count, RankedFigure.basic, highest: nil, options: 2)
        case "odd_one_out_series": oddOneOut(category, count)
        case "element_classifications": classifications(category, count)
        case "periodic_period": positions(category, count, "question_period_of") { PeriodicPosition.period($0) }
        case "periodic_group": positions(category, count, "question_group_of") { PeriodicPosition.group($0) }
        case "valence_electrons": positions(category, count, "question_valence_electrons") { PeriodicPosition.valenceElectrons($0) }
        case "molar_mass": molarMasses(category, count)
        case "isotope_neutrons": neutronCounts(category, count)
        case "isotope_stability": stableIsotopes(category, count)
        case "isotope_half_life": halfLives(category, count)
        case "isotope_decay": decays(category, count)
        default: lookups(category, count)
        }
    }

    /// Collects questions from `make`, which gives nil for a draw that makes a bad one. None is asked twice.
    mutating func collect(_ count: Int, tries: Int, _ make: (inout Random) -> QuizQuestion?) -> [QuizQuestion] {
        var questions: [QuizQuestion] = []
        var asked = Set<String>()
        for _ in 0..<(count * tries) where questions.count < count {
            guard let question = make(&random), Set(question.options).count == question.options.count,
                  asked.insert(question.text + "|" + question.options.sorted().joined(separator: "|")).inserted
            else { continue }
            questions.append(question)
        }
        return questions
    }
}

// MARK: One property of one element

extension QuizMaker {
    private struct Lookup {
        let questionKey: String
        let value: (Element) -> String?
    }

    /// The games that ask for a value on the element page.
    private func lookup(_ category: String) -> Lookup? {
        func field(_ key: String, _ field: String) -> Lookup {
            Lookup(questionKey: key) { $0[field: field].map(ElementFormat.superscripted) }
        }
        func rating(_ key: String, _ prefix: String, _ level: @escaping (Hazard) -> Int?) -> Lookup {
            Lookup(questionKey: key) { element in
                level(Hazard(element)).flatMap { (0...4).contains($0) ? text("\(prefix)\($0)", []) : nil }
            }
        }
        return switch category {
        case "element_symbols": Lookup(questionKey: "question_element_symbol") { $0.symbol }
        case "element_names": Lookup(questionKey: "question_element_name") { $0.name }
        case "discovered_by": field("question_discovered_by", "element_discovered_name")
        case "discovery_year": field("question_discovery_year", "element_year")
        case "appearance": field("question_appearance", "element_appearance")
        case "atomic_number": Lookup(questionKey: "question_atomic_number") { String($0.number) }
        case "electrical_type": field("question_electrical_type", "electrical_type")
        case "atomic_mass": field("question_atomic_mass", "element_atomicmass")
        case "density": field("question_density", "element_density")
        case "electronegativity": field("question_electronegativity", "element_electronegativty")
        case "block": field("question_block", "element_block")
        case "magnetic_type": field("question_magnetic_type", "magnetic_type")
        case "phase_stp": field("question_phase_stp", "element_phase")
        case "crystal_structure": field("question_crystal_structure", "crystal_structure")
        case "superconducting_point": field("question_superconducting_point", "superconducting_point")
        case "neutron_cross_sectional": field("question_neutron_cross_sectional", "neutron_cross_sectional")
        case "specific_heat_capacity": field("question_specific_heat_capacity", "element_specific_heat_capacity")
        case "mohs_hardness": field("question_mohs_hardness", "mohs_hardness")
        case "vickers_hardness": field("question_vickers_hardness", "vickers_hardness")
        case "brinell_hardness": field("question_brinell_hardness", "brinell_hardness")
        case "element_boiling_kelvin": field("question_boiling_point_kelvin", "element_boiling_kelvin")
        case "element_boiling_celsius": field("question_boiling_point_celsius", "element_boiling_celsius")
        case "element_boiling_fahrenheit": field("question_boiling_point_fahrenheit", "element_boiling_fahrenheit")
        case "element_melting_kelvin": field("question_melting_point_kelvin", "element_melting_kelvin")
        case "element_melting_celsius": field("question_melting_point_celsius", "element_melting_celsius")
        case "element_melting_fahrenheit": field("question_melting_point_fahrenheit", "element_melting_fahrenheit")
        case "earth_crust": field("question_earth_crust_abundance", "earth_crust")
        case "earth_soils": field("question_earth_soils_abundance", "earth_soils")
        case "nfpa_health": rating("question_nfpa_health", "ai_nfpa_health_", \.health)
        case "nfpa_flammability": rating("question_nfpa_flammability", "ai_nfpa_flammable_", \.flammability)
        case "nfpa_instability": rating("question_nfpa_instability", "ai_nfpa_instability_", \.instability)
        case "nfpa_diamond":
            Lookup(questionKey: "question_nfpa_diamond") { element in
                let hazard = Hazard(element)
                guard let h = hazard.health, let f = hazard.flammability, let i = hazard.instability else { return nil }
                return "H\(h) / F\(f) / I\(i)"
            }
        default: nil
        }
    }

    private mutating func lookups(_ category: String, _ count: Int) -> [QuizQuestion] {
        if category == "radioactive" { return radioactive(category, count) }
        guard let lookup = lookup(category) else { return [] }
        // The first letter is raised so that the data's spelling does not make two options of one answer.
        let values = table.elements.compactMap { element -> (Element, String)? in
            guard let value = lookup.value(element)?.trimmed, !value.isEmpty else { return nil }
            return (element, value.prefix(1).uppercased() + value.dropFirst())
        }
        let distinct = Array(Set(values.map(\.1))).sorted()
        guard distinct.count >= 2 else { return [] }
        let (text, isName) = (self.text, category == "element_names")
        var asked = Set<String>()
        return collect(count, tries: 8) { random in
            guard let (element, answer) = values.randomElement(using: &random), !asked.contains(element.key) else { return nil }
            asked.insert(element.key)
            let wrong = distinct.filter { $0 != answer }.shuffled(using: &random).prefix(3)
            let question = text(lookup.questionKey, [isName ? element.symbol : element.name])
            return makeQuestion(category, question, answer, (wrong + [answer]).shuffled(using: &random))
        }
    }

    private mutating func radioactive(_ category: String, _ count: Int) -> [QuizQuestion] {
        let (yes, no) = (text("answer_yes", []), text("answer_no", []))
        let elements = table.elements
        let text = self.text
        return collect(count, tries: 8) { random in
            guard let element = elements.randomElement(using: &random) else { return nil }
            // The data has "yes" and "no" in every language.
            let isRadioactive = element[.radioactive]?.lowercased().hasPrefix("y") == true
            return makeQuestion(category, text("question_radioactive", [element.name]), isRadioactive ? yes : no, [yes, no])
        }
    }
}
