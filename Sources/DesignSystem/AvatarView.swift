import SwiftUI

struct AvatarView: View {
    let image: String
    var size: CGFloat = Theme.avatarPost

    var body: some View {
        Image(image)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
    }
}
