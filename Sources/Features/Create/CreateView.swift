import SwiftUI

struct CreateView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            HStack(alignment: .top, spacing: 12) {
                AvatarView(image: MockData.me.avatar, size: Theme.avatarPost)
                TextField("Что нового?", text: $text, axis: .vertical)
                    .font(.system(size: 17))
                    .focused($isFocused)
                Spacer(minLength: 0)
            }
            .padding(Theme.screenPadding)
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle("Новый пост")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Опубликовать", systemImage: "arrow.up") { dismiss() }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.large])
    }
}
