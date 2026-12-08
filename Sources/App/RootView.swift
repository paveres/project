import SwiftUI

enum AppTab: Hashable {
    case home, explore, create, chats, activity
}

/// Нижний навбар — системный TabView. На iOS 26 система сама
/// рисует его в Liquid Glass: никаких своих фонов и эффектов.
struct RootView: View {
    @State private var selection: AppTab = .home
    @State private var isCreating = false

    var body: some View {
        TabView(selection: $selection) {
            Tab(value: AppTab.home) {
                FeedView()
            } label: {
                Image(systemName: "house.fill").accessibilityLabel("Главная")
            }

            Tab(value: AppTab.explore) {
                ExploreView()
            } label: {
                Image(systemName: "safari").accessibilityLabel("Обзор")
            }

            Tab(value: AppTab.create) {
                Color.clear
            } label: {
                Image(systemName: "plus").accessibilityLabel("Создать")
            }

            Tab(value: AppTab.chats) {
                ChatsView()
            } label: {
                Image(systemName: "person.3").accessibilityLabel("Сообщества")
            }

            Tab(value: AppTab.activity) {
                ActivityView()
            } label: {
                Image(systemName: "heart").accessibilityLabel("Активность")
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .onChange(of: selection) { oldValue, newValue in
            // «+» не вкладка, а действие: открываем шит и остаёмся на месте.
            if newValue == .create {
                selection = oldValue
                isCreating = true
            }
        }
        .sheet(isPresented: $isCreating) {
            CreateView()
        }
    }
}
