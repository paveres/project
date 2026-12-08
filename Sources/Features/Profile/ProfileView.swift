import SwiftUI

struct ProfileView: View {
    let username: String

    @Environment(FeedStore.self) private var store
    @Environment(Session.self) private var session
    @State private var profile: Profile?
    @State private var postIDs: [Int] = []
    @State private var errorMessage: String?
    @State private var isEditing = false
    @State private var isFollowBusy = false
    @State private var confirmLogout = false

    private let api = APIClient.shared

    private var visiblePostIDs: [Int] { postIDs.filter { store.posts[$0] != nil } }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                if let profile {
                    header(profile)
                } else if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.secondary)
                        .padding(.top, 80)
                } else {
                    ProgressView().padding(.top, 80)
                }

                LazyVStack(alignment: .leading, spacing: Theme.postSpacing) {
                    ForEach(visiblePostIDs, id: \.self) { id in
                        if let post = store.posts[id] {
                            PostRow(post: post)
                        }
                    }
                }

                if profile != nil && visiblePostIDs.isEmpty {
                    Text(profile?.isMe == true ? "Здесь будут твои посты" : "Постов пока нет")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Theme.background)
        .navigationTitle("@\(username)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if profile?.isMe == true {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            isEditing = true
                        } label: {
                            Label("Редактировать профиль", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            confirmLogout = true
                        } label: {
                            Label("Выйти", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } label: {
                        HeaderIcon(name: "Icons/more")
                    }
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $isEditing) {
            EditProfileView {
                Task { await load() }
            }
        }
        .logoutDialog(isPresented: $confirmLogout)
    }

    private func header(_ profile: Profile) -> some View {
        let user = profile.isMe ? (session.user ?? profile.user) : profile.user
        let deleted = postIDs.count - visiblePostIDs.count

        return VStack(spacing: 14) {
            UserAvatar(author: user, size: 92)

            VStack(spacing: 3) {
                Text(user.displayName)
                    .font(.system(size: 24, weight: .bold))
                Text("@\(user.username)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if !user.bio.isEmpty {
                Text(user.bio)
                    .font(.system(size: 15))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            HStack(spacing: 0) {
                stat(max(0, profile.posts - deleted), "посты")
                stat(profile.followers, "подписчики")
                stat(profile.following, "подписки")
            }
            .padding(.horizontal, Theme.screenPadding)

            if profile.isMe {
                Button {
                    isEditing = true
                } label: {
                    Text("Редактировать профиль")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.glass)
                .padding(.horizontal, Theme.screenPadding)
            } else if profile.isFollowing {
                Button {
                    Task { await toggleFollow() }
                } label: {
                    followLabel("Вы подписаны")
                }
                .buttonStyle(.glass)
                .disabled(isFollowBusy)
                .padding(.horizontal, Theme.screenPadding)
            } else {
                Button {
                    Task { await toggleFollow() }
                } label: {
                    followLabel("Подписаться")
                }
                .buttonStyle(.glassProminent)
                .tint(Color(white: 0.1))
                .disabled(isFollowBusy)
                .padding(.horizontal, Theme.screenPadding)
            }
        }
    }

    private func followLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
    }

    private func stat(_ value: Int, _ title: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 18, weight: .bold))
                .contentTransition(.numericText())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func load() async {
        do {
            let loaded: Profile = try await api.get("users/\(username)")
            let posts: [Post] = try await api.get("users/\(username)/posts")
            profile = loaded
            postIDs = store.remember(posts)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggleFollow() async {
        guard var current = profile else { return }
        isFollowBusy = true
        defer { isFollowBusy = false }
        let follow = !current.isFollowing
        do {
            let _: OK = try await api.call(follow ? "POST" : "DELETE", "users/\(username)/follow")
            current.isFollowing = follow
            current.followers += follow ? 1 : -1
            withAnimation(.snappy) { profile = current }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
