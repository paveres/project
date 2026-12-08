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
                    LikeIcon(isLiked: post.isLiked)
                    Text("\(post.likes)")
                        .contentTransition(.numericText())
                        .foregroundStyle(post.isLiked ? Theme.like : Theme.actionTint)
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: post.isLiked)
            .animation(.snappy, value: post.likes)

            Button {
                // TODO: комментарии
            } label: {
                HStack(spacing: 5) {
                    ActionIcon(name: "Icons/comment")
                    Text("\(post.comments)")
                }
            }

            Spacer()

            Button {
                // TODO: репост
            } label: {
                HStack(spacing: 5) {
                    ActionIcon(name: "Icons/share")
                    Text("\(post.reposts)")
                }
            }
        }
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(Theme.actionTint)
        .buttonStyle(.plain)
        .padding(.top, 2)
    }
}

private struct ActionIcon: View {
    let name: String

    var body: some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: Theme.actionIcon, height: Theme.actionIcon)
    }
}

/// Сердце: по умолчанию контур. При лайке красная заливка плавно
/// поднимается снизу вверх, сердце слегка «подпрыгивает».
/// При снятии лайка заливка так же плавно уходит вниз.
private struct LikeIcon: View {
    let isLiked: Bool

    var body: some View {
        let size = Theme.actionIcon

        ZStack {
            Image("Icons/heart")
                .resizable()
                .scaledToFit()
                .foregroundStyle(isLiked ? Theme.like : Theme.actionTint)

            Image("Icons/heart-fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(Theme.like)
                .mask(alignment: .bottom) {
                    Rectangle()
                        .frame(height: isLiked ? size : 0)
                }
        }
        .frame(width: size, height: size)
        .animation(.easeInOut(duration: 0.45), value: isLiked)
        .keyframeAnimator(initialValue: 1.0, trigger: isLiked) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(isLiked ? 1.22 : 0.9, duration: 0.18)
                SpringKeyframe(1.0, duration: 0.3)
            }
        }
    }
}
