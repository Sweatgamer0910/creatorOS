//
//  AppGroup.swift
//  CreatorOS
//
//  The App Group shared by the app, the share extension and the widget.
//  Built into all three targets.
//
//  App Groups need the paid Apple Developer Program on a real iPhone, so
//  the entitlement is only in Simulator builds for now
//  (CODE_SIGN_ENTITLEMENTS[sdk=iphonesimulator*] in each target). Without
//  it `containerURL` is nil, and each feature says so instead of failing.
//

import Foundation

nonisolated enum AppGroup {
    static let id = "group.ayaan.kumar.CreatorOS"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }
}
