import Observation
import SwiftUI

/// Какое фото или видео открыто на весь экран (один просмотрщик на всё приложение).
@MainActor
@Observable
final class MediaPresenter {
    var item: RemoteMedia?
}

extension View {
    /// Переходы в профиль и на экран поста — одинаковые во всех вкладках.
    func appDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .profile(let username):
                ProfileView(username: username)
            case .post(let id):
                PostDetailView(postID: id)
            }
        }
    }
}
