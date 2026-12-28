/// A unit the gas calculator takes. The same ones as Android's `IdealGasCalculatorActivity`.
public struct GasUnit: Hashable, Identifiable, Sendable {
    public let symbol: String
    /// To the unit `GasLaw` works in: `(value + offset) * scale`.
    private let offset: Double
    private let scale: Double

    public var id: String { symbol }

    private init(_ symbol: String, scale: Double, offset: Double = 0) {
        self.symbol = symbol
        self.scale = scale
        self.offset = offset
    }

    public func toBase(_ value: Double) -> Double { (value + offset) * scale }

    public func fromBase(_ value: Double) -> Double { value / scale - offset }

    /// The first is the one `GasLaw` works in.
    public static func units(of quantity: GasLaw.Quantity) -> [GasUnit] {
        switch quantity {
        case .pressure:
            [
                GasUnit("atm", scale: 1), GasUnit("Pa", scale: 1 / 101_325), GasUnit("kPa", scale: 1 / 101.325),
                GasUnit("bar", scale: 1 / 1.01325), GasUnit("mmHg", scale: 1.0 / 760),
            ]
        case .volume:
            [
                GasUnit("L", scale: 1), GasUnit("mL", scale: 0.001), GasUnit("m³", scale: 1000),
                GasUnit("cm³", scale: 0.001),
            ]
        case .moles:
            [GasUnit("mol", scale: 1)]
        case .temperature:
            [
                GasUnit("K", scale: 1), GasUnit("°C", scale: 1, offset: 273.15),
                GasUnit("°F", scale: 5.0 / 9, offset: 459.67),
            ]
        }
    }
}
