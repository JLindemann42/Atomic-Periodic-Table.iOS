import Foundation

/// What keeps somebody signed in, for the keychain.
public struct AccountKey: Codable, Equatable, Sendable {
    public let uid: String
    let refreshToken: String
}

/// Where the key is kept between launches.
public protocol AccountKeyStore: Sendable {
    func read() -> AccountKey?
    /// - Parameter key: nil to forget it.
    func write(_ key: AccountKey?)
}

/// The account that is signed in: signing in and out, and syncing with it.
public actor AccountClient {
    private static let mostTries = 4

    private let server: FirebaseServer
    private let keys: AccountKeyStore
    private let now: @Sendable () -> Date
    private var key: AccountKey?
    private var session: AccountSession?

    public init(
        config: FirebaseConfig, keys: AccountKeyStore, transport: @escaping AccountTransport = AccountClient.network,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        server = FirebaseServer(config: config, send: transport)
        self.keys = keys
        self.now = now
        key = keys.read()
    }

    public static let network: AccountTransport = { request in
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, response)
    }

    /// The account that is signed in, or nil.
    public var uid: String? { key?.uid }

    // MARK: Signing in and out

    public func signIn(_ proof: SignInProof) async throws -> AccountProfile {
        let (session, profile) = try await named { try await server.signIn(proof, now: now()) }
        keep(session)
        return profile
    }

    public func signOut() {
        key = nil
        session = nil
        keys.write(nil)
    }

    /// Deletes the account and everything it keeps, on all platforms.
    /// - Parameter proof: from signing in once more. Firebase only deletes an account right after that, and it shows that
    ///   the one holding the device is its owner.
    public func delete(_ proof: SignInProof) async throws {
        guard let key else { throw AccountError.signedOut }
        try await named {
            let (session, _) = try await server.signIn(proof, now: now())
            guard session.uid == key.uid else { throw AccountError.otherAccount }
            keep(session)
            try await server.delete("users/\(key.uid)", session)
            // The account goes also when Apple cannot be told: the user can end that connection in their settings.
            if case .apple(_, _, _, let code?) = proof { try? await server.revokeApple(code: code, session) }
            try await server.deleteAccount(session)
        }
        signOut()
    }

    private func keep(_ session: AccountSession) {
        self.session = session
        let key = AccountKey(uid: session.uid, refreshToken: session.refreshToken)
        guard key != self.key else { return }
        self.key = key
        keys.write(key)
    }

    private func current() async throws -> AccountSession {
        // The keychain cannot be read before a device is unlocked for the first time.
        if key == nil { key = keys.read() }
        guard let key else { throw AccountError.signedOut }
        if let session, session.isFresh(at: now()) { return session }
        do {
            let fresh = try await server.refresh(uid: key.uid, refreshToken: key.refreshToken, now: now())
            // Signed out while it was on its way.
            guard self.key?.uid == key.uid else { throw AccountError.signedOut }
            keep(fresh)
            return fresh
        } catch let refusal as FirebaseServer.Refusal where refusal.endsSession {
            if self.key == key { signOut() }
            throw AccountError.signedOut
        }
    }

    /// The app only sees `AccountError` and what the network gives.
    private func named<Value>(_ work: () async throws -> Value) async throws -> Value {
        do {
            return try await work()
        } catch let refusal as FirebaseServer.Refusal {
            // They said no in the provider's window.
            if refusal.code == "USER_CANCELLED" { throw AccountError.cancelled }
            throw AccountError.refused(refusal.code)
        }
    }

    // MARK: Syncing

    public struct Outcome: Sendable {
        /// What device and account now both have. The device has to take it over.
        public let merged: AccountData
        public let memory: SyncMemory
    }

    /// What was bought on each platform. Read for everybody who is signed in, because it is what decides who can sync.
    public func licences() async throws -> Licences {
        try await named {
            let session = try await current()
            return try await read(session).data.licences
        }
    }

    /// Merges what this device has with what the account has, and writes what the account lacked.
    /// - Parameters:
    ///   - local: what this device has.
    ///   - memory: what is remembered about this account.
    ///   - remember: called with what to remember before something is written, so that a write whose answer never comes
    ///     is not counted twice.
    public func sync(
        _ local: AccountData, memory: SyncMemory, remember: @Sendable (SyncMemory) async -> Void
    ) async throws -> Outcome {
        try await named {
            let session = try await current()
            let place = "users/\(session.uid)"
            var (local, memory) = (local, memory)
            // Once the progress is written the device has to take it over, whatever happens to the conversations.
            var settled: Outcome?
            for _ in 0..<Self.mostTries {
                do {
                    let (document, cloud) = try await read(session)
                    let merged = local.merged(with: cloud, memory: memory, now: now())
                    let changes = merged.changes(from: cloud, now: now())
                    var known = document
                    if !changes.progress.isEmpty {
                        var trying = memory
                        // An earlier write that did arrive is settled by what was just read.
                        trying.synced = memory.baseline(for: cloud)
                        trying.attempt = SyncMemory.Attempt(local: local.counters, merged: merged.counters)
                        await remember(trying)
                        do {
                            known = try await server.write(changes.progress, to: place, known: known, session)
                        } catch let refusal as FirebaseServer.Refusal {
                            // It did not arrive, and that is known.
                            await remember(memory)
                            throw refusal
                        }
                    }
                    memory.synced = merged.counters
                    memory.attempt = nil
                    memory.notes = merged.notes
                    memory.lastSynced = now()
                    local = merged
                    settled = Outcome(merged: merged, memory: memory)
                    if merged.licences.isUltimate, !cloud.licences.isUltimate {
                        known = try await giveUltimate(to: place, known: known, session) ?? known
                    }
                    if let chats = changes.chats { _ = try await server.write(["chats": chats], to: place, known: known, session) }
                    break
                } catch let refusal as FirebaseServer.Refusal where refusal.isOutdated {
                    // Another device was faster. What it wrote is read and merged as well.
                    continue
                } catch {
                    guard settled != nil else { throw error }
                    break
                }
            }
            guard let settled else { throw AccountError.busy }
            return settled
        }
    }

    /// Writes that PRO+ Ultimate was bought in this app, for the others to see. It is never taken back from here, because
    /// another app may have sold it too.
    /// - Returns: nil when the database's rules leave it to the server. That must not stop the rest.
    private func giveUltimate(
        to place: String, known: FirestoreDocument?, _ session: AccountSession
    ) async throws -> FirestoreDocument? {
        do {
            return try await server.write(
                ["entitlements.ultimate": .bool(true), "lastUpdated": .moment(now())], to: place, known: known, session
            )
        } catch let refusal as FirebaseServer.Refusal where !refusal.isOutdated {
            return nil
        }
    }

    private func read(_ session: AccountSession) async throws -> (document: FirestoreDocument?, data: AccountData) {
        async let user = server.read("users/\(session.uid)", session)
        // Until the database's rules let everybody read their own, there is nothing here, and that must not stop the rest.
        async let entitlements = try? await server.read("entitlements/\(session.uid)", session)
        let document = try await user
        return (document, AccountData(document: document, entitlements: await entitlements))
    }
}
