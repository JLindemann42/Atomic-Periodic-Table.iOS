import Foundation

/// What someone has earned in the games: XP, lives, the streak, and which games they have played.
public struct PlayerProgress: Codable, Equatable, Sendable {
    public private(set) var xp = 0
    public private(set) var gamesCompleted = 0
    /// When each game was last played, by its key.
    public private(set) var played: [String: Date] = [:]
    /// The best share of right answers in each exam, in percent.
    public private(set) var examScores: [String: Int] = [:]
    public var difficulty = GameDifficulty.easy

    /// Nil until some have been lost.
    private var livesLeft: Int?
    private var lastRefill: Date?

    private var streakDays = 0
    private var lastPlay: Date?
    public private(set) var bestStreak = 0

    public init(xp: Int = 0) { self.xp = xp }

    public var level: Int { Levels.level(xp: xp) }
    /// The XP earned in this level, and what the level takes.
    public var levelProgress: (earned: Int, needed: Int) {
        (xp - Levels.xp(for: level), Levels.xp(for: level + 1) - Levels.xp(for: level))
    }

    public mutating func addXP(_ amount: Int) { xp += max(0, amount) }

    // MARK: Lives

    public static let refillAmount = 5
    public static let refillInterval: TimeInterval = 10 * 60

    /// Nil for no limit.
    public static func maxLives(_ tier: Tier) -> Int? {
        switch tier {
        case .free: 30
        case .pro: 60
        case .proPlus: nil
        }
    }

    /// The lives left, or nil for no limit.
    public func lives(_ tier: Tier) -> Int? { PlayerProgress.maxLives(tier).map { min($0, livesLeft ?? $0) } }

    public func canPlay(_ tier: Tier) -> Bool { lives(tier) != 0 }

    public mutating func loseLives(_ count: Int, _ tier: Tier, at now: Date = .now) {
        guard let most = PlayerProgress.maxLives(tier), let lives = lives(tier) else { return }
        // The wait for new lives starts with the first one lost.
        if lives >= most || lastRefill == nil { lastRefill = now }
        livesLeft = max(0, lives - count)
    }

    /// Gives the lives that have come back since the last time.
    public mutating func refillLives(_ tier: Tier, at now: Date = .now) {
        guard let most = PlayerProgress.maxLives(tier), let lives = lives(tier), lives < most else { return }
        guard let last = lastRefill else {
            lastRefill = now
            return
        }
        let intervals = Int(now.timeIntervalSince(last) / PlayerProgress.refillInterval)
        guard intervals > 0 else { return }
        livesLeft = min(most, lives + intervals * PlayerProgress.refillAmount)
        lastRefill = last.addingTimeInterval(Double(intervals) * PlayerProgress.refillInterval)
    }

    /// When the next lives come, or nil when there are none to wait for.
    public func nextRefill(_ tier: Tier) -> Date? {
        guard let most = PlayerProgress.maxLives(tier), let lives = lives(tier), lives < most else { return nil }
        return lastRefill?.addingTimeInterval(PlayerProgress.refillInterval)
    }

    // MARK: Streak

    /// The days in a row that something was played, or 0 when more than a day has gone by.
    public func streak(at now: Date = .now, calendar: Calendar = .current) -> Int {
        guard let lastPlay, let days = PlayerProgress.days(from: lastPlay, to: now, calendar) else { return 0 }
        return days <= 1 ? streakDays : 0
    }

    /// Whether something was played on the day of `now`.
    public func hasPlayed(on now: Date = .now, calendar: Calendar = .current) -> Bool {
        lastPlay.map { calendar.isDate($0, inSameDayAs: now) } ?? false
    }

    /// Whether a day is one of the streak's, which ends today or, when nothing was played yet, yesterday.
    public func isInStreak(daysAgo: Int, at now: Date = .now, calendar: Calendar = .current) -> Bool {
        let last = hasPlayed(on: now, calendar: calendar) ? 0 : 1
        return (last..<(last + streak(at: now, calendar: calendar))).contains(daysAgo)
    }

    /// An answer to a card of the widget. It is counted later than it was given, and something may have been played since.
    public mutating func take(_ answer: FlashcardDeck.Answer, calendar: Calendar = .current) {
        addXP(answer.xp)
        if let lastPlay, lastPlay >= answer.date { return }
        recordDay(at: answer.date, calendar: calendar)
    }

    private mutating func recordDay(at now: Date, calendar: Calendar) {
        let days = lastPlay.flatMap { PlayerProgress.days(from: $0, to: now, calendar) }
        if days == 0, streakDays > 0 { return }
        streakDays = days == 1 ? streakDays + 1 : 1
        bestStreak = max(bestStreak, streakDays)
        lastPlay = now
    }

    private static func days(from: Date, to: Date, _ calendar: Calendar) -> Int? {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day
    }

    // MARK: Games

    /// A game in which at least one question was answered.
    public mutating func recordPlay(_ key: String, at now: Date = .now, calendar: Calendar = .current) {
        played[key] = now
        recordDay(at: now, calendar: calendar)
    }

    public mutating func recordCompleted() { gamesCompleted += 1 }

    /// Only a better result is kept, so that a bad retake cannot undo a pass.
    public mutating func recordExam(_ key: String, correct: Int, of total: Int) {
        guard total > 0 else { return }
        examScores[key] = max(examScores[key] ?? 0, correct * 100 / total)
    }

    /// The unlocked games not played yet, in order, and then those played longest ago.
    public func nextGames(_ tier: Tier, count: Int) -> [GameCategory] {
        let unlocked = GameCatalog.unlocked(level: level, tier: tier).enumerated()
        let order = unlocked.sorted { a, b in
            (played[a.element.key] ?? .distantPast, a.offset) < (played[b.element.key] ?? .distantPast, b.offset)
        }
        return order.prefix(count).map(\.element)
    }

    /// The first unlocked game not played yet, or once all have been, the one played longest ago.
    public func nextGame(_ tier: Tier) -> GameCategory {
        let unlocked = GameCatalog.unlocked(level: level, tier: tier)
        return unlocked.first { played[$0.key] == nil }
            ?? unlocked.min { (played[$0.key] ?? .distantPast) < (played[$1.key] ?? .distantPast) }
            ?? GameCatalog.boxes[0].categories[0]
    }
}

// The extension is here because only this file can set what it takes over.
extension PlayerProgress {
    public var streakRecord: StreakRecord { StreakRecord(days: streakDays, last: lastPlay.map { StreakRecord.day(of: $0) }) }

    /// - Parameter local: what this device had when it was merged. What has been earned since comes on top.
    public mutating func take(_ merged: AccountData, since local: AccountData) {
        xp = max(xp, merged.xp + max(0, xp - local.xp))
        gamesCompleted = max(gamesCompleted, merged.gamesCompleted + max(0, gamesCompleted - local.gamesCompleted))
        examScores.merge(merged.examScores, uniquingKeysWith: max)
        for (game, time) in merged.gamesPlayed where time > played[game]?.milliseconds ?? .min { played[game] = Date(milliseconds: time) }
        let streak = StreakRecord.merge(streakRecord, merged.streak)
        if streak != streakRecord, let day = StreakRecord.date(of: streak.last) {
            streakDays = streak.days
            lastPlay = day
            bestStreak = max(bestStreak, streak.days)
        }
    }
}
