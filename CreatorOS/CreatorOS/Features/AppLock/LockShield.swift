//
//  LockShield.swift
//  CreatorOS
//
//  Puts the lock screen in its own window above the app. A view inside
//  ContentView isn't enough: sheets (Settings), web alerts and Safari
//  sheets are presented above it and would stay visible and tappable.
//

import SwiftUI
import UIKit

/// Add as a background of the root view. Once it's in a window, it
/// installs the shield window in the same scene.
struct LockShieldInstaller: UIViewRepresentable {
    let lock: AppLock

    func makeUIView(context: Context) -> InstallerView {
        InstallerView(lock: lock)
    }

    func updateUIView(_ uiView: InstallerView, context: Context) {}

    final class InstallerView: UIView {
        private let lock: AppLock
        private var shieldWindow: ShieldWindow?

        init(lock: AppLock) {
            self.lock = lock
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard shieldWindow == nil, let scene = window?.windowScene else { return }

            let shield = ShieldWindow(windowScene: scene)
            shield.isShielding = { [weak lock] in lock?.isShieldVisible ?? false }
            let host = UIHostingController(rootView: LockShieldRoot(lock: lock))
            host.view.backgroundColor = .clear
            shield.rootViewController = host
            shield.windowLevel = .alert + 1
            shield.overrideUserInterfaceStyle = .dark
            shield.backgroundColor = .clear
            shield.isHidden = false
            shieldWindow = shield
        }
    }
}

/// Transparent and untouchable unless the shield is up, so the app below
/// works normally.
final class ShieldWindow: UIWindow {
    var isShielding: () -> Bool = { false }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        isShielding() ? super.hitTest(point, with: event) : nil
    }
}

/// The shield window's content: nothing, the background cover, or the
/// lock screen.
struct LockShieldRoot: View {
    let lock: AppLock

    @State private var method = AppLock.currentMethod()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if lock.isShieldVisible {
                LockScreenView(
                    showsUnlock: lock.isLocked,
                    methodName: method.name,
                    methodSystemImage: method.systemImage,
                    isAuthenticating: lock.isAuthenticating,
                    failureMessage: lock.failureMessage,
                    onUnlock: { Task { await lock.unlock() } }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.04)))
            }
        }
        // Cover instantly (the app switcher snapshot must never catch the
        // app half-hidden); settle away when unlocked.
        .animation(
            lock.isShieldVisible ? nil : Theme.Motion.standard(reduceMotion: reduceMotion),
            value: lock.isShieldVisible
        )
        .onChange(of: lock.isLocked) {
            method = AppLock.currentMethod()
        }
    }
}
