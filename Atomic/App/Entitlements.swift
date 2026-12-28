import AtomicCore
import Foundation
import Observation

/// What the user has bought. There is no store yet, so everybody is on the free tier; a debug build can pretend
/// otherwise in Settings.
@MainActor @Observable
final class Entitlements {
    var tier = Tier.free

    init() {
        #if DEBUG
        // `-debug_tier pro` as a launch argument, for the UI tests.
        if let tier = UserDefaults.standard.string(forKey: "debug_tier").flatMap(Tier.init(rawValue:)) { self.tier = tier }
        #endif
    }

    var hasPro: Bool { tier.hasPro }
    var hasProPlus: Bool { tier >= .proPlus }
}
