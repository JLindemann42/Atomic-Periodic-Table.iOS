import AtomicCore
import Foundation
import Observation

/// The player's level, lives and streak, kept on this device.
@MainActor @Observable
final class Player {
    private static let key = "player"

    private(set) var progress: PlayerProgress = Saved.read(Player.key) ?? PlayerProgress()

    init() {
        #if DEBUG
        // `-debug_xp 5000` as a launch argument, for the UI tests.
        let xp = UserDefaults.standard.integer(forKey: "debug_xp")
        if xp > 0 { progress = PlayerProgress(xp: xp) }
        #endif
    }

    func update<Result>(_ edit: (inout PlayerProgress) -> Result) -> Result {
        var changed = progress
        let result = edit(&changed)
        if changed != progress {
            progress = changed
            Saved.write(changed, Player.key)
        }
        return result
    }

    var difficulty: GameDifficulty {
        get { progress.difficulty }
        set { update { $0.difficulty = newValue } }
    }
}
