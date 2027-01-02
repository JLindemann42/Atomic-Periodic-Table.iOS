import CryptoKit
import XCTest
@testable import AtomicCore

/// Several devices with one account, against a server in memory.
final class AccountTests: XCTestCase {
    private let server = AccountServer()
    private var cloud: [String: FirestoreValue] { server["users/user1"] ?? [:] }

    // MARK: Signing in

    func testReadsTheConfigurationAndGoesWithoutIt() {
        XCTAssertNil(FirebaseConfig(plist: nil, bundleID: "a"))
        XCTAssertNil(FirebaseConfig(plist: Data("not a list".utf8), bundleID: "a"))
        XCTAssertEqual(AccountServer.config.callbackScheme, "com.googleusercontent.apps.12-ab")
    }

    func testAsksGoogleAsRFC7636Says() throws {
        // The example in the standard's appendix B.
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        let request = GoogleSignInRequest(config: AccountServer.config, verifier: verifier, state: "s")
        let url = try XCTUnwrap(request.url)
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
        XCTAssertEqual(value("code_challenge"), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        XCTAssertEqual(value("client_id"), "12-ab.apps.googleusercontent.com")
        XCTAssertEqual(value("redirect_uri"), "com.googleusercontent.apps.12-ab:/oauth2redirect")
        XCTAssertFalse(url.absoluteString.contains(verifier))
        XCTAssertNotEqual(GoogleSignInRequest(config: AccountServer.config).verifier, GoogleSignInRequest(config: AccountServer.config).verifier)
    }

    func testOnlyTakesTheAnswerToItsOwnQuestion() throws {
        let request = GoogleSignInRequest(config: AccountServer.config, verifier: "v", state: "mine")
        func code(_ query: String, scheme: String = "com.googleusercontent.apps.12-ab") throws -> String {
            try request.code(from: XCTUnwrap(URL(string: "\(scheme):/oauth2redirect?\(query)")))
        }
        XCTAssertEqual(try code("state=mine&code=4%2F0A"), "4/0A")
        XCTAssertThrowsError(try code("state=other&code=1")) { XCTAssertEqual($0 as? AccountError, .answerToAnother) }
        XCTAssertThrowsError(try code("code=1")) { XCTAssertEqual($0 as? AccountError, .answerToAnother) }
        XCTAssertThrowsError(try code("state=mine&code=1", scheme: "other")) { XCTAssertEqual($0 as? AccountError, .answerToAnother) }
        XCTAssertThrowsError(try code("state=mine&error=access_denied")) { XCTAssertEqual($0 as? AccountError, .cancelled) }
        XCTAssertThrowsError(try code("state=mine")) { XCTAssertEqual($0 as? AccountError, .refused("no code")) }
    }

    func testSignsInWithGoogleAndStaysSignedIn() async throws {
        let keys = MemoryKeys()
        let client = AccountClient(config: AccountServer.config, keys: keys, transport: server.transport)
        let before = await client.uid
        XCTAssertNil(before)
        let profile = try await client.signIn(googleProof())
        XCTAssertEqual(profile.uid, "user1")
        XCTAssertEqual(profile.name, "Ada Example")
        let exchange = try XCTUnwrap(server.requests("POST", "/token").first?.httpBody)
        XCTAssertTrue(String(decoding: exchange, as: UTF8.self).contains("code_verifier=v&"))
        let asked = try XCTUnwrap(server.requests("POST", "signInWithIdp").first)
        XCTAssertEqual(asked.value(forHTTPHeaderField: "X-Ios-Bundle-Identifier"), "com.jlindemann.science")

        let next = AccountClient(config: AccountServer.config, keys: keys, transport: server.transport)
        let uid = await next.uid
        XCTAssertEqual(uid, "user1")
        _ = try await next.licences()
        await next.signOut()
        XCTAssertNil(keys.read())
    }

    func testSignsInWithAppleByTheNonce() async throws {
        let client = AccountClient(config: AccountServer.config, keys: MemoryKeys(), transport: server.transport)
        let nonce = Nonce()
        var name = PersonNameComponents()
        name.givenName = "Grace"
        name.familyName = "Example"
        let profile = try await client.signIn(.apple(token: "apple-proof", nonce: nonce, name: name, code: nil))
        XCTAssertEqual(profile.uid, "user2")
        XCTAssertEqual(profile.name, name.formatted())
        struct Body: Decodable { let postBody: String }
        let body = try JSONDecoder().decode(Body.self, from: XCTUnwrap(server.requests("POST", "signInWithIdp").first?.httpBody)).postBody
        XCTAssertTrue(body.contains("providerId=apple.com&nonce=\(nonce.raw)&user=%7B"))
        XCTAssertEqual(nonce.hash.count, 64)
        XCTAssertFalse(body.contains(nonce.hash))
    }

    // MARK: Microsoft

    private let microsoft = MicrosoftSignInRequest(config: AccountServer.config, session: Nonce(), event: "mine")

    /// What Firebase's page sends the user back with.
    private func microsoftAnswer(_ fields: [(String, String)], scheme: String = "com.googleusercontent.apps.12-ab") throws -> URL {
        let link = "https://atomic.firebaseapp.com/__/auth/callback?" + FirebaseServer.encoded(fields)
        return try XCTUnwrap(URL(string: "\(scheme)://firebaseauth/link?" + FirebaseServer.encoded([("deep_link_id", link)])))
    }

    func testAsksMicrosoftThroughFirebasesPage() throws {
        let url = try XCTUnwrap(microsoft.url)
        XCTAssertTrue(url.absoluteString.hasPrefix("https://atomic.firebaseapp.com/__/auth/handler?"))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
        XCTAssertEqual(value("providerId"), "microsoft.com")
        XCTAssertEqual(value("clientId"), "12-ab.apps.googleusercontent.com")
        XCTAssertEqual(value("ibi"), "com.jlindemann.science")
        XCTAssertEqual(value("eventId"), "mine")
        XCTAssertEqual(value("customParameters"), #"{"prompt":"select_account"}"#)
        // The number itself stays here until there is an answer.
        XCTAssertEqual(value("sessionId"), microsoft.session.hash)
        XCTAssertFalse(url.absoluteString.contains(microsoft.session.raw))
    }

    func testOnlyTakesMicrosoftsAnswerToItsOwnQuestion() throws {
        let answer = "https://atomic.firebaseapp.com/__/auth/handler?state=a&code=1"
        let good = [("authType", "signInWithRedirect"), ("link", answer), ("eventId", "mine")]
        XCTAssertEqual(try microsoft.answer(from: microsoftAnswer(good)), answer)
        func expect(_ error: AccountError, _ fields: [(String, String)], scheme: String = "com.googleusercontent.apps.12-ab", line: UInt = #line) {
            XCTAssertThrowsError(try microsoft.answer(from: microsoftAnswer(fields, scheme: scheme)), line: line) {
                XCTAssertEqual($0 as? AccountError, error, line: line)
            }
        }
        expect(.answerToAnother, good, scheme: "other")
        expect(.answerToAnother, [good[0], good[1], ("eventId", "other")])
        expect(.answerToAnother, [good[1], good[2]])
        expect(.answerToAnother, [])
        expect(.refused("no answer"), [good[0], good[2]])
        expect(.cancelled, [("firebaseError", #"{"code":"auth/user-cancelled","message":"No"}"#)])
        expect(.refused("auth/operation-not-allowed"), [("firebaseError", #"{"code":"auth/operation-not-allowed"}"#)])
    }

    func testSignsInWithMicrosoftByTheSession() async throws {
        let client = AccountClient(config: AccountServer.config, keys: MemoryKeys(), transport: server.transport)
        let answer = "https://atomic.firebaseapp.com/__/auth/handler?code=microsoft-proof"
        let proof = SignInProof.microsoft(
            microsoft, callback: try microsoftAnswer([("authType", "signInWithRedirect"), ("link", answer), ("eventId", "mine")])
        )
        let profile = try await client.signIn(proof)
        XCTAssertEqual(profile.uid, "user3")
        XCTAssertEqual(profile.provider, .microsoft)
        struct Body: Decodable {
            let postBody, requestUri, sessionId: String?
            let returnSecureToken: Bool
        }
        let body = try JSONDecoder().decode(Body.self, from: XCTUnwrap(server.requests("POST", "signInWithIdp").first?.httpBody))
        XCTAssertNil(body.postBody)
        XCTAssertEqual(body.requestUri, answer)
        XCTAssertEqual(body.sessionId, microsoft.session.raw)
        XCTAssertTrue(body.returnSecureToken)

        server.interrupt("POST", "signInWithIdp") {
            (AccountServer.json(["error": ["message": "USER_CANCELLED : The user said no.", "status": "INVALID_ARGUMENT"]]), 400)
        }
        await expect(.cancelled) { _ = try await client.signIn(proof) }
    }

    func testSaysWhenTheAddressBelongsToTheOtherWayOfSigningIn() async {
        server.interrupt("POST", "signInWithIdp") { (AccountServer.json(["needConfirmation": true, "email": "a@example.com"]), 200) }
        let client = AccountClient(config: AccountServer.config, keys: MemoryKeys(), transport: server.transport)
        await expect(.otherSignIn) { _ = try await client.signIn(self.googleProof()) }
    }

    func testKeepsTheKeyWithoutAConnectionAndDropsItWhenItIsNoUse() async throws {
        let device = Device(server)
        server.interrupt("POST", "/token") { throw URLError(.notConnectedToInternet) }
        do {
            try await device.sync()
            XCTFail("There is no connection")
        } catch { XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet) }
        XCTAssertNotNil(device.keys.read())
        server.accounts = [:]
        await expect(.signedOut) { try await device.sync() }
        XCTAssertNil(device.keys.read())
    }

    func testDeletesTheAccountAfterSigningInAgain() async throws {
        let device = Device(server)
        device.progress.addXP(100)
        try await device.sync()
        await expect(.otherAccount) { try await device.client.delete(.apple(token: "apple-proof", nonce: Nonce(), name: nil, code: nil)) }
        XCTAssertNotNil(server["users/user1"])
        try await device.client.delete(googleProof())
        XCTAssertNil(server["users/user1"])
        XCTAssertFalse(server.accounts.values.contains("user1"))
        XCTAssertNil(device.keys.read())
        XCTAssertTrue(server.requests("POST", "revokeToken").isEmpty)
    }

    func testEndsTheConnectionWithAppleWhenDeleting() async throws {
        let client = AccountClient(config: AccountServer.config, keys: MemoryKeys(), transport: server.transport)
        _ = try await client.signIn(.apple(token: "apple-proof", nonce: Nonce(), name: nil, code: nil))
        server.interrupt("POST", "revokeToken") { AccountServer.refusal("INVALID_ARGUMENT", 400) }
        try await client.delete(.apple(token: "apple-proof", nonce: Nonce(), name: nil, code: "once"))
        XCTAssertEqual(server.requests("POST", "revokeToken").count, 1)
        XCTAssertFalse(server.accounts.values.contains("user2"))
    }

    // MARK: Counting

    func testAddsWhatEachDeviceEarnedAndNeverTwice() async throws {
        let phone = Device(server), pad = Device(server)
        phone.progress.addXP(500)
        try await phone.sync()
        try await pad.sync()
        XCTAssertEqual(pad.progress.xp, 500)
        phone.progress.addXP(30)
        pad.progress.addXP(70)
        phone.progress.recordCompleted()
        pad.progress.recordCompleted()
        try await phone.sync()
        try await pad.sync()
        XCTAssertEqual(pad.progress.xp, 600)
        try await phone.sync()
        XCTAssertEqual(phone.progress.xp, 600)
        XCTAssertEqual(phone.progress.gamesCompleted, 2)
        XCTAssertEqual(cloud["level"]?.count, Levels.level(xp: 600))
        for _ in 0..<3 {
            try await phone.sync()
            try await pad.sync()
        }
        XCTAssertEqual(cloud["xp"], .integer(600))
    }

    func testWritesNothingWhenNothingIsNew() async throws {
        let device = Device(server)
        device.progress.addXP(10)
        device.progress.recordPlay("atomic_mass")
        device.reading.open("guide", section: 2)
        device.study = ["symbol:iron": StudyCard(s: 2, d: 5.5, due: 1_000.4, last: 900.6, reps: 1, lapses: 0)]
        device.notes = ["AAB": "note"]
        device.saved = [.unitConversions: [SavedResult(key: UnitConversion(category: "Length", from: "Meter", to: "Foot", input: 1.5).key, value: "4.92")]]
        device.bar = FavouriteBarChoice(keys: ["Phase"], edited: 5)
        device.history = [conversation("a", asked: "What is iron?")]
        try await device.sync()
        let written = server.requests("PATCH", "/documents/").count
        XCTAssertEqual(written, 2)
        try await device.sync()
        XCTAssertEqual(server.requests("PATCH", "/documents/").count, written)
    }

    func testKeepsWhatIsEarnedDuringTheSync() async throws {
        let device = Device(server)
        device.progress.addXP(100)
        try await device.sync { device.progress.addXP(5) }
        XCTAssertEqual(device.progress.xp, 105)
        try await device.sync()
        XCTAssertEqual(cloud["xp"], .integer(105))
    }

    /// The write arrives, but the connection breaks before the answer comes.
    func testDoesNotCountTwiceWhenTheAnswerIsLost() async throws {
        let phone = Device(server), pad = Device(server)
        phone.progress.addXP(100)
        try await phone.sync()
        try await pad.sync()
        pad.progress.addXP(50)
        try await pad.sync()
        phone.progress.addXP(10)
        server.interrupt("PATCH", "users/user1") { [server] in
            _ = server.answer(to: server.requests("PATCH", "users/user1").last!)
            throw URLError(.networkConnectionLost)
        }
        do {
            try await phone.sync()
            XCTFail("The answer was lost")
        } catch {}
        XCTAssertEqual(cloud["xp"], .integer(160))
        phone.progress.addXP(1)
        try await phone.sync()
        XCTAssertEqual(cloud["xp"], .integer(161))
        XCTAssertEqual(phone.progress.xp, 161)
    }

    /// The write does not arrive.
    func testCountsOnceWhenTheWriteIsLost() async throws {
        let device = Device(server)
        device.progress.addXP(100)
        try await device.sync()
        device.progress.addXP(10)
        server.interrupt("PATCH", "users/user1") { throw URLError(.timedOut) }
        do {
            try await device.sync()
            XCTFail("There was no connection")
        } catch {}
        try await device.sync()
        XCTAssertEqual(cloud["xp"], .integer(110))
    }

    /// Another device writes between this one's reading and writing.
    func testReadsAgainWhenAnotherDeviceWasFaster() async throws {
        let device = Device(server)
        device.progress.addXP(100)
        try await device.sync()
        device.progress.addXP(10)
        device.notes = ["AAB": "mine"]
        server.interrupt("PATCH", "users/user1") { [server] in
            var fields = server["users/user1"]!
            fields["xp"] = .integer(140)
            fields["chats"] = .array([])
            server["users/user1"] = fields
            return nil
        }
        try await device.sync()
        XCTAssertEqual(cloud["xp"], .integer(150))
        XCTAssertEqual(cloud["notes"], .string("<AAB>mine</AAB>"))
    }

    func testGivesUpWhenOthersNeverStopWriting() async {
        let device = Device(server)
        for _ in 0..<4 { server.interrupt("PATCH", "users/user1") { AccountServer.refusal("FAILED_PRECONDITION", 400) } }
        await expect(.busy) { try await device.sync() }
        XCTAssertNil(device.memory.attempt)
    }

    /// Conversations are large, and what they do must not cost any progress.
    func testTakesOverTheProgressWhenTheConversationsAreRefused() async throws {
        server["users/user1"] = ["xp": .integer(200)]
        let device = Device(server)
        device.progress.addXP(100)
        device.history = [conversation("a", asked: "What is iron?")]
        // The first is the progress.
        server.interrupt("PATCH", "users/user1") { [server] in
            server.interrupt("PATCH", "users/user1") { AccountServer.refusal("INVALID_ARGUMENT", 400) }
            return nil
        }
        try await device.sync()
        XCTAssertEqual(device.progress.xp, 200)
        XCTAssertNil(cloud["chats"])
        device.progress.addXP(10)
        try await device.sync()
        XCTAssertEqual(cloud["xp"], .integer(210))
        XCTAssertEqual(cloud["chats"]?.items.count, 1)
    }

    func testAFailedReadIsNotAnEmptyAccount() async throws {
        server["users/user1"] = ["xp": .integer(900)]
        let device = Device(server)
        server.interrupt("GET", "users/user1") { AccountServer.refusal("UNAVAILABLE", 503) }
        await expect(.refused("UNAVAILABLE")) { try await device.sync() }
        XCTAssertTrue(server.requests("PATCH", "/documents/").isEmpty)
    }

    // MARK: What the others keep

    /// The document belongs to all the apps, and a write without a mask would empty it.
    func testLeavesAloneWhatIsNotItsOwn() async throws {
        server["users/user1"] = [
            "xp": .integer(5), "somethingNew": .string("kept"),
            "entitlements": .map(["android": .string("pro+"), "windows": .string("pro"), "ultimate": .bool(false)]),
            "study": .map(["cards": .map([:]), "plan": .string("kept")]),
            "favorites": .map(["compounds": .array([]), "later": .array([.string("kept")])]),
        ]
        let device = Device(server)
        device.progress.addXP(50)
        device.study = ["symbol:iron": StudyCard(s: 2, d: 5, due: 1, last: 1, reps: 1, lapses: 0)]
        device.saved = [.compounds: [SavedResult(key: "H2O", value: "18.015")]]
        let merged = try await device.sync()
        XCTAssertEqual(cloud["somethingNew"], .string("kept"))
        XCTAssertEqual(cloud["study"]?["plan"], .string("kept"))
        XCTAssertEqual(cloud["favorites"]?["later"], .array([.string("kept")]))
        XCTAssertEqual(cloud["entitlements"], .map([
            "android": .string("pro+"), "windows": .string("pro"), "ultimate": .bool(false), "ios": .string("pro"),
        ]))
        XCTAssertEqual(merged.licences.tier(.android), .proPlus)
        XCTAssertNil(merged.licences.tier(.web))
        for request in server.requests("PATCH", "/documents/") {
            let query = try XCTUnwrap(request.url?.query)
            XCTAssertTrue(query.contains("updateMask.fieldPaths="))
            for others in ["ultimate", "android", "windows", "entitlements&", "study&", "favorites&"] { XCTAssertFalse(query.contains(others)) }
        }
    }

    func testWritesThatUltimateWasBoughtHere() async throws {
        server["users/user1"] = ["entitlements": .map(["android": .string("free")])]
        let device = Device(server)
        device.tier = .proPlus
        device.isUltimate = true
        let merged = try await device.sync()
        XCTAssertTrue(merged.licences.hasUltimate())
        XCTAssertEqual(cloud["entitlements"], .map(["android": .string("free"), "ios": .string("pro+"), "ultimate": .bool(true)]))
        let written = server.requests("PATCH", "/documents/").count
        try await device.sync()
        XCTAssertEqual(server.requests("PATCH", "/documents/").count, written)
        // Another device only sees it, and does not take it back.
        let pad = Device(server)
        let seen = try await pad.sync()
        XCTAssertTrue(seen.licences.hasUltimate())
        XCTAssertEqual(cloud["entitlements"]?["ultimate"], .bool(true))
    }

    /// The database's rules may leave PRO+ Ultimate to the server.
    func testSyncsTheRestWhenUltimateIsNotItsToWrite() async throws {
        let device = Device(server)
        device.isUltimate = true
        device.progress.addXP(10)
        device.history = [conversation("a", asked: "What is iron?")]
        // The first is the progress.
        server.interrupt("PATCH", "users/user1") { [server] in
            server.interrupt("PATCH", "users/user1") { AccountServer.refusal("PERMISSION_DENIED", 403) }
            return nil
        }
        try await device.sync()
        XCTAssertEqual(cloud["xp"], .integer(10))
        XCTAssertEqual(cloud["chats"]?.items.count, 1)
        XCTAssertNil(cloud["entitlements"]?["ultimate"])
    }

    func testReadsLicencesWithoutWriting() async throws {
        server["users/user1"] = ["entitlements": .map(["web": .string("pro")])]
        server["entitlements/user1"] = ["ultimate": .map(["active": .bool(true), "expiresAt": .moment(.now.addingTimeInterval(60))])]
        let licences = try await Device(server).client.licences()
        XCTAssertTrue(licences.hasUltimate())
        XCTAssertFalse(licences.hasUltimate(at: .now.addingTimeInterval(120)))
        XCTAssertEqual(licences.tier(.web), .pro)
        XCTAssertTrue(server.requests("PATCH", "/documents/").isEmpty)
    }

    func testGoesOnWhenTheLicencesOfTheServerCannotBeRead() async throws {
        server.interrupt("GET", "entitlements/user1") { AccountServer.refusal("PERMISSION_DENIED", 403) }
        let device = Device(server)
        device.progress.addXP(1)
        let merged = try await device.sync()
        XCTAssertFalse(merged.licences.hasUltimate())
        XCTAssertEqual(cloud["xp"], .integer(1))
    }

    // MARK: The other things

    func testReadsWhatTheOtherAppsWrite() throws {
        let json = """
        {"updateTime": "2026-12-29T10:00:00.123456Z", "fields": {
          "xp": {"integerValue": "700"}, "streak": {"integerValue": 3}, "streakLastPlay": {"stringValue": "2026-12-28"},
          "gamesPlayed": {"mapValue": {"fields": {"atomic_mass": {"doubleValue": 1766900000000}}}},
          "examScores": {"mapValue": {"fields": {"exam_5": {"integerValue": "80"}, "bad": {"integerValue": "900"}}}},
          "achievements": {"arrayValue": {"values": [
            {"mapValue": {"fields": {"id": {"integerValue": "1"}, "title": {"stringValue": "It's a start!"}, "progress": {"integerValue": "4"}, "maxProgress": {"integerValue": "10"}}}}
          ]}},
          "learn": {"mapValue": {"fields": {"entries": {"mapValue": {"fields": {
            "a": {"mapValue": {"fields": {"section": {"integerValue": "2"}, "finished": {"booleanValue": true}, "opened": {"integerValue": "10"}}}},
            "broken": {"mapValue": {}}
          }}}}}},
          "study": {"mapValue": {"fields": {"cards": {"mapValue": {"fields": {
            "symbol:iron": {"mapValue": {"fields": {"s": {"integerValue": "3"}, "d": {"doubleValue": 5.1}, "due": {"integerValue": "20"}, "last": {"integerValue": "10"}, "reps": {"integerValue": "2"}, "lapses": {"integerValue": "0"}}}}
          }}}}}},
          "favoriteBar": {"mapValue": {"fields": {"keys": {"arrayValue": {}}, "updatedAt": {"integerValue": "7"}}}},
          "chats": {"arrayValue": {}}, "nothing": {"nullValue": null}, "place": {"geoPointValue": {"latitude": 1.5}}
        }}
        """
        let document = try JSONDecoder().decode(FirestoreDocument.self, from: Data(json.utf8))
        let data = AccountData(document: document)
        XCTAssertEqual(data.xp, 700)
        XCTAssertEqual(data.streak, StreakRecord(days: 3, last: "2026-12-28"))
        XCTAssertEqual(data.gamesPlayed, ["atomic_mass": 1_766_900_000_000])
        XCTAssertEqual(data.examScores, ["exam_5": 80])
        XCTAssertEqual(data.achievements, [1: AchievementRecord(title: "It's a start!", progress: 4, goal: 10)])
        XCTAssertEqual(data.reading, ["a": ReadingRecord(section: 2, isFinished: true, opened: 10)])
        XCTAssertEqual(data.study["symbol:iron"]?.s, 3)
        XCTAssertEqual(data.favouriteBar, FavouriteBarChoice(keys: [], edited: 7), "Nothing in the bar is a choice too")
        // Nothing of it is lost on the way back.
        let again = try JSONDecoder().decode([String: FirestoreValue].self, from: JSONEncoder().encode(document.fields))
        XCTAssertEqual(again, document.fields)
        XCTAssertTrue(data.changes(from: data, now: .now).progress.isEmpty)
    }

    func testWritesWholeNumbersAsTextAndTimesAsTheServerWantsThem() throws {
        func json(_ value: FirestoreValue) throws -> String { String(decoding: try JSONEncoder().encode(value), as: UTF8.self) }
        XCTAssertEqual(try json(.integer(5)), #"{"integerValue":"5"}"#)
        XCTAssertEqual(try json(.null), #"{"nullValue":null}"#)
        XCTAssertEqual(try json(.moment(Date(timeIntervalSince1970: 0))), #"{"timestampValue":"1970-01-01T00:00:00.000Z"}"#)
        XCTAssertEqual(FirestoreValue.date("1970-01-01T00:01:00.123456789Z"), Date(timeIntervalSince1970: 60))
        XCTAssertEqual(FirestoreValue.date("1970-01-01T00:01:00Z"), Date(timeIntervalSince1970: 60))
    }

    func testJoinsStreaksThatAreOneRunOfDays() {
        func merge(_ a: (Int, String?), _ b: (Int, String?)) -> StreakRecord {
            let one = StreakRecord.merge(StreakRecord(days: a.0, last: a.1), StreakRecord(days: b.0, last: b.1))
            XCTAssertEqual(one, StreakRecord.merge(StreakRecord(days: b.0, last: b.1), StreakRecord(days: a.0, last: a.1)))
            return one
        }
        XCTAssertEqual(merge((3, "2026-12-29"), (5, "2026-12-26")), StreakRecord(days: 8, last: "2026-12-29"))
        XCTAssertEqual(merge((1, "2026-12-29"), (10, "2026-11-02")), StreakRecord(days: 1, last: "2026-12-29"))
        XCTAssertEqual(merge((2, "2027-01-01"), (4, "2026-12-31")), StreakRecord(days: 5, last: "2027-01-01"))
        XCTAssertEqual(merge((4, "2026-12-29"), (0, nil)), StreakRecord(days: 4, last: "2026-12-29"))
        XCTAssertEqual(merge((4, "tomorrow"), (0, nil)), StreakRecord())
    }

    func testTakesOverAStreakThatStillGoes() throws {
        let now = Date.now
        var progress = PlayerProgress()
        progress.recordPlay("atomic_mass", at: now)
        var merged = AccountData()
        merged.streak = StreakRecord(days: 6, last: StreakRecord.day(of: now))
        progress.take(merged, since: AccountData())
        XCTAssertEqual(progress.streak(at: now), 6)
        XCTAssertEqual(progress.streakRecord, merged.streak)
    }

    func testMergesReadingAndStudyByWhatWasDoneLast() async throws {
        let phone = Device(server), pad = Device(server)
        phone.reading.finish("guide", at: Date(timeIntervalSince1970: 100))
        pad.reading.open("guide", section: 4, at: Date(timeIntervalSince1970: 200))
        phone.study = ["symbol:iron": StudyCard(s: 1, d: 5, due: 50, last: 10, reps: 3, lapses: 0)]
        pad.study = ["symbol:iron": StudyCard(s: 9, d: 5, due: 90, last: 20, reps: 1, lapses: 0)]
        try await phone.sync()
        try await pad.sync()
        try await phone.sync()
        XCTAssertEqual(phone.reading.states["guide"], LearnProgress.State(section: 4, isFinished: true, opened: Date(timeIntervalSince1970: 200)))
        XCTAssertEqual(phone.study["symbol:iron"]?.s, 9)
        XCTAssertEqual(phone.study, pad.study)
    }

    func testNotesAreKeptByElementAndCanBeMadeShorter() async throws {
        let phone = Device(server), pad = Device(server)
        phone.notes = ["AAB": "Two\nlines & <b>", "AAC": "short"]
        pad.notes = ["AAC": "a longer one"]
        try await phone.sync()
        XCTAssertEqual(cloud["notes"], .string("<AAB>Two\nlines & <b></AAB><AAC>short</AAC>"))
        try await pad.sync()
        try await phone.sync()
        XCTAssertEqual(phone.notes, ["AAB": "Two\nlines & <b>", "AAC": "a longer one"])
        phone.notes = ["AAB": "One"]
        try await phone.sync()
        XCTAssertEqual(cloud["notes"], .string("<AAB>One</AAB>"))
        XCTAssertEqual(NotesCodec.format(["A": "x</A>y"]), "<A>xy</A>", "A note cannot end the entry it is in")
    }

    func testEveryElementHasACodeOfItsOwn() throws {
        let table = try SharedData.english.get()
        XCTAssertEqual(Set(table.elements.compactMap { $0[field: "element_code"] }).count, 118)
    }

    func testARemovedResultStaysRemoved() async throws {
        let phone = Device(server), pad = Device(server)
        let time = Date.now
        phone.saved = [.equations: [SavedResult(key: "H2 + O2 = H2O", value: "2H2 + O2 → 2H2O", at: time)]]
        try await phone.sync()
        try await pad.sync()
        XCTAssertEqual(SavedResult.shown(pad.saved[.equations] ?? []).map(\.value), ["2H2 + O2 → 2H2O"])
        pad.saved[.equations] = SavedResult.removing("H2 + O2 = H2O", from: pad.saved[.equations] ?? [], at: time.addingTimeInterval(1))
        try await pad.sync()
        try await phone.sync()
        XCTAssertTrue(SavedResult.shown(phone.saved[.equations] ?? []).isEmpty)
        XCTAssertEqual(cloud["favorites"]?["equations"]?.items.first?["deleted"], .bool(true))
    }

    func testUnitConversionsAreWrittenAsTheOtherAppsWriteThem() throws {
        let conversion = UnitConversion(category: "Length", from: "Meter", to: "Kilometer", input: 1500)
        XCTAssertEqual(conversion.key, "Length\u{1F}Meter\u{1F}Kilometer\u{1F}1500")
        XCTAssertEqual(UnitConversion(key: conversion.key), conversion)
        let result = SavedResult(key: conversion.key, value: "1.5", at: Date(timeIntervalSince1970: 1))
        let document = result.document(.unitConversions)
        XCTAssertEqual(document["inputValue"], .double(1500))
        XCTAssertEqual(document["convertedValue"], .double(1.5))
        // Firestore gives a double without decimals back as a whole number now and then.
        var fields = document.fields
        fields["inputValue"] = .integer(1500)
        fields["later"] = .string("kept")
        let read = try XCTUnwrap(SavedResult(.map(fields), kind: .unitConversions))
        XCTAssertEqual(read.key, result.key)
        XCTAssertFalse(SavedResult.differ([read], [result]))
        let merged = SavedResult.merge(local: [result], cloud: [read], now: Date(timeIntervalSince1970: 2))
        XCTAssertEqual(merged.first?.document(.unitConversions)["later"], .string("kept"))
        XCTAssertEqual(PlainNumber.text(0.1 + 0.2), "0.30000000000000004")
        XCTAssertEqual(PlainNumber.rounded(0.1 + 0.2), "0.3")
        XCTAssertEqual(PlainNumber.rounded(1_234_567_890), "1234567900")
    }

    func testReadsAGasSummaryBack() {
        let summary = GasSummary(key: "P=1 atm, V=22.4 L, T=273 K")
        XCTAssertEqual(summary.unknown, .moles)
        XCTAssertEqual(summary.known.map(\.value), ["1", "22.4", "273"])
        XCTAssertEqual(summary.key, "P=1 atm, V=22.4 L, T=273 K")
        XCTAssertNil(GasSummary(key: "nonsense").unknown)
    }

    func testTheBarChosenLastWins() async throws {
        let phone = Device(server), pad = Device(server)
        phone.bar = FavouriteBarChoice(keys: ["Phase", "SomethingNew"], edited: 10)
        try await phone.sync()
        try await pad.sync()
        XCTAssertEqual(pad.bar, phone.bar)
        pad.bar = FavouriteBarChoice(keys: [], edited: 20)
        try await pad.sync()
        try await phone.sync()
        XCTAssertEqual(phone.bar?.keys, [])
    }

    func testConversationsGoWithTheAccount() async throws {
        let phone = Device(server), pad = Device(server)
        var first = conversation("7b", asked: "How dense is iron, and what else is about as dense as that?")
        let action = ChatAction(label: "Open Iron", target: "ElementDetails", args: ["key": "iron", "a": "b=c"])
        first.messages.append(ChatMessage("7.87", isFromUser: false, actions: [action], cardCode: "ElectronShell\u{1F}iron\u{1F}Shells\u{1F}"))
        phone.history = [first]
        try await phone.sync()
        XCTAssertEqual(cloud["chats"]?.items.first?["title"], .string("How dense is iron, and what else is a..."))
        try await pad.sync()
        let arrived = try XCTUnwrap(pad.history.first)
        XCTAssertEqual(arrived.id, "7b")
        XCTAssertEqual(arrived.messages.last?.actions, [action])
        XCTAssertEqual(arrived.messages.last?.cardCode, first.messages.last?.cardCode)

        // The other app adds something this version does not know, and this device then goes on with it.
        var fields = cloud
        var chat = fields["chats"]!.items[0].fields
        chat["pinned"] = .bool(true)
        fields["chats"] = .array([.map(chat)])
        server["users/user1"] = fields
        pad.history[0].messages.append(ChatMessage("And gold?", isFromUser: true))
        pad.history[0].date += 60
        try await pad.sync()
        XCTAssertEqual(cloud["chats"]?.items.first?["pinned"], .bool(true))
        XCTAssertEqual(cloud["chats"]?.items.first?["messages"]?.items.count, 3)
    }

    func testADeletedConversationStaysDeletedUnlessItGoesOn() async throws {
        let phone = Device(server), pad = Device(server)
        phone.history = [conversation("a", asked: "What is iron?")]
        try await phone.sync()
        try await pad.sync()
        phone.history = []
        phone.memory.deleteChat("a")
        try await phone.sync()
        XCTAssertEqual(cloud["chats"], .array([]))
        try await pad.sync()
        try await phone.sync()
        XCTAssertTrue(phone.history.isEmpty)
        pad.history[0].date = .now.addingTimeInterval(60)
        try await pad.sync()
        try await phone.sync()
        XCTAssertEqual(phone.history.map(\.id), ["a"])
    }

    func testKeepsTheTwentyNewestConversations() async throws {
        let device = Device(server)
        device.history = (0..<25).map { conversation("\($0)", asked: "Q", at: Date(timeIntervalSince1970: Double($0))) }
        try await device.sync()
        XCTAssertEqual(cloud["chats"]?.items.count, 20)
        XCTAssertEqual(cloud["chats"]?.items.first?["id"], .string("24"))
        XCTAssertEqual(device.history.count, 25, "Those on the device stay there")
    }

    // MARK: Helpers

    private func googleProof() -> SignInProof {
        let request = GoogleSignInRequest(config: AccountServer.config, verifier: "v", state: "s")
        return .google(request, callback: URL(string: "com.googleusercontent.apps.12-ab:/oauth2redirect?state=s&code=c")!)
    }

    private func conversation(_ id: String, asked: String, at date: Date = .now) -> ChatSession {
        ChatSession(id: id, date: date, language: "en", messages: [ChatMessage(asked, isFromUser: true)])
    }

    private func expect(_ wanted: AccountError, line: UInt = #line, _ work: () async throws -> Void) async {
        do {
            try await work()
            XCTFail("Went well", line: line)
        } catch { XCTAssertEqual(error as? AccountError, wanted, line: line) }
    }
}
