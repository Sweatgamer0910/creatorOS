//
//  Motion.swift
//  CreatorOS
//
//  The motion DESIGN.md rule 8 lists, in one place: the zoom from a row
//  into its screen, and numbers that count to their new value.
//
//  "Open a video, script or idea: zoom from the tapped row (iOS 18+),
//  else push" (DESIGN.md rule 8). The row is the source, the pushed screen
//  the destination, matched by a shared id in one namespace. On iOS 17
//  and under Reduce Motion it's the normal push, untouched.
//
//      @Namespace private var zoom
//      row.zoomSource(id: script.id, in: zoom)
//      .navigationDestination(for: …) { ScriptEditorView(…).zoomDestination(id: script.id, in: zoom) }
//
//  A source deep inside child views can read the namespace from the
//  environment instead: set `.zoomNamespace(zoom)` on the screen.
//

import SwiftUI

extension EnvironmentValues {
    /// The screen's zoom namespace, for sources in its child views.
    @Entry var zoomNamespace: Namespace.ID?
}

extension View {
    /// Shares `namespace` with the zoom sources inside this view.
    func zoomNamespace(_ namespace: Namespace.ID) -> some View {
        environment(\.zoomNamespace, namespace)
    }

    /// The row a screen zooms out of. `namespace` defaults to the one set
    /// with `zoomNamespace(_:)`.
    func zoomSource(id: some Hashable, in namespace: Namespace.ID? = nil) -> some View {
        modifier(ZoomSource(id: AnyHashable(id), namespace: namespace))
    }

    /// The pushed screen that zooms in from its source row.
    func zoomDestination(id: some Hashable, in namespace: Namespace.ID) -> some View {
        modifier(ZoomDestination(id: AnyHashable(id), namespace: namespace))
    }
}

private struct ZoomSource: ViewModifier {
    let id: AnyHashable
    let namespace: Namespace.ID?
    @Environment(\.zoomNamespace) private var shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if #available(iOS 18, *), !reduceMotion, let namespace = namespace ?? shared {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

private struct ZoomDestination: ViewModifier {
    let id: AnyHashable
    let namespace: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if #available(iOS 18, *), !reduceMotion {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}

// MARK: - Numbers

extension View {
    /// "A number refreshes: `.contentTransition(.numericText())`". The
    /// digits roll to `value` when it changes in place; under Reduce Motion
    /// they cross-fade. No haptic.
    func numericChange(_ value: Double) -> some View {
        modifier(NumericChange(value: value))
    }
}

private struct NumericChange: ViewModifier {
    let value: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .opacity : .numericText(value: value))
            .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: value)
    }
}
