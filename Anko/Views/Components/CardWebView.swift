import SwiftUI
import WebKit

/// Construye el documento HTML de una cara de la tarjeta.
enum CardHTML {
    static let baseCSS = """
    :root { color-scheme: dark; }
    html, body { margin: 0; padding: 0; background: transparent; }
    body {
      min-height: 100vh; box-sizing: border-box; padding: 24px 22px;
      display: flex; align-items: center; justify-content: center;
      color: #F4F5F7; font-family: -apple-system, Roboto, "Helvetica Neue", sans-serif;
      font-size: 20px; line-height: 1.45; text-align: center;
      -webkit-text-size-adjust: 100%; -webkit-user-select: none; word-wrap: break-word;
    }
    .wrap { width: 100%; }
    .q { font-size: 25px; font-weight: 600; line-height: 1.3; }
    .q.small { font-size: 15px; font-weight: 500; color: #8D9098; margin-bottom: 18px; }
    .a { font-size: 24px; font-weight: 600; }
    .hint { margin-top: 18px; font-size: 14px; color: #8D9098; }
    .hint summary { color: #78A9FF; }
    .divider { height: 1px; background: #292C32; margin: 0 auto 20px; width: 60%; }
    code, pre {
      font-family: "SF Mono", Menlo, "Roboto Mono", monospace; font-size: 15px;
      color: #B8D2FF; background: #172238; border-radius: 10px;
    }
    code { padding: 2px 6px; }
    pre { text-align: left; padding: 12px 14px; margin: 14px auto 0; white-space: pre-wrap; display: inline-block; max-width: 100%; box-sizing: border-box; }
    img { max-width: 100%; height: auto; border-radius: 10px; }
    hr, hr#answer { border: none; height: 1px; background: #292C32; margin: 18px 0; }
    .cloze { color: #78A9FF; font-weight: 700; }
    a { color: #78A9FF; }
    """

    static func document(body: String, extraCSS: String = "") -> String {
        """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <style>\(baseCSS)</style>
        <style>\(extraCSS)</style>
        <style>
          .card, body { background: transparent !important; color: #F4F5F7 !important; }
          .card { font-size: inherit; }
        </style>
        </head><body><div class="wrap card">\(body)</div></body></html>
        """
    }

    /// Texto "plano" con `código` → HTML: los bloques que empiezan con ` van en <pre>.
    static func markup(_ text: String) -> String {
        var html = ""
        var paragraph: [String] = []
        let parts = text.components(separatedBy: "`")
        // Índices impares = código.
        for (i, part) in parts.enumerated() {
            if i % 2 == 1 {
                let isBlock = part.contains("\n") || parts[i - 1].hasSuffix("\n") || parts[i - 1].isEmpty
                if isBlock {
                    if !paragraph.isEmpty { html += "<div>\(paragraph.joined())</div>"; paragraph = [] }
                    html += "<pre>\(HTMLText.escape(part))</pre>"
                } else {
                    paragraph.append("<code>\(HTMLText.escape(part))</code>")
                }
            } else {
                let t = part.trimmingCharacters(in: .newlines)
                if !t.isEmpty { paragraph.append(HTMLText.escape(t).replacingOccurrences(of: "\n", with: "<br>")) }
            }
        }
        if !paragraph.isEmpty { html += "<div>\(paragraph.joined())</div>" }
        return html
    }

    static func front(_ card: Card) -> String {
        if card.isHTML { return document(body: card.front, extraCSS: card.deck?.css ?? "") }
        var body = "<div class=\"q\">\(markup(card.front))</div>"
        if !card.hint.isEmpty { body += "<div class=\"hint\">Pista: \(HTMLText.escape(card.hint))</div>" }
        return document(body: body)
    }

    static func back(_ card: Card) -> String {
        if card.isHTML { return document(body: card.back, extraCSS: card.deck?.css ?? "") }
        let body = """
        <div class="q small">\(markup(card.front))</div>
        <div class="divider"></div>
        <div class="a">\(markup(card.back))</div>
        """
        return document(body: body)
    }
}

/// Renderiza HTML/CSS de una tarjeta con WKWebView (fondo transparente).
struct CardWebView: UIViewRepresentable {
    let html: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()        // 100% local, sin datos persistentes
        config.dataDetectorTypes = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.bounces = false
        web.scrollView.showsHorizontalScrollIndicator = false
        web.navigationDelegate = context.coordinator
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        guard context.coordinator.lastHTML != html else { return }
        context.coordinator.lastHTML = html
        web.loadHTMLString(html, baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastHTML: String?
        // Bloquea cualquier navegación externa: las tarjetas no salen a la red.
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(navigationAction.navigationType == .other ? .allow : .cancel)
        }
    }
}
