import PhotosUI
import SwiftUI

/// Вход и регистрация. Стиль: сверху тёмный, книзу светлый градиент,
/// текст и кнопка-капсула внизу экрана.
struct AuthFlow: View {
    enum Step: Hashable { case welcome, login, register, finish }

    @Environment(Session.self) private var session
    @State private var step: Step = .welcome

    private var current: Step {
        session.user != nil && session.needsOnboarding ? .finish : step
    }

    var body: some View {
        ZStack {
            AuthBackground()
                .onTapGesture { hideKeyboard() }

            Group {
                switch current {
                case .welcome:
                    WelcomeStep(onRegister: { step = .register }, onLogin: { step = .login })
                case .login:
                    LoginStep(onBack: { step = .welcome })
                case .register:
                    RegisterStep(onBack: { step = .welcome })
                case .finish:
                    FinishStep()
                }
            }
            .id(current)
            .transition(.asymmetric(
                insertion: .opacity.combined(with: .offset(y: 28)),
                removal: .opacity
            ))
        }
        .animation(.smooth(duration: 0.55), value: current)
    }
}

// MARK: - Шаги

private struct WelcomeStep: View {
    let onRegister: () -> Void
    let onLogin: () -> Void

    var body: some View {
        AuthLayout {
            AuthTitle(lead: "Добро пожаловать.", strong: "Посты, друзья и чаты — всё в одном месте.")
        } actions: {
            PrimaryButton(title: "Создать аккаунт", action: onRegister)
            Button(action: onLogin) {
                Text("У меня уже есть аккаунт")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color(white: 0.35))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct LoginStep: View {
    let onBack: () -> Void

    @Environment(Session.self) private var session
    @State private var username = ""
    @State private var password = ""
    @State private var isBusy = false
    @State private var errorMessage: String?

    var body: some View {
        AuthLayout(onBack: onBack) {
            AuthTitle(lead: "С возвращением.", strong: "Войди, чтобы продолжить.")
        } fields: {
            AuthField(placeholder: "Имя пользователя", text: $username, contentType: .username)
            AuthField(placeholder: "Пароль", text: $password, isSecure: true, contentType: .password)
                .onSubmit { Task { await submit() } }
            AuthError(message: errorMessage)
        } actions: {
            PrimaryButton(title: "Войти", isBusy: isBusy) { Task { await submit() } }
                .disabled(username.isEmpty || password.isEmpty)
        }
    }

    private func submit() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await session.login(username: username, password: password)
        } catch {
            withAnimation(.snappy) { errorMessage = error.localizedDescription }
        }
    }
}

private struct RegisterStep: View {
    let onBack: () -> Void

    @Environment(Session.self) private var session
    @State private var name = ""
    @State private var username = ""
    @State private var password = ""
    @State private var isBusy = false
    @State private var errorMessage: String?

    var body: some View {
        AuthLayout(onBack: onBack) {
            AuthTitle(lead: "Давай знакомиться.", strong: "Создай аккаунт за минуту.")
        } fields: {
            AuthField(placeholder: "Как тебя зовут", text: $name, contentType: .name)
            AuthField(placeholder: "Имя пользователя (латиница)", text: $username, contentType: .username)
            AuthField(placeholder: "Пароль, от 6 символов", text: $password, isSecure: true, contentType: .newPassword)
                .onSubmit { Task { await submit() } }
            AuthError(message: errorMessage)
        } actions: {
            PrimaryButton(title: "Создать аккаунт", isBusy: isBusy) { Task { await submit() } }
                .disabled(username.isEmpty || password.isEmpty)
        }
    }

    private func submit() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await session.register(username: username, password: password,
                                       name: name.trimmingCharacters(in: .whitespaces))
        } catch {
            withAnimation(.snappy) { errorMessage = error.localizedDescription }
        }
    }
}

/// «Почти готово»: фото профиля и пара слов о себе — как на референсе.
private struct FinishStep: View {
    @Environment(Session.self) private var session
    @State private var bio = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @State private var isBusy = false
    @State private var errorMessage: String?

    var body: some View {
        AuthLayout {
            VStack(alignment: .leading, spacing: 22) {
                PhotosPicker(selection: $pickedItem, matching: .images) {
                    ZStack {
                        if let pickedImage {
                            Image(uiImage: pickedImage)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Circle().fill(.white.opacity(0.55))
                            Image("Icons/camera")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 28, height: 28)
                                .foregroundStyle(Color(white: 0.3))
                        }
                    }
                    .frame(width: 84, height: 84)
                    .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Выбрать фото профиля")

                AuthTitle(lead: "Почти готово, \(session.user?.displayName ?? "друг")!",
                          strong: "Ещё пара штрихов, чтобы всё было по-твоему.")
            }
        } fields: {
            AuthField(placeholder: "Пара слов о себе", text: $bio)
            AuthError(message: errorMessage)
        } actions: {
            PrimaryButton(title: "Я готов", isBusy: isBusy) { Task { await finish() } }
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
    }

    private func finish() async {
        guard !isBusy else { return }
        let text = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        isBusy = true
        defer { isBusy = false }
        do {
            if pickedImage != nil || !text.isEmpty {
                try await session.updateProfile(bio: text.isEmpty ? nil : text, avatar: pickedImage)
            }
            session.needsOnboarding = false
        } catch {
            withAnimation(.snappy) { errorMessage = error.localizedDescription }
        }
    }
}

// MARK: - Общие детали

private struct AuthLayout<Title: View, Fields: View, Actions: View>: View {
    var onBack: (() -> Void)?
    @ViewBuilder var title: Title
    @ViewBuilder var fields: Fields
    @ViewBuilder var actions: Actions

    init(onBack: (() -> Void)? = nil,
         @ViewBuilder title: () -> Title,
         @ViewBuilder fields: () -> Fields,
         @ViewBuilder actions: () -> Actions) {
        self.onBack = onBack
        self.title = title()
        self.fields = fields()
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Назад")
                }
                Spacer()
            }
            .frame(height: 44)

            Spacer(minLength: 24)

            title
                .padding(.bottom, 24)

            VStack(spacing: 12) { fields }
                .padding(.bottom, 20)

            VStack(spacing: 6) { actions }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}

extension AuthLayout where Fields == EmptyView {
    init(onBack: (() -> Void)? = nil,
         @ViewBuilder title: () -> Title,
         @ViewBuilder actions: () -> Actions) {
        self.init(onBack: onBack, title: title, fields: { EmptyView() }, actions: actions)
    }
}

private struct AuthTitle: View {
    let lead: String
    let strong: String

    var body: some View {
        Text(attributed)
            .font(.system(size: 24, weight: .regular))
            .lineSpacing(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var attributed: AttributedString {
        var first = AttributedString(lead + " ")
        first.foregroundColor = Color(white: 0.42)
        var second = AttributedString(strong)
        second.foregroundColor = Color(white: 0.07)
        second.font = .system(size: 24, weight: .semibold)
        return first + second
    }
}

private struct AuthField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var contentType: UITextContentType?

    var body: some View {
        Group {
            if isSecure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .textContentType(contentType)
        .textInputAutocapitalization(contentType == .name ? .words : .never)
        .autocorrectionDisabled()
        .font(.system(size: 16))
        .foregroundStyle(Color(white: 0.07))
        .padding(.horizontal, 18)
        .frame(height: 54)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct AuthError: View {
    let message: String?

    var body: some View {
        if let message {
            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color(red: 0.8, green: 0.2, blue: 0.15))
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity)
        }
    }
}

/// Тёмная капсула как на референсе, со стеклом системы при нажатии.
private struct PrimaryButton: View {
    let title: String
    var isBusy = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                if isBusy {
                    ProgressView().tint(.white)
                } else {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(Color(white: 0.1)).interactive(), in: .capsule)
        .opacity(isEnabled ? 1 : 0.55)
        .disabled(isBusy)
    }
}

/// Градиент: почти чёрный тёплый верх → светло-серый низ, медленно «дышит».
private struct AuthBackground: View {
    @State private var shift = false

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Color(red: 0.07, green: 0.055, blue: 0.05), location: 0),
                .init(color: Color(red: 0.17, green: 0.13, blue: 0.115), location: shift ? 0.22 : 0.18),
                .init(color: Color(red: 0.55, green: 0.53, blue: 0.52), location: shift ? 0.5 : 0.46),
                .init(color: Color(white: 0.86), location: 0.74),
                .init(color: Color(white: 0.9), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) {
                shift = true
            }
        }
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
