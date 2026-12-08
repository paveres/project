import SwiftUI
import UIKit

/// Поле текста поста. Форматирование — через системное меню выделения iOS:
/// выделил текст → «Формат» (жирный, курсив, подчёркнутый — это системное),
/// плюс наши пункты в том же меню: «Формула» и «Ещё формат».
struct RichTextEditor: UIViewRepresentable {
    @Binding var text: NSAttributedString
    var focusOnAppear = true
    var onError: (String) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.allowsEditingTextAttributes = true
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.font = PostTypography.font
        view.typingAttributes = PostTypography.baseAttributes
        view.attributedText = text
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if focusOnAppear {
            DispatchQueue.main.async { view.becomeFirstResponder() }
        }
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        if !view.attributedText.isEqual(to: text) {
            view.attributedText = text
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(ceil(size.height), 44))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: RichTextEditor

        init(parent: RichTextEditor) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            if textView.text.isEmpty {
                textView.typingAttributes = PostTypography.baseAttributes
            }
            parent.text = textView.attributedText
        }

        func textView(_ textView: UITextView,
                      editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard range.length > 0 else { return nil }

            let formula = UIAction(title: "Формула", image: UIImage(named: "Icons/formula")) { [weak self, weak textView] _ in
                guard let self, let textView else { return }
                self.insertFormula(in: textView, range: range)
            }

            let more = UIMenu(title: "Ещё формат", image: UIImage(systemName: "textformat"), children: [
                UIAction(title: "Зачеркнуть", image: UIImage(systemName: "strikethrough")) { [weak self, weak textView] _ in
                    guard let self, let textView else { return }
                    self.toggleStrikethrough(in: textView, range: range)
                },
                UIAction(title: "Моноширинный", image: UIImage(systemName: "chevron.left.forwardslash.chevron.right")) { [weak self, weak textView] _ in
                    guard let self, let textView else { return }
                    self.toggleMonospace(in: textView, range: range)
                },
                UIAction(title: "Очистить формат", image: UIImage(systemName: "eraser")) { [weak self, weak textView] _ in
                    guard let self, let textView else { return }
                    self.clearFormatting(in: textView, range: range)
                }
            ])

            return UIMenu(children: suggestedActions + [formula, more])
        }

        // MARK: - Форматирование

        private func edit(_ textView: UITextView, select selection: NSRange, _ change: (NSTextStorage) -> Void) {
            let storage = textView.textStorage
            storage.beginEditing()
            change(storage)
            storage.endEditing()
            textView.selectedRange = selection
            parent.text = textView.attributedText
        }

        private func toggleStrikethrough(in textView: UITextView, range: NSRange) {
            let current = textView.textStorage.attribute(.strikethroughStyle, at: range.location, effectiveRange: nil) as? Int ?? 0
            edit(textView, select: range) { storage in
                if current != 0 {
                    storage.removeAttribute(.strikethroughStyle, range: range)
                } else {
                    storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                }
            }
        }

        private func toggleMonospace(in textView: UITextView, range: NSRange) {
            let font = textView.textStorage.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont
            let isMono = font?.fontDescriptor.symbolicTraits.contains(.traitMonoSpace) ?? false
            edit(textView, select: range) { storage in
                storage.addAttribute(.font, value: isMono ? PostTypography.font : PostTypography.monoFont, range: range)
            }
        }

        private func clearFormatting(in textView: UITextView, range: NSRange) {
            edit(textView, select: range) { storage in
                storage.enumerateAttribute(.attachment, in: range) { value, subrange, _ in
                    if value == nil {
                        storage.setAttributes(PostTypography.baseAttributes, range: subrange)
                    }
                }
            }
        }

        private func insertFormula(in textView: UITextView, range: NSRange) {
            let latex = textView.textStorage.attributedSubstring(from: range).string
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !latex.isEmpty else { return }

            guard let image = FormulaRenderer.image(latex: latex, fontSize: PostTypography.size + 2) else {
                parent.onError("Не получилось разобрать формулу «\(latex)». Пиши в формате LaTeX, например: x^2 + y^2, \\frac{a}{b}, \\sqrt{x}")
                return
            }

            let font = PostTypography.font
            let attachment = NSTextAttachment()
            attachment.image = image
            attachment.bounds = CGRect(x: 0,
                                       y: (font.capHeight - image.size.height) / 2,
                                       width: image.size.width,
                                       height: image.size.height)

            let formula = NSMutableAttributedString(attachment: attachment)
            var attributes = PostTypography.baseAttributes
            attributes[.latex] = latex
            formula.addAttributes(attributes, range: NSRange(location: 0, length: formula.length))

            edit(textView, select: NSRange(location: range.location + formula.length, length: 0)) { storage in
                storage.replaceCharacters(in: range, with: formula)
            }
            textView.typingAttributes = PostTypography.baseAttributes
        }
    }
}
