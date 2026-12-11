//
//  AppTab.swift
//  CreatorOS
//
//  The app's five native tabs. For now each one shows its route of the
//  live site; as screens go native, a tab swaps its web page for a
//  SwiftUI view without the tab bar changing.
//

import Foundation

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home, ideas, scripts, pipeline, coach

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Home"
        case .ideas: "Ideas"
        case .scripts: "Scripts"
        case .pipeline: "Pipeline"
        case .coach: "Coach"
        }
    }

    /// SF Symbol for the tab bar.
    var systemImage: String {
        switch self {
        case .home: "house"
        case .ideas: "lightbulb"
        case .scripts: "doc.text"
        case .pipeline: "rectangle.split.3x1"
        case .coach: "sparkles"
        }
    }

    /// The site route this tab shows.
    var path: String {
        switch self {
        case .home: "dashboard"
        case .ideas: "ideas"
        case .scripts: "scripts"
        case .pipeline: "pipeline"
        case .coach: "coach"
        }
    }

    var url: URL {
        AppConfig.siteURL.appending(path: path)
    }
}
