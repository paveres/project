import SwiftUI
import UIKit

extension NSAttributedString.Key {
    /// Исходник формулы (LaTeX) у вставленной картинки-формулы.
    static let latex = NSAttributedString.Key("app.project.latex")
}

/// Шрифт и цвет текста постов — одинаковые в редакторе и в ленте.
enum PostTypography {
    static let size: CGFloat = 16

    static var font: UIFont { .systemFont(ofSize: size) }
    static var monoFont: UIFont { .monospacedSystemFont(ofSize: size - 1, weight: .regular) }

    static var baseAttributes: [NSAttributedString.Key: Any] {
        [.font: font, .foregroundColor: UIColor.label]
    }
}

/// Текст поста с форматированием и формулами (только чтение, можно выделять и копировать).
struct RichTextView: UIViewRepresentable {
    let text: NSAttributedString
    /// false — текст не перехватывает нажатия (в ленте нажатие открывает пост).
    var isSelectable = true

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = isSelectable
        view.isUserInteractionEnabled = isSelectable
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.attributedText = text
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        if !view.attributedText.isEqual(to: text) {
            view.attributedText = text
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(size.height))
    }
}
