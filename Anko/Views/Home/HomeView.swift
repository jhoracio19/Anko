import SwiftUI
import SwiftData

/// Pantalla 2: principal.
struct HomeView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \Deck.name) private var decks: [Deck]
    @Query private var logs: [ReviewLog]
    @State private var sheet: NewDeckSheet.Mode?

    private var counts: [UUID: Int] {
        Dictionary(uniqueKeysWithValues: decks.map { ($0.id, StudyQueue.counts(for: $0, logs: logs).pending) })
    }

    var body: some View {
        let counts = self.counts
        let pending = counts.values.reduce(0, +)
        let studied = Stats.studiedToday(logs)
        let total = studied + pending
        let topFolders = Dictionary(grouping: decks.filter { !$0.folder.isEmpty }, by: { $0.folder[0] })
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
        let rootDecks = decks.filter { $0.folder.isEmpty }
        let recent = decks.sorted { ($0.lastStudiedAt ?? $0.createdAt) > ($1.lastStudiedAt ?? $1.createdAt) }.prefix(5)

        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Saludo + racha
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(greeting)
                                .font(AnkoFont.headlineSmall)
                                .foregroundStyle(AnkoColor.onSurface)
                            Text(pending == 0 ? "¡Todo al día! No tienes tarjetas pendientes"
                                 : "Tienes \(pending) \(pending == 1 ? "tarjeta" : "tarjetas") para hoy")
                                .font(AnkoFont.bodyLarge)
                                .foregroundStyle(AnkoColor.onSurfaceVariant)
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            Text("🔥")
                            Text("\(Stats.streak(logs))").font(AnkoFont.titleMedium).monospacedDigit()
                        }
                        .padding(.horizontal, 12).frame(height: 36)
                        .foregroundStyle(AnkoColor.onPrimaryContainer)
                        .background(AnkoColor.primaryContainer, in: Capsule())
                        .accessibilityLabel("Racha de \(Stats.streak(logs)) días")
                    }

                    // Progreso de hoy
                    HStack(spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Progreso de hoy")
                                .font(AnkoFont.labelLarge)
                                .foregroundStyle(AnkoColor.onSurfaceVariant)
                            Text("\(studied) de \(total)")
                                .font(AnkoFont.headlineSmall)
                                .foregroundStyle(AnkoColor.onSurface)
                                .monospacedDigit()
                            Text("tarjetas repasadas")
                                .font(AnkoFont.bodyMedium)
                                .foregroundStyle(AnkoColor.onSurfaceVariant)
                        }
                        Spacer()
                        ProgressRing(progress: total == 0 ? 0 : Double(studied) / Double(total))
                    }
                    .padding(20)
                    .ankoCard(AnkoColor.surface2)

                    if decks.isEmpty {
                        EmptyDecksView { sheet = .deck(folder: []) }
                    }

                    if !topFolders.isEmpty {
                        section("CARPETAS") {
                            ForEach(topFolders, id: \.key) { name, inside in
                                NavigationLink(value: Route.folder([name])) {
                                    FolderRow(name: name, deckCount: inside.count,
                                              pending: inside.reduce(0) { $0 + (counts[$1.id] ?? 0) })
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !rootDecks.isEmpty {
                        section("SIN CARPETA") {
                            ForEach(rootDecks) { deck in
                                NavigationLink(value: Route.deck(deck.id)) {
                                    DeckRow(deck: deck, pending: counts[deck.id] ?? 0)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !recent.isEmpty {
                        section("MAZOS RECIENTES") {
                            ForEach(Array(recent)) { deck in
                                NavigationLink(value: Route.deck(deck.id)) {
                                    DeckRow(deck: deck, pending: counts[deck.id] ?? 0, showPath: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 96)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) {
                TopBar(title: "Anko") {
                    IconButton(systemName: "square.and.arrow.down") { appState.showImport = true }
                    Menu {
                        Button { sheet = .deck(folder: []) } label: { Label("Nuevo mazo", systemImage: "rectangle.stack.badge.plus") }
                        Button { sheet = .folder(parent: []) } label: { Label("Nueva carpeta", systemImage: "folder.badge.plus") }
                        Button { appState.showImport = true } label: { Label("Importar .apkg", systemImage: "square.and.arrow.down") }
                        Divider()
                        Button { appState.tab = .settings } label: { Label("Ajustes", systemImage: "gearshape") }
                    } label: {
                        Image(systemName: "ellipsis")
                            .rotationEffect(.degrees(90))
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(AnkoColor.onSurface)
                            .frame(width: 44, height: 44)
                    }
                }
                .background(AnkoColor.background)
            }

            CreateFAB(onSelect: { sheet = $0 }, folder: [])
                .padding(20)
        }
        .background(AnkoColor.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet) { mode in NewDeckSheet(mode: mode) }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Buenos días"
        case 12..<19: "Buenas tardes"
        default: "Buenas noches"
        }
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).sectionLabelStyle().padding(.leading, 4)
            content()
        }
    }
}

/// Botón flotante (+) para crear mazo o carpeta.
struct CreateFAB: View {
    var onSelect: (NewDeckSheet.Mode) -> Void
    var folder: [String]

    var body: some View {
        Menu {
            Button { onSelect(.deck(folder: folder)) } label: { Label("Nuevo mazo", systemImage: "rectangle.stack.badge.plus") }
            Button { onSelect(.folder(parent: folder)) } label: { Label("Nueva carpeta", systemImage: "folder.badge.plus") }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AnkoColor.onPrimaryContainer)
                .frame(width: 58, height: 58)
                .background(AnkoColor.primaryContainer, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: .black.opacity(0.45), radius: 8, y: 4)
        }
        .accessibilityLabel("Crear mazo o carpeta")
    }
}

private struct EmptyDecksView: View {
    var onCreate: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 36))
                .foregroundStyle(AnkoColor.primary)
            Text("Aún no tienes mazos").font(AnkoFont.titleMedium).foregroundStyle(AnkoColor.onSurface)
            Text("Crea uno, impórtalo desde un .apkg o restaura los mazos precargados en Ajustes.")
                .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button("Crear mazo", action: onCreate).buttonStyle(TonalButtonStyle(fullWidth: false))
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .ankoCard(AnkoColor.surface1)
    }
}
