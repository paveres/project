import UIKit

/// Перевод текста с форматированием в вид для сервера (простой текст + отрезки) и обратно.
/// Отрезки считаются в UTF-16, как в NSString. Формула — один символ-вложение с LaTeX.
@MainActor
enum RichTextCoding {
    private static var cache: [Int: NSAttributedString] = [:]

    static func attributed(for post: Post) -> NSAttributedString {
        if let cached = cache[post.id] { return cached }
        let result = decode(text: post.text, spans: post.spans)
        cache[post.id] = result
        return result
    }

    static func encode(_ string: NSAttributedString) -> (String, [TextSpan]) {
        var ranges: [String: [NSRange]] = [:]
        var formulas: [TextSpan] = []

        string.enumerateAttributes(in: NSRange(location: 0, length: string.length)) { attributes, range, _ in
            func mark(_ type: String) { ranges[type, default: []].append(range) }

            if attributes[.attachment] != nil {
                if let latex = attributes[.latex] as? String {
                    formulas.append(TextSpan(type: "formula", start: range.location, length: range.length, latex: latex))
                }
                return
            }
            if let font = attributes[.font] as? UIFont {
                let traits = font.fontDescriptor.symbolicTraits
                if traits.contains(.traitMonoSpace) {
                    mark("code")
                } else {
                    if traits.contains(.traitBold) { mark("b") }
                    if traits.contains(.traitItalic) { mark("i") }
                }
            }
            if (attributes[.underlineStyle] as? Int ?? 0) != 0 { mark("u") }
            if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { mark("s") }
        }

        var spans: [TextSpan] = []
        for (type, list) in ranges {
            var merged: [NSRange] = []
            for range in list.sorted(by: { $0.location < $1.location }) {
                if let last = merged.last, last.location + last.length == range.location {
                    merged[merged.count - 1].length += range.length
                } else {
                    merged.append(range)
                }
            }
            spans += merged.map { TextSpan(type: type, start: $0.location, length: $0.length) }
        }
        return (string.string, spans + formulas)
    }

    static func decode(text: String, spans: [TextSpan]) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: PostTypography.baseAttributes)
        let length = result.length

        func range(_ span: TextSpan) -> NSRange? {
            guard span.start >= 0, span.length > 0, span.start + span.length <= length else { return nil }
            return NSRange(location: span.start, length: span.length)
        }

        for span in spans where span.type == "code" {
            if let r = range(span) { result.addAttribute(.font, value: PostTypography.monoFont, range: r) }
        }
        for span in spans where span.type == "b" || span.type == "i" {
            guard let r = range(span) else { continue }
            let trait: UIFontDescriptor.SymbolicTraits = span.type == "b" ? .traitBold : .traitItalic
            result.enumerateAttribute(.font, in: r) { value, subrange, _ in
                let font = (value as? UIFont) ?? PostTypography.font
                let traits = font.fontDescriptor.symbolicTraits.union(trait)
                if let descriptor = font.fontDescriptor.withSymbolicTraits(traits) {
                    result.addAttribute(.font, value: UIFont(descriptor: descriptor, size: font.pointSize), range: subrange)
                }
            }
        }
        for span in spans where span.type == "u" {
            if let r = range(span) { result.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: r) }
        }
        for span in spans where span.type == "s" {
            if let r = range(span) { result.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: r) }
        }

        // С конца, чтобы замена не сдвигала следующие формулы.
        let formulas = spans.filter { $0.type == "formula" }.sorted { $0.start > $1.start }
        for span in formulas {
            guard let r = range(span), let latex = span.latex,
                  let formula = FormulaRenderer.attachmentString(latex: latex) else { continue }
            result.replaceCharacters(in: r, with: formula)
        }
        return result
    }
}
