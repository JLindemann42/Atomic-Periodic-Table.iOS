import Foundation

/// `users/{uid}`, which Android, Windows, the website and this app all write. Everything here is about keeping to
/// what they have agreed on, and about never writing a field that is not this app's to write.
extension AccountData {
    /// - Parameters:
    ///   - document: `users/{uid}`, or nil when there is none yet.
    ///   - entitlements: `entitlements/{uid}`, which only the server writes.
    init(document: FirestoreDocument?, entitlements: FirestoreDocument? = nil) {
        self.init()
        let fields = document?.fields ?? [:]
        xp = fields["xp"]?.count ?? 0
        gamesCompleted = fields["gamesCompleted"]?.count ?? 0
        streak = StreakRecord(days: fields["streak"]?.count ?? 0, last: fields["streakLastPlay"]?.text)
        for item in fields["achievements"]?.items ?? [] {
            // A number, but some early versions wrote it as text.
            guard let id = item["id"]?.count ?? item["id"]?.text.flatMap({ Int($0) }) else { continue }
            let record = AchievementRecord(
                title: item["title"]?.text ?? "", progress: item["progress"]?.count ?? 0, goal: item["maxProgress"]?.count ?? 0
            )
            achievements[id] = achievements[id].map { $0.merged(with: record) } ?? record
        }
        statistics = (fields["statistics"]?.fields ?? [:]).compactMapValues(\.count)
        gamesPlayed = (fields["gamesPlayed"]?.fields ?? [:]).compactMapValues(\.whole)
        examScores = (fields["examScores"]?.fields ?? [:]).compactMapValues(\.count).filter { $0.value <= 100 }
        reading = (fields["learn"]?["entries"]?.fields ?? [:]).compactMapValues { entry in
            guard let section = entry["section"]?.count, let isFinished = entry["finished"]?.flag,
                  let opened = entry["opened"]?.whole else { return nil }
            return ReadingRecord(section: section, isFinished: isFinished, opened: opened)
        }
        study = (fields["study"]?["cards"]?.fields ?? [:]).compactMapValues { card in
            guard let s = card["s"]?.number, let d = card["d"]?.number, let due = card["due"]?.whole,
                  let last = card["last"]?.whole, let reps = card["reps"]?.count, let lapses = card["lapses"]?.count
            else { return nil }
            return StudyCard(s: s, d: d, due: Double(due), last: Double(last), reps: reps, lapses: lapses)
        }
        notes = NotesCodec.parse(fields["notes"]?.text)
        for kind in SavedResult.Kind.allCases {
            saved[kind] = (fields["favorites"]?[kind.rawValue]?.items ?? []).compactMap { SavedResult($0, kind: kind) }
        }
        favouriteBar = FavouriteBarChoice(fields["favoriteBar"])
        chats = (fields["chats"]?.items ?? []).compactMap(ChatRecord.init).sorted { $0.time > $1.time }
        licences = Licences(user: fields["entitlements"], server: entitlements?.fields ?? [:])
    }

    /// The fields to write so that the account has this, by their paths: only those that differ from what it has. The
    /// conversations are apart, because they are large and must not be able to stop the rest.
    func changes(from cloud: AccountData, now: Date) -> (progress: [String: FirestoreValue], chats: FirestoreValue?) {
        var changes: [String: FirestoreValue] = [:]
        func whole(_ value: Int) -> FirestoreValue { .integer(Int64(value)) }

        if xp != cloud.xp {
            changes["xp"] = whole(xp)
            changes["level"] = whole(Levels.level(xp: xp))
        }
        if gamesCompleted != cloud.gamesCompleted { changes["gamesCompleted"] = whole(gamesCompleted) }
        if streak != cloud.streak {
            changes["streak"] = whole(streak.days)
            changes["streakLastPlay"] = streak.last.map(FirestoreValue.string) ?? .null
        }
        if achievements != cloud.achievements {
            changes["achievements"] = .array(achievements.sorted { $0.key < $1.key }.map { id, record in
                .map([
                    "id": whole(id), "title": .string(record.title), "progress": whole(record.progress),
                    "maxProgress": whole(record.goal),
                ])
            })
        }
        if statistics != cloud.statistics { changes["statistics"] = .map(statistics.mapValues(whole)) }
        if gamesPlayed != cloud.gamesPlayed { changes["gamesPlayed"] = .map(gamesPlayed.mapValues(FirestoreValue.integer)) }
        if examScores != cloud.examScores { changes["examScores"] = .map(examScores.mapValues(whole)) }
        if reading != cloud.reading {
            changes["learn.entries"] = .map(reading.mapValues { entry in
                .map(["section": whole(entry.section), "finished": .bool(entry.isFinished), "opened": .integer(entry.opened)])
            })
        }
        if study != cloud.study {
            changes["study.cards"] = .map(study.mapValues { card in
                .map([
                    "s": .double(card.s), "d": .double(card.d), "due": .integer(Int64(card.due)), "last": .integer(Int64(card.last)),
                    "reps": whole(card.reps), "lapses": whole(card.lapses),
                ])
            })
        }
        if notes != cloud.notes { changes["notes"] = .string(NotesCodec.format(notes)) }
        for kind in SavedResult.Kind.allCases {
            let results = saved[kind] ?? []
            guard SavedResult.differ(results, cloud.saved[kind] ?? []) else { continue }
            changes["favorites.\(kind.rawValue)"] = .array(results.map { $0.document(kind) })
        }
        if let favouriteBar, favouriteBar != cloud.favouriteBar { changes["favoriteBar"] = favouriteBar.value }
        // This app's own tier and no other: what was bought elsewhere is for that app or the server to say.
        let own = Licences.Platform.ios.rawValue
        if let tier = licences.tiers[own], tier != cloud.licences.tiers[own] { changes["entitlements.\(own)"] = .string(tier) }

        if !changes.isEmpty { changes["lastUpdated"] = .moment(now) }
        return (changes, ChatRecord.differ(chats, cloud.chats) ? .array(chats.map(\.document)) : nil)
    }
}

extension AchievementRecord {
    func merged(with other: AchievementRecord) -> AchievementRecord {
        AchievementRecord(
            title: title.isEmpty ? other.title : title, progress: max(progress, other.progress), goal: max(goal, other.goal)
        )
    }
}

extension Licences {
    init(user: FirestoreValue?, server: [String: FirestoreValue]) {
        self.init()
        for platform in Platform.allCases { tiers[platform.rawValue] = user?[platform.rawValue]?.text }
        isUltimate = user?["ultimate"]?.flag ?? false
        if let ultimate = server["ultimate"], let isActive = ultimate["active"]?.flag {
            lease = Lease(isActive: isActive, expires: ultimate["expiresAt"]?.date)
        }
        // The website's purchases can come from the server as well, and the higher one counts.
        if let web = server["web"], web["active"]?.flag == true, web["expiresAt"]?.date.map({ Date.now < $0 }) ?? true,
           let leased = web["tier"]?.text.flatMap(Tier.init(rawValue:)), leased > tier(.web) ?? .free {
            tiers[Platform.web.rawValue] = leased.rawValue
        }
    }
}
