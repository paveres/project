import Foundation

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

struct Post: Identifiable, Hashable {
    let id = UUID()
    let author: User
    let location: String?
    let timeAgo: String
    let text: String
    let media: String?
    var likes: Int
    let comments: Int
    let reposts: Int
    var isLiked: Bool
}
