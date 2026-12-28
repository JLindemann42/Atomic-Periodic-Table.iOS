import Foundation

extension Isotope {
    /// Whether the half-life says so, "Stable" or "Observationally Stable".
    public var hasStableHalfLife: Bool {
        let text = (halfLife ?? "").lowercased()
        return text.hasPrefix("stable") || text.hasPrefix("observationally stable")
    }

    /// The half-life in seconds, or nil for a stable isotope and for one without a figure.
    public var halfLifeSeconds: Double? { halfLife.flatMap(HalfLife.seconds) }
}

/// Reads the data's half-lives, which spell their units in many ways: "4.12 m", "18.3 minu-Tes", "5.0×10^−21 (s)".
enum HalfLife {
    private static let year = 3.15576e7
    private static let units: [String: Double] = [
        "ps": 1e-12, "ns": 1e-9, "nanosecond": 1e-9, "nanoseconds": 1e-9,
        // The Greek letter and the micro sign.
        "μs": 1e-6, "µs": 1e-6, "us": 1e-6, "microsecond": 1e-6, "microseconds": 1e-6,
        "ms": 1e-3, "millisecond": 1e-3, "milliseconds": 1e-3,
        "s": 1, "second": 1, "seconds": 1,
        // A bare "m" is minutes here, never metres.
        "m": 60, "min": 60, "minute": 60, "minutes": 60,
        "h": 3600, "hr": 3600, "hour": 3600, "hours": 3600,
        "d": 86400, "day": 86400, "days": 86400,
        "y": year, "a": year, "year": year, "years": year,
        "million years": year * 1e6, "million y": year * 1e6, "billion years": year * 1e9,
    ]
    private static let uncertainty = Pattern("([0-9])\\([0-9]+\\)")
    private static let figure = Pattern("^([0-9.]+)(?:\\s*[×xX*]\\s*10\\s*\\^?\\s*([+-]?[0-9]+))?")

    static func seconds(_ raw: String) -> Double? {
        var text = raw.replacingOccurrences(of: "minu-Tes", with: "minutes", options: .caseInsensitive)
            .replacingOccurrences(of: "−", with: "-").replacingOccurrences(of: "–", with: "-")
        text = uncertainty.replacing(in: text) { $0.groups[1] ?? "" }
            .trimmingCharacters(in: CharacterSet(charactersIn: "~≈<> \n"))
        guard let match = figure.first(in: text), let value = match.groups[1].flatMap({ Double($0) }), value > 0 else { return nil }
        let power = match.groups[2].flatMap { Int($0) } ?? 0
        let unit = text[match.range.upperBound...].lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: " ()\n"))
        guard let factor = units[unit] else { return nil }
        return value * pow(10, Double(power)) * factor
    }
}
