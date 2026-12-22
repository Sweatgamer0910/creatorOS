//
//  AppTab.swift
//  CreatorOS
//
//  The app's five native tabs. ContentView maps each to its screen.
//  Raw values are stable: reminders and links store them, so a renamed
//  tab keeps its old raw value (Growth is still `coach`).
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
        case .coach: "Growth"
        }
    }

    /// SF Symbol for the tab bar.
    var systemImage: String {
        switch self {
        case .home: "house"
        case .ideas: "lightbulb"
        case .scripts: "doc.text"
        case .pipeline: "rectangle.split.3x1"
        case .coach: "chart.line.uptrend.xyaxis"
        }
    }
}
