/// One element, in one language. Read a property with `element[.density]`; nil means the data has no figure.
public struct Element: Identifiable, Sendable {
    /// The lower-case English name the shared files use as key, "iron". The same in every language.
    public let key: String
    public let number: Int
    public let symbol: String
    /// In the app's language.
    public let name: String
    public let englishName: String
    public let isotopes: [Isotope]

    let fields: [String: JSONValue]

    public var id: String { key }

    init?(key: String, fields: [String: JSONValue], english: [String: JSONValue]) {
        // Taken from the English file: a translation cannot get them wrong.
        guard let number = english["element_atomic_number"]?.text.flatMap({ Int($0) }),
              let symbol = english["short"]?.text else { return nil }
        self.key = key
        self.number = number
        self.symbol = symbol
        self.fields = fields
        let englishName = Element.capitalised(english["element"]?.text ?? key)
        self.englishName = englishName
        name = fields["element"]?.text.map(Element.capitalised) ?? englishName
        isotopes = Isotope.all(in: fields)
    }

    public subscript(property: ElementProperty) -> String? { self[field: property.rawValue] }

    /// A property by its key in the shared files, for the table's display modes.
    public subscript(field field: String) -> String? { fields[field]?.text }

    /// "55.845 (u)" as a number, or nil.
    public var atomicMass: Double? {
        self[.atomicMass].flatMap { $0.split(separator: " ").first }.flatMap { Double($0) }
    }

    /// Electrons per shell, innermost first, without the empty outer shells: "K2 L8 M14 N2 O0" is 2, 8, 14, 2.
    public var shells: [Int] {
        let counts = (self[.shells] ?? "").split(separator: " ").compactMap { Int($0.dropFirst()) }
        return Array(counts.prefix { $0 > 0 })
    }

    /// First to last ionization energy, with their units.
    public var ionizationEnergies: [String] {
        var energies: [String] = []
        while let energy = self[field: "element_ionization_energy\(energies.count + 1)"] { energies.append(energy) }
        return energies
    }

    /// Signed oxidation states, lowest first. The data lists them without signs, "4 2 1 0", and every state is
    /// one digit, so each digit is one: germanium's are written "4 3 2 10".
    public var oxidationStates: [Int] {
        func digits(_ property: ElementProperty) -> [Int] { (self[property] ?? "").compactMap(\.wholeNumberValue) }
        return Set(digits(.oxidationNegative).map { -$0 } + digits(.oxidationPositive)).sorted()
    }

    /// "a = 2.866 Å, c = 4.947 Å", or nil.
    public var latticeConstants: String? {
        let lengths = ["a", "b", "c"].compactMap { axis in
            fields["lattice_constants"]?[axis]?.text.map { "\(axis) = \($0)" }
        }
        return lengths.isEmpty ? nil : lengths.joined(separator: ", ")
    }

    /// Beryllium's is one figure rather than two; it is shown as the low temperature limit, as on Android.
    public var debyeTemperature: (low: String?, room: String?) {
        let value = fields["debye_temperature"]
        return (value?["low_temperature_limit"]?.text ?? value?.text, value?["room_temperature"]?.text)
    }

    /// "China (2025)": the country, with the year its figure is from.
    public var topProducer: String? {
        self[.topProducer].map { producer in self[.topProducerYear].map { "\(producer) (\($0))" } ?? producer }
    }

    private static func capitalised(_ name: String) -> String { name.prefix(1).uppercased() + name.dropFirst() }
}

/// The properties the screens read, by their keys in the shared files, misspellings included.
public enum ElementProperty: String, Sendable {
    case description
    case wikipedia = "wikilink"
    case year = "element_year"
    case discoveredBy = "element_discovered_name"
    case group = "element_group"
    case appearance = "element_appearance"
    case electrons = "element_electrons"
    case protons = "element_protons"
    case neutrons = "element_neutron_common"
    case shells = "element_shells_electrons"
    case atomicMass = "element_atomicmass"
    case density = "element_density"
    case block = "element_block"
    case phase = "element_phase"
    case electronegativity = "element_electronegativty"
    case electronegativityAllen = "electronegativity_allen"

    case electronConfiguration = "element_electron_config"
    case ionCharge = "element_ion_charge"
    case atomicRadiusEmpirical = "element_atomic_radius_e"
    case atomicRadius = "element_atomic_radius"
    case covalentRadius = "element_covalent_radius"
    case vanDerWaalsRadius = "element_van_der_waals"
    case oxidationNegative = "oxidation_state_neg"
    case oxidationPositive = "oxidation_state_pos"
    case electronAffinity = "electron_affinity"

    case fusionHeat = "element_fusion_heat"
    case specificHeat = "element_specific_heat_capacity"
    case vaporizationHeat = "element_vaporization_heat"
    case thermalConductivity = "thermal_conductivity"
    case thermalExpansion = "thermal_expansion"
    case molarHeatCapacity = "molar_heat_capacity"
    case molarVolume = "molar_volume"

    case electricalType = "electrical_type"
    case resistivity
    case magneticType = "magnetic_type"
    case superconductingPoint = "superconducting_point"
    case workFunction = "work_function"
    case curiePoint = "curie_point"
    case neelPoint = "neel_point"
    case refractiveIndex = "refractive_index"

    case radioactive
    case neutronCrossSection = "neutron_cross_sectional"

    case mohs = "mohs_hardness"
    case vickers = "vickers_hardness"
    case brinell = "brinell_hardness"
    case soundSolid = "speed_of_sound_solid"
    case soundLiquid = "speed_of_sound_liquid"
    case soundGas = "speed_of_sound_gas"
    case youngModulus = "young_modulus"
    case shearModulus = "shear_modulus"
    case bulkModulus = "bulk_modulus"
    case poissonRatio = "poisson_ratio"

    case crystalStructure = "crystal_structure"
    case spaceGroupName = "space_group_name"
    case spaceGroupNumber = "space_group_number"

    case mainUses = "main_uses"
    case mainSource = "main_source"
    case productionMethod = "production_method"
    case topProducer = "top_producer"
    case topProducerYear = "top_producer_year"
    case biologicalRole = "biological_role"

    case casNumber = "cas_number"
    case egNumber = "eg_number"

    case health, flammability, instability
    case specialHazard = "special"
}

public enum TemperatureUnit: String, CaseIterable, Identifiable, Sendable {
    case kelvin, celsius, fahrenheit
    public var id: String { rawValue }
}

public enum TransitionPoint: String, Sendable {
    case melting, boiling
}

extension Element {
    /// The melting or boiling point with its unit, "1538 (°C)".
    public func point(_ point: TransitionPoint, in unit: TemperatureUnit) -> String? {
        self[field: "element_\(point.rawValue)_\(unit.rawValue)"]
    }
}
