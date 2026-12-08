import Observation
import UIKit

/// Кто вошёл в приложение.
@MainActor
@Observable
final class Session {
    private(set) var user: Author?
    private(set) var isRestoring = true
    /// После регистрации показываем шаг «Почти готово»: фото и пара слов о себе.
    var needsOnboarding = false

    private let api = APIClient.shared
    private static let tokenKey = "token"
    private static let userKey = "me"

    init() {
        api.onUnauthorized = { [weak self] in self?.signOutLocally() }
    }

    func restore() async {
        defer { isRestoring = false }
        guard let token = Keychain.read(Self.tokenKey) else { return }
        api.token = token
        if let data = UserDefaults.standard.data(forKey: Self.userKey),
           let cached = try? JSONDecoder().decode(Author.self, from: data) {
            user = cached
        }
        if let fresh: Author = try? await api.get("me") {
            setUser(fresh)
        }
    }

    func login(username: String, password: String) async throws {
        struct Body: Encodable { let username: String; let password: String }
        let response: AuthResponse = try await api.json("POST", "auth/login",
                                                        body: Body(username: username, password: password))
        apply(response)
    }

    func register(username: String, password: String, name: String) async throws {
        struct Body: Encodable { let username: String; let password: String; let name: String }
        let response: AuthResponse = try await api.json("POST", "auth/register",
                                                        body: Body(username: username, password: password, name: name))
        needsOnboarding = true
        apply(response)
    }

    func logout() async {
        let _: OK? = try? await api.call("POST", "auth/logout")
        signOutLocally()
    }

    func updateProfile(name: String? = nil, bio: String? = nil, avatar: UIImage? = nil) async throws {
        var form = MultipartForm()
        if let name { form.add("name", name) }
        if let bio { form.add("bio", bio) }
        if let avatar {
            form.add("avatar", filename: "avatar.jpg", mime: "image/jpeg",
                     data: avatar.resizedJPEG(maxSide: 1024, quality: 0.85))
        }
        let updated: Author = try await api.upload("PATCH", "me", form: form)
        setUser(updated)
    }

    private func apply(_ response: AuthResponse) {
        api.token = response.token
        Keychain.save(response.token, for: Self.tokenKey)
        setUser(response.user)
    }

    private func setUser(_ user: Author) {
        self.user = user
        UserDefaults.standard.set(try? JSONEncoder().encode(user), forKey: Self.userKey)
    }

    private func signOutLocally() {
        api.token = nil
        Keychain.delete(Self.tokenKey)
        UserDefaults.standard.removeObject(forKey: Self.userKey)
        needsOnboarding = false
        user = nil
    }
}

extension UIImage {
    /// JPEG с ограничением по длинной стороне (в пикселях), с учётом поворота фото.
    func resizedJPEG(maxSide: CGFloat, quality: CGFloat) -> Data {
        let pixels = CGSize(width: size.width * scale, height: size.height * scale)
        let factor = min(1, maxSide / max(pixels.width, pixels.height, 1))
        let target = CGSize(width: (pixels.width * factor).rounded(), height: (pixels.height * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
        return image.jpegData(compressionQuality: quality) ?? Data()
    }

    var pixelSize: [Int] {
        [Int(size.width * scale), Int(size.height * scale)]
    }
}
