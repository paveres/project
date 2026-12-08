import SwiftUI

struct ExploreView: View {
    @State private var query = ""

    var body: some View {
        NavigationStack {
            ContentUnavailableView("Обзор", systemImage: "safari",
                                   description: Text("Здесь будут поиск, тренды и каналы."))
                .background(Theme.background)
                .navigationTitle("Обзор")
                .searchable(text: $query, prompt: "Люди, посты, каналы")
        }
    }
}
