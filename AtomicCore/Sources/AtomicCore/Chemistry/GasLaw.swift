/// PV = nRT in litres, atmospheres, moles and kelvin. Port of Android's `ai/data/GasLaw.kt`.
public enum GasLaw {
    /// L·atm/(mol·K).
    public static let r = 0.082057366080960

    public enum Quantity: String, CaseIterable, Identifiable, Sendable {
        case pressure, volume, moles, temperature
        public var id: String { rawValue }
    }

    /// Solves for the one value that is nil. Nil when not exactly one is missing, or when a given value is
    /// not a positive number: a gas with no volume or at zero kelvin is not an ideal gas.
    public static func solve(
        atm: Double?, litres: Double?, moles: Double?, kelvin: Double?
    ) -> (unknown: Quantity, value: Double)? {
        let given = [atm, litres, moles, kelvin].compactMap { $0 }
        guard given.count == 3, given.allSatisfy({ $0 > 0 && $0.isFinite }) else { return nil }
        switch (atm, litres, moles, kelvin) {
        case let (nil, v?, n?, t?): return (.pressure, n * r * t / v)
        case let (p?, nil, n?, t?): return (.volume, n * r * t / p)
        case let (p?, v?, nil, t?): return (.moles, p * v / (r * t))
        case let (p?, v?, n?, nil): return (.temperature, p * v / (n * r))
        default: return nil
        }
    }
}
