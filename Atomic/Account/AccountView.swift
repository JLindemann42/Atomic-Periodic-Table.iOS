import AtomicCore
import StoreKit
import SwiftUI

/// Android's user page in its order. There is no signing in yet, so it is about this device only and says so.
struct AccountView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.requestReview) private var requestReview

    private static let website = URL(string: "https://atomic.jlindemann.se")

    private var tier: String {
        switch entitlements.tier {
        case .free: L("free")
        case .pro: L("get_pro_short")
        case .proPlus: L("pro_plus_badge")
        }
    }

    var body: some View {
        GroupedList {
            Section {
                VStack(spacing: 12) {
                    Icon("ic_account", size: 64)
                        .foregroundStyle(Color.accentColor)
                        .padding(20)
                        .background(Color(platform: .secondarySystemGroupedBackground), in: .circle)
                    Text(L("user_title")).font(.title.bold())
                    Label { Text(L("ios_sync_unavailable")) } icon: { Icon("ic_cloud_sync") }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section(L("licenses_title")) {
                LabeledContent(L("license_platform_ios"), value: tier)
                // Without an account there is no telling what is owned elsewhere.
                ForEach(["license_platform_android", "license_platform_windows", "license_platform_web"], id: \.self) {
                    LabeledContent(L($0), value: L("account_tier_unknown"))
                }
            }
            Section(L("usage_statistics")) {
                HStack(alignment: .top) {
                    UsageFigure(usage: .elements, titleKey: "elements_opened")
                    UsageFigure(usage: .calculations, titleKey: "calculations_stat")
                    UsageFigure(usage: .searches, titleKey: "searches")
                }
            }
            Section {
                Button { requestReview() } label: { described("rate_app", "ios_rate_description", "ic_star") }
                if let website = Self.website {
                    ShareLink(item: website) { described("share_app", "share_app_description", "ic_share") }
                }
            }
            .foregroundStyle(.primary)
            Section(L("user_achievements")) {
                ForEach(Achievement.all) { AchievementRow(achievement: $0) }
            }
            if let website = Self.website {
                Section(L("web_version_title")) {
                    described("web_version_host", "ios_web_version_description", "ic_language")
                    Link(destination: website) { Label { Text(L("web_version_open")) } icon: { Icon("ic_open") } }
                }
            }
            Section(L("account_title")) {
                LabeledContent(L("account_id"), value: L("account_id_signed_out"))
                LabeledContent(L("last_synced"), value: L("last_synced_never"))
            }
        }
        .navigationTitle(L("account"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func described(_ titleKey: String, _ textKey: String, _ icon: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(L(titleKey)).font(.headline)
                Text(L(textKey)).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
        } icon: {
            Icon(icon).foregroundStyle(Color.accentColor)
        }
    }
}

private struct UsageFigure: View {
    let titleKey: String
    @AppStorage private var count: Int

    init(usage: Usage, titleKey: String) {
        self.titleKey = titleKey
        _count = AppStorage(wrappedValue: 0, usage.key)
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(count, format: .number).font(.title2.bold())
            Text(L(titleKey)).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct AchievementRow: View {
    let achievement: Achievement
    @AppStorage private var count: Int

    init(achievement: Achievement) {
        self.achievement = achievement
        _count = AppStorage(wrappedValue: 0, achievement.usage.key)
    }

    var body: some View {
        let reached = min(count, achievement.goal)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(achievement.title).font(.headline)
                Spacer()
                if reached == achievement.goal {
                    Icon("ic_check", size: 20).foregroundStyle(Color.accentColor)
                } else {
                    Text(verbatim: "\(reached)/\(achievement.goal)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(achievement.text).font(.subheadline).foregroundStyle(.secondary)
            ProgressLine(share: Double(reached) / Double(achievement.goal))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: "\(reached)/\(achievement.goal)"))
    }
}
