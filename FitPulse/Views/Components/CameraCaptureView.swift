//
//  CameraCaptureView.swift
//  WorkoutTracker
//
//  A thin UIImagePickerController wrapper for snapping a photo with the
//  device camera (PhotosPicker only covers the existing library). Used by
//  the meal-photo nutrition scanner.
//
//  Requires `NSCameraUsageDescription` in the target's Info settings (see
//  SETUP.md) before this will work on device; on the simulator, or if that
//  key is missing, `UIImagePickerController.isSourceTypeAvailable(.camera)`
//  simply reports false and callers should fall back to the photo library.
//

import SwiftUI
import UIKit

struct CameraCaptureView: UIViewControllerRepresentable {
    var onCapture: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    /// True only if the target's Info settings actually declare
    /// `NSCameraUsageDescription`. Presenting a `UIImagePickerController`
    /// with `sourceType = .camera` without that key is a hard, uncatchable
    /// crash the moment iOS tries to show the permission prompt — the same
    /// failure mode HealthKit has (see HealthKitManager). Callers MUST check
    /// this before presenting `CameraCaptureView`, since by the time this
    /// view's `makeUIViewController` runs, it's already too late.
    static var isConfigured: Bool {
        let value = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String
        return value?.isEmpty == false
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraCaptureView
        init(_ parent: CameraCaptureView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.7) {
                parent.onCapture(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
