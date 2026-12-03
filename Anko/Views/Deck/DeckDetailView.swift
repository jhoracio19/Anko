import SwiftUI
import SwiftData

/// Pantalla 3: detalle de mazo.
struct DeckDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var match: [Deck]
    @Query private var logs: [ReviewLog]

    enum Filter: String, CaseIterable { case all = "Todo", pending = "Pendientes", new = "Nuevas" }
    @State private var filter: Filter = .all
    @State private var showAddCard = false
    @State private var showRename = false
    @State private var showMove = false
    @State private var confirmDelete = false
    @State private var showFreeReview = false
    @State private var session: StudySession?

    init(deckID: UUID) {
        _match = Query(filter: #Predicate<Deck> { $0.id == deckID })
    }

    var body: some View {
        if let deck = match.first {
            content(deck)
        } else {
            AnkoColor.background.ignoresSafeArea()
                .toolbar(.hidden, for: .navigationBar)
                .onAppear { dismiss() }
        }
    }

    private func content(_ deck: Deck) -> some View {
        let counts = StudyQueue.counts(for: deck, logs: logs)
        let queueIDs = Set(StudyQueue.build(for: deck, logs: logs).map(\.id))
        let cards = deck.cards.sorted { $0.ordinal < $1.ordinal }.filter { card in
            switch filter {
            case .all: true
            case .pending: queueIDs.contains(card.id)
            case .new: card.state == .new
            }
        }

        return VStack(spacing: 0) {
            TopBar(title: deck.title, subtitle: deck.folder.isEmpty ? nil : DeckPath.display(deck.folder),
                   onBack: { dismiss() }) {
                Menu {
                    Button { showRename = true } label: { Label("Renombrar", systemImage: "pencil") }
                    Button { showMove = true } label: { Label("Mover a carpeta", systemImage: "folder") }
                    Button { showAddCard = true } label: { Label("Agregar tarjeta", systemImage: "plus") }
                    Divider()
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Eliminar mazo", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").rotationEffect(.degrees(90))
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(AnkoColor.onSurface)
                        .frame(width: 44, height: 44)
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Resumen
                    HStack(spacing: 16) {
                        IconTile(systemName: deck.icon, size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(deck.title).font(AnkoFont.titleLarge).foregroundStyle(AnkoColor.onSurface)
                            Text("\(deck.cards.count) tarjetas · \(counts.pending) pendientes")
                                .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                            HStack(spacing: 12) {
                                stat("Nuevas", counts.new)
                                stat("Aprendiendo", counts.learning)
                                stat("Repaso", counts.review)
                            }
                            .padding(.top, 4)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(18)
                    .ankoCard(AnkoColor.surface2)

                    // Filtros + agregar
                    HStack(spacing: 8) {
                        ForEach(Filter.allCases, id: \.self) { f in
                            FilterChip(title: f.rawValue, selected: filter == f) { filter = f }
                        }
                        Spacer(minLength: 0)
                        Button { showAddCard = true } label: {
                            Label("Tarjeta", systemImage: "plus").font(AnkoFont.labelLarge)
                                .padding(.horizontal, 12).frame(height: 34)
                                .foregroundStyle(AnkoColor.onPrimaryContainer)
                                .background(AnkoColor.primaryContainer, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if cards.isEmpty {
                        Text(filter == .all ? "Este mazo no tiene tarjetas. Agrega la primera con «+ Tarjeta»."
                                            : "No hay tarjetas en este filtro.")
                            .font(AnkoFont.bodyMedium)
                            .foregroundStyle(AnkoColor.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    }

                    LazyVStack(spacing: 10) {
                        ForEach(cards) { card in
                            CardRow(card: card)
                                .contextMenu {
                                    Button(role: .destructive) { delete(card) } label: {
                                        Label("Eliminar tarjeta", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            // Acciones de estudio
            HStack(spacing: 12) {
                Button("Repaso libre") { showFreeReview = true }
                    .buttonStyle(TonalButtonStyle())
                    .disabled(deck.cards.isEmpty)
                Button("Estudiar (\(counts.pending))") {
                    let q = StudyQueue.build(for: deck, logs: logs)
                    session = StudySession(deck: deck, cards: q, mode: .scheduled)
                }
                .buttonStyle(FilledButtonStyle())
                .disabled(counts.pending == 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(AnkoColor.surface1.ignoresSafeArea(edges: .bottom))
        }
        .background(AnkoColor.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAddCard) { AddCardSheet(deck: deck) }
        .sheet(isPresented: $showRename) { RenameDeckSheet(deck: deck) }
        .sheet(isPresented: $showMove) { MoveDeckSheet(deck: deck) }
        .sheet(isPresented: $showFreeReview) {
            FreeReviewSheet(total: deck.cards.count) { n in
                showFreeReview = false
                let picked = Array(deck.cards.shuffled().prefix(n))
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    session = StudySession(deck: deck, cards: picked, mode: .free)
                }
            }
        }
        .fullScreenCover(item: $session) { s in StudyView(session: s) }
        .confirmationDialog("¿Eliminar «\(deck.title)»?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Eliminar mazo y \(deck.cards.count) tarjetas", role: .destructive) {
                context.delete(deck)
                try? context.save()
                dismiss()
            }
        } message: {
            Text("Esta acción no se puede deshacer.")
        }
    }

    private func stat(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)").font(AnkoFont.labelLarge).foregroundStyle(AnkoColor.onPrimaryContainer).monospacedDigit()
            Text(label).font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.onSurfaceVariant)
        }
    }

    private func delete(_ card: Card) {
        context.delete(card)
        try? context.save()
    }
}

/// Fila de tarjeta: número, ANVERSO y REVERSO.
private struct CardRow: View {
    let card: Card
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(card.ordinal)")
                .font(AnkoFont.labelMedium)
                .monospacedDigit()
                .foregroundStyle(AnkoColor.onSurfaceVariant)
                .frame(width: 28, height: 28)
                .background(AnkoColor.surface4, in: Circle())
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ANVERSO").font(AnkoFont.labelSmall).tracking(1).foregroundStyle(AnkoColor.onSurfaceVariant)
                    Text(card.frontPreview).font(AnkoFont.bodyLarge).foregroundStyle(AnkoColor.onSurface).lineLimit(2)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("REVERSO").font(AnkoFont.labelSmall).tracking(1).foregroundStyle(AnkoColor.onSurfaceVariant)
                    Text(card.backPreview)
                        .font(card.back.contains("`") ? AnkoFont.code : AnkoFont.bodyMedium)
                        .foregroundStyle(AnkoColor.onPrimaryContainer)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            stateDot
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ankoCard(AnkoColor.surface1, radius: AnkoRadius.medium)
    }

    @ViewBuilder private var stateDot: some View {
        switch card.state {
        case .new: Text("Nueva").font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.primary)
        case .learning, .relearning: Text("Aprendiendo").font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.good)
        case .review:
            Text(Scheduler.intervalText(from: .now, to: card.due))
                .font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.onSurfaceVariant)
        }
    }
}
