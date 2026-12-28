/// How a nuclide decays, as the table of nuclides colours it.
public enum DecayMode: String, CaseIterable, Sendable {
    case stable, alpha, betaMinus, doubleBetaMinus, betaPlus, electronCapture, proton, doubleProton, tripleProton
    case neutron, doubleNeutron, fission

    /// The data's code. Android colours the ones it does not know as stable, and prints the code.
    public init(code: String) {
        self = switch code {
        case "α", "a", "alpha": .alpha
        case "B-": .betaMinus
        case "2B-": .doubleBetaMinus
        case "B+": .betaPlus
        case "EC", "ε", "e- capture", "e-capture": .electronCapture
        case "p": .proton
        case "2p": .doubleProton
        case "3p": .tripleProton
        case "n": .neutron
        case "2n": .doubleNeutron
        case "SF": .fission
        default: .stable
        }
    }

    public var symbol: String {
        switch self {
        case .stable: "stable"
        case .alpha: "α"
        case .betaMinus: "β-"
        case .doubleBetaMinus: "2β-"
        case .betaPlus: "β+"
        case .electronCapture: "ε"
        case .proton: "p"
        case .doubleProton: "2p"
        case .tripleProton: "3p"
        case .neutron: "n"
        case .doubleNeutron: "2n"
        case .fission: "SF"
        }
    }

    /// As RGB, the same as Android's.
    public var colour: UInt32 {
        switch self {
        case .stable: 0x2A323D
        case .alpha: 0xFFEB3B
        case .betaMinus: 0x59CCFF
        case .doubleBetaMinus: 0x039BE5
        case .betaPlus: 0xD36659
        case .electronCapture: 0xB0004E
        case .proton: 0xD32F2F
        case .doubleProton: 0x9A0007
        case .tripleProton: 0x890007
        case .neutron: 0x4EBAAA
        case .doubleNeutron: 0x00897B
        case .fission: 0x57C962
        }
    }

    /// Whether white is read more easily on `colour` than black.
    public var isDark: Bool {
        switch self {
        case .stable, .electronCapture, .proton, .doubleProton, .tripleProton, .doubleNeutron: true
        default: false
        }
    }
}

/// A square in the table of nuclides.
public struct Nuclide: Equatable, Sendable {
    public let symbol: String
    public let protons: Int
    public let neutrons: Int
    public let decay: DecayMode
    /// What the square says about its decay.
    public let decayText: String

    public var massNumber: Int { protons + neutrons }

    /// Every isotope that the data gives both numbers for, after a free neutron.
    public static func all(in table: ElementTable) -> [Nuclide] {
        let neutron = Nuclide(symbol: "n", protons: 0, neutrons: 1, decay: .betaMinus, decayText: "β-")
        return [neutron] + table.elements.flatMap { element in
            element.isotopes.compactMap { isotope in
                guard let protons = isotope.protons.flatMap({ Int($0) }),
                      let neutrons = isotope.neutrons.flatMap({ Int($0) }) else { return nil }
                let code = isotope.decay ?? "stable"
                let decay = DecayMode(code: code)
                let isKnown = decay != .stable || isotope.isStable
                return Nuclide(
                    symbol: element.symbol, protons: protons, neutrons: neutrons, decay: decay,
                    decayText: isKnown ? decay.symbol : code
                )
            }
        }
    }
}
