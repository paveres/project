import Foundation

/// Временные данные, пока нет бэкенда.
enum MockData {
    static let me = User(username: "me", avatar: "Avatars/me")
    static let katrina = User(username: "Katrina_", avatar: "Avatars/katrina")
    static let marissa = User(username: "Marissaaa", avatar: "Avatars/marissa")

    static let stories: [Story] = (1...6).map { index in
        Story(user: index.isMultiple(of: 2) ? katrina : marissa,
              cover: "Stories/story\(index)",
              count: index + 4)
    }

    static let posts: [Post] = [
        Post(author: katrina,
             location: "Rio De Janeiro",
             timeAgo: "2hrs",
             text: "I had so much fun at Ipanema beach today, I also met amazing people and loved the music! xo",
             media: "Media/ipanema",
             likes: 43, comments: 12, reposts: 2, isLiked: false),
        Post(author: marissa,
             location: "Rio De Janeiro",
             timeAgo: "2hrs",
             text: "Sunset walk along Copacabana. Who's coming tomorrow?",
             media: nil,
             likes: 18, comments: 4, reposts: 1, isLiked: false)
    ]
}
