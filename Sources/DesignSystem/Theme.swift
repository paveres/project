import SwiftUI

/// Все размеры и цвета в одном месте. Стекло здесь не задаётся:
/// его даёт система (навбар, тулбар, шиты).
enum Theme {
    static let background = Color(uiColor: .secondarySystemBackground)
    static let like = Color(red: 0.957, green: 0.267, blue: 0.180)
    static let actionTint = Color.primary.opacity(0.7)
    static let actionIcon: CGFloat = 22

    static let screenPadding: CGFloat = 16
    static let postSpacing: CGFloat = 28
    static let mediaRadius: CGFloat = 22
    static let mediaHeight: CGFloat = 300

    static let avatarSmall: CGFloat = 36
    static let avatarPost: CGFloat = 40

    static let storyWidth: CGFloat = 44
    static let storyHeight: CGFloat = 64
}
