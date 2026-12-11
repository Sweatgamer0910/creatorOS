//
//  ShareViewController.swift
//  ShareExtension
//
//  "Save to CreatorOS" in the share sheet. Hosts the SwiftUI sheet and
//  hands the result back to the system.
//

import SwiftUI
import UIKit

final class ShareViewController: UIViewController {
    private let model = SaveIdeaModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark

        let sheet = SaveIdeaView(
            model: model,
            onFinish: { [weak self] in
                self?.extensionContext?.completeRequest(returningItems: nil)
            },
            onCancel: { [weak self] in
                self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
            }
        )
        .preferredColorScheme(.dark)
        .tint(Theme.Palette.accent)

        let host = UIHostingController(rootView: sheet)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        Task { await model.load(from: items) }
    }
}
