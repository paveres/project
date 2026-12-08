import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Видео из галереи: копируется во временную папку приложения.
struct Movie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let destination = MediaLoader.temporaryURL(extension: received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: destination)
            return Movie(url: destination)
        }
    }
}

enum MediaLoader {
    static func load(_ item: PhotosPickerItem) async -> MediaItem? {
        let isVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
        if isVideo {
            guard let movie = try? await item.loadTransferable(type: Movie.self) else { return nil }
            return await video(at: movie.url)
        }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return nil }
        return MediaItem(kind: .photo(image), preview: image)
    }

    static func video(at url: URL) async -> MediaItem {
        MediaItem(kind: .video(url), preview: await thumbnail(for: url))
    }

    static func thumbnail(for url: URL) async -> UIImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        if let frame = try? await generator.image(at: .zero) {
            return UIImage(cgImage: frame.image)
        }
        return UIImage()
    }

    static func temporaryURL(extension ext: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext.isEmpty ? "mov" : ext)
    }
}
