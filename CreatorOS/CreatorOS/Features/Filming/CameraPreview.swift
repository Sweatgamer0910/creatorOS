//
//  CameraPreview.swift
//  CreatorOS
//
//  The live picture, the rule-of-thirds grid over it, and hardware capture
//  buttons (volume buttons, and AirPods stem presses where the system
//  supports them) that start and stop a take.
//

import AVFoundation
import AVKit
import SwiftUI

/// The capture session's picture, filling the screen.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer?.session = session
        view.previewLayer?.videoGravity = .resizeAspectFill
        view.backgroundColor = .black
        view.isAccessibilityElement = true
        view.accessibilityLabel = "Camera preview"
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        // The app is portrait-only.
        if let connection = view.previewLayer?.connection, connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }
}

/// Rule-of-thirds lines to help frame the shot.
struct FramingGrid: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for fraction in [1.0 / 3, 2.0 / 3] {
                path.move(to: CGPoint(x: size.width * fraction, y: 0))
                path.addLine(to: CGPoint(x: size.width * fraction, y: size.height))
                path.move(to: CGPoint(x: 0, y: size.height * fraction))
                path.addLine(to: CGPoint(x: size.width, y: size.height * fraction))
            }
            context.stroke(
                path,
                with: .color(Theme.Palette.text.opacity(Theme.Filming.gridOpacity)),
                lineWidth: Theme.Filming.gridLineWidth
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Hardware capture buttons

extension View {
    /// Volume buttons (and AirPods stem presses where available) start and
    /// stop a take. iOS 18 uses SwiftUI's `onCameraCaptureEvent`; iOS 17.2
    /// uses AVKit's interaction directly. Off when filming can't respond, so
    /// the buttons keep their normal behavior.
    @ViewBuilder
    func recordsOnCaptureButtons(isEnabled: Bool, action: @escaping () -> Void) -> some View {
        if #available(iOS 18.0, *) {
            onCameraCaptureEvent(isEnabled: isEnabled) { event in
                if event.phase == .ended { action() }
            }
        } else if #available(iOS 17.2, *) {
            background(CaptureEventInteractionView(isEnabled: isEnabled, action: action))
        } else {
            self
        }
    }
}

/// iOS 17.2: attaches AVCaptureEventInteraction to a view in the hierarchy.
@available(iOS 17.2, *)
private struct CaptureEventInteractionView: UIViewRepresentable {
    let isEnabled: Bool
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        let coordinator = context.coordinator
        let interaction = AVCaptureEventInteraction { event in
            if event.phase == .ended { coordinator.action?() }
        }
        view.addInteraction(interaction)
        coordinator.interaction = interaction
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.action = action
        context.coordinator.interaction?.isEnabled = isEnabled
    }

    final class Coordinator {
        var action: (() -> Void)?
        var interaction: AVCaptureEventInteraction?
    }
}
