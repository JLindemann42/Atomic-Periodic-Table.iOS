import Foundation

/// The reference tables, generated from Android's by `tools/port/models.mjs`. They are in English, as on Android.
public struct Reference: Decodable, Sendable {
    public struct Constant: Decodable, Hashable, Sendable {
        public let name, value, unit, info, category: String
    }

    public struct Equation: Decodable, Hashable, Sendable {
        public let title, category: String
        /// Name of the picture in the app's asset catalogue.
        public let image: String
        public let info: String
    }

    public struct Indicator: Decodable, Hashable, Sendable {
        /// "methyl_orange"; its name is the string `activity_ph_methyl_orange`.
        public let id: String
        public let acid, acidColor, neutral, neutralColor, alkali, alkaliColor: String
    }

    public struct Poisson: Decodable, Hashable, Sendable {
        public let name: String
        public let start, end: Double
        /// "rock", "soil" or "mineral".
        public let type: String
    }

    public struct Rock: Decodable, Hashable, Sendable {
        public let name, type, group, color, streak, crystal, hardness, luster, density, magnetism, hydrochloride: String
    }

    public struct Term: Decodable, Hashable, Sendable {
        /// One or more, separated by commas: "chemistry, physics".
        public let category: String
        public let heading, text, wiki: String

        public var categories: [String] {
            category.split(separator: ",").map { String($0).trimmed.lowercased() }
        }
    }

    public struct Electrode: Decodable, Hashable, Sendable {
        /// Key of the element.
        public let element: String
        public let symbol: String
        /// "2+".
        public let charge: String
        /// Standard electrode potential in volts.
        public let voltage: Double
    }

    public struct Alloy: Decodable, Hashable, Sendable {
        public let name: String
        /// Key of the element it is mostly made of.
        public let base: String
        public let composition, info, wiki: String
    }

    public struct Solubility: Decodable, Sendable {
        public enum Level: String, Decodable, Sendable {
            case soluble = "S"
            case slightly = "Ss"
            case insoluble = "I"
            /// The pair forms no stable compound in water.
            case none = "---"
        }

        public struct Row: Decodable, Sendable {
            public let cation: String
            /// One per anion, in the order of `anions`.
            public let values: [Level]
        }

        public let anions: [String]
        public let rows: [Row]
    }

    public let constants: [Constant]
    public let equations: [Equation]
    public let indicators: [Indicator]
    public let poisson: [Poisson]
    public let geology: [Rock]
    public let dictionary: [Term]
    /// Most negative first.
    public let series: [Electrode]
    public let alloys: [Alloy]
    public let solubility: Solubility

    /// Read once, on first use.
    public static let shared: Reference = {
        do {
            guard let url = Bundle.module.url(forResource: "reference", withExtension: "json") else {
                preconditionFailure("reference.json is not in the package")
            }
            return try JSONDecoder().decode(Reference.self, from: Data(contentsOf: url))
        } catch {
            preconditionFailure("reference.json: \(error). Run tools/port/models.mjs.")
        }
    }()
}
