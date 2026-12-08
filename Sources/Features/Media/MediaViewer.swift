import AVKit
import Photos
import SwiftUI

/// Просмотр фото или видео на чёрном экране.
/// Сверху: закрыть (слева), меню (справа). Снизу: переслать (слева), сохранить (справа).
struct MediaViewer: View {
    let media: RemoteMedia

    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var toast: String?
    @State private var isSaving = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if media.isVideo {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            } else if let image {
                ZoomableImage(image: image)
                    .ignoresSafeArea()
            } else {
                ProgressView().tint(.white)
            }
        }
        .overlay(alignment: .topLeading) {
            CornerButton(icon: "Icons/close", title: "Закрыть") { dismiss() }
                .padding(.leading, 16)
        }
        .overlay(alignment: .topTrailing) {
            Menu {
                Button {
                    if let image {
                        UIPasteboard.general.image = image
                    } else {
                        UIPasteboard.general.url = media.url
                    }
                    show("Скопировано")
                } label: {
                    Label { Text(media.isVideo ? "Копировать ссылку" : "Копировать") } icon: { Image("Icons/copy") }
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
            CornerButton(icon: "Icons/download", title: "Сохранить в галерею", isBusy: isSaving) {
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
        .task {
            if media.isVideo {
                let player = AVPlayer(url: media.url)
                self.player = player
                player.play()
            } else {
                if let preview = ImageLoader.shared.cached(media.previewURL) { image = preview }
                if let full = await ImageLoader.shared.load(media.url) { image = full }
            }
        }
        .onDisappear { player?.pause() }
    }

    @ViewBuilder
    private var shareButton: some View {
        if let image, !media.isVideo {
            let picture = Image(uiImage: image)
            ShareLink(item: picture, preview: SharePreview("Фото", image: picture)) {
                CornerIcon(icon: "Icons/send")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Переслать")
        } else {
            ShareLink(item: media.url) {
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
        isSaving = true
        defer { isSaving = false }
        do {
            if media.isVideo {
                let (downloaded, _) = try await URLSession.shared.download(from: media.url)
                let ext = media.url.pathExtension.isEmpty ? "mp4" : media.url.pathExtension
                let file = MediaLoader.temporaryURL(extension: ext)
                try FileManager.default.moveItem(at: downloaded, to: file)
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file)
                }
                try? FileManager.default.removeItem(at: file)
            } else {
                guard let image else { return }
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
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
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if isBusy {
                ProgressView().frame(width: 30, height: 30)
            } else {
                CornerIcon(icon: icon)
            }
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .disabled(isBusy)
        .accessibilityLabel(title)
    }
}
