import SwiftUI

/// Экран поста: сам пост, комментарии, поле «Написать комментарий» внизу.
struct PostDetailView: View {
    let postID: Int

    @Environment(FeedStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var comments: [Comment] = []
    @State private var isLoading = true
    @State private var draft = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @FocusState private var isInputFocused: Bool

    private let api = APIClient.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let post = store.posts[postID] {
                    PostRow(post: post, isDetail: true)
                } else if isLoading {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                }

                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 1)
                    .padding(.horizontal, Theme.screenPadding)

                if comments.isEmpty && !isLoading {
                    Text("Пока нет комментариев. Будь первым!")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                } else {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach($comments) { $comment in
                            CommentRow(comment: $comment) {
                                await delete(comment)
                            }
                        }
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { inputBar }
        .navigationTitle("Пост")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: store.posts[postID] == nil) { _, isGone in
            if isGone && !isLoading { dismiss() }
        }
        .alert("Ошибка", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Написать комментарий…", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($isInputFocused)
                .padding(.vertical, 12)

            Button {
                Task { await send() }
            } label: {
                Group {
                    if isSending {
                        ProgressView()
                    } else {
                        Image("Icons/send")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 22, height: 22)
                    }
                }
                .frame(width: 32, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
            .accessibilityLabel("Отправить")
        }
        .padding(.horizontal, 18)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func load() async {
        isLoading = true
        await store.reload(postID)
        if let list: [Comment] = try? await api.get("posts/\(postID)/comments") {
            comments = list
        }
        isLoading = false
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        struct Body: Encodable { let text: String }
        isSending = true
        defer { isSending = false }
        do {
            let comment: Comment = try await api.json("POST", "posts/\(postID)/comments", body: Body(text: text))
            withAnimation(.snappy) { comments.append(comment) }
            store.changeCommentCount(postID, by: 1)
            draft = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ comment: Comment) async {
        do {
            let _: OK = try await api.call("DELETE", "comments/\(comment.id)")
            withAnimation(.snappy) { comments.removeAll { $0.id == comment.id } }
            store.changeCommentCount(postID, by: -1)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct CommentRow: View {
    @Binding var comment: Comment
    let onDelete: () async -> Void

    @State private var confirmDelete = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            NavigationLink(value: Route.profile(comment.author.username)) {
                UserAvatar(author: comment.author, size: 32)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(comment.author.displayName)
                        .font(.system(size: 15, weight: .semibold))
                    Text(comment.createdAt, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(comment.text)
                    .font(.system(size: 15))
                    .textSelection(.enabled)
            }

            Spacer(minLength: 8)

            Button {
                Task { await toggleLike() }
            } label: {
                VStack(spacing: 2) {
                    LikeIcon(isLiked: comment.liked, size: 16)
                    if comment.likes > 0 {
                        Text("\(comment.likes)")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(comment.liked ? Theme.like : Theme.actionTint)
                            .contentTransition(.numericText())
                    }
                }
                .frame(minWidth: 28)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: comment.liked)
        }
        .padding(.horizontal, Theme.screenPadding)
        .contextMenu {
            Button {
                UIPasteboard.general.string = comment.text
            } label: {
                Label("Копировать", systemImage: "doc.on.doc")
            }
            if comment.canDelete {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Удалить", systemImage: "trash")
                }
            }
        }
        .confirmationDialog("Удалить комментарий?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                Task { await onDelete() }
            }
        }
    }

    private func toggleLike() async {
        let liked = !comment.liked
        withAnimation(.snappy) {
            comment.liked = liked
            comment.likes += liked ? 1 : -1
        }
        do {
            let fresh: Comment = try await APIClient.shared.call(liked ? "POST" : "DELETE", "comments/\(comment.id)/like")
            comment = fresh
        } catch {
            comment.liked = !liked
            comment.likes -= liked ? 1 : -1
        }
    }
}
