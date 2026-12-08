import Foundation

/// Временные данные, пока нет бэкенда. Тестовых постов нет:
/// лента заполняется тем, что опубликовано в приложении.
enum MockData {
    static let me = User(username: "me", avatar: "Avatars/me")
    static let katrina = User(username: "Katrina_", avatar: "Avatars/katrina")
    static let marissa = User(username: "Marissaaa", avatar: "Avatars/marissa")

    static let stories: [Story] = (1...6).map { index in
        Story(user: index.isMultiple(of: 2) ? katrina : marissa,
              cover: "Stories/story\(index)",
              count: index + 4)
    }
}
