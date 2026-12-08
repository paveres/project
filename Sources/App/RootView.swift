import SwiftUI

enum AppTab: Hashable {
    case home, explore, create, chats, activity
}

/// Нижний навбар — системный TabView. На iOS 26 система сама рисует его
/// в Liquid Glass: если провести пальцем по навбару, за пальцем едет
/// стеклянная линза. Своих фонов и эффектов нет, иконки — из Assets/Icons.
struct RootView: View {
    @Environment(FeedStore.self) private var store
    @Environment(Session.self) private var session
    @State private var selection: AppTab = .home
    @State private var isCreating = false
    @State private var presenter = MediaPresenter()

    var body: some View {
        TabView(selection: $selection) {
            Tab(value: AppTab.home) {
                FeedView()
            } label: {
                Image("Icons/tab-home").accessibilityLabel("Главная")
            }

            Tab(value: AppTab.explore) {
                ExploreView()
            } label: {
                Image("Icons/tab-explore").accessibilityLabel("Обзор")
            }

            Tab(value: AppTab.create) {
                Color.clear
            } label: {
                Image("Icons/tab-create").accessibilityLabel("Создать")
            }

            Tab(value: AppTab.chats) {
                ChatsView()
            } label: {
                Image("Icons/tab-community").accessibilityLabel("Сообщества")
            }

            Tab(value: AppTab.activity) {
                ActivityView()
            } label: {
                Image("Icons/tab-activity").accessibilityLabel("Активность")
            }
        }
        .onChange(of: selection) { oldValue, newValue in
            // «+» не вкладка, а действие: открываем шит и остаёмся на месте.
            if newValue == .create {
                selection = oldValue
                isCreating = true
            }
        }
        .sheet(isPresented: $isCreating) {
            CreateView()
                .environment(store)
                .environment(session)
        }
        .fullScreenCover(item: Bindable(presenter).item) { media in
            MediaViewer(media: media)
        }
        .environment(presenter)
    }
}
