import SwiftUI

struct PostRow: View {
    @Binding var post: Post

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(image: post.author.avatar, size: Theme.avatarPost)

            VStack(alignment: .leading, spacing: 10) {
                header

                Text(post.text)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.primary.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)

                if let media = post.media {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.mediaHeight)
                        .overlay {
                            Image(media)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipShape(RoundedRectangle(cornerRadius: Theme.mediaRadius, style: .continuous))
                }

                actions
            }
        }
        .padding(.horizontal, Theme.screenPadding)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(post.author.username)
                    .font(.system(size: 17, weight: .semibold))
                if let location = post.location {
                    Text(location)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(post.timeAgo)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var actions: some View {
        HStack(spacing: 20) {
            Button {
                post.isLiked.toggle()
                post.likes += post.isLiked ? 1 : -1
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: post.isLiked ? "heart.fill" : "heart")
                        .symbolEffect(.bounce, value: post.isLiked)
                    Text("\(post.likes)")
                        .contentTransition(.numericText())
                }
                .foregroundStyle(post.isLiked ? Theme.like : Color.primary)
            }
            .sensoryFeedback(.impact(weight: .light), trigger: post.isLiked)
            .animation(.snappy, value: post.likes)

            Button {
                // TODO: комментарии
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "ellipsis.bubble")
                    Text("\(post.comments)")
                }
            }

            Spacer()

            Button {
                // TODO: репост
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrowshape.turn.up.right")
                    Text("\(post.reposts)")
                }
            }
        }
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .padding(.top, 2)
    }
}
