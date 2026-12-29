import Foundation

/// What the assistant answers.
public struct AssistantReply: Decodable, Sendable {
    /// With headings, lists and bold, for `ChatText`.
    public let text: String
    /// The language of the question, which the answer has too.
    public let language: String
    /// Why there is no answer, or nil when there is one.
    public let declined: String?
    public let actions: [ChatAction]
    /// In the order they stand in the text.
    public let cards: [ChatCard]
    /// The cards by the engine's code for them.
    public let cardCode: String?
    public let tiles: [ChatTile]
    public let quiz: ChatQuiz?
    /// Questions to go on with.
    public let suggestions: [String]
    public let gainedXP: Int
    public let memory: AssistantMemory
}

/// What the assistant remembers from one day to the next. Kept on the device.
public struct AssistantMemory: Codable, Equatable, Sendable {
    /// How often each element was asked about, by its key.
    public var interests: [String: Int] = [:]
    /// The study coach's cards, by skill and element.
    public var study: [String: StudyCard] = [:]

    public init() {}
}

/// When a question comes back, by the FSRS method. The times are milliseconds since 1970, as on the other platforms.
public struct StudyCard: Codable, Equatable, Sendable {
    let s, d, due, last: Double
    let reps, lapses: Int
}

/// Something to open from an answer.
public struct ChatAction: Codable, Hashable, Sendable {
    public let label: String
    public let target: String
    public let args: [String: String]

    public init(label: String, target: String, args: [String: String] = [:]) {
        self.label = label
        self.target = target
        self.args = args
    }
}

/// An element that an answer is about, as its tile in the table.
public struct ChatTile: Codable, Equatable, Sendable {
    public let key: String
    public let atomicNumber: Int
    public let symbol: String
    public let name: String
    public let seriesLabel: String
    public let facts: [String]
    /// As `ChatCard.at`. Nil before the whole text.
    public let at: Int?
}

/// A question of a quiz in the chat, or the score when it is over.
public struct ChatQuiz: Codable, Equatable, Sendable {
    /// Said before the first question.
    public let lead: String
    /// About the answer before this question.
    public let verdict: String?
    public let isRight: Bool
    /// How many questions have been answered.
    public let done: Int
    public let total: Int
    public let correct: Int
    public let xp: Int
    /// Nil once the quiz is over.
    public let question: String?
    public let options: [String]
    public let answer: String?

    public var share: Double { Double(correct) / Double(max(done, 1)) }
}

/// A picture that goes with an answer.
public struct ChatCard: Codable, Equatable, Sendable {
    public enum Chart: Equatable, Sendable {
        case electronShell(ElectronShellChart)
        case crystal(CrystalChart)
        case hazard(HazardChart)
        case poisson(PoissonChart)
        case ionization(IonizationChart)
        case isotopes(IsotopeChart)
        case abundance(AbundanceChart)
        case trend(TrendChart)
        case heatMap(HeatMapChart)
        case emission(EmissionChart)
    }

    private enum Kind: String, Codable {
        case electronShell = "ElectronShell", crystal = "CrystalStructure", hazard = "NfpaDiamond", poisson = "PoissonBand"
        case ionization = "IonizationSeries", isotopes = "IsotopeDecay", abundance = "Abundance", trend = "TrendLine"
        case heatMap = "HeatMap", emission = "EmissionSpectrum"
    }

    private enum Key: CodingKey { case kind, title, at, chart }

    public let title: String
    /// After how many UTF-16 units of the answer's text it stands. Nil after all of it.
    public let at: Int?
    public let chart: Chart

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        func read<Value: Decodable>() throws -> Value { try values.decode(Value.self, forKey: .chart) }
        title = try values.decode(String.self, forKey: .title)
        at = try values.decodeIfPresent(Int.self, forKey: .at)
        chart = switch try values.decode(Kind.self, forKey: .kind) {
        case .electronShell: .electronShell(try read())
        case .crystal: .crystal(try read())
        case .hazard: .hazard(try read())
        case .poisson: .poisson(try read())
        case .ionization: .ionization(try read())
        case .isotopes: .isotopes(try read())
        case .abundance: .abundance(try read())
        case .trend: .trend(try read())
        case .heatMap: .heatMap(try read())
        case .emission: .emission(try read())
        }
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        func write(_ kind: Kind, _ chart: some Encodable) throws {
            try values.encode(kind, forKey: .kind)
            try values.encode(chart, forKey: .chart)
        }
        try values.encode(title, forKey: .title)
        try values.encodeIfPresent(at, forKey: .at)
        switch chart {
        case .electronShell(let chart): try write(.electronShell, chart)
        case .crystal(let chart): try write(.crystal, chart)
        case .hazard(let chart): try write(.hazard, chart)
        case .poisson(let chart): try write(.poisson, chart)
        case .ionization(let chart): try write(.ionization, chart)
        case .isotopes(let chart): try write(.isotopes, chart)
        case .abundance(let chart): try write(.abundance, chart)
        case .trend(let chart): try write(.trend, chart)
        case .heatMap(let chart): try write(.heatMap, chart)
        case .emission(let chart): try write(.emission, chart)
        }
    }
}

public struct ElectronShellChart: Codable, Equatable, Sendable {
    public let symbol: String
    /// The electrons in each shell, from the nucleus out.
    public let shells: [Int]
}

/// A unit cell, seen from the side: the points' x to the right and y down.
public struct CrystalChart: Codable, Equatable, Sendable {
    public let system: String
    public let points: [[Double]]
    /// Pairs of points, by their places in `points`.
    public let edges: [[Int]]
}

/// The four fields of an NFPA 704 diamond, each with what it says in words.
public struct HazardChart: Codable, Equatable, Sendable {
    public let health, healthText, fire, fireText, reactivity, reactivityText, special, specialText: String
}

public struct PoissonChart: Codable, Equatable, Sendable {
    public struct Row: Codable, Equatable, Sendable {
        public let label: String
        public let low, high: Double
    }

    public let min, max: Double
    /// The element first, then kinds of material to compare it with.
    public let rows: [Row]
}

public struct IonizationChart: Codable, Equatable, Sendable {
    public struct Step: Codable, Equatable, Sendable {
        public let order: Int
        /// In eV.
        public let value: Double
        public let label: String
    }

    public let isLogarithmic: Bool
    /// The electrons after which the next one is much harder to take, because a shell is empty.
    public let closedShells: [Int]
    public let steps: [Step]
}

public struct IsotopeChart: Codable, Equatable, Sendable {
    public struct Tick: Codable, Equatable, Sendable {
        public let at: Double
        public let label: String
    }

    public struct Isotope: Codable, Equatable, Sendable {
        public let name: String
        public let mass: Int
        /// The logarithm of the half-life in seconds, or nil for a stable one.
        public let halfLife: Double?
        /// The kind of decay, by the engine's name.
        public let decay: String
        public let label: String
    }

    public let low, high: Double
    public let ticks: [Tick]
    public let isotopes: [Isotope]
}

public struct AbundanceChart: Codable, Equatable, Sendable {
    public struct Bar: Codable, Equatable, Sendable {
        public let label, value: String
        /// Of the whole width, on a logarithmic scale, or nil for a trace.
        public let share: Double?
    }

    public struct Group: Codable, Equatable, Sendable {
        public let unit: String
        public let bars: [Bar]
    }

    public let groups: [Group]
}

public struct TrendChart: Codable, Equatable, Sendable {
    public struct Point: Codable, Equatable, Sendable {
        public let symbol: String
        public let value: Double
        public let label: String
    }

    public let isLogarithmic: Bool
    public let points: [Point]
}

public struct HeatMapChart: Codable, Equatable, Sendable {
    public struct Cell: Codable, Equatable, Sendable {
        public let key, symbol: String
        /// Rows 8 and 9 are the lanthanoids and the actinoids.
        public let row, column: Int
        /// Between the lowest value and the highest, or nil when the element has none.
        public let share: Double?
        public let label: String
    }

    public let min, max: String
    public let cells: [Cell]
}

public struct EmissionChart: Codable, Equatable, Sendable { public let symbol: String }
