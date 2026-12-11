//
//  AppLock.swift
//  CreatorOS
//
//  Optional app lock: Face ID, Touch ID or Optic ID, falling back to the
//  device passcode. The on/off setting lives in UserDefaults under
//  `AppLock.enabledKey` (the Settings screen binds it with @AppStorage).
//
//  When it's on, the app locks at launch and when it comes back from the
//  background after `relockInterval` or more. While the app is in the
//  background a shield covers it, so the app switcher snapshot never shows
//  the user's work.
//

import LocalAuthentication
import SwiftUI

@Observable
@MainActor
final class AppLock {

    static let enabledKey = "appLockEnabled"
    /// Time in the background after which the app locks again.
    static let relockInterval: TimeInterval = 60

    /// The user has to authenticate before seeing the app.
    private(set) var isLocked: Bool
    /// The app is in the background; hide it without requiring unlock yet.
    private(set) var isCovered = false
    private(set) var isAuthenticating = false
    /// Shown on the lock screen after a real failure (not a cancel).
    private(set) var failureMessage: String?

    /// Whether the shield (lock screen or background cover) is up.
    var isShieldVisible: Bool { isLocked || isCovered }

    private var backgroundedAt: Date?
    /// The lock screen prompts on its own once per lock, never in a loop
    /// (the system prompt itself makes the app inactive and active again).
    private var hasAutoPrompted = false
    private let defaults: UserDefaults

    private var isEnabled: Bool { defaults.bool(forKey: Self.enabledKey) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isLocked = defaults.bool(forKey: Self.enabledKey)
    }

    // MARK: Scene phase

    func sceneDidEnterBackground() {
        guard isEnabled else { return }
        backgroundedAt = .now
        isCovered = true
    }

    func sceneDidBecomeActive() {
        if let backgroundedAt {
            self.backgroundedAt = nil
            if isEnabled, Date.now.timeIntervalSince(backgroundedAt) >= Self.relockInterval {
                isLocked = true
                hasAutoPrompted = false
                failureMessage = nil
            }
        }
        isCovered = false

        if isLocked, !hasAutoPrompted {
            hasAutoPrompted = true
            Task { await unlock() }
        }
    }

    // MARK: Unlocking

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        switch await Self.authenticate(reason: "Unlock CreatorOS") {
        case .success:
            failureMessage = nil
            isLocked = false
            Haptics.success()
        case .cancelled:
            break
        case .failed(let message):
            failureMessage = message
            Haptics.error()
        case .unavailable:
            // The passcode was removed from the device, so there's nothing
            // to check against. Turn the lock off rather than lock the user
            // out of their own app.
            defaults.set(false, forKey: Self.enabledKey)
            failureMessage = nil
            isLocked = false
        }
    }

    // MARK: LocalAuthentication

    enum AuthResult: Equatable {
        case success
        case cancelled
        case failed(String)
        /// No passcode is set, so the device can't authenticate anyone.
        case unavailable
    }

    /// Biometrics, with the device passcode as the fallback.
    static func authenticate(reason: String) async -> AuthResult {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return .unavailable
        }
        do {
            try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return .success
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .appCancel, .systemCancel:
                return .cancelled
            case .passcodeNotSet:
                return .unavailable
            default:
                return .failed("Couldn't confirm it's you. Try again.")
            }
        } catch {
            return .failed("Couldn't confirm it's you. Try again.")
        }
    }

    /// How this device unlocks, for labels and icons.
    struct Method {
        let name: String
        let systemImage: String
        let isAvailable: Bool
    }

    static func currentMethod() -> Method {
        let context = LAContext()
        let isAvailable = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        // biometryType is only filled in after a canEvaluatePolicy call.
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return Method(name: "Face ID", systemImage: "faceid", isAvailable: isAvailable)
        case .touchID: return Method(name: "Touch ID", systemImage: "touchid", isAvailable: isAvailable)
        case .opticID: return Method(name: "Optic ID", systemImage: "opticid", isAvailable: isAvailable)
        default: return Method(name: "Passcode", systemImage: "lock", isAvailable: isAvailable)
        }
    }
}
