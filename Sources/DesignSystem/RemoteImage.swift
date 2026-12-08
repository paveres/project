import SwiftUI
import UIKit

/// Картинки с сервера с кэшем в памяти (на диске кэширует сам URLSession).
@MainActor
final class ImageLoader {
    static let shared = ImageLoader()
    private let cache = NSCache<NSURL, UIImage>()

    func cached(_ url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func load(_ url: URL) async -> UIImage? {
        if let image = cached(url) { return image }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data) else { return nil }
        let prepared = await image.byPreparingForDisplay() ?? image
        cache.setObject(prepared, forKey: url as NSURL)
        return prepared
    }
}

struct RemoteImage: View {
    let url: URL?
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                Rectangle().fill(Color(uiColor: .tertiarySystemFill))
            }
        }
        .task(id: url) {
            guard let url else { image = nil; return }
            if let cached = ImageLoader.shared.cached(url) {
                image = cached
                return
            }
            let loaded = await ImageLoader.shared.load(url)
            withAnimation(.easeOut(duration: 0.25)) { image = loaded }
        }
    }
}

/// Аватар пользователя с сервера; без фото — первая буква имени.
struct UserAvatar: View {
    let author: Author?
    var size: CGFloat = Theme.avatarPost

    var body: some View {
        Group {
            if let url = author?.avatarUrl {
                RemoteImage(url: url)
            } else {
                ZStack {
                    Circle().fill(Color(uiColor: .tertiarySystemFill))
                    Text(String((author?.displayName ?? "?").prefix(1)).uppercased())
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}
