import Foundation

private let compounds = [
    // Water, acids and bases
    "H2O", "H2O2", "HCl", "HBr", "HF", "HNO3", "HNO2", "H2SO4", "H2SO3", "H3PO4",
    "H2CO3", "H2S", "NaOH", "KOH", "LiOH", "Ca(OH)2", "Mg(OH)2", "Ba(OH)2", "NH3", "Al(OH)3",
    // Halides and simple salts
    "NaCl", "KCl", "LiCl", "CaCl2", "MgCl2", "AlCl3", "FeCl2", "FeCl3", "CuCl2", "ZnCl2",
    "NaF", "CaF2", "KI", "NaBr", "AgCl", "NH4Cl",
    // Sulfates, carbonates, nitrates, phosphates
    "CuSO4", "ZnSO4", "MgSO4", "FeSO4", "Na2SO4", "K2SO4", "CaSO4", "BaSO4", "Al2(SO4)3", "Fe2(SO4)3",
    "CaCO3", "Na2CO3", "K2CO3", "MgCO3", "NaHCO3", "Li2CO3",
    "NaNO3", "KNO3", "AgNO3", "Ca(NO3)2", "Cu(NO3)2", "NH4NO3", "Ca3(PO4)2", "Na3PO4", "K3PO4",
    // Oxidisers and other notable salts
    "KMnO4", "K2Cr2O7", "K2CrO4", "NaClO", "NaClO3", "KClO3", "Na2S2O3",
    // Oxides
    "CO", "CO2", "SO2", "SO3", "NO", "NO2", "N2O", "Fe2O3", "Fe3O4", "Al2O3",
    "CaO", "MgO", "ZnO", "CuO", "TiO2", "SiO2", "MnO2", "PbO2", "P4O10", "Na2O",
    // Organic
    "CH4", "C2H6", "C3H8", "C4H10", "C2H4", "C2H2", "C6H6", "C7H8",
    "CH3OH", "C2H5OH", "C3H7OH", "CH3COOH", "C6H12O6", "C12H22O11", "CO(NH2)2",
    // Others
    "SiC", "PH3", "N2H4", "SF6", "CCl4", "CHCl3",
]

extension QuizMaker {
    /// "What is the molar mass of Fe2(SO4)3?"
    mutating func molarMasses(_ category: String, _ count: Int) -> [QuizQuestion] {
        let table = self.table
        let masses = compounds.compactMap { formula in
            ChemistryMath.parseFormula(formula) { table.element(symbol: $0)?.atomicMass }.map { (formula, $0.molarMass) }
        }
        let text = self.text
        func shown(_ mass: Double) -> String {
            text("molar_mass_value", [mass.formatted(.number.precision(.fractionLength(2)).grouping(.never))])
        }
        var asked = Set<String>()
        return collect(count, tries: 8) { random in
            guard let (formula, mass) = masses.randomElement(using: &random), asked.insert(formula).inserted else { return nil }
            let answer = shown(mass)
            // Those of other compounds of about the same size, so that no answer is wrong at a glance.
            let near = Set(masses.filter { ($0.1 / mass) >= 0.4 && ($0.1 / mass) <= 2.5 }.map { shown($0.1) }).subtracting([answer])
            guard near.count >= 3 else { return nil }
            let options = near.sorted().shuffled(using: &random).prefix(3) + [answer]
            let name = ElementFormat.subscripted(formula: formula)
            return makeQuestion(category, text("question_molar_mass", [name]), answer, options.shuffled(using: &random))
        }
    }

    // MARK: Isotopes

    private struct QuizIsotope {
        /// "C-14". The data's own names are spelled in several ways.
        let label: String
        let neutrons: Int
        let isotope: Isotope
    }

    /// Those whose numbers agree. A name that two records share would make a question with no answer.
    private var isotopes: [QuizIsotope] {
        let all = table.elements.flatMap { element in
            element.isotopes.compactMap { isotope -> QuizIsotope? in
                guard let protons = isotope.protons.flatMap({ Int($0) }), let neutrons = isotope.neutrons.flatMap({ Int($0) }),
                      let mass = isotope.massNumber, protons + neutrons == mass, protons == element.number else { return nil }
                return QuizIsotope(label: "\(element.symbol)-\(mass)", neutrons: neutrons, isotope: isotope)
            }
        }
        let counts = Dictionary(all.map { ($0.label, 1) }, uniquingKeysWith: +)
        return all.filter { counts[$0.label] == 1 }
    }

    mutating func neutronCounts(_ category: String, _ count: Int) -> [QuizQuestion] {
        let pool = isotopes
        let text = self.text
        var asked = Set<String>()
        return collect(count, tries: 8) { random in
            guard let isotope = pool.randomElement(using: &random), asked.insert(isotope.label).inserted else { return nil }
            let answer = isotope.neutrons
            // Close enough that it takes counting.
            let near = ((answer - 4)...(answer + 4)).filter { $0 >= 0 && $0 != answer }
            let options = near.shuffled(using: &random).prefix(3) + [answer]
            return makeQuestion(
                category, text("question_isotope_neutrons", [isotope.label]), String(answer),
                options.shuffled(using: &random).map { String($0) }
            )
        }
    }

    mutating func stableIsotopes(_ category: String, _ count: Int) -> [QuizQuestion] {
        let pool = isotopes
        let stable = pool.filter(\.isotope.hasStableHalfLife)
        let unstable = pool.filter { !$0.isotope.hasStableHalfLife }
        let text = self.text
        return collect(count, tries: 10) { random in
            guard let answer = stable.randomElement(using: &random), unstable.count >= 3 else { return nil }
            let options = unstable.shuffled(using: &random).prefix(3).map(\.label) + [answer.label]
            return makeQuestion(category, text("question_isotope_stable", []), answer.label, options.shuffled(using: &random))
        }
    }

    mutating func halfLives(_ category: String, _ count: Int) -> [QuizQuestion] {
        let pool = isotopes.compactMap { isotope in isotope.isotope.halfLifeSeconds.map { (isotope.label, $0) } }
        let text = self.text
        return collect(count, tries: 12) { random in
            guard pool.count >= 4 else { return nil }
            let wantsLongest = Bool.random(using: &random)
            let draw = pool.shuffled(using: &random).prefix(4)
            let order = draw.sorted { wantsLongest ? $0.1 > $1.1 : $0.1 < $1.1 }
            // They span forty orders of magnitude, so twice as long is a fair difference to ask for.
            let (first, second) = (order[0].1, order[1].1)
            guard max(first, second) >= 2 * min(first, second) else { return nil }
            let key = wantsLongest ? "question_isotope_longest_half_life" : "question_isotope_shortest_half_life"
            return makeQuestion(category, text(key, []), order[0].0, draw.map(\.0))
        }
    }

    mutating func decays(_ category: String, _ count: Int) -> [QuizQuestion] {
        let pool = isotopes.compactMap { isotope -> (String, DecayMode)? in
            let mode = DecayMode(code: isotope.isotope.decay ?? "")
            return mode.questionKey == nil ? nil : (isotope.label, mode)
        }
        let text = self.text
        let modes = DecayMode.allCases.filter { $0.questionKey != nil }
        // The data has only one of these two for a nuclide that does both, so they are never offered together.
        func areAlike(_ a: DecayMode, _ b: DecayMode) -> Bool { Set([a, b]) == [.betaPlus, .electronCapture] }
        var asked = Set<String>()
        return collect(count, tries: 10) { random in
            guard let (label, mode) = pool.randomElement(using: &random), asked.insert(label).inserted else { return nil }
            var options = [mode]
            for other in modes.shuffled(using: &random)
            where options.count < 4 && !options.contains(where: { $0 == other || areAlike($0, other) }) {
                options.append(other)
            }
            let names = options.map { text($0.questionKey ?? "", []) }
            return makeQuestion(category, text("question_isotope_decay", [label]), names[0], names.shuffled(using: &random))
        }
    }
}

extension DecayMode {
    /// String key of its name, for the ones that the games ask about.
    var questionKey: String? {
        switch self {
        case .alpha: "decay_alpha"
        case .betaMinus: "decay_beta_minus"
        case .betaPlus: "decay_beta_plus"
        case .electronCapture: "decay_electron_capture"
        case .proton: "decay_proton_emission"
        case .neutron: "decay_neutron_emission"
        case .fission: "decay_spontaneous_fission"
        case .stable, .doubleBetaMinus, .doubleProton, .tripleProton, .doubleNeutron: nil
        }
    }
}
