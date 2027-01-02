import XCTest
@testable import AtomicCore

final class PurchaseTests: XCTestCase {
    /// They are Android's, and App Store Connect has to have the very same.
    func testProductIDs() {
        XCTAssertEqual(PaidProduct.allCases.map(\.rawValue), [
            "pro_version", "pro_version_plus", "pro_version_plus_upgrade", "pro_plus_ultimate", "pro_plus_ultimate_upgrade",
        ])
    }

    func testOffersNothingThatIsOwned() {
        XCTAssertEqual(PaidProduct.offers(tier: .free, hasUltimate: false), [.pro, .proPlus, .ultimate])
        XCTAssertEqual(PaidProduct.offers(tier: .pro, hasUltimate: false), [.proPlusUpgrade, .ultimate])
        XCTAssertEqual(PaidProduct.offers(tier: .proPlus, hasUltimate: false), [.ultimateUpgrade])
        for tier in Tier.allCases { XCTAssertEqual(PaidProduct.offers(tier: tier, hasUltimate: true), []) }
        for tier in Tier.allCases {
            for offer in PaidProduct.offers(tier: tier, hasUltimate: false) {
                XCTAssertTrue(offer.tier > tier || offer.isUltimate, "\(offer) gives nothing new")
            }
        }
    }

    func testUnlocksTheHighestThatWasBought() {
        var owned = OwnedProducts()
        XCTAssertEqual(owned.tier, .free)
        owned.add(.pro, account: nil)
        XCTAssertEqual(owned.tier, .pro)
        owned.add(.proPlusUpgrade, account: nil)
        XCTAssertEqual(owned.tier, .proPlus)
        XCTAssertFalse(owned.hasUltimate)
        owned.add(.ultimateUpgrade, account: nil)
        XCTAssertTrue(owned.hasUltimate)
        // Refunded one after the other.
        owned.remove(.ultimateUpgrade)
        XCTAssertEqual(owned.tier, .proPlus)
        XCTAssertFalse(owned.hasUltimate)
        owned.remove(.proPlusUpgrade)
        XCTAssertEqual(owned.tier, .pro)
        owned.remove(.pro)
        XCTAssertEqual(owned, OwnedProducts())
    }

    func testUltimateAloneIsEnough() {
        var owned = OwnedProducts()
        owned.add(.ultimate, account: nil)
        XCTAssertEqual(owned.tier, .proPlus)
        XCTAssertTrue(owned.hasUltimate)
    }

    func testUltimateIsForOneAccount() {
        var owned = OwnedProducts()
        XCTAssertFalse(owned.givesUltimate(to: "user1"))
        owned.add(.proPlus, account: PaidProduct.accountToken(uid: "user1"))
        XCTAssertFalse(owned.givesUltimate(to: "user1"), "PRO+ is for this platform only")
        owned.add(.ultimateUpgrade, account: PaidProduct.accountToken(uid: "user1"))
        XCTAssertFalse(owned.givesUltimate(to: "user2"))
        XCTAssertTrue(owned.givesUltimate(to: "user1"))
        // The App Store repeats a purchase at times, and may not have the account then.
        owned.add(.ultimateUpgrade, account: nil)
        XCTAssertFalse(owned.givesUltimate(to: "user2"))
    }

    func testUltimateBoughtWithoutAnAccountGoesToTheFirst() throws {
        var owned = OwnedProducts()
        owned.add(.ultimate, account: nil)
        XCTAssertTrue(owned.givesUltimate(to: "user2"))
        let kept = try JSONDecoder().decode(OwnedProducts.self, from: JSONEncoder().encode(owned))
        XCTAssertEqual(kept, owned)
        owned = kept
        XCTAssertFalse(owned.givesUltimate(to: "user1"))
        XCTAssertTrue(owned.givesUltimate(to: "user2"))
    }

    func testTheAccountTokenIsAlwaysTheSameAndHidesTheAccount() {
        let token = PaidProduct.accountToken(uid: "user1")
        // SHA-256 of "user1", with the marks of version 5.
        XCTAssertEqual(token.uuidString, "0A041B94-62CA-54A3-9BAC-3567E0B6E6FD")
        XCTAssertNotEqual(token, PaidProduct.accountToken(uid: "user2"))
    }
}
