import SwiftUI

/// Кто лайкнул, прокомментировал, подписался.
struct ActivityView: View {
    @State private var items: [ActivityItem] = []
    @State private var hasLoaded = false

    var body: some View {
        NavigationStack {
            List {
                if hasLoaded && items.isEmpty {
                    Text("Здесь появятся лайки, комментарии и новые подписчики")
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(items) { item in
                    NavigationLink(value: item.postId.map(Route.post) ?? Route.profile(item.user.username)) {
                        ActivityRow(item: item)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .overlay { if !hasLoaded { ProgressView() } }
            .navigationTitle("Активность")
            .task { await load() }
            .refreshable { await load() }
            .appDestinations()
        }
    }

    private func load() async {
        if let list: [ActivityItem] = try? await APIClient.shared.get("activity") {
            items = list
        }
        hasLoaded = true
    }
}

private struct ActivityRow: View {
    let item: ActivityItem

    private var action: String {
        switch item.type {
        case "like": return "нравится твой пост"
        case "comment": return "прокомментировал(а): \(item.text ?? "")"
        default: return "подписался(ась) на тебя"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            UserAvatar(author: item.user, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(Text(item.user.displayName).fontWeight(.semibold)) \(action)")
                    .font(.system(size: 15))
                    .lineLimit(3)
                Text(item.createdAt, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
