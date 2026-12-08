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

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Уведомления", systemImage: "bell") {}
                }

                ToolbarSpacer(.fixed, placement: .topBarTrailing)

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Меню", systemImage: "line.3.horizontal") {}
                }
            }
        }
    }
}

#Preview {
    FeedView()
}
