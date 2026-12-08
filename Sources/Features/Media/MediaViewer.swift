import AVKit
import Photos
import SwiftUI

/// Просмотр фото или видео на чёрном экране.
/// Сверху: закрыть (слева), меню (справа). Снизу: переслать (слева), сохранить (справа).
struct MediaViewer: View {
    let item: MediaItem

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var toast: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch item.kind {
            case .photo(let image):
                ZoomableImage(image: image)
                    .ignoresSafeArea()
            case .video:
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            }
        }
        .overlay(alignment: .topLeading) {
            CornerButton(systemImage: "xmark", title: "Закрыть") { dismiss() }
                .padding(.leading, 16)
        }
        .overlay(alignment: .topTrailing) {
            Menu {
                if case .photo(let image) = item.kind {
                    Button("Копировать", systemImage: "doc.on.doc") {
                        UIPasteboard.general.image = image
                        show("Скопировано")
                    }
                }
                if case .video(let url) = item.kind {
                    Button("Копировать ссылку на файл", systemImage: "doc.on.doc") {
                        UIPasteboard.general.url = url
                        show("Скопировано")
                    }
                }
            } label: {
                CornerIcon(systemImage: "ellipsis")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Ещё")
            .padding(.trailing, 16)
        }
        .overlay(alignment: .bottomLeading) {
            shareButton
                .padding(.leading, 16)
        }
        .overlay(alignment: .bottomTrailing) {
            CornerButton(systemImage: "arrow.down.to.line", title: "Сохранить в галерею") {
                Task { await save() }
            }
            .padding(.trailing, 16)
        }
        .overlay {
            if let toast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.black.opacity(0.6), in: Capsule())
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .statusBarHidden()
        .onAppear {
            if case .video(let url) = item.kind {
                let player = AVPlayer(url: url)
                self.player = player
                player.play()
            }
        }
        .onDisappear { player?.pause() }
    }

    @ViewBuilder
    private var shareButton: some View {
        switch item.kind {
        case .photo(let image):
            let picture = Image(uiImage: image)
            ShareLink(item: picture, preview: SharePreview("Фото", image: picture)) {
                CornerIcon(systemImage: "paperplane")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Переслать")
        case .video(let url):
            ShareLink(item: url) {
                CornerIcon(systemImage: "paperplane")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Переслать")
        }
    }

    private func save() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            show("Нет доступа к галерее")
            return
        }
        let kind = item.kind
        do {
            try await PHPhotoLibrary.shared().performChanges {
                switch kind {
                case .photo(let image):
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                case .video(let url):
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                }
            }
            show("Сохранено в галерею")
        } catch {
            show("Не удалось сохранить")
        }
    }

    private func show(_ message: String) {
        withAnimation(.snappy) { toast = message }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.snappy) { toast = nil }
        }
    }
}

private struct CornerIcon: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .semibold))
            .frame(width: 30, height: 30)
    }
}

private struct CornerButton: View {
    let systemImage: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CornerIcon(systemImage: systemImage)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(title)
    }
}
