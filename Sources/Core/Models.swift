import UIKit

struct User: Identifiable, Hashable {
    let id = UUID()
    let username: String
    let avatar: String
}

struct Story: Identifiable, Hashable {
    let id = UUID()
    let user: User
    let cover: String
    let count: Int
}

/// Фото или видео во вложении поста.
struct MediaItem: Identifiable {
    enum Kind {
        case photo(UIImage)
        case video(URL)
    }

    let id = UUID()
    let kind: Kind
    /// Картинка для превью: само фото или первый кадр видео.
    let preview: UIImage

    var isVideo: Bool {
        if case .video = kind { return true }
        return false
    }
}

struct Post: Identifiable {
    let id = UUID()
    let author: User
    let createdAt: Date
    var location: String? = nil
    /// Текст с форматированием: жирный, курсив, формулы и т.д.
    let text: NSAttributedString
    let media: [MediaItem]
    var likes = 0
    var comments = 0
    var reposts = 0
    var isLiked = false
}
