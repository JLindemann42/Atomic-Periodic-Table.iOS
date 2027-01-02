import AtomicCore
import Foundation
import Observation
#if os(iOS)
import UIKit
#endif

/// The account that is signed in, and the syncing with it, which happens by itself: when the app is opened and left,
/// every few minutes, and shortly after a note or something else was changed.
@MainActor @Observable
final class AccountStore {
    enum Work { case signingIn, syncing, deleting }

    private enum Key {
        static let profile = "account.profile"
        static let licences = "account.licences"
        static func memory(_ uid: String) -> String { "account.memory.\(uid)" }
    }

    /// How often it syncs by itself, and how close to each other two syncs can be.
    private static let period: Duration = .seconds(5 * 60)
    private static let leastPause: TimeInterval = 2 * 60
    /// How long to wait for the next key after a change.
    private static let typingPause: Duration = .seconds(2)

    private(set) var profile: AccountProfile?
    private(set) var licences = Licences()
    private(set) var hasReadLicences = false
    private(set) var lastSynced: Date?
    private(set) var work: Work?
    /// What went wrong last, for the account's page.
    private(set) var problem: String?

    private let config: FirebaseConfig?
    /// A debug build can show the page as it is with the file.
    private let isPretended: Bool
    @ObservationIgnored private let client: AccountClient?
    @ObservationIgnored private let device: DeviceData
    @ObservationIgnored private let entitlements: Entitlements
    @ObservationIgnored private var lastTry = Date.distantPast
    /// What the device had after the last sync, to see whether anything is new.
    @ObservationIgnored private var settled: AccountData?
    @ObservationIgnored private var hasNewChat = false
    @ObservationIgnored private var isRunning = false
    /// The conversations that were deleted during the sync that is under way.
    @ObservationIgnored private var forgotten: [String] = []
    @ObservationIgnored private var hasChangedSince = false
    @ObservationIgnored private var waiting: Task<Void, Never>?

    /// False in a build without Firebase's file for this app.
    var isAvailable: Bool { config != nil || isPretended }

    init(device: DeviceData, entitlements: Entitlements) {
        self.device = device
        self.entitlements = entitlements
        #if DEBUG
        // `-debug_account "Ada Example"` as a launch argument, for the UI tests: signed in, with no server behind it.
        // With an empty name it is signed out.
        let pretended = UserDefaults.standard.string(forKey: "debug_account")
        #else
        let pretended: String? = nil
        #endif
        isPretended = pretended != nil
        let plist = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist").flatMap { try? Data(contentsOf: $0) }
        let config = pretended == nil ? FirebaseConfig(plist: plist, bundleID: Bundle.main.bundleIdentifier ?? "") : nil
        self.config = config
        let keys = KeychainStore()
        client = config.map { AccountClient(config: $0, keys: keys, transport: OfflineMode.transport) }
        if let pretended {
            guard !pretended.isEmpty else { return }
            profile = AccountProfile(uid: "Zx81ExampleAccount4Tests", name: pretended)
            licences.tiers = ["android": "pro+", "windows": "pro"]
            hasReadLicences = true
            lastSynced = .now
            return
        }
        guard config != nil else { return }
        let kept: AccountProfile? = Saved.read(Key.profile)
        profile = kept
        if let kept {
            lastSynced = memory(for: kept.uid).lastSynced
            if let licences: Licences = Saved.read(Key.licences) { take(licences) }
        } else {
            // The keychain outlives the app. Somebody who installs it again expects to be signed out.
            keys.write(nil)
        }
        device.chat.onDelete = { [weak self] in self?.forgetChat($0) }
        device.chat.onKeep = { [weak self] in self?.hasNewChat = true }
    }

    // MARK: Signing in and out

    func googleRequest() -> GoogleSignInRequest? { config.map { GoogleSignInRequest(config: $0) } }
    func microsoftRequest() -> MicrosoftSignInRequest? { config.map { MicrosoftSignInRequest(config: $0) } }

    /// - Parameter proof: asks the user, in Google's, Microsoft's or Apple's own window.
    func signIn(_ proof: () async throws -> SignInProof) async {
        guard let client, work == nil, !OfflineMode.isOn else { return }
        await perform(.signingIn) {
            let profile = try await client.signIn(try await proof())
            Saved.write(profile, Key.profile)
            self.profile = profile
            settled = nil
            lastSynced = memory(for: profile.uid).lastSynced
        }
        await sync(isForced: true)
    }

    /// What is on the device stays there.
    func signOut() async {
        await client?.signOut()
        forget()
    }

    /// Deletes the account on all platforms, after signing in once more.
    func delete(_ proof: () async throws -> SignInProof) async {
        guard let client, let uid = profile?.uid, work == nil, !OfflineMode.isOn else { return }
        await perform(.deleting) {
            try await client.delete(try await proof())
            UserDefaults.standard.removeObject(forKey: Key.memory(uid))
            forget()
        }
    }

    private func forget() {
        waiting?.cancel()
        for key in [Key.profile, Key.licences] { UserDefaults.standard.removeObject(forKey: key) }
        profile = nil
        licences = Licences()
        hasReadLicences = false
        lastSynced = nil
        settled = nil
        problem = nil
        entitlements.isUltimate = false
    }

    private func perform(_ work: Work, _ steps: () async throws -> Void) async {
        self.work = work
        problem = nil
        do {
            try await steps()
        } catch AccountError.cancelled {
        } catch AccountError.signedOut {
            forget()
        } catch {
            problem = Self.text(of: error, in: work)
        }
        self.work = nil
    }

    private static func text(of error: Error, in work: Work) -> String {
        switch error {
        // Switched on while it was under way.
        case is URLError where OfflineMode.isOn: return L("offline_mode_on")
        case AccountError.otherSignIn: return L("ios_sign_in_other")
        case AccountError.otherAccount: return L("ios_delete_account_other")
        case let error as URLError: return error.localizedDescription
        default:
            let what = switch work {
            case .signingIn: L("sign_in_failed")
            case .syncing: L("sync_failed")
            case .deleting: L("ios_delete_account_failed")
            }
            // The server's own word for it, for somebody who reports it.
            if case AccountError.refused(let code) = error { return "\(what) (\(code))" }
            return what
        }
    }

    // MARK: Purchases

    /// The account that something is bought with, as the App Store may know it.
    var purchaseToken: UUID? { profile.map { PaidProduct.accountToken(uid: $0.uid) } }

    /// Whether the account has PRO+ Ultimate by now. When it cannot be asked, what is known counts: a bad connection must
    /// not stop somebody from buying it.
    func checkUltimate() async -> Bool {
        if let client, let uid = profile?.uid, !OfflineMode.isOn, let read = try? await client.licences(), profile?.uid == uid {
            take(read)
        }
        return entitlements.isUltimate
    }

    // MARK: Syncing

    /// Syncs for as long as the app is open.
    func run() async {
        // Every window asks for it.
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        while !Task.isCancelled {
            await sync()
            try? await Task.sleep(for: Self.period)
        }
    }

    /// Something was changed that should be on the other devices soon.
    func changed() {
        guard profile != nil, entitlements.hasPro else { return }
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: Self.typingPause)
            if !Task.isCancelled { await sync(isForced: true) }
        }
    }

    private var hasNews: Bool { hasNewChat || settled != device.quickData }

    /// The app is left: what is new goes out before the system stops it.
    func leave() {
        guard profile != nil, entitlements.hasPro, hasNews else { return }
        #if os(iOS)
        let app = UIApplication.shared
        var background = UIBackgroundTaskIdentifier.invalid
        background = app.beginBackgroundTask {
            app.endBackgroundTask(background)
            background = .invalid
        }
        Task {
            await sync(isForced: true)
            if background != .invalid { app.endBackgroundTask(background) }
            background = .invalid
        }
        #else
        Task { await sync(isForced: true) }
        #endif
    }

    /// Does nothing in Offline Mode. What is new then goes out once that is switched off.
    /// - Parameter isForced: also when the last one was just now.
    func sync(isForced: Bool = false) async {
        guard let client, let uid = profile?.uid, !OfflineMode.isOn else { return }
        guard work == nil else {
            // The one that is under way has already read this device.
            hasChangedSince = hasChangedSince || isForced
            return
        }
        guard isForced || Date.now.timeIntervalSince(lastTry) >= Self.leastPause else { return }
        lastTry = .now
        repeat {
            hasChangedSince = false
            await perform(.syncing) {
                // Everybody can see what they own, and it can be what lets them sync.
                if !entitlements.hasPro {
                    let read = try await client.licences()
                    guard profile?.uid == uid else { return }
                    take(read)
                }
                guard entitlements.hasPro else { return }
                forgotten = []
                hasNewChat = false
                var local = await device.data()
                local.licences.tiers[Licences.Platform.ios.rawValue] = entitlements.owned.tier.rawValue
                local.licences.isUltimate = entitlements.givesUltimate(to: uid)
                let outcome = try await client.sync(local, memory: memory(for: uid)) { [weak self] in
                    await self?.keep($0, for: uid)
                }
                // Somebody else may have signed in by now, whose account this is not.
                guard profile?.uid == uid else { return }
                var merged = outcome.merged
                merged.chats.removeAll { forgotten.contains($0.id) }
                var sent = local.withoutChats
                sent.licences = Licences()
                let isAllSent = device.quickData == sent
                await device.take(merged, since: local)
                keep(outcome.memory, for: uid)
                take(merged.licences)
                lastSynced = outcome.memory.lastSynced
                // What was done during the sync is still to be sent.
                settled = isAllSent ? device.quickData : nil
            }
        } while hasChangedSince && problem == nil && profile != nil
    }

    private func forgetChat(_ id: String) {
        guard let uid = profile?.uid else { return }
        if work == .syncing { forgotten.append(id) }
        var kept = memory(for: uid)
        kept.deleteChat(id)
        Saved.write(kept, Key.memory(uid))
        changed()
    }

    private func memory(for uid: String) -> SyncMemory { Saved.read(Key.memory(uid)) ?? SyncMemory() }

    /// The sync began before the last conversations were deleted, and does not know of them.
    private func keep(_ memory: SyncMemory, for uid: String) {
        var memory = memory
        for id in forgotten { memory.deleteChat(id) }
        Saved.write(memory, Key.memory(uid))
    }

    private func take(_ licences: Licences) {
        self.licences = licences
        hasReadLicences = true
        entitlements.isUltimate = licences.hasUltimate()
        Saved.write(licences, Key.licences)
    }
}
