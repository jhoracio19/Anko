import Foundation

/// Botones de calificación.
enum Rating: Int, CaseIterable, Identifiable {
    case again = 1, hard = 2, good = 3, easy = 4
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .again: "Otra vez"
        case .hard: "Difícil"
        case .good: "Bien"
        case .easy: "Fácil"
        }
    }
}

/// Resultado de aplicar una calificación (sin tocar el modelo): permite previsualizar.
struct ScheduleResult {
    var state: CardState
    var due: Date
    var interval: Int
    var ease: Double
    var step: Int
    var lapses: Int
}

/// Planificador SM-2 con pasos de aprendizaje (NO es FSRS).
///
/// - Tarjetas nuevas / en aprendizaje:
///   Otra vez → 5 min · Difícil → 10 min · Bien → gradúa a 1 día · Fácil → gradúa a 4 días.
/// - Tarjetas en repaso (SM-2 clásico, factor de facilidad EF):
///   Otra vez → reaprendizaje (5 min), EF −0.20, intervalo × 0.5
///   Difícil  → intervalo × 1.2, EF −0.15
///   Bien     → intervalo × EF
///   Fácil    → intervalo × EF × 1.3, EF +0.15
///   EF nunca baja de 1.3.
enum Scheduler {
    static let againStep: TimeInterval = 5 * 60
    static let hardStep: TimeInterval = 10 * 60
    static let graduatingInterval = 1
    static let easyInterval = 4
    static let minEase = 1.3
    static let maxInterval = 36_500
    /// Una tarjeta en aprendizaje puede adelantarse hasta 20 min dentro de una sesión (como Anki).
    static let learnAhead: TimeInterval = 20 * 60

    static func preview(_ card: Card, rating: Rating, now: Date = .now) -> ScheduleResult {
        var r = ScheduleResult(state: card.state, due: now, interval: card.interval,
                               ease: card.ease, step: card.step, lapses: card.lapses)
        let days: (Int) -> Date = { d in now.addingTimeInterval(TimeInterval(d) * 86_400) }

        switch card.state {
        case .new, .learning:
            switch rating {
            case .again:
                r.state = .learning; r.step = 0; r.due = now.addingTimeInterval(againStep)
            case .hard:
                r.state = .learning; r.step = 1; r.due = now.addingTimeInterval(hardStep)
            case .good:
                r.state = .review; r.step = 0; r.interval = graduatingInterval; r.due = days(r.interval)
            case .easy:
                r.state = .review; r.step = 0; r.interval = easyInterval; r.due = days(r.interval)
            }

        case .relearning:
            switch rating {
            case .again:
                r.step = 0; r.due = now.addingTimeInterval(againStep)
            case .hard:
                r.step = 1; r.due = now.addingTimeInterval(hardStep)
            case .good:
                r.state = .review; r.interval = max(1, card.interval); r.due = days(r.interval)
            case .easy:
                r.state = .review; r.interval = max(2, card.interval + 1); r.due = days(r.interval)
            }

        case .review:
            let prev = max(1, card.interval)
            switch rating {
            case .again:
                r.state = .relearning
                r.step = 0
                r.lapses += 1
                r.ease = max(minEase, card.ease - 0.20)
                r.interval = max(1, Int((Double(prev) * 0.5).rounded()))
                r.due = now.addingTimeInterval(againStep)
            case .hard:
                r.ease = max(minEase, card.ease - 0.15)
                r.interval = max(prev + 1, Int((Double(prev) * 1.2).rounded()))
                r.due = days(r.interval)
            case .good:
                r.interval = max(prev + 1, Int((Double(prev) * card.ease).rounded()))
                r.due = days(r.interval)
            case .easy:
                r.ease = card.ease + 0.15
                r.interval = max(prev + 2, Int((Double(prev) * card.ease * 1.3).rounded()))
                r.due = days(r.interval)
            }
        }
        r.interval = min(r.interval, maxInterval)
        return r
    }

    /// Aplica la calificación y guarda la fecha real (los cooldowns persisten en SwiftData).
    static func apply(_ rating: Rating, to card: Card, now: Date = .now) {
        let r = preview(card, rating: rating, now: now)
        card.state = r.state
        card.due = r.due
        card.interval = r.interval
        card.ease = r.ease
        card.step = r.step
        card.lapses = r.lapses
        card.reps += 1
        card.lastReviewedAt = now
    }

    /// Texto corto del intervalo: "5 min", "1 día", "4 días", "2 meses".
    static func intervalText(from now: Date, to due: Date) -> String {
        let s = max(0, due.timeIntervalSince(now))
        if s < 3600 { return "\(max(1, Int((s / 60).rounded()))) min" }
        if s < 86_400 { return "\(Int((s / 3600).rounded())) h" }
        let d = Int((s / 86_400).rounded())
        if d < 30 { return d == 1 ? "1 día" : "\(d) días" }
        if d < 365 { let m = Int((Double(d) / 30).rounded()); return m == 1 ? "1 mes" : "\(m) meses" }
        let y = Double(d) / 365
        return y < 1.05 ? "1 año" : String(format: "%.1f años", y)
    }
}

// MARK: - Colas y conteos

struct DeckCounts {
    var new = 0
    var learning = 0
    var review = 0
    var pending: Int { new + learning + review }
}

enum StudyQueue {
    static var newPerDay: Int {
        let v = UserDefaults.standard.integer(forKey: "newPerDay")
        return v == 0 ? 8 : v
    }

    static func newStudiedToday(deck: Deck, logs: [ReviewLog], now: Date = .now) -> Int {
        let start = Calendar.current.startOfDay(for: now)
        return logs.filter { $0.deckID == deck.id && $0.wasNew && $0.date >= start }.count
    }

    static func endOfDay(_ now: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))!
    }

    static func counts(for deck: Deck, logs: [ReviewLog], now: Date = .now) -> DeckCounts {
        let eod = endOfDay(now)
        var c = DeckCounts()
        var newTotal = 0
        for card in deck.cards {
            switch card.state {
            case .new: newTotal += 1
            case .learning, .relearning: if card.due <= now { c.learning += 1 }
            case .review: if card.due < eod { c.review += 1 }
            }
        }
        let remaining = max(0, newPerDay - newStudiedToday(deck: deck, logs: logs, now: now))
        c.new = min(newTotal, remaining)
        return c
    }

    /// Cola de estudio: aprendizaje vencido → repasos del día → nuevas (hasta el límite).
    static func build(for deck: Deck, logs: [ReviewLog], now: Date = .now) -> [Card] {
        let eod = endOfDay(now)
        let learning = deck.cards
            .filter { ($0.state == .learning || $0.state == .relearning) && $0.due <= now }
            .sorted { $0.due < $1.due }
        let reviews = deck.cards
            .filter { $0.state == .review && $0.due < eod }
            .sorted { $0.due < $1.due }
        let remaining = max(0, newPerDay - newStudiedToday(deck: deck, logs: logs, now: now))
        let news = deck.cards
            .filter { $0.state == .new }
            .sorted { $0.ordinal < $1.ordinal }
            .prefix(remaining)
        return learning + reviews + Array(news)
    }
}

// MARK: - Estadísticas

enum Stats {
    /// Días consecutivos (terminando hoy o ayer) con al menos un repaso.
    static func streak(_ logs: [ReviewLog], now: Date = .now) -> Int {
        let cal = Calendar.current
        let days = Set(logs.map { cal.startOfDay(for: $0.date) })
        var day = cal.startOfDay(for: now)
        if !days.contains(day) { day = cal.date(byAdding: .day, value: -1, to: day)! }
        var n = 0
        while days.contains(day) {
            n += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return n
    }

    /// Tarjetas distintas estudiadas hoy.
    static func studiedToday(_ logs: [ReviewLog], now: Date = .now) -> Int {
        let start = Calendar.current.startOfDay(for: now)
        return Set(logs.filter { $0.date >= start }.map(\.cardID)).count
    }
}
