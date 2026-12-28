import Foundation

/// Levels, from the XP that games give. The same table on every platform, since XP is shared between them.
public enum Levels {
    public static let highest = 100
    private static let table = [
        0, 90, 180, 270, 360, 495, 630, 765, 900, 1050, 1275, 1500, 1725, 1950, 2175, 2550, 2925, 3300, 3675, 4050, 4575,
    ]

    /// The XP that a level starts at.
    public static func xp(for level: Int) -> Int {
        if level <= 1 { return 0 }
        if level <= table.count { return table[level - 1] }
        let extra = Double(level - table.count)
        return Int((4575 + 600 * (pow(1.02, extra) - 1) / 0.02).rounded())
    }

    public static func level(xp: Int) -> Int {
        var level = 1
        while level < highest, Levels.xp(for: level + 1) <= xp { level += 1 }
        return level
    }
}

/// The levels that each add 5 % to the XP a game gives, with PRO+.
public enum XPBonus {
    public static let levels = [10, 15, 20, 30, 40]
    public static let step = 5

    public static func percent(xp: Int, tier: Tier) -> Int {
        guard tier >= .proPlus else { return 0 }
        let level = Levels.level(xp: xp)
        return levels.filter { $0 <= level }.count * step
    }

    /// `amount` with the bonus on it, rounded half up.
    public static func adding(_ percent: Int, to amount: Int) -> Int {
        amount <= 0 ? 0 : (amount * (100 + percent) + 50) / 100
    }
}

/// The stretch of levels leading up to the next bonus.
public struct BonusTrack: Equatable, Sendable {
    /// The levels to mark, ending at the one with the bonus.
    public let stops: [Int]
    /// How far along the stops, counted in stops: 1.5 is halfway between the second and the third.
    public let position: Double

    public var bonusLevel: Int { stops[stops.count - 1] }

    /// Nil when there is no bonus left to reach.
    public init?(xp: Int) {
        let level = Levels.level(xp: xp)
        guard let bonus = XPBonus.levels.first(where: { $0 > level }) else { return nil }
        // Close to the bonus the start stays put, so that the last levels fill up instead of the track shrinking.
        let start = max(1, min(level, bonus - 3))
        let stops = (0...3).map { start + (bonus - start) * $0 / 3 }
        let passed = stops.lastIndex { $0 <= level } ?? 0
        let from = Levels.xp(for: stops[passed])
        let to = Levels.xp(for: stops[passed + 1])
        self.stops = stops
        position = Double(passed) + Double(xp - from) / Double(to - from)
    }
}
