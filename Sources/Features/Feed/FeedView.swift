import SwiftUI

struct FeedView: View {
    @State private var posts = MockData.posts

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.postSpacing) {
                    StoriesRow(stories: MockData.stories)

                    ForEach($posts) { $post in
                        PostRow(post: $post)
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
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
        }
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
}
