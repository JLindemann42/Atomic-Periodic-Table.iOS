import AtomicCore
import Foundation
import Observation
import StoreKit

/// Buying in the App Store, and hearing from it what was bought: here, on another device, or by a parent who was asked.
/// What the user then has is in `Entitlements`.
@MainActor @Observable
final class PurchaseStore {
    enum Work: Equatable { case buying(PaidProduct), restoring }

    /// What to tell the user about their last purchase.
    struct Notice: Equatable {
        let text: String
        var isProblem = false
    }

    /// As the App Store has them for this user's country. Empty until they are loaded.
    private(set) var items: [PaidProduct: Product] = [:]
    private(set) var isLoading = false
    private(set) var work: Work?
    private(set) var notice: Notice?

    @ObservationIgnored private let entitlements: Entitlements
    @ObservationIgnored private let account: AccountStore

    init(entitlements: Entitlements, account: AccountStore) {
        self.entitlements = entitlements
        self.account = account
        // From the start and for as long as the app runs, as the App Store asks: a purchase can also be finished later.
        Task {
            await refresh()
            for await update in StoreKit.Transaction.updates { await take(update) }
        }
    }

    // MARK: What there is to buy

    /// Asks for the prices, which Offline Mode does not.
    func load() async {
        guard items.count < PaidProduct.allCases.count, !isLoading, !OfflineMode.isOn else { return }
        isLoading = true
        defer { isLoading = false }
        guard let found = try? await Product.products(for: PaidProduct.allCases.map(\.rawValue)) else { return }
        for item in found {
            if let product = PaidProduct(rawValue: item.id) { items[product] = item }
        }
    }

    // MARK: Buying

    /// - Parameter purchase: the view's own way to buy, which knows the window to ask in.
    func buy(
        _ product: PaidProduct,
        with purchase: @MainActor (Product, Set<Product.PurchaseOption>) async throws -> Product.PurchaseResult
    ) async {
        guard work == nil, let item = items[product] else { return }
        notice = nil
        guard !OfflineMode.isOn else { return tell("offline_mode_on", isProblem: true) }
        work = .buying(product)
        defer { work = nil }
        // Bought on another platform, perhaps only a moment ago: nobody should pay for it twice.
        if product.isUltimate, await account.checkUltimate() { return tell("ultimate_already_owned_account") }
        do {
            let options = account.purchaseToken.map { Set([Product.PurchaseOption.appAccountToken($0)]) } ?? []
            switch try await purchase(item, options) {
            case .success(let result):
                if await take(result) { tell("ios_purchase_done") } else { tell("ios_purchase_failed", isProblem: true) }
            // A parent has to say yes, or the bank. It comes through the updates when they have.
            case .pending: tell("ios_purchase_pending")
            case .userCancelled: break
            @unknown default: break
            }
        } catch StoreKitError.userCancelled {
        } catch {
            tell("ios_purchase_failed", isProblem: true)
        }
    }

    /// Asks the App Store for everything this Apple account has bought. It may want the password, so only when the user
    /// asks for it.
    func restore() async {
        guard work == nil else { return }
        notice = nil
        guard !OfflineMode.isOn else { return tell("offline_mode_on", isProblem: true) }
        work = .restoring
        defer { work = nil }
        do {
            try await AppStore.sync()
            await refresh(isComplete: true)
            tell(entitlements.owned.products.isEmpty ? "ios_restore_nothing" : "ios_restore_done")
        } catch StoreKitError.userCancelled {
        } catch {
            tell("ios_restore_failed", isProblem: true)
        }
    }

    private func tell(_ key: String, isProblem: Bool = false) { notice = Notice(text: L(key), isProblem: isProblem) }

    // MARK: What was bought

    /// Compares what is known with the App Store's own list, which the system keeps on the device.
    /// - Parameter isComplete: the list has just been fetched, so that what is not on it was not bought.
    private func refresh(isComplete: Bool = false) async {
        var current: [(product: PaidProduct, account: UUID?)] = []
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil,
                  let product = PaidProduct(rawValue: transaction.productID) else { continue }
            current.append((product, transaction.appAccountToken))
        }
        let listed = Set(current.map(\.product))
        var gone: Set<PaidProduct> = []
        for product in entitlements.owned.products where !listed.contains(product) {
            if isComplete {
                gone.insert(product)
            } else if case .verified(let last)? = await StoreKit.Transaction.latest(for: product.rawValue), last.revocationDate != nil {
                gone.insert(product)
            }
        }
        change { owned in
            for product in gone { owned.remove(product) }
            for (product, account) in current { owned.add(product, account: account) }
        }
    }

    /// - Returns: false when it does not carry the App Store's signature. It then gives nothing.
    @discardableResult
    private func take(_ result: VerificationResult<StoreKit.Transaction>) async -> Bool {
        guard case .verified(let transaction) = result else { return false }
        if let product = PaidProduct(rawValue: transaction.productID) {
            let isRefunded = transaction.revocationDate != nil
            change { owned in
                if isRefunded { owned.remove(product) } else { owned.add(product, account: transaction.appAccountToken) }
            }
        }
        // Only once the user has it. The App Store repeats it at every launch until then.
        await transaction.finish()
        return true
    }

    private func change(_ change: (inout OwnedProducts) -> Void) {
        let before = entitlements.owned
        entitlements.change(change)
        // The account shows it on the other platforms, and PRO is what lets it sync.
        if entitlements.owned != before { Task { await account.sync(isForced: true) } }
    }
}
