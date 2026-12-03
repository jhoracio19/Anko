import SwiftUI
import SwiftData

/// Crear una tarjeta a mano.
struct AddCardSheet: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var front = ""
    @State private var back = ""
    @State private var hint = ""
    @State private var added = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    OutlinedField(label: "Anverso (pregunta)", text: $front, axis: .vertical)
                    OutlinedField(label: "Reverso (respuesta)", text: $back, axis: .vertical)
                    OutlinedField(label: "Pista (opcional)", text: $hint)
                    Text("Escribe código o fórmulas entre `comillas invertidas` para mostrarlos en monoespaciada.")
                        .font(AnkoFont.bodyMedium)
                        .foregroundStyle(AnkoColor.onSurfaceVariant)
                    Button("Guardar y agregar otra") { save(close: false) }
                        .buttonStyle(TonalButtonStyle())
                        .disabled(!valid)
                    if added > 0 {
                        Label("\(added) \(added == 1 ? "tarjeta agregada" : "tarjetas agregadas")", systemImage: "checkmark.circle.fill")
                            .font(AnkoFont.bodyMedium)
                            .foregroundStyle(AnkoColor.primary)
                    }
                }
                .padding(20)
            }
            .background(AnkoColor.surface1.ignoresSafeArea())
            .navigationTitle("Nueva tarjeta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(added > 0 ? "Listo" : "Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save(close: true) }.disabled(!valid).fontWeight(.semibold)
                }
            }
        }
        .presentationBackground(AnkoColor.surface1)
    }

    private var valid: Bool {
        !front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !back.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save(close: Bool) {
        let card = Card(front: front.trimmingCharacters(in: .whitespacesAndNewlines),
                        back: back.trimmingCharacters(in: .whitespacesAndNewlines),
                        hint: hint.trimmingCharacters(in: .whitespacesAndNewlines),
                        ordinal: deck.nextOrdinal)
        card.deck = deck
        context.insert(card)
        try? context.save()
        added += 1
        if close { dismiss() } else { front = ""; back = ""; hint = "" }
    }
}

/// Renombrar (solo el último componente; la carpeta se conserva).
struct RenameDeckSheet: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                OutlinedField(label: "Nombre del mazo", text: $name)
                if !deck.folder.isEmpty {
                    Text("Carpeta: \(DeckPath.display(deck.folder))")
                        .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                }
                Spacer()
            }
            .padding(20)
            .background(AnkoColor.surface1.ignoresSafeArea())
            .navigationTitle("Renombrar mazo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        deck.name = DeckPath.join(deck.folder + DeckPath.split(name))
                        dismiss()
                    }
                    .disabled(DeckPath.split(name).isEmpty)
                    .fontWeight(.semibold)
                }
            }
            .onAppear { name = deck.title }
        }
        .presentationDetents([.medium])
        .presentationBackground(AnkoColor.surface1)
    }
}

/// Mover el mazo a otra carpeta (cambia el prefijo "::" del nombre).
struct MoveDeckSheet: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @Query private var decks: [Deck]
    @State private var folder = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                OutlinedField(label: "Carpeta destino", text: $folder)
                FolderSuggestions(decks: decks, text: $folder)
                Text("Resultado: \(DeckPath.display(DeckPath.split(folder) + [deck.title]))")
                    .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                Spacer()
            }
            .padding(20)
            .background(AnkoColor.surface1.ignoresSafeArea())
            .navigationTitle("Mover mazo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Mover") {
                        deck.name = DeckPath.join(DeckPath.split(folder) + [deck.title])
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { folder = DeckPath.display(deck.folder) }
        }
        .presentationDetents([.medium])
        .presentationBackground(AnkoColor.surface1)
    }
}
