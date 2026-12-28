import AtomicCore
import SwiftUI

/// What the paid tiers add, of what this app has. Nothing can be bought yet, and the page says so rather than showing
/// a button that does nothing.
struct ProView: View {
    @Environment(Entitlements.self) private var entitlements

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
                Label(
                    entitlements.hasPro ? L("member_already") : L("ios_purchases_unavailable"),
                    systemImage: entitlements.hasPro ? "checkmark.seal.fill" : "info.circle"
                )
                .font(.headline)
            }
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
    }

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
