import SwiftUI

/// Пост в ленте, в профиле и наверху экрана комментариев.
struct PostRow: View {
    let post: Post
    /// На экране поста текст можно выделять, а нажатие на пост никуда не ведёт.
    var isDetail = false

    @Environment(FeedStore.self) private var store
    @Environment(MediaPresenter.self) private var presenter
    @State private var confirmDelete = false
    @State private var deleteError: String?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NavigationLink(value: Route.profile(post.author.username)) {
                UserAvatar(author: post.author, size: Theme.avatarPost)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 10) {
                header

                if post.text.contains(where: { !$0.isWhitespace }) {
                    if isDetail {
                        RichTextView(text: RichTextCoding.attributed(for: post), isSelectable: true)
                    } else {
                        NavigationLink(value: Route.post(post.id)) {
                            RichTextView(text: RichTextCoding.attributed(for: post), isSelectable: false)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !post.media.isEmpty {
                    MediaGallery(items: post.media) { presenter.item = $0 }
                }

                actions
            }
        }
        .padding(.horizontal, Theme.screenPadding)
        .confirmationDialog("Удалить пост?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                Task {
                    do { try await store.delete(post.id) }
                    catch { deleteError = error.localizedDescription }
                }
            }
        } message: {
            Text("Пост, фото и комментарии удалятся навсегда.")
        }
        .alert("Не получилось удалить", isPresented: Binding(
            get: { deleteError != nil }, set: { if !$0 { deleteError = nil } }
        )) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            NavigationLink(value: Route.profile(post.author.username)) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.author.displayName)
                        .font(.system(size: 17, weight: .semibold))
                    Text("@\(post.author.username)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Text(post.createdAt, format: .relative(presentation: .named))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if post.isMine {
                Menu {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Удалить пост", systemImage: "trash")
                    }
                } label: {
                    Image("Icons/more")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 22)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Ещё")
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 20) {
            Button {
                Task { await store.toggleLike(post.id) }
            } label: {
                HStack(spacing: 5) {
                    LikeIcon(isLiked: post.liked)
                    Text("\(post.likes)")
                        .contentTransition(.numericText())
                        .foregroundStyle(post.liked ? Theme.like : Theme.actionTint)
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: post.liked)
            .animation(.snappy, value: post.likes)

            NavigationLink(value: Route.post(post.id)) {
                HStack(spacing: 5) {
                    ActionIcon(name: "Icons/comment")
                    Text("\(post.comments)")
                        .contentTransition(.numericText())
                }
            }
            .disabled(isDetail)

            Spacer()

            ShareLink(item: shareText) {
                ActionIcon(name: "Icons/share")
            }
        }
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(Theme.actionTint)
        .buttonStyle(.plain)
        .padding(.top, 2)
    }

    private var shareText: String {
        var parts = ["@\(post.author.username)"]
        if !post.text.isEmpty { parts.append(post.text.replacingOccurrences(of: "\u{FFFC}", with: "[формула]")) }
        parts += post.media.map(\.url.absoluteString)
        return parts.joined(separator: "\n")
    }
}

struct ActionIcon: View {
    let name: String
    var size: CGFloat = Theme.actionIcon

    var body: some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

/// Сердце: по умолчанию контур. При лайке красная заливка плавно
/// поднимается снизу вверх, сердце слегка «подпрыгивает».
/// При снятии лайка заливка так же плавно уходит вниз.
struct LikeIcon: View {
    let isLiked: Bool
    var size: CGFloat = Theme.actionIcon

    var body: some View {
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
    let items: [RemoteMedia]
    let onOpen: (RemoteMedia) -> Void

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

    private func tile(_ item: RemoteMedia) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.mediaRadius, style: .continuous)
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Theme.mediaHeight)
            .overlay { RemoteImage(url: item.previewURL) }
            .overlay {
                if item.isVideo { VideoBadge() }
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
