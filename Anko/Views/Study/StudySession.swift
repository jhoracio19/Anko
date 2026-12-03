import Foundation
import SwiftData
import Observation

/// Lógica de una sesión de estudio (programada o repaso libre).
@Observable
final class StudySession: Identifiable {
    enum Mode { case scheduled, free }

    let id = UUID()
    let deck: Deck
    let mode: Mode
    private(set) var queue: [Card]
    private(set) var done = 0
    private(set) var ratings: [Rating: Int] = [:]

    init(deck: Deck, cards: [Card], mode: Mode) {
        self.deck = deck
        self.queue = cards
        self.mode = mode
    }

    var current: Card? { queue.first }
    var total: Int { done + queue.count }
    var position: Int { min(done + 1, total) }
    var progress: Double { total == 0 ? 1 : Double(done) / Double(total) }
    var isFinished: Bool { queue.isEmpty }

    /// Calificación en sesión programada: actualiza SM-2 y guarda la fecha real.
    func rate(_ rating: Rating, context: ModelContext, now: Date = .now) {
        guard mode == .scheduled, let card = queue.first else { return }
        let wasNew = card.state == .new
        Scheduler.apply(rating, to: card, now: now)
        context.insert(ReviewLog(cardID: card.id, deckID: deck.id, date: now, rating: rating.rawValue, wasNew: wasNew))
        deck.lastStudiedAt = now
        try? context.save()
        ratings[rating, default: 0] += 1

        queue.removeFirst()
        if (card.state == .learning || card.state == .relearning),
           card.due.timeIntervalSince(now) <= Scheduler.learnAhead {
            // Vuelve a aparecer en esta sesión (pasos de aprendizaje de minutos).
            // Se coloca al final para respetar al máximo su cooldown (aprendizaje anticipado ≤ 20 min, como Anki).
            queue.append(card)
        } else {
            done += 1
        }
    }

    /// Repaso libre: NO modifica la programación.
    func freeAnswer(again: Bool) {
        guard mode == .free, !queue.isEmpty else { return }
        let card = queue.removeFirst()
        if again { queue.append(card) } else { done += 1 }
        ratings[again ? .again : .good, default: 0] += 1
    }
}
