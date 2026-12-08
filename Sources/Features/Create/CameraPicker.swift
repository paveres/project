import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Системная камера: снять фото или видео прямо в пост.
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (MediaItem?) -> Void

    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.image.identifier, UTType.movie.identifier]
        picker.videoQuality = .typeHigh
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (MediaItem?) -> Void

        init(onFinish: @escaping (MediaItem?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onFinish(MediaItem(kind: .photo(image), preview: image))
            } else if let url = info[.mediaURL] as? URL {
                let destination = MediaLoader.temporaryURL(extension: url.pathExtension)
                try? FileManager.default.copyItem(at: url, to: destination)
                let onFinish = onFinish
                Task { onFinish(await MediaLoader.video(at: destination)) }
            } else {
                onFinish(nil)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
