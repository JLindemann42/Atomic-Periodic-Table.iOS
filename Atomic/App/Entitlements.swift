import AtomicCore
import Foundation
import Observation

/// What the user has bought. There is no store yet, so only somebody whose account has PRO+ Ultimate from another
/// platform is above the free tier; a debug build can pretend otherwise in Settings.
@MainActor @Observable
final class Entitlements {
    /// In this app's own store.
    private(set) var purchased = Tier.free
    /// The account that is signed in has PRO+ on every platform.
    var isUltimate = false
    /// Only ever set by a debug build.
    var pretended: Tier?

    var tier: Tier { pretended ?? (isUltimate ? .proPlus : purchased) }

    init() {
        #if DEBUG
        // `-debug_tier pro` as a launch argument, for the UI tests.
        if let tier = UserDefaults.standard.string(forKey: "debug_tier").flatMap(Tier.init(rawValue:)) { pretended = tier }
        #endif
    }

    var hasPro: Bool { tier.hasPro }
    var hasProPlus: Bool { tier >= .proPlus }
}
