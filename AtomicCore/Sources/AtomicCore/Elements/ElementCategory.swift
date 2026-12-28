/// The family an element belongs to and its colour. By atomic number, as on Android, because the data names the
/// families in the app's language.
public enum ElementCategory: CaseIterable, Sendable {
    case alkaliMetal, alkalineEarthMetal, lanthanoid, actinoid, metalloid, halogen, nobleGas, nonmetal
    case postTransitionMetal, transitionMetal

    public init(number: Int) {
        switch number {
        case 3, 11, 19, 37, 55, 87: self = .alkaliMetal
        case 4, 12, 20, 38, 56, 88: self = .alkalineEarthMetal
        case 57...71: self = .lanthanoid
        case 89...103: self = .actinoid
        case 5, 14, 32, 33, 51, 52, 84: self = .metalloid
        case 9, 17, 35, 53, 85, 117: self = .halogen
        case 2, 10, 18, 36, 54, 86, 118: self = .nobleGas
        case 1, 6, 7, 8, 15, 16, 34: self = .nonmetal
        case 13, 31, 49, 50, 81, 82, 83: self = .postTransitionMetal
        default: self = .transitionMetal
        }
    }

    /// 0xRRGGBB, the same in every Atomic app.
    public var colour: UInt32 {
        switch self {
        case .alkaliMetal: 0xFF6666
        case .alkalineEarthMetal: 0xFFC370
        case .lanthanoid: 0xF5C5A7
        case .actinoid: 0xE68A5C
        case .metalloid: 0xB8B888
        case .halogen: 0x9CC4EF
        case .nobleGas: 0x61C1C1
        case .nonmetal: 0x81C784
        case .postTransitionMetal: 0xAEAEAE
        case .transitionMetal: 0xE1A8A6
        }
    }
}
