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
            CornerButton(icon: "Icons/close", title: "Закрыть") { dismiss() }
                .padding(.leading, 16)
        }
        .overlay(alignment: .topTrailing) {
            Menu {
                if case .photo(let image) = item.kind {
                    Button {
                        UIPasteboard.general.image = image
                        show("Скопировано")
                    } label: {
                        Label { Text("Копировать") } icon: { Image("Icons/copy") }
                    }
                }
                if case .video(let url) = item.kind {
                    Button {
                        UIPasteboard.general.url = url
                        show("Скопировано")
                    } label: {
                        Label { Text("Копировать ссылку на файл") } icon: { Image("Icons/copy") }
                    }
                }
            } label: {
                CornerIcon(icon: "Icons/more")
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
            CornerButton(icon: "Icons/download", title: "Сохранить в галерею") {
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
                CornerIcon(icon: "Icons/send")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Переслать")
        case .video(let url):
            ShareLink(item: url) {
                CornerIcon(icon: "Icons/send")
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
    let icon: String

    var body: some View {
        Image(icon)
            .resizable()
            .scaledToFit()
            .frame(width: 22, height: 22)
            .frame(width: 30, height: 30)
    }
}

private struct CornerButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CornerIcon(icon: icon)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(title)
    }
}
