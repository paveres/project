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
}
