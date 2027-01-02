import CryptoKit
import Foundation

/// What the App Store sells, by the product IDs, which are Android's. Each is bought once and kept.
public enum PaidProduct: String, CaseIterable, Codable, Sendable {
    case pro = "pro_version"
    case proPlus = "pro_version_plus"
    case proPlusUpgrade = "pro_version_plus_upgrade"
    case ultimate = "pro_plus_ultimate"
    case ultimateUpgrade = "pro_plus_ultimate_upgrade"

    /// What it unlocks in this app.
    public var tier: Tier { self == .pro ? .pro : .proPlus }

    /// PRO+ on the other platforms as well.
    public var isUltimate: Bool { self == .ultimate || self == .ultimateUpgrade }

    /// What there is to buy for somebody who has this: never what they have already, and the cheaper upgrade where there
    /// is one.
    public static func offers(tier: Tier, hasUltimate: Bool) -> [PaidProduct] {
        if hasUltimate { return [] }
        return switch tier {
        case .free: [.pro, .proPlus, .ultimate]
        case .pro: [.proPlusUpgrade, .ultimate]
        case .proPlus: [.ultimateUpgrade]
        }
    }

    /// The account as the App Store may know it: a number that says nothing about who it is.
    public static func accountToken(uid: String) -> UUID {
        var bytes = Array(SHA256.hash(data: Data(uid.utf8)).prefix(16))
        // The bits that mark a UUID as one that was made from a name.
        bytes[6] = bytes[6] & 0x0F | 0x50
        bytes[8] = bytes[8] & 0x3F | 0x80
        return bytes.withUnsafeBytes { NSUUID(uuidBytes: $0.bindMemory(to: UInt8.self).baseAddress!) as UUID }
    }
}

/// What was bought in this app, as this device knows it.
///
/// The App Store's silence takes nothing away: with no connection, or somebody else's Apple account on the device, it has
/// nothing to say. Only a refund does, and what it answers when the user has asked it to look again.
public struct OwnedProducts: Codable, Equatable, Sendable {
    public private(set) var products: Set<PaidProduct> = []
    /// The account that PRO+ Ultimate counts for, where one is known.
    private(set) var ultimateAccount: UUID?

    public init() {}

    public var tier: Tier { products.map(\.tier).max() ?? .free }
    public var hasUltimate: Bool { products.contains(where: \.isUltimate) }

    /// - Parameter account: the one that was signed in when it was bought.
    public mutating func add(_ product: PaidProduct, account: UUID?) {
        products.insert(product)
        if product.isUltimate, let account { ultimateAccount = account }
    }

    public mutating func remove(_ product: PaidProduct) {
        products.remove(product)
        if !hasUltimate { ultimateAccount = nil }
    }

    /// Whether this account gets PRO+ Ultimate from the purchase. One purchase is for one account: the one it was made
    /// with, or else the first that is signed in to afterwards.
    public mutating func givesUltimate(to uid: String) -> Bool {
        guard hasUltimate else { return false }
        let token = PaidProduct.accountToken(uid: uid)
        if ultimateAccount == nil { ultimateAccount = token }
        return ultimateAccount == token
    }
}
