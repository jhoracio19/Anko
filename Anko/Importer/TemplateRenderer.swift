import Foundation

/// Motor de plantillas de Anki (qfmt / afmt) simplificado.
/// Soporta {{Campo}}, {{text:Campo}}, {{hint:Campo}}, {{type:Campo}} (se omite),
/// {{#Campo}}…{{/Campo}}, {{^Campo}}…{{/Campo}}, {{FrontSide}}, {{Tags}}, {{Deck}} y {{cloze:Campo}}.
enum TemplateRenderer {
    static func render(_ template: String, fields: [String: String], frontSide: String? = nil,
                       clozeOrdinal: Int? = nil, isAnswer: Bool = false) -> String {
        var t = sections(template, fields: fields)
        let pattern = try! NSRegularExpression(pattern: "\\{\\{([^{}]+?)\\}\\}")
        var result = ""
        var last = t.startIndex
        let ns = t as NSString
        for m in pattern.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            let r = Range(m.range, in: t)!
            result += t[last..<r.lowerBound]
            let key = String(t[Range(m.range(at: 1), in: t)!]).trimmingCharacters(in: .whitespaces)
            result += replacement(for: key, fields: fields, frontSide: frontSide,
                                  clozeOrdinal: clozeOrdinal, isAnswer: isAnswer)
            last = r.upperBound
        }
        result += t[last...]
        t = result
        return t
    }

    /// Resuelve secciones condicionales {{#X}}…{{/X}} y {{^X}}…{{/X}} (con anidamiento).
    private static func sections(_ template: String, fields: [String: String]) -> String {
        var t = template
        let re = try! NSRegularExpression(pattern: "\\{\\{([#^])\\s*([^}]+?)\\s*\\}\\}([\\s\\S]*?)\\{\\{/\\s*\\2\\s*\\}\\}")
        for _ in 0..<20 {
            let ns = t as NSString
            guard let m = re.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) else { break }
            let kind = ns.substring(with: m.range(at: 1))
            let name = ns.substring(with: m.range(at: 2))
            let inner = ns.substring(with: m.range(at: 3))
            let value = fieldValue(name, fields: fields)
            let nonEmpty = !HTMLText.plain(value).isEmpty || value.contains("<img")
            let keep = kind == "#" ? nonEmpty : !nonEmpty
            t = ns.replacingCharacters(in: m.range, with: keep ? inner : "")
        }
        return t
    }

    private static func fieldValue(_ name: String, fields: [String: String]) -> String {
        if let v = fields[name] { return v }
        // Coincidencia sin distinguir mayúsculas como respaldo.
        return fields.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value ?? ""
    }

    private static func replacement(for key: String, fields: [String: String], frontSide: String?,
                                    clozeOrdinal: Int?, isAnswer: Bool) -> String {
        if key == "FrontSide" { return frontSide ?? "" }
        if key == "Tags" { return fields["__tags"] ?? "" }
        if key == "Deck" || key == "Subdeck" { return fields["__deck"] ?? "" }
        if key == "Card" { return "" }
        let parts = key.split(separator: ":").map { String($0).trimmingCharacters(in: .whitespaces) }
        guard parts.count > 1 else { return fieldValue(key, fields: fields) }
        let name = parts.last!
        let value = fieldValue(name, fields: fields)
        let filters = parts.dropLast()
        if filters.contains("type") { return "" }
        if filters.contains("cloze") {
            return cloze(value, ordinal: clozeOrdinal ?? 1, isAnswer: isAnswer)
        }
        if filters.contains("text") { return HTMLText.escape(HTMLText.plain(value)) }
        if filters.contains("hint") {
            return value.isEmpty ? "" : "<details class=\"hint\"><summary>Pista</summary>\(value)</details>"
        }
        return value
    }

    /// {{c1::texto::pista}} → "[...]" en el anverso de la tarjeta N; resaltado en el reverso.
    static func cloze(_ text: String, ordinal: Int, isAnswer: Bool) -> String {
        let re = try! NSRegularExpression(pattern: "\\{\\{c(\\d+)::([\\s\\S]*?)(?:::([\\s\\S]*?))?\\}\\}")
        let ns = text as NSString
        var out = ""
        var last = 0
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let n = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let body = ns.substring(with: m.range(at: 2))
            let hint = m.range(at: 3).location != NSNotFound ? ns.substring(with: m.range(at: 3)) : nil
            if n == ordinal {
                out += isAnswer ? "<span class=\"cloze\">\(body)</span>"
                                : "<span class=\"cloze\">[\(hint ?? "…")]</span>"
            } else {
                out += body
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }

    /// Limpia el HTML: quita scripts, audio [sound:…] y etiquetas de reproducción.
    static func clean(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "<script[\\s\\S]*?</script>", with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "\\[sound:[^\\]]*\\]", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\[anki:[^\\]]*\\][\\s\\S]*?\\[/anki:[^\\]]*\\]", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: " on[a-z]+=\"[^\"]*\"", with: "", options: [.regularExpression, .caseInsensitive])
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
