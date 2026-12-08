import SwiftMath
import UIKit

/// Превращает LaTeX (например `\frac{a}{b}` или `x^2 + y^2`) в картинку формулы.
enum FormulaRenderer {
    @MainActor
    static func image(latex: String, fontSize: CGFloat, color: UIColor = .label) -> UIImage? {
        let label = MTMathUILabel()
        label.latex = latex
        label.fontSize = fontSize
        label.textColor = color
        label.labelMode = .text
        label.backgroundColor = .clear

        guard label.error == nil else { return nil }

        let size = label.intrinsicContentSize
        guard size.width > 0, size.height > 0 else { return nil }

        label.frame = CGRect(origin: .zero, size: size)
        label.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            label.draw(label.bounds)
        }
    }

    /// Готовый кусок текста: картинка формулы по центру строки + исходник LaTeX внутри.
    @MainActor
    static func attachmentString(latex: String) -> NSAttributedString? {
        guard let image = image(latex: latex, fontSize: PostTypography.size + 2) else { return nil }
        let font = PostTypography.font
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0,
                                   y: (font.capHeight - image.size.height) / 2,
                                   width: image.size.width,
                                   height: image.size.height)
        let result = NSMutableAttributedString(attachment: attachment)
        var attributes = PostTypography.baseAttributes
        attributes[.latex] = latex
        result.addAttributes(attributes, range: NSRange(location: 0, length: result.length))
        return result
    }
}
