import SwiftUI
import SwiftData

/// Carpeta derivada de los nombres con "::". Muestra subcarpetas y mazos directos.
struct FolderView: View {
    let path: [String]
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Deck.name) private var allDecks: [Deck]
    @Query private var logs: [ReviewLog]
    @State private var sheet: NewDeckSheet.Mode?

    var body: some View {
        let inside = allDecks.filter { DeckPath.deck($0, isInside: path) }
        let direct = inside.filter { $0.folder == path }
        let subfolders = Dictionary(grouping: inside.filter { $0.folder.count > path.count }, by: { $0.folder[path.count] })
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
        let counts = Dictionary(uniqueKeysWithValues: inside.map { ($0.id, StudyQueue.counts(for: $0, logs: logs).pending) })

        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if inside.isEmpty {
                        Text("Esta carpeta está vacía.")
                            .font(AnkoFont.bodyLarge)
                            .foregroundStyle(AnkoColor.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                    }
                    ForEach(subfolders, id: \.key) { name, decks in
                        NavigationLink(value: Route.folder(path + [name])) {
                            FolderRow(name: name, deckCount: decks.count,
                                      pending: decks.reduce(0) { $0 + (counts[$1.id] ?? 0) })
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(direct) { deck in
                        NavigationLink(value: Route.deck(deck.id)) {
                            DeckRow(deck: deck, pending: counts[deck.id] ?? 0)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 96)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                TopBar(title: path.last ?? "Carpeta",
                       subtitle: "\(inside.count) \(inside.count == 1 ? "mazo" : "mazos") · \(counts.values.reduce(0, +)) pendientes",
                       onBack: { dismiss() }) { EmptyView() }
                    .background(AnkoColor.background)
            }
            CreateFAB(onSelect: { sheet = $0 }, folder: path).padding(20)
        }
        .background(AnkoColor.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet) { mode in NewDeckSheet(mode: mode) }
    }
}
