import Foundation
import Observation

/// Все посты, которые приложение уже видело, по id. Лента, профиль и экран поста
/// берут данные отсюда, поэтому лайк или удаление сразу видны везде.
@MainActor
@Observable
final class FeedStore {
    var posts: [Int: Post] = [:]
    var feedIDs: [Int] = []
    var hasLoaded = false
    var isLoadingMore = false
    var reachedEnd = false
    var error: String?

    private let api = APIClient.shared
    private let pageSize = 20

    @discardableResult
    func remember(_ list: [Post]) -> [Int] {
        for post in list { posts[post.id] = post }
        return list.map(\.id)
    }

    // MARK: - Лента

    func refresh() async {
        do {
            let list: [Post] = try await api.get("feed")
            feedIDs = remember(list)
            reachedEnd = list.count < pageSize
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        hasLoaded = true
    }

    func loadMore() async {
        guard !isLoadingMore, !reachedEnd, let last = feedIDs.last else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        if let list: [Post] = try? await api.get("feed", query: [URLQueryItem(name: "before", value: "\(last)")]) {
            feedIDs += remember(list)
            reachedEnd = list.count < pageSize
        }
    }

    func reload(_ id: Int) async {
        do {
            let post: Post = try await api.get("posts/\(id)")
            posts[id] = post
        } catch APIError.server {
            forget(id)
        } catch {}
    }

    func reset() {
        posts = [:]
        feedIDs = []
        hasLoaded = false
        reachedEnd = false
        error = nil
    }

    // MARK: - Действия

    func toggleLike(_ id: Int) async {
        guard var post = posts[id] else { return }
        let liked = !post.liked
        post.liked = liked
        post.likes += liked ? 1 : -1
        posts[id] = post
        do {
            let fresh: Post = try await api.call(liked ? "POST" : "DELETE", "posts/\(id)/like")
            posts[id] = fresh
        } catch {
            post.liked = !liked
            post.likes -= liked ? 1 : -1
            posts[id] = post
        }
    }

    func delete(_ id: Int) async throws {
        let _: OK = try await api.call("DELETE", "posts/\(id)")
        forget(id)
    }

    func changeCommentCount(_ id: Int, by delta: Int) {
        posts[id]?.comments += delta
    }

    func publish(text: NSAttributedString, media: [MediaItem]) async throws {
        let (plain, spans) = RichTextCoding.encode(text)
        var form = MultipartForm()
        form.add("text", plain)
        form.add("spans", String(decoding: try JSONEncoder().encode(spans), as: UTF8.self))

        var sizes: [[Int]] = []
        for (index, item) in media.enumerated() {
            switch item.kind {
            case .photo(let image):
                form.add("media", filename: "\(index).jpg", mime: "image/jpeg",
                         data: image.resizedJPEG(maxSide: 2560, quality: 0.85))
            case .video(let url):
                let ext = url.pathExtension.isEmpty ? "mov" : url.pathExtension.lowercased()
                let mime = ext == "mp4" || ext == "m4v" ? "video/mp4" : "video/quicktime"
                form.add("media", filename: "\(index).\(ext)", mime: mime, file: url)
            }
            form.add("thumbs", filename: "thumb\(index).jpg", mime: "image/jpeg",
                     data: item.preview.resizedJPEG(maxSide: 900, quality: 0.8))
            sizes.append(item.preview.pixelSize)
        }
        form.add("sizes", String(decoding: try JSONEncoder().encode(sizes), as: UTF8.self))

        let post: Post = try await api.upload("POST", "posts", form: form)
        posts[post.id] = post
        feedIDs.insert(post.id, at: 0)
    }

    private func forget(_ id: Int) {
        posts[id] = nil
        feedIDs.removeAll { $0 == id }
    }
}
