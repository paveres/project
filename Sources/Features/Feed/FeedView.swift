import SwiftUI

struct FeedView: View {
    @Environment(FeedStore.self) private var store
    @State private var openedMedia: MediaItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.postSpacing) {
                    StoriesRow(stories: MockData.stories)

                    if store.posts.isEmpty {
                        EmptyFeed()
                    } else {
                        ForEach(Bindable(store).posts) { $post in
                            PostRow(post: $post) { openedMedia = $0 }
                        }
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            // Без серой размытой полосы под шапкой.
            .scrollEdgeEffectHidden(true, for: .top)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        // TODO: профиль
                    } label: {
                        AvatarView(image: MockData.me.avatar, size: Theme.avatarSmall)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Профиль")
                }
                .sharedBackgroundVisibility(.hidden)

                // Кнопки без стеклянного круга вокруг: системный фон скрыт,
                // остаётся только иконка и системная реакция на нажатие.
                ToolbarItem(placement: .topBarTrailing) {
                    HeaderButton(icon: "Icons/bell", title: "Уведомления") {}
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .topBarTrailing) {
                    HeaderButton(icon: "Icons/menu", title: "Меню") {}
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .fullScreenCover(item: $openedMedia) { item in
                MediaViewer(item: item)
            }
        }
    }
}

private struct EmptyFeed: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("Пока нет постов")
                .font(.headline)
            Text("Нажми ＋ внизу, чтобы опубликовать первый")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

private struct HeaderButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .foregroundStyle(Color.primary.opacity(0.85))
        }
        .accessibilityLabel(title)
    }
}

#Preview {
    FeedView()
        .environment(FeedStore())
}
