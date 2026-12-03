import SwiftUI
import SwiftData

/// Crear mazo o carpeta. Las carpetas se derivan del nombre con "::",
/// así que crear una carpeta equivale a crear su primer mazo dentro de ella.
struct NewDeckSheet: View {
    enum Mode: Identifiable {
        case deck(folder: [String])
        case folder(parent: [String])
        var id: String {
            switch self {
            case .deck(let f): "d" + DeckPath.join(f)
            case .folder(let p): "f" + DeckPath.join(p)
            }
        }
    }

    let mode: Mode
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var decks: [Deck]

    @State private var deckName = ""
    @State private var folderText = ""
    @State private var icon = "square.stack.3d.up.fill"

    static let icons = ["square.stack.3d.up.fill", "cylinder.split.1x2.fill", "network", "cpu",
                        "chevron.left.forwardslash.chevron.right", "point.3.connected.trianglepath.dotted",
                        "function", "lock.shield.fill", "server.rack", "brain.head.profile", "book.closed.fill", "globe"]

    private var isFolder: Bool { if case .folder = mode { true } else { false } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if isFolder {
                        OutlinedField(label: "Nombre de la carpeta", text: $folderText)
                        OutlinedField(label: "Primer mazo de la carpeta", text: $deckName)
                    } else {
                        OutlinedField(label: "Nombre del mazo", text: $deckName)
                        VStack(alignment: .leading, spacing: 6) {
                            OutlinedField(label: "Carpeta (opcional)", text: $folderText)
                            FolderSuggestions(decks: decks, text: $folderText)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ícono").font(AnkoFont.labelMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                            ForEach(Self.icons, id: \.self) { name in
                                Button { icon = name } label: {
                                    Image(systemName: name)
                                        .font(.system(size: 18))
                                        .frame(width: 46, height: 46)
                                        .foregroundStyle(icon == name ? AnkoColor.onPrimary : AnkoColor.onPrimaryContainer)
                                        .background(icon == name ? AnkoColor.primary : AnkoColor.primaryContainer,
                                                    in: RoundedRectangle(cornerRadius: 14))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text("Usa «::» para crear subcarpetas. Ej.: «Bases de Datos :: SQL» crea la carpeta «Bases de Datos» con el mazo «SQL».")
                        .font(AnkoFont.bodyMedium)
                        .foregroundStyle(AnkoColor.onSurfaceVariant)
                }
                .padding(20)
            }
            .background(AnkoColor.surface1.ignoresSafeArea())
            .navigationTitle(isFolder ? "Nueva carpeta" : "Nuevo mazo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crear") { create() }.disabled(!isValid).fontWeight(.semibold)
                }
            }
            .onAppear {
                switch mode {
                case .deck(let f): folderText = DeckPath.display(f)
                case .folder(let p): folderText = p.isEmpty ? "" : DeckPath.display(p) + " :: "
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(AnkoColor.surface1)
    }

    private var isValid: Bool {
        !DeckPath.split(deckName).isEmpty && (!isFolder || !DeckPath.split(folderText).isEmpty)
    }

    private func create() {
        let full = DeckPath.join(DeckPath.split(folderText) + DeckPath.split(deckName))
        let deck = Deck(name: full, icon: icon)
        context.insert(deck)
        try? context.save()
        dismiss()
        appState.decksPath.append(.deck(deck.id))
    }
}

/// Sugerencias de carpetas existentes (para crear o mover mazos).
struct FolderSuggestions: View {
    let decks: [Deck]
    @Binding var text: String
    var body: some View {
        let folders = DeckPath.allFolders(decks)
        if !folders.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: "Sin carpeta", selected: DeckPath.split(text).isEmpty) { text = "" }
                    ForEach(folders, id: \.self) { f in
                        FilterChip(title: DeckPath.display(f), selected: DeckPath.split(text) == f) {
                            text = DeckPath.display(f)
                        }
                    }
                }
            }
        }
    }
}
