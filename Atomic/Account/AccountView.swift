import AtomicCore
import AuthenticationServices
import StoreKit
import SwiftUI

/// Android's user page in its order. Without an account it is about this device only.
struct AccountView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(AccountStore.self) private var account
    @Environment(\.webAuthenticationSession) private var web
    @Environment(\.authorizationController) private var authorization
    @Environment(\.requestReview) private var requestReview
    @AppStorage(SettingsKey.offline) private var isOffline = false
    @State private var isDeleting = false
    @State private var hasCopied = false

    private static let website = URL(string: "https://atomic.jlindemann.se")

    private func name(of tier: Tier) -> String {
        switch tier {
        case .free: L("free")
        case .pro: L("get_pro_short")
        case .proPlus: L("pro_plus_badge")
        }
    }

    /// What is owned on one of the platforms.
    private func licence(_ platform: Licences.Platform) -> String {
        if account.licences.hasUltimate() { return L("ultimate_version") }
        if platform == .ios { return entitlements.hasUltimate ? L("ultimate_version") : name(of: entitlements.tier) }
        if let tier = account.licences.tier(platform) { return name(of: tier) }
        // The website only writes down what is bought there.
        return platform == .web && account.hasReadLicences ? name(of: .free) : L("account_tier_unknown")
    }

    var body: some View {
        GroupedList {
            Section {
                header
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section(L("licenses_title")) {
                LabeledContent(L("license_platform_ios"), value: licence(.ios))
                LabeledContent(L("license_platform_android"), value: licence(.android))
                LabeledContent(L("license_platform_windows"), value: licence(.windows))
                LabeledContent(L("license_platform_web"), value: licence(.web))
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
                    .disabled(isOffline)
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
            Section {
                if let profile = account.profile {
                    Button { copy(profile.uid) } label: {
                        LabeledContent(L("account_id")) {
                            Text(hasCopied ? L("account_id_copied") : profile.uid).lineLimit(1).truncationMode(.middle)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L("ios_copy"))
                } else {
                    LabeledContent(L("account_id"), value: L("account_id_signed_out"))
                }
                LabeledContent(L("last_synced")) {
                    if let time = account.lastSynced {
                        Text(time, format: .dateTime.day().month().hour().minute())
                    } else {
                        Text(L("last_synced_never"))
                    }
                }
            } header: {
                Text(L("account_title"))
            } footer: {
                if account.profile != nil { Text(L("account_id_hint")) }
            }
            if account.profile != nil {
                Section {
                    if entitlements.hasPro {
                        Button(L("ios_sync_now")) { Task { await account.sync(isForced: true) } }.disabled(isOffline)
                    }
                    Button(L("sign_out")) { Task { await account.signOut() } }
                    Button(L("ios_delete_account"), role: .destructive) { isDeleting = true }
                        .disabled(isOffline)
                        .confirmationDialog(L("ios_delete_account"), isPresented: $isDeleting, titleVisibility: .visible) {
                            Button(L("ios_delete_account"), role: .destructive, action: delete)
                        } message: {
                            Text(L("ios_delete_account_text"))
                        }
                }
                .disabled(account.work != nil)
            }
        }
        .navigationTitle(L("account"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(spacing: 12) {
            picture
            Text(account.profile.map { $0.name ?? $0.email ?? L("user_title") } ?? L("user_title")).font(.title.bold())
            if let email = account.profile?.email {
                Text(L("user_signed_in_fmt", email)).font(.subheadline).foregroundStyle(.secondary)
            }
            Label { Text(state) } icon: { Icon("ic_cloud_sync") }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let problem = account.problem, !isOffline {
                Text(problem).font(.subheadline).foregroundStyle(.red)
            }
            if account.isAvailable && account.profile == nil && !isOffline {
                SignInButtons().padding(.top, 4)
                Text(L("ios_sign_in_hint")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private var picture: some View {
        let empty = Icon("ic_account", size: 64)
            .foregroundStyle(Color.accentColor)
            .padding(20)
            .background(Color(platform: .cardBackground), in: .circle)
        if let photo = account.profile?.photo {
            WebPicture(url: photo) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { empty }
            }
                .frame(width: 104, height: 104)
                .clipShape(.circle)
                .accessibilityHidden(true)
        } else {
            empty
        }
    }

    /// Where signing in and syncing are, in a few words.
    private var state: String {
        switch account.work {
        case .signingIn: return L("signing_in")
        case .syncing: return L("syncing_progress")
        case .deleting: return L("ios_deleting_account")
        case nil: break
        }
        guard account.isAvailable else { return L("ios_sign_in_unavailable") }
        guard !isOffline else { return L("offline_mode_on") }
        guard account.profile != nil else { return L("login_for_sync_and_more") }
        guard entitlements.hasPro else { return L("sync_available_pro_only") }
        return account.problem != nil ? L("sync_failed") : account.lastSynced == nil ? L("login_for_sync_and_more") : L("sync_complete")
    }

    private func copy(_ id: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(id, forType: .string)
        #else
        UIPasteboard.general.string = id
        #endif
        hasCopied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            hasCopied = false
        }
    }

    /// The same way they signed in before, so that nobody else can do it on a phone that was left open.
    private func delete() {
        let windows = SignInWindows(web: web, apple: authorization)
        let provider = account.profile?.provider
        guard let google = account.googleRequest(), let microsoft = account.microsoftRequest() else { return }
        Task {
            await account.delete {
                switch provider {
                case .google: try await windows.google(google)
                case .microsoft: try await windows.microsoft(microsoft)
                case .apple, nil: try await windows.apple()
                }
            }
        }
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
