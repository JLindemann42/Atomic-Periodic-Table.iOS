import AtomicCore
import StoreKit
import SwiftUI

/// What the paid tiers add, of what this app has, and where to buy them. Only what the user does not have is for sale.
struct ProView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(PurchaseStore.self) private var purchases
    @Environment(AccountStore.self) private var account
    @Environment(\.purchase) private var purchase
    @AppStorage(SettingsKey.offline) private var isOffline = false

    private struct Function: Identifiable {
        let id: String
        let tier: Tier

        init(_ titleKey: String, _ tier: Tier) {
            id = titleKey
            self.tier = tier
        }
    }

    /// Android's table, less what is not in this app.
    private static let functions = [
        Function("element_overview", .free),
        Function("isotopes_colon", .free),
        Function("dictionary", .free),
        Function("nuclide_table", .pro),
        Function("emission_spectrum_table", .pro),
        Function("favorite_bar", .free),
        Function("split_view", .proPlus),
        Function("flashcards_unlimited_lives", .proPlus),
        Function("save_calculations", .pro),
        Function("save_units", .pro),
        Function("save_equations", .pro),
        Function("data_visualisations", .pro),
        Function("hardness_properties", .pro),
        Function("young_bulk_shear_modulus", .pro),
        Function("poisson_constants_sound_speed", .pro),
        Function("hazard_materials", .pro),
        Function("constants_table_label", .pro),
        Function("geology_table", .pro),
        Function("poisson_ratio_table", .pro),
    ]

    var body: some View {
        GroupedList {
            Section {
                Text(L("pro_title")).font(.largeTitle.bold()).listRowSeparator(.hidden)
                Text(L("pro_descr"))
                if let owned { Label(owned, systemImage: "checkmark.seal.fill").font(.headline) }
            }
            store
            Section(label("pro_features_title")) {
                feature("pro_additional_data", "get_pro_element_text", "ic_data")
                feature("pro_additional_tables", "pro_additional_tables_descr", "ic_menu")
                feature("pro_better_calculator", "pro_better_calculator_descr", "ic_calculator")
                feature("pro_additional_visualisations", "pro_additional_visualisations_descr", "ic_grid")
            }
            Section(label("more_information")) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow {
                        Text(label("features")).frame(maxWidth: .infinity, alignment: .leading)
                        ForEach([L("free"), L("get_pro_short"), L("pro_plus_badge")], id: \.self) {
                            Text($0).gridColumnAlignment(.center)
                        }
                    }
                    .font(.subheadline.bold())
                    ForEach(Self.functions) { function in
                        Divider()
                        GridRow {
                            Text(label(function.id)).fixedSize(horizontal: false, vertical: true)
                            ForEach(Tier.allCases, id: \.self) { mark($0 >= function.tier) }
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
        // Again when Offline Mode is switched off.
        .task(id: isOffline) { await purchases.load() }
    }

    // MARK: Buying

    private var owned: String? {
        if entitlements.hasUltimate { return L("ultimate_owned") }
        switch entitlements.tier {
        case .free: return nil
        case .pro: return L("member_already")
        case .proPlus: return L("owns_pro_plus")
        }
    }

    private var store: some View {
        Section {
            ForEach(PaidProduct.offers(tier: entitlements.tier, hasUltimate: entitlements.hasUltimate), id: \.self) { offer($0) }
            if isOffline {
                Label(L("offline_mode_on"), systemImage: "wifi.slash").font(.subheadline)
            } else if let notice = purchases.notice {
                Label(notice.text, systemImage: notice.isProblem ? "exclamationmark.triangle" : "info.circle").font(.subheadline)
            }
            if entitlements.owned.hasUltimate && account.profile == nil && account.isAvailable {
                Label(L("ios_ultimate_sign_in"), systemImage: "person.crop.circle").font(.subheadline)
            }
            Button {
                Task { await purchases.restore() }
            } label: {
                HStack {
                    Text(L("ios_restore_purchases"))
                    Spacer()
                    if purchases.work == .restoring { ProgressView().controlSize(.small) }
                }
                .foregroundStyle(Color.accentColor)
                .contentShape(.rect)
            }
            .disabled(isOffline || purchases.work != nil)
        }
    }

    private func offer(_ product: PaidProduct) -> some View {
        let text = words(for: product)
        let item = purchases.items[product]
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(text.title).font(.title3.bold())
                Spacer()
                if let item {
                    Text(item.displayPrice).font(.headline)
                } else if purchases.isLoading {
                    ProgressView().controlSize(.small)
                } else if !isOffline {
                    Text(L("price_not_available")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(text.description).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await purchases.buy(product) { try await purchase($0, options: $1) } }
            } label: {
                ZStack {
                    Text(text.button).opacity(purchases.work == .buying(product) ? 0 : 1)
                    if purchases.work == .buying(product) { ProgressView().controlSize(.small) }
                }
                .frame(maxWidth: .infinity, minHeight: 28)
            }
            .glassButton(isProminent: true)
            .disabled(item == nil || isOffline || purchases.work != nil)
            .accessibilityIdentifier(product.rawValue)
        }
        .padding(.vertical, 6)
    }

    private func words(for product: PaidProduct) -> (title: String, description: String, button: String) {
        switch product {
        case .pro: (L("get_pro_short"), L("ios_pro_description"), L("get_pro"))
        case .proPlus: (L("pro_plus_badge"), L("ios_pro_plus_description"), L("get_pro_plus"))
        case .proPlusUpgrade: (L("pro_plus_badge"), L("ios_pro_plus_description"), L("upgrade_to_pro_plus"))
        case .ultimate: (L("ultimate_version"), L("ios_ultimate_description"), L("ultimate_buy"))
        case .ultimateUpgrade: (L("ultimate_version"), L("ios_ultimate_description"), L("ultimate_upgrade_title"))
        }
    }

    // MARK: What it adds

    private func mark(_ isIncluded: Bool) -> some View {
        Image(systemName: isIncluded ? "checkmark" : "xmark")
            .foregroundStyle(isIncluded ? Color.accentColor : Color.secondary)
    }

    private func feature(_ titleKey: String, _ textKey: String, _ icon: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(label(titleKey)).font(.headline)
                Text(L(textKey)).font(.caption).foregroundStyle(.secondary)
            }
        } icon: {
            Icon(icon)
        }
    }
}
