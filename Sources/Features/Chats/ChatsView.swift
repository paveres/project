import SwiftUI

/// Telegram-часть: чаты, группы, каналы.
struct ChatsView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("Сообщества", systemImage: "person.3",
                                   description: Text("Здесь будут чаты, группы и каналы."))
                .background(Theme.background)
                .navigationTitle("Сообщества")
        }
    }
}
