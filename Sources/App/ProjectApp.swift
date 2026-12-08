import SwiftUI

@main
struct ProjectApp: App {
    @State private var session = Session()
    @State private var store = FeedStore()

    var body: some Scene {
        WindowGroup {
            AppRoot()
                .environment(session)
                .environment(store)
        }
    }
}

/// Заставка (один раз) → вход/регистрация → приложение.
struct AppRoot: View {
    @Environment(Session.self) private var session
    @AppStorage("didShowIntro") private var didShowIntro = false

    var body: some View {
        ZStack {
            Group {
                if session.isRestoring {
                    Color.black.ignoresSafeArea()
                } else if session.user == nil || session.needsOnboarding {
                    AuthFlow()
                        .transition(.opacity)
                } else {
                    RootView()
                        .transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.6), value: session.user?.id)
            .animation(.smooth(duration: 0.6), value: session.needsOnboarding)

            if !didShowIntro {
                IntroView {
                    withAnimation(.easeInOut(duration: 1.0)) { didShowIntro = true }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .task { await session.restore() }
    }
}
