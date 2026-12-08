import PhotosUI
import SwiftUI

struct EditProfileView: View {
    var onSaved: () -> Void = {}

    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var bio = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    PhotosPicker(selection: $pickedItem, matching: .images) {
                        VStack(spacing: 10) {
                            Group {
                                if let pickedImage {
                                    Image(uiImage: pickedImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 96, height: 96)
                                        .clipShape(Circle())
                                } else {
                                    UserAvatar(author: session.user, size: 96)
                                }
                            }
                            Text("Изменить фото")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .buttonStyle(.plain)

                    VStack(spacing: 12) {
                        ProfileField(title: "Имя", text: $name)
                        ProfileField(title: "О себе", text: $bio, isMultiline: true)
                    }
                }
                .padding(Theme.screenPadding)
            }
            .background(Theme.background)
            .navigationTitle("Профиль")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Сохранить", systemImage: "checkmark") {
                            Task { await save() }
                        }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .onAppear {
                name = session.user?.name ?? ""
                bio = session.user?.bio ?? ""
            }
            .onChange(of: pickedItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        withAnimation(.snappy) { pickedImage = image }
                    }
                }
            }
            .alert("Не получилось сохранить", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("Понятно", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await session.updateProfile(name: name, bio: bio, avatar: pickedImage)
            onSaved()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ProfileField: View {
    let title: String
    @Binding var text: String
    var isMultiline = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Group {
                if isMultiline {
                    TextField(title, text: $text, axis: .vertical)
                        .lineLimit(3...6)
                } else {
                    TextField(title, text: $text)
                }
            }
            .padding(14)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
