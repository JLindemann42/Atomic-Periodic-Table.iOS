import AtomicCore
import Foundation
import Observation

/// What the user has: bought in this app, or on another platform with an account that has PRO+ Ultimate. A debug build
/// can pretend otherwise in Settings.
@MainActor @Observable
final class Entitlements {
    private static let key = "store.owned"

    /// Bought in this app's own store, as `PurchaseStore` last heard. It is kept, so that it holds without a connection.
    private(set) var owned: OwnedProducts
    /// The account that is signed in has PRO+ on every platform.
    var isUltimate = false
    /// Only ever set by a debug build.
    var pretended: Tier?

    var tier: Tier { pretended ?? (isUltimate ? .proPlus : owned.tier) }

    init() {
        owned = Saved.read(Self.key) ?? OwnedProducts()
        #if DEBUG
        // `-debug_tier pro` as a launch argument, for the UI tests.
        if let tier = UserDefaults.standard.string(forKey: "debug_tier").flatMap(Tier.init(rawValue:)) { pretended = tier }
        #endif
    }

    var hasPro: Bool { tier.hasPro }
    var hasProPlus: Bool { tier >= .proPlus }
    /// From here or from another platform.
    var hasUltimate: Bool { pretended == nil && (isUltimate || owned.hasUltimate) }

    func change(_ change: (inout OwnedProducts) -> Void) {
        var new = owned
        change(&new)
        guard new != owned else { return }
        owned = new
        Saved.write(new, Self.key)
    }

    /// Whether this account gets PRO+ Ultimate from what was bought here.
    func givesUltimate(to uid: String) -> Bool {
        var isGiven = false
        change { isGiven = $0.givesUltimate(to: uid) }
        return isGiven
    }
}
