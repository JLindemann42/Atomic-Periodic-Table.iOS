/// Exact rational arithmetic, for the equation balancer. Port of Android's `ai/data/Fraction.kt`.
///
/// Gaussian elimination over a stoichiometry matrix produces thirds and sevenths constantly, and in
/// floating point the residue they leave cannot be told from a real zero pivot, which is the difference
/// between an equation that balances and one that does not.
///
/// Always in lowest terms with a positive denominator, so equality is structural. Overflow returns nil:
/// Swift would otherwise trap where Kotlin throws.
public struct Fraction: Hashable, Sendable, CustomStringConvertible {
    public let numerator: Int64
    public let denominator: Int64

    public static let zero = Fraction(unchecked: 0, 1)
    public static let one = Fraction(unchecked: 1, 1)

    private init(unchecked numerator: Int64, _ denominator: Int64) {
        self.numerator = numerator
        self.denominator = denominator
    }

    /// Nil when `d` is zero, or for `Int64.min`, which has no positive counterpart.
    public init?(_ n: Int64, _ d: Int64 = 1) {
        guard d != 0, n != .min, d != .min else { return nil }
        guard n != 0 else {
            self = .zero
            return
        }
        let sign: Int64 = (n < 0) != (d < 0) ? -1 : 1
        let divisor = Fraction.gcd(n, d)
        self.init(unchecked: sign * (abs(n) / divisor), abs(d) / divisor)
    }

    public var isZero: Bool { numerator == 0 }

    public var negated: Fraction { Fraction(unchecked: -numerator, denominator) }

    public func adding(_ other: Fraction) -> Fraction? {
        guard let left = multiply(numerator, other.denominator),
              let right = multiply(other.numerator, denominator),
              let bottom = multiply(denominator, other.denominator) else { return nil }
        let (top, overflow) = left.addingReportingOverflow(right)
        return overflow ? nil : Fraction(top, bottom)
    }

    public func subtracting(_ other: Fraction) -> Fraction? { adding(other.negated) }

    public func multiplied(by other: Fraction) -> Fraction? {
        guard let top = multiply(numerator, other.numerator),
              let bottom = multiply(denominator, other.denominator) else { return nil }
        return Fraction(top, bottom)
    }

    /// Nil when `other` is zero, or on overflow.
    public func divided(by other: Fraction) -> Fraction? {
        guard !other.isZero,
              let top = multiply(numerator, other.denominator),
              let bottom = multiply(denominator, other.numerator) else { return nil }
        return Fraction(top, bottom)
    }

    public var description: String { denominator == 1 ? "\(numerator)" : "\(numerator)/\(denominator)" }

    /// Never negative. Neither argument may be `Int64.min`.
    static func gcd(_ a: Int64, _ b: Int64) -> Int64 {
        var (a, b) = (abs(a), abs(b))
        while b != 0 { (a, b) = (b, a % b) }
        return a
    }

    /// Least common multiple, or nil on overflow.
    static func lcm(_ a: Int64, _ b: Int64) -> Int64? {
        guard a != 0, b != 0 else { return 0 }
        return multiply(abs(a) / gcd(a, b), abs(b))
    }
}

/// `a * b`, or nil on overflow.
func multiply<T: FixedWidthInteger>(_ a: T, _ b: T) -> T? {
    let (product, overflow) = a.multipliedReportingOverflow(by: b)
    return overflow ? nil : product
}
