import AtomicCore
import AuthenticationServices
import SwiftUI

/// Google's, Microsoft's and Apple's own windows, which ask the user who they are.
@MainActor
struct SignInWindows {
    let web: WebAuthenticationSession
    let apple: AuthorizationController

    func google(_ request: GoogleSignInRequest) async throws -> SignInProof {
        .google(request, callback: try await answer(at: request.url, request.callbackScheme))
    }

    func microsoft(_ request: MicrosoftSignInRequest) async throws -> SignInProof {
        .microsoft(request, callback: try await answer(at: request.url, request.callbackScheme))
    }

    private func answer(at url: URL?, _ scheme: String) async throws -> URL {
        guard let url else { throw AccountError.refused("no address") }
        do {
            return try await web.authenticate(using: url, callbackURLScheme: scheme)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            throw AccountError.cancelled
        }
    }

    func apple() async throws -> SignInProof {
        let nonce = Nonce()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.nonce = nonce.hash
        do {
            guard case .appleID(let credential) = try await apple.performRequest(request) else { throw AccountError.cancelled }
            return try Self.proof(credential, nonce)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            throw AccountError.cancelled
        }
    }

    /// What Apple's own button gives.
    static func proof(_ result: Result<ASAuthorization, Error>, _ nonce: Nonce) throws -> SignInProof {
        do {
            guard let credential = try result.get().credential as? ASAuthorizationAppleIDCredential else { throw AccountError.cancelled }
            return try proof(credential, nonce)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            throw AccountError.cancelled
        }
    }

    private static func proof(_ credential: ASAuthorizationAppleIDCredential, _ nonce: Nonce) throws -> SignInProof {
        func text(_ data: Data?) -> String? { data.flatMap { String(data: $0, encoding: .utf8) } }
        guard let token = text(credential.identityToken) else { throw AccountError.refused("no token") }
        return .apple(token: token, nonce: nonce, name: credential.fullName, code: text(credential.authorizationCode))
    }
}

/// The three ways to sign in, one as easy to choose as the other.
struct SignInButtons: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.webAuthenticationSession) private var web
    @Environment(\.authorizationController) private var authorization
    @Environment(\.colorScheme) private var scheme
    @State private var nonce = Nonce()

    private var isDark: Bool { scheme == .dark }

    var body: some View {
        VStack(spacing: 10) {
            SignInWithAppleButton(.signIn) { request in
                nonce = Nonce()
                request.requestedScopes = [.fullName, .email]
                request.nonce = nonce.hash
            } onCompletion: { result in
                let nonce = nonce
                Task { await account.signIn { try SignInWindows.proof(result, nonce) } }
            }
            .signInWithAppleButtonStyle(isDark ? .white : .black)
            // The button keeps the colours it was made with.
            .id(isDark)
            .frame(height: 44)
            button(L("ios_sign_in_google")) {
                guard let request = account.googleRequest() else { return }
                let windows = SignInWindows(web: web, apple: authorization)
                Task { await account.signIn { try await windows.google(request) } }
            }
            button(L("ios_sign_in_microsoft")) {
                guard let request = account.microsoftRequest() else { return }
                let windows = SignInWindows(web: web, apple: authorization)
                Task { await account.signIn { try await windows.microsoft(request) } }
            }
        }
        .frame(maxWidth: 340)
        .disabled(account.work != nil)
    }

    /// Looks like Apple's.
    private func button(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(isDark ? Color.black : Color.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isDark ? Color.white : Color.black, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
