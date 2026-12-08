import SwiftUI

struct PostRow: View {
    @Binding var post: Post
    var onOpenMedia: (MediaItem) -> Void = { _ in }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(image: post.author.avatar, size: Theme.avatarPost)

            VStack(alignment: .leading, spacing: 10) {
                header

                if post.text.length > 0 {
                    RichTextView(text: post.text)
                }

                if !post.media.isEmpty {
                    MediaGallery(items: post.media, onOpen: onOpenMedia)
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
            Text(post.createdAt, format: .relative(presentation: .named))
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

/// Одно вложение — на всю ширину, несколько — лентой вбок.
private struct MediaGallery: View {
    let items: [MediaItem]
    let onOpen: (MediaItem) -> Void

    var body: some View {
        if items.count == 1, let item = items.first {
            tile(item)
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(items) { item in
                        tile(item).frame(width: 220)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func tile(_ item: MediaItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.mediaRadius, style: .continuous)
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Theme.mediaHeight)
            .overlay {
                Image(uiImage: item.preview)
                    .resizable()
                    .scaledToFill()
            }
            .overlay {
                if item.isVideo {
                    VideoBadge()
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .onTapGesture { onOpen(item) }
    }
}

struct VideoBadge: View {
    var size: CGFloat = 22

    var body: some View {
        Image("Icons/play")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .offset(x: size * 0.08)
            .foregroundStyle(.white)
            .padding(size * 0.7)
            .background(.black.opacity(0.35), in: Circle())
    }
}
