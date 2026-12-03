import SwiftUI
import SwiftData

/// Pantallas 4 y 5: estudio (anverso / reverso + calificación).
struct StudyView: View {
    @Bindable var session: StudySession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var flipped = false
    @State private var now = Date.now

    var body: some View {
        VStack(spacing: 0) {
            header
            if let card = session.current {
                cardView(card)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .id(card.id.uuidString + "\(session.done)-\(session.queue.count)")
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
                controls(card)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            } else {
                finished
            }
        }
        .background(AnkoColor.background.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.28), value: session.done)
        .animation(.easeInOut(duration: 0.28), value: session.queue.count)
    }

    // MARK: Encabezado

    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                IconButton(systemName: "xmark") { dismiss() }
                VStack(alignment: .leading, spacing: 1) {
                    Text(session.deck.shortPath.uppercased())
                        .font(AnkoFont.labelMedium)
                        .tracking(0.8)
                        .foregroundStyle(AnkoColor.onPrimaryContainer)
                        .lineLimit(1)
                    Text(session.mode == .free ? "Repaso libre" : "Sesión de estudio")
                        .font(AnkoFont.titleMedium)
                        .foregroundStyle(AnkoColor.onSurface)
                }
                Spacer()
                Text("\(session.position) / \(session.total)")
                    .font(AnkoFont.labelLarge)
                    .monospacedDigit()
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
                    .padding(.trailing, 12)
            }
            LinearBar(progress: session.progress)
                .padding(.horizontal, 16)
        }
        .padding(.top, 4)
    }

    // MARK: Tarjeta con giro 3D

    private func cardView(_ card: Card) -> some View {
        ZStack {
            face(label: "PREGUNTA", html: CardHTML.front(card))
                .opacity(flipped ? 0 : 1)
                .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0), perspective: 0.6)
            face(label: "RESPUESTA", html: CardHTML.back(card))
                .opacity(flipped ? 1 : 0)
                .rotation3DEffect(.degrees(flipped ? 0 : -180), axis: (0, 1, 0), perspective: 0.6)
        }
        .onTapGesture { if !flipped { flip() } }
    }

    private func face(label: String, html: String) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(label)
                    .font(AnkoFont.labelSmall)
                    .tracking(1.2)
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
                Spacer()
                if session.mode == .free {
                    Text("No afecta tu programación")
                        .font(AnkoFont.labelSmall)
                        .foregroundStyle(AnkoColor.onSurfaceVariant)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            CardWebView(html: html)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AnkoColor.surface2, in: RoundedRectangle(cornerRadius: AnkoRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AnkoRadius.xl, style: .continuous)
            .strokeBorder(AnkoColor.outlineVariant, lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 14, y: 6)
    }

    private func flip() {
        now = .now
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { flipped = true }
    }

    // MARK: Controles

    @ViewBuilder
    private func controls(_ card: Card) -> some View {
        if !flipped {
            Button(action: flip) {
                Label("Voltear", systemImage: "arrow.triangle.2.circlepath")
            }
            .buttonStyle(FilledButtonStyle())
            .frame(height: 120, alignment: .bottom)
        } else if session.mode == .free {
            HStack(spacing: 12) {
                Button("Repetir") { advance { session.freeAnswer(again: true) } }
                    .buttonStyle(TonalButtonStyle())
                Button("Siguiente") { advance { session.freeAnswer(again: false) } }
                    .buttonStyle(FilledButtonStyle())
            }
            .frame(height: 120, alignment: .bottom)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Rating.allCases) { rating in
                    let result = Scheduler.preview(card, rating: rating, now: now)
                    RatingButton(rating: rating, interval: Scheduler.intervalText(from: now, to: result.due)) {
                        advance { session.rate(rating, context: context) }
                    }
                }
            }
            .frame(height: 120, alignment: .bottom)
        }
    }

    private func advance(_ action: () -> Void) {
        flipped = false
        action()
    }

    // MARK: Fin de sesión

    private var finished: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(AnkoColor.primary)
            Text("¡Sesión terminada!")
                .font(AnkoFont.headlineSmall)
                .foregroundStyle(AnkoColor.onSurface)
            Text(session.mode == .free
                 ? "Repasaste \(session.done) tarjetas. Tu programación no cambió."
                 : "Repasaste \(session.done) tarjetas. Las volverás a ver cuando toque.")
                .font(AnkoFont.bodyLarge)
                .foregroundStyle(AnkoColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            if session.mode == .scheduled {
                HStack(spacing: 10) {
                    ForEach(Rating.allCases) { r in
                        VStack(spacing: 2) {
                            Text("\(session.ratings[r] ?? 0)").font(AnkoFont.titleMedium).monospacedDigit()
                            Text(r.label).font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.onSurfaceVariant)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AnkoColor.surface2, in: RoundedRectangle(cornerRadius: AnkoRadius.small))
                        .overlay(alignment: .top) {
                            RatingButton.topBorder(r).frame(height: 3).padding(.horizontal, 12)
                        }
                    }
                }
                .foregroundStyle(AnkoColor.onSurface)
            }
            Spacer()
            Button("Volver al mazo") { dismiss() }
                .buttonStyle(FilledButtonStyle())
        }
        .padding(24)
    }
}

/// Botón de calificación con borde superior de color e intervalo.
struct RatingButton: View {
    let rating: Rating
    let interval: String
    var action: () -> Void

    static func color(_ r: Rating) -> Color {
        switch r {
        case .again: AnkoColor.again
        case .hard: AnkoColor.hard
        case .good: AnkoColor.good
        case .easy: AnkoColor.easy
        }
    }

    static func topBorder(_ r: Rating) -> some View {
        UnevenRoundedRectangle(bottomLeadingRadius: 2, bottomTrailingRadius: 2).fill(color(r))
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(rating.label)
                    .font(AnkoFont.labelLarge)
                    .foregroundStyle(AnkoColor.onSurface)
                Text(interval)
                    .font(AnkoFont.bodyMedium)
                    .monospacedDigit()
                    .foregroundStyle(rating == .good || rating == .easy ? Self.color(rating) : AnkoColor.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(AnkoColor.surface2, in: RoundedRectangle(cornerRadius: AnkoRadius.small, style: .continuous))
            .overlay(alignment: .top) {
                Self.topBorder(rating).frame(height: 3).padding(.horizontal, 14)
            }
            .overlay(RoundedRectangle(cornerRadius: AnkoRadius.small, style: .continuous)
                .strokeBorder(AnkoColor.outlineVariant, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(rating.label), \(interval)")
    }
}
