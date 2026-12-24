//
//  TextUndo.swift
//  CreatorOS
//
//  Undo and Redo for whatever text has the cursor, through that text
//  view's own undo manager: the same one ⌘Z and shake-to-undo use.
//  SwiftUI's environment undo manager isn't the one text edits go into.
//

import UIKit

@MainActor
enum TextUndo {
    static func undo() {
        guard let manager = undoManager, manager.canUndo else { return }
        manager.undo()
    }

    static func redo() {
        guard let manager = undoManager, manager.canRedo else { return }
        manager.redo()
    }

    private static var undoManager: UndoManager? {
        FirstResponder.current?.undoManager
    }
}

/// Finds the first responder by sending it an action that records itself.
@MainActor
private enum FirstResponder {
    static weak var found: UIResponder?

    static var current: UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(UIResponder.creatorOSReportFirstResponder), to: nil, from: nil, for: nil)
        return found
    }
}

extension UIResponder {
    @objc fileprivate func creatorOSReportFirstResponder() {
        FirstResponder.found = self
    }
}
