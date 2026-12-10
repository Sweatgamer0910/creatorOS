//
//  CreatorWebView.swift
//  CreatorOS
//
//  Puts the shell's WKWebView into the SwiftUI view hierarchy. All the
//  behavior lives in WebShell; this is only the bridge.
//

import SwiftUI
import UIKit
import WebKit

struct CreatorWebView: UIViewRepresentable {
    let shell: WebShell

    func makeUIView(context: Context) -> WKWebView {
        shell.webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}
}
