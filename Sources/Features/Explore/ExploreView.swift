import SwiftUI

/// Поиск людей по имени или @username.
struct ExploreView: View {
    @State private var query = ""
    @State private var results: [Author] = []
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text("Найди людей по имени или @username")
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                } else if results.isEmpty && !isSearching {
                    Text("Никого не нашли")
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(results) { user in
                    NavigationLink(value: Route.profile(user.username)) {
                        UserRow(user: user)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Обзор")
            .searchable(text: $query, prompt: "Люди")
            .task(id: query) { await search() }
            .appDestinations()
        }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { results = []; return }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        isSearching = true
        defer { isSearching = false }
        if let found: [Author] = try? await APIClient.shared.get("users", query: [URLQueryItem(name: "q", value: text)]) {
            results = found
        }
    }
}

struct UserRow: View {
    let user: Author

    var body: some View {
        HStack(spacing: 12) {
            UserAvatar(author: user, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.system(size: 16, weight: .semibold))
                Text("@\(user.username)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
