import UIKit

// MARK: - С сервера

struct Author: Codable, Hashable, Identifiable {
    let id: Int
    let username: String
    let name: String
    let bio: String
    let avatarUrl: URL?

    var displayName: String { name.isEmpty ? username : name }
}

struct TextSpan: Codable, Hashable {
    let type: String
    let start: Int
    let length: Int
    var latex: String? = nil
}

struct RemoteMedia: Codable, Hashable, Identifiable {
    let type: String
    let url: URL
    let thumbUrl: URL?
    let width: Int?
    let height: Int?

    var id: URL { url }
    var isVideo: Bool { type == "video" }
    var previewURL: URL { thumbUrl ?? url }
}

struct Post: Codable, Identifiable {
    let id: Int
    let author: Author
    let createdAt: Date
    let text: String
    let spans: [TextSpan]
    let media: [RemoteMedia]
    var likes: Int
    var comments: Int
    var liked: Bool
    let isMine: Bool
}

struct Comment: Codable, Identifiable {
    let id: Int
    let postId: Int
    let author: Author
    let text: String
    let createdAt: Date
    var likes: Int
    var liked: Bool
    let canDelete: Bool
}

struct Profile: Codable {
    let user: Author
    var posts: Int
    var followers: Int
    var following: Int
    var isFollowing: Bool
    let isMe: Bool
}

struct ActivityItem: Codable, Identifiable {
    let id: String
    let type: String
    let user: Author
    let postId: Int?
    let text: String?
    let createdAt: Date
}

struct AuthResponse: Codable {
    let token: String
    let user: Author
}

struct OK: Codable {
    let ok: Bool
}

// MARK: - Локальные

/// Временные пользователи для историй, пока истории не на сервере.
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

/// Фото или видео, выбранное для нового поста (ещё не загружено).
struct MediaItem: Identifiable {
    enum Kind {
        case photo(UIImage)
        case video(URL)
    }

    let id = UUID()
    let kind: Kind
    let preview: UIImage

    var isVideo: Bool {
        if case .video = kind { return true }
        return false
    }
}

/// Куда можно перейти внутри вкладки.
enum Route: Hashable {
    case profile(String)
    case post(Int)
}
