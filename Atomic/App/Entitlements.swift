import AtomicCore
import Observation

/// What the user has bought. There is no store yet, so everybody is on the free tier; a debug build can pretend
/// otherwise in Settings.
@MainActor @Observable
final class Entitlements {
    var tier = Tier.free
    var hasPro: Bool { tier.hasPro }
}
