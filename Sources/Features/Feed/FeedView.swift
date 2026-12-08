import SwiftUI

struct FeedView: View {
    @Environment(FeedStore.self) private var store
    @Environment(Session.self) private var session
    @State private var path: [Route] = []
    @State private var confirmLogout = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.postSpacing) {
                    StoriesRow(stories: MockData.stories)

                    if store.feedIDs.isEmpty {
                        FeedPlaceholder(hasLoaded: store.hasLoaded, error: store.error) {
                            Task { await store.refresh() }
                        }
                    } else {
                        ForEach(store.feedIDs, id: \.self) { id in
                            if let post = store.posts[id] {
                                PostRow(post: post)
                                    .onAppear {
                                        if id == store.feedIDs.last {
                                            Task { await store.loadMore() }
                                        }
                                    }
                            }
                        }
                        if store.isLoadingMore {
                            ProgressView().frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .refreshable { await store.refresh() }
            .task { if !store.hasLoaded { await store.refresh() } }
            // Без серой размытой полосы под шапкой.
            .scrollEdgeEffectHidden(true, for: .top)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        if let me = session.user { path.append(.profile(me.username)) }
                    } label: {
                        UserAvatar(author: session.user, size: Theme.avatarSmall)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Мой профиль")
                }
                .sharedBackgroundVisibility(.hidden)

                // Кнопки без стеклянного круга вокруг: системный фон скрыт,
                // остаётся только иконка и системная реакция на нажатие.
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        // TODO: уведомления
                    } label: {
                        HeaderIcon(name: "Icons/bell")
                    }
                    .accessibilityLabel("Уведомления")
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            if let me = session.user { path.append(.profile(me.username)) }
                        } label: {
                            Label("Мой профиль", systemImage: "person.crop.circle")
                        }
                        Button(role: .destructive) {
                            confirmLogout = true
                        } label: {
                            Label("Выйти", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    } label: {
                        HeaderIcon(name: "Icons/menu")
                    }
                    .accessibilityLabel("Меню")
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .appDestinations()
            .logoutDialog(isPresented: $confirmLogout)
        }
    }
}

private struct FeedPlaceholder: View {
    let hasLoaded: Bool
    let error: String?
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if !hasLoaded {
                ProgressView()
            } else if let error {
                Text(error)
                    .font(.headline)
                Button("Повторить", action: retry)
                    .buttonStyle(.glass)
            } else {
                Text("Пока нет постов")
                    .font(.headline)
                Text("Нажми ＋ внизу, чтобы опубликовать первый")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

struct HeaderIcon: View {
    let name: String

    var body: some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: 22, height: 22)
            .foregroundStyle(Color.primary.opacity(0.85))
    }
}

extension View {
    func logoutDialog(isPresented: Binding<Bool>) -> some View {
        modifier(LogoutDialog(isPresented: isPresented))
    }
}

private struct LogoutDialog: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(Session.self) private var session
    @Environment(FeedStore.self) private var store

    func body(content: Content) -> some View {
        content.confirmationDialog("Выйти из аккаунта?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Выйти", role: .destructive) {
                Task {
                    await session.logout()
                    store.reset()
                }
            }
        }
    }
}
