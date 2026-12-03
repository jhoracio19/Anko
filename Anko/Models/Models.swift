import Foundation
import SwiftData

/// Estado de una tarjeta dentro del planificador SM-2.
enum CardState: Int, Codable {
    case new = 0          // nunca vista
    case learning = 1     // en pasos de aprendizaje (minutos)
    case review = 2       // graduada, intervalos en días
    case relearning = 3   // falló en repaso, vuelve a pasos cortos
}

/// Mazo. Las carpetas NO se guardan: se derivan del nombre usando "::".
/// Ej. "4° semestre::Bases de Datos::SQL" → carpeta "4° semestre" > "Bases de Datos" > mazo "SQL".
@Model
final class Deck {
    @Attribute(.unique) var id: UUID
    var name: String
    var icon: String
    var createdAt: Date
    var lastStudiedAt: Date?
    /// CSS de los tipos de nota (solo mazos importados de .apkg).
    var css: String
    var isImported: Bool

    @Relationship(deleteRule: .cascade, inverse: \Card.deck)
    var cards: [Card] = []

    init(name: String, icon: String = "square.stack.3d.up.fill", css: String = "", isImported: Bool = false) {
        self.id = UUID()
        self.name = DeckPath.normalize(name)
        self.icon = icon
        self.createdAt = .now
        self.css = css
        self.isImported = isImported
    }

    /// Componentes de la ruta: ["4° semestre", "Bases de Datos", "SQL"].
    var components: [String] { DeckPath.split(name) }
    /// Nombre corto (último componente): "SQL".
    var title: String { components.last ?? name }
    /// Carpetas que contienen al mazo: ["4° semestre", "Bases de Datos"].
    var folder: [String] { Array(components.dropLast()) }
    /// Ruta relativa a la carpeta superior: "Bases de Datos :: SQL".
    var shortPath: String {
        let c = components
        return DeckPath.display(c.count > 1 ? Array(c.dropFirst()) : c)
    }
    var nextOrdinal: Int { (cards.map(\.ordinal).max() ?? 0) + 1 }
}

@Model
final class Card {
    @Attribute(.unique) var id: UUID
    var ordinal: Int
    var front: String
    var back: String
    var hint: String
    /// true si front/back ya son HTML (tarjetas importadas).
    var isHTML: Bool
    var createdAt: Date

    // --- Programación (SM-2) ---
    var stateRaw: Int
    var due: Date
    var interval: Int        // días
    var ease: Double         // factor de facilidad (2.5 inicial)
    var reps: Int
    var lapses: Int
    var step: Int            // paso de aprendizaje actual
    var lastReviewedAt: Date?

    var deck: Deck?

    init(front: String, back: String, hint: String = "", isHTML: Bool = false, ordinal: Int) {
        self.id = UUID()
        self.ordinal = ordinal
        self.front = front
        self.back = back
        self.hint = hint
        self.isHTML = isHTML
        self.createdAt = .now
        self.stateRaw = CardState.new.rawValue
        self.due = .now
        self.interval = 0
        self.ease = 2.5
        self.reps = 0
        self.lapses = 0
        self.step = 0
    }

    var state: CardState {
        get { CardState(rawValue: stateRaw) ?? .new }
        set { stateRaw = newValue.rawValue }
    }

    var frontPreview: String { isHTML ? HTMLText.plain(front) : front.replacingOccurrences(of: "`", with: "") }
    var backPreview: String { isHTML ? HTMLText.plain(back) : back.replacingOccurrences(of: "`", with: "") }
}

/// Registro de cada respuesta: sirve para estadísticas, racha y límite diario de nuevas.
@Model
final class ReviewLog {
    var cardID: UUID
    var deckID: UUID
    var date: Date
    var rating: Int
    var wasNew: Bool

    init(cardID: UUID, deckID: UUID, date: Date, rating: Int, wasNew: Bool) {
        self.cardID = cardID
        self.deckID = deckID
        self.date = date
        self.rating = rating
        self.wasNew = wasNew
    }
}

// MARK: - Rutas jerárquicas con "::"

enum DeckPath {
    static let separator = "::"

    static func split(_ name: String) -> [String] {
        name.components(separatedBy: separator)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    static func join(_ parts: [String]) -> String { parts.joined(separator: separator) }

    static func display(_ parts: [String]) -> String { parts.joined(separator: " :: ") }

    static func normalize(_ name: String) -> String { join(split(name)) }

    /// Todas las carpetas existentes (cada prefijo de cada mazo).
    static func allFolders(_ decks: [Deck]) -> [[String]] {
        var set = Set<String>()
        var result: [[String]] = []
        for d in decks {
            let f = d.folder
            guard !f.isEmpty else { continue }
            for i in 1...f.count {
                let p = Array(f.prefix(i))
                if set.insert(join(p)).inserted { result.append(p) }
            }
        }
        return result.sorted { join($0).localizedStandardCompare(join($1)) == .orderedAscending }
    }

    /// ¿El mazo está dentro (a cualquier profundidad) de la carpeta `path`?
    static func deck(_ deck: Deck, isInside path: [String]) -> Bool {
        let c = deck.folder
        return c.count >= path.count && Array(c.prefix(path.count)) == path
    }
}

// MARK: - Utilidades de HTML

enum HTMLText {
    /// Convierte HTML a texto plano (para vistas previas en listas).
    static func plain(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "<br\\s*/?>|</div>|</p>|</li>", with: " ", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "<style[\\s\\S]*?</style>|<script[\\s\\S]*?</script>", with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "<img[^>]*>", with: "[imagen]", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities = ["&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'"]
        for (k, v) in entities { s = s.replacingOccurrences(of: k, with: v) }
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
