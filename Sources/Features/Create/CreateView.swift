import PhotosUI
import SwiftUI

struct CreateView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(FeedStore.self) private var store

    @State private var text = NSAttributedString()
    @State private var media: [MediaItem] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isCameraOpen = false
    @State private var isLoadingMedia = false
    @State private var formulaError: String?

    private var canPublish: Bool {
        !text.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !media.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                HStack(alignment: .top, spacing: 12) {
                    AvatarView(image: MockData.me.avatar, size: Theme.avatarPost)

                    VStack(alignment: .leading, spacing: 14) {
                        ZStack(alignment: .topLeading) {
                            if text.length == 0 {
                                Text("Что нового?")
                                    .font(.system(size: PostTypography.size))
                                    .foregroundStyle(.tertiary)
                                    .allowsHitTesting(false)
                            }
                            RichTextEditor(text: $text) { formulaError = $0 }
                        }

                        if !media.isEmpty || isLoadingMedia {
                            mediaStrip
                        }
                    }
                }
                .padding(Theme.screenPadding)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { attachBar }
            .navigationTitle("Новый пост")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Опубликовать", systemImage: "arrow.up") {
                        store.publish(text: text, media: media)
                        dismiss()
                    }
                    .disabled(!canPublish || isLoadingMedia)
                }
            }
            .onChange(of: pickerItems) { _, items in
                guard !items.isEmpty else { return }
                load(items)
            }
            .fullScreenCover(isPresented: $isCameraOpen) {
                CameraPicker { item in
                    if let item { media.append(item) }
                    isCameraOpen = false
                }
                .ignoresSafeArea()
            }
            .alert("Формула", isPresented: Binding(
                get: { formulaError != nil },
                set: { if !$0 { formulaError = nil } }
            )) {
                Button("Понятно", role: .cancel) {}
            } message: {
                Text(formulaError ?? "")
            }
        }
        .presentationDetents([.large])
    }

    // MARK: - Вложения

    private var attachBar: some View {
        HStack(spacing: 22) {
            PhotosPicker(selection: $pickerItems,
                         maxSelectionCount: 10,
                         matching: .any(of: [.images, .videos])) {
                Image("Icons/gallery").resizable().scaledToFit().frame(width: 26, height: 26)
            }
            .accessibilityLabel("Фото или видео из галереи")

            Button {
                isCameraOpen = true
            } label: {
                Image("Icons/camera").resizable().scaledToFit().frame(width: 26, height: 26)
            }
            .disabled(!CameraPicker.isAvailable)
            .accessibilityLabel("Снять фото или видео")

            Spacer()

            Text("Выдели текст, чтобы форматировать")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .font(.system(size: 20))
        .foregroundStyle(Theme.actionTint)
        .padding(.horizontal, Theme.screenPadding + 4)
        .padding(.vertical, 12)
    }

    private var mediaStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(media) { item in
                    Image(uiImage: item.preview)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 110, height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            if item.isVideo { VideoBadge(size: 14) }
                        }
                        .overlay(alignment: .topTrailing) {
                            Button {
                                withAnimation(.snappy) {
                                    media.removeAll { $0.id == item.id }
                                }
                            } label: {
                                Image("Icons/close-small")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 10, height: 10)
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(.black.opacity(0.5), in: Circle())
                            }
                            .padding(6)
                            .accessibilityLabel("Убрать")
                        }
                }

                if isLoadingMedia {
                    ProgressView()
                        .frame(width: 110, height: 140)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func load(_ items: [PhotosPickerItem]) {
        isLoadingMedia = true
        Task {
            for item in items {
                if let loaded = await MediaLoader.load(item) {
                    withAnimation(.snappy) { media.append(loaded) }
                }
            }
            pickerItems = []
            isLoadingMedia = false
        }
    }
}
