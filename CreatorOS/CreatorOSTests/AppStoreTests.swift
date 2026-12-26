//
//  AppStoreTests.swift
//  CreatorOSTests
//
//  App Store compliance (prompt 40): Sign in with Apple stays off until the
//  paid program is in place, its nonce is fresh and hashed, and the token
//  exchange sends what Better Auth's social route expects.
//

import Foundation
import Testing
@testable import CreatorOS

private func client(_ server: StubServer) -> AuthClient {
    let configuration = LiveCreatorAPI.defaultConfiguration()
    configuration.protocolClasses = [StubURLProtocol.self]
    return AuthClient(siteURL: URL(string: "https://\(server.host)")!, configuration: configuration)
}

@Suite("App Store: Sign in with Apple")
struct SignInWithAppleTests {

    @Test func isOffUntilThePaidProgram() {
        // Needs the paid program's capability and the server's Apple
        // provider; turned on before submission (see docs/APP_STORE.md).
        #expect(FeatureFlags.signInWithAppleBuildEnabled == false)
    }

    @Test func eachNonceIsNewAndLongEnough() {
        let first = SignInModel.makeNonce()
        let second = SignInModel.makeNonce()
        #expect(first != second)
        #expect(first.count == 64)
        let isHex = first.allSatisfy { $0.isHexDigit }
        #expect(isHex)
    }

    @Test func appleGetsTheSHA256OfTheNonce() {
        // The SHA-256 of "abc", a standard test vector.
        #expect(SignInModel.sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test func theTokenExchangeSendsProviderTokenAndRawNonce() async throws {
        let server = StubServer(["POST /api/auth/sign-in/social": .json(200, #"{"token":"t-apple","user":{"id":"u1"}}"#)])
        let token = try await client(server).signIn(appleIdentityToken: "apple-jwt", nonce: "raw-nonce")
        #expect(token == "t-apple")
        let body = try #require(server.requests.first?.bodyObject)
        #expect(body["provider"] as? String == "apple")
        let idToken = try #require(body["idToken"] as? [String: Any])
        #expect(idToken["token"] as? String == "apple-jwt")
        #expect(idToken["nonce"] as? String == "raw-nonce")
    }

    @Test func aRejectedTokenSaysSoPlainly() async {
        let server = StubServer(["POST /api/auth/sign-in/social": .json(401, #"{"code":"INVALID_TOKEN"}"#)])
        await #expect(throws: AuthError.appleFailed) {
            _ = try await client(server).signIn(appleIdentityToken: "bad", nonce: "n")
        }
    }
}
