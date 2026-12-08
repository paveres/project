import AVFoundation
import SwiftUI

/// Заставка при первом запуске: видео из Blender (логотип собирается из частиц
/// и рассыпается), потом чёрный экран плавно исчезает.
struct IntroView: View {
    let onFinish: () -> Void

    private let url = Bundle.main.url(forResource: "intro", withExtension: "mp4")

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let url {
                IntroPlayer(url: url, onEnd: onFinish)
                    .ignoresSafeArea()
            }
        }
        .statusBarHidden()
        .onAppear {
            if url == nil { onFinish() }
        }
    }
}

private struct IntroPlayer: UIViewRepresentable {
    let url: URL
    let onEnd: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PlayerView {
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        let view = PlayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        view.backgroundColor = .black

        let onEnd = onEnd
        context.coordinator.observer = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { _ in
            onEnd()
        }
        player.play()
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {}

    static func dismantleUIView(_ view: PlayerView, coordinator: Coordinator) {
        view.playerLayer.player?.pause()
        if let observer = coordinator.observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    final class Coordinator {
        var observer: NSObjectProtocol?
    }

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
