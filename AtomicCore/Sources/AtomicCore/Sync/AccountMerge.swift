import Foundation

/// What this device remembers about an account between two syncs.
public struct SyncMemory: Codable, Equatable, Sendable {
    struct Counters: Codable, Equatable, Sendable {
        var xp: Int
        var gamesCompleted: Int
    }

    /// A write that nobody knows the outcome of.
    struct Attempt: Codable, Equatable, Sendable {
        /// What this device had when it was made.
        var local: Counters
        /// What the account has if it arrived.
        var merged: Counters
    }

    /// The counters when device and account were last the same. What has come on top since is new, and is added.
    var synced: Counters?
    var attempt: Attempt?
    /// The notes when they were last the same.
    var notes: [String: String] = [:]
    /// Conversations that were deleted here, and when, in milliseconds since 1970.
    var deletedChats: [String: Int64] = [:]
    public internal(set) var lastSynced: Date?

    public init() {}

    public mutating func deleteChat(_ id: String, at date: Date = .now) { deletedChats[id] = date.milliseconds }

    /// What the counters are compared with. When an unconfirmed write has arrived after all, the account already has
    /// what this device had then, and adding it again would count it twice.
    func baseline(for cloud: AccountData) -> Counters? {
        guard let attempt, cloud.xp >= attempt.merged.xp, cloud.gamesCompleted >= attempt.merged.gamesCompleted else { return synced }
        return attempt.local
    }
}

extension AccountData {
    var counters: SyncMemory.Counters { SyncMemory.Counters(xp: xp, gamesCompleted: gamesCompleted) }

    /// This device's data and the account's as one, by the rules that all the platforms have. Nothing that either
    /// side has is lost, but for what was removed on purpose.
    func merged(with cloud: AccountData, memory: SyncMemory, now: Date) -> AccountData {
        var merged = self
        let baseline = memory.baseline(for: cloud)
        merged.xp = AccountData.counter(local: xp, cloud: cloud.xp, baseline: baseline?.xp)
        merged.gamesCompleted = AccountData.counter(
            local: gamesCompleted, cloud: cloud.gamesCompleted, baseline: baseline?.gamesCompleted
        )
        merged.streak = StreakRecord.merge(streak, cloud.streak)
        merged.achievements.merge(cloud.achievements) { $0.merged(with: $1) }
        merged.statistics.merge(cloud.statistics, uniquingKeysWith: max)
        merged.gamesPlayed.merge(cloud.gamesPlayed, uniquingKeysWith: max)
        merged.examScores.merge(cloud.examScores, uniquingKeysWith: max)
        merged.reading.merge(cloud.reading) { mine, theirs in
            // The place in the text is the one of the device it was opened on last.
            let section = mine.opened == theirs.opened ? max(mine.section, theirs.section)
                : mine.opened > theirs.opened ? mine.section : theirs.section
            return ReadingRecord(
                section: section, isFinished: mine.isFinished || theirs.isFinished, opened: max(mine.opened, theirs.opened)
            )
        }
        merged.study.merge(cloud.study, uniquingKeysWith: StudyCard.newer)
        merged.notes = NotesCodec.merge(local: notes, cloud: cloud.notes, synced: memory.notes)
        for kind in SavedResult.Kind.allCases {
            merged.saved[kind] = SavedResult.merge(local: saved[kind] ?? [], cloud: cloud.saved[kind] ?? [], now: now)
        }
        merged.favouriteBar = FavouriteBarChoice.merge(local: favouriteBar, cloud: cloud.favouriteBar)
        merged.chats = ChatRecord.merge(local: chats, cloud: cloud.chats, deleted: memory.deletedChats)
        let own = Licences.Platform.ios.rawValue
        merged.licences = cloud.licences
        merged.licences.tiers[own] = licences.tiers[own] ?? cloud.licences.tiers[own]
        merged.licences.isUltimate = licences.isUltimate || cloud.licences.isUltimate
        return merged
    }

    /// What was earned here since the last sync is added to what the account has by now.
    static func counter(local: Int, cloud: Int, baseline: Int?) -> Int {
        let largest = max(local, cloud)
        guard let baseline else { return largest }
        return max(largest, cloud + max(0, local - baseline))
    }
}

// MARK: Taking over what was merged

extension AssistantMemory {
    public mutating func take(_ merged: AccountData) { study.merge(merged.study) { StudyCard.newer($0.wholeTimes, $1) } }
}
