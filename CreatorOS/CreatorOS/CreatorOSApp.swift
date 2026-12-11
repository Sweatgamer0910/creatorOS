//
//  CreatorOSApp.swift
//  CreatorOS
//
//  Created by Ayaan Kumar on 12/1/26.
//
//  Test build: the live CreatorOS web app (creatoros.onl) in a native iOS
//  shell. See AppConfig.swift for how it works.
//

import SwiftUI

@main
struct CreatorOSApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // CreatorOS is dark-only, so the status bar, alerts, and
                // Safari sheets follow suit.
                .preferredColorScheme(.dark)
                .tint(Theme.Palette.accent)
        }
    }
}
