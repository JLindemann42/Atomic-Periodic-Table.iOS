import AtomicCore
import Foundation

/// Everything on this device that an account keeps, gathered from where the app has it, and put back there.
@MainActor
struct DeviceData {
    let model: AppModel
    let player: Player
    let learn: LearnStore
    let chat: ChatStore

    /// With the conversations, which are read from files.
    func data() async -> AccountData {
        // The notes are kept by the elements' codes, which are in the element data.
        await model.load()
        var data = quickData
        data.chats = await chat.records()
        return data
    }

    /// Without the conversations.
    var quickData: AccountData {
        var data = AccountData(progress: player.progress, reading: learn.reading, study: chat.study)
        for achievement in Achievement.all where achievement.reached > 0 {
            data.achievements[achievement.number] = AchievementRecord(
                title: achievement.title, progress: achievement.reached, goal: achievement.goal
            )
        }
        for (id, usage) in Usage.shared where usage.total > 0 { data.statistics[id] = usage.total }
        for (code, key) in noteKeys {
            if let note = UserDefaults.standard.string(forKey: key), !note.isEmpty { data.notes[code] = note }
        }
        for tool in Tool.allCases {
            if let kind = tool.savedKind { data.saved[kind] = SavedResults.read(tool) }
        }
        data.favouriteBar = FavouriteField.choice
        return data
    }

    private var noteKeys: [(code: String, key: String)] {
        guard case .ready(let table) = model.state else { return [] }
        return table.elements.compactMap { element in
            element[field: "element_code"].map { ($0, SettingsKey.note(element.key)) }
        }
    }

    /// - Parameter local: what was here when it was merged. What the user has done since is kept.
    func take(_ merged: AccountData, since local: AccountData) async {
        player.update { $0.take(merged, since: local) }
        learn.take(merged)
        for achievement in Achievement.all {
            if let record = merged.achievements[achievement.number] { achievement.usage.raise(to: record.progress) }
        }
        for (id, usage) in Usage.shared { usage.raise(to: merged.statistics[id] ?? 0) }
        let settings = UserDefaults.standard
        for (code, key) in noteKeys where (settings.string(forKey: key) ?? "") == local.notes[code] ?? "" {
            let note = merged.notes[code] ?? ""
            if note != local.notes[code] ?? "" { settings.set(note, forKey: key) }
        }
        for tool in Tool.allCases {
            guard let kind = tool.savedKind, let results = merged.saved[kind] else { continue }
            SavedResults.write(SavedResult.merge(local: SavedResults.read(tool), cloud: results), tool)
        }
        if let choice = merged.favouriteBar, choice.edited > FavouriteField.choice?.edited ?? -1 { FavouriteField.keep(choice) }
        await chat.take(merged)
    }
}
