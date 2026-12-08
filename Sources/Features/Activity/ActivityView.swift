import SwiftUI

struct ActivityView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView("Активность", systemImage: "heart",
                                   description: Text("Лайки, ответы и подписки появятся здесь."))
                .background(Theme.background)
                .navigationTitle("Активность")
        }
    }
}
