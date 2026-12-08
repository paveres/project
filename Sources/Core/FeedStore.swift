import Foundation
import Observation

/// Посты ленты. Пока живут в памяти: после перезапуска пропадают,
/// пока не подключим сервер.
@Observable
final class FeedStore {
    var posts: [Post] = []

    func publish(text: NSAttributedString, media: [MediaItem]) {
        let post = Post(author: MockData.me, createdAt: .now, text: text, media: media)
        posts.insert(post, at: 0)
    }
}
