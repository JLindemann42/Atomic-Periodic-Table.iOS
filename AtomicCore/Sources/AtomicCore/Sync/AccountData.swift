import Foundation

/// The days in a row that something was played, up to the day it was last extended.
public struct StreakRecord: Equatable, Sendable {
    public var days: Int
    /// "2026-12-29", where the user was, or nil when nothing was ever played.
    public var last: String?

    public init(days: Int = 0, last: String? = nil) {
        self.days = days
        self.last = last
    }

    private static let gregorian = Calendar(identifier: .gregorian)

    static func day(of date: Date, in zone: TimeZone = .current) -> String {
        var calendar = gregorian
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The noon of a day, or nil for a text that is not one.
    static func date(of day: String?, in zone: TimeZone = .current) -> Date? {
        guard let parts = day?.split(separator: "-", omittingEmptySubsequences: false), parts.count == 3,
              parts.map(\.count) == [4, 2, 2],
              let year = Int(parts[0]), let month = Int(parts[1]), let number = Int(parts[2]) else { return nil }
        var calendar = gregorian
        calendar.timeZone = zone
        let wanted = DateComponents(year: year, month: month, day: number, hour: 12)
        guard let date = calendar.date(from: wanted), StreakRecord.day(of: date, in: zone) == day else { return nil }
        return date
    }

    /// Two devices' streaks as one. Where the runs of days overlap or follow on each other they are one run, and
    /// otherwise the later one stands alone: the longer must not simply win, or a streak that has ended would come back.
    static func merge(_ a: StreakRecord, _ b: StreakRecord) -> StreakRecord {
        let utc = TimeZone(secondsFromGMT: 0) ?? .current
        guard let dayA = date(of: a.last, in: utc) else {
            return date(of: b.last, in: utc) == nil ? StreakRecord() : StreakRecord(days: max(0, b.days), last: b.last)
        }
        guard let dayB = date(of: b.last, in: utc) else { return StreakRecord(days: max(0, a.days), last: a.last) }
        let (late, early) = dayA >= dayB ? (a, b) : (b, a)
        let gap = Int((abs(dayA.timeIntervalSince(dayB)) / 86400).rounded())
        let isOneRun = early.days > 0 && gap <= late.days
        return StreakRecord(days: max(0, isOneRun ? max(late.days, early.days + gap) : late.days), last: late.last)
    }
}

public struct AchievementRecord: Equatable, Sendable {
    public var title: String
    public var progress: Int
    public var goal: Int

    public init(title: String, progress: Int, goal: Int) {
        self.title = title
        self.progress = progress
        self.goal = goal
    }
}

/// How far a guide or an article has been read, as the account keeps it.
struct ReadingRecord: Equatable, Sendable {
    var section: Int
    var isFinished: Bool
    /// In milliseconds since 1970.
    var opened: Int64
}

/// What was bought on each platform. Each app writes its own store's and reads the others'.
public struct Licences: Codable, Equatable, Sendable {
    public enum Platform: String, CaseIterable, Codable, Sendable { case ios, android, windows, web }

    /// The tiers as they are written, "pro+". A platform that has never said is missing.
    public var tiers: [String: String] = [:]
    /// The flag that an app sets when it is bought there, which came before the lease.
    public var isUltimate = false
    /// What the server has checked with a store, until when.
    var lease: Lease?

    struct Lease: Codable, Equatable, Sendable {
        var isActive: Bool
        var expires: Date?
    }

    public init() {}

    /// Nil when that platform has never said.
    public func tier(_ platform: Platform) -> Tier? {
        tiers[platform.rawValue].map { Tier(rawValue: $0) ?? .free }
    }

    /// PRO+ Ultimate is PRO+ on every platform.
    public func hasUltimate(at now: Date = .now) -> Bool {
        if isUltimate { return true }
        guard let lease, lease.isActive else { return false }
        return lease.expires.map { now < $0 } ?? true
    }
}

/// What an account keeps, or this device has of the same, to be merged with each other.
public struct AccountData: Equatable, Sendable {
    public var xp = 0
    public var gamesCompleted = 0
    public var streak = StreakRecord()
    /// By the number that the apps share.
    public var achievements: [Int: AchievementRecord] = [:]
    /// How often elements were opened ("1"), something was calculated ("2") and something was searched for ("3").
    public var statistics: [String: Int] = [:]
    /// When each game was last played, in milliseconds since 1970.
    var gamesPlayed: [String: Int64] = [:]
    /// The best results in percent.
    var examScores: [String: Int] = [:]
    var reading: [String: ReadingRecord] = [:]
    var study: [String: StudyCard] = [:]
    /// By the shared data's `element_code`.
    public var notes: [String: String] = [:]
    public var saved: [SavedResult.Kind: [SavedResult]] = [:]
    /// Nil when nothing was ever chosen.
    public var favouriteBar: FavouriteBarChoice?
    public var chats: [ChatRecord] = []
    public var licences = Licences()

    public init() {}

    /// To see whether anything is new, without reading the conversations.
    public var withoutChats: AccountData {
        var data = self
        data.chats = []
        return data
    }

    /// What this device has.
    public init(progress: PlayerProgress, reading: LearnProgress, study: [String: StudyCard]) {
        xp = progress.xp
        gamesCompleted = progress.gamesCompleted
        streak = progress.streakRecord
        gamesPlayed = progress.played.mapValues(\.milliseconds)
        examScores = progress.examScores
        self.reading = reading.states.mapValues {
            ReadingRecord(section: $0.section, isFinished: $0.isFinished, opened: $0.opened.milliseconds)
        }
        self.study = study.mapValues(\.wholeTimes)
    }
}

extension Date {
    var milliseconds: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }

    init(milliseconds: Int64) { self.init(timeIntervalSince1970: Double(milliseconds) / 1000) }
}

extension StudyCard {
    /// The account keeps the times without parts of a millisecond.
    var wholeTimes: StudyCard { StudyCard(s: s, d: d, due: due.rounded(), last: last.rounded(), reps: reps, lapses: lapses) }

    /// The one answered last; then the one answered more often; then the account's.
    static func newer(_ mine: StudyCard, _ theirs: StudyCard) -> StudyCard {
        if mine.last != theirs.last { return mine.last > theirs.last ? mine : theirs }
        return mine.reps > theirs.reps ? mine : theirs
    }
}
