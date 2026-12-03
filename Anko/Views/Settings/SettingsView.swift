import SwiftUI
import SwiftData

/// Pestaña "Ajustes".
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("newPerDay") private var newPerDay = 8
    @AppStorage("hasOnboarded") private var hasOnboarded = true
    @Query private var decks: [Deck]
    @State private var confirmReset = false
    @State private var confirmErase = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                group("ESTUDIO") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tarjetas nuevas por día").font(AnkoFont.bodyLarge).foregroundStyle(AnkoColor.onSurface)
                            Text("Por mazo").font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                        }
                        Spacer()
                        Stepper("\(newPerDay)", value: $newPerDay, in: 1...100)
                            .fixedSize()
                            .foregroundStyle(AnkoColor.onSurface)
                    }
                    infoRow("Algoritmo", "SM-2 con pasos de aprendizaje")
                    infoRow("Pasos", "Otra vez 5 min · Difícil 10 min")
                    infoRow("Graduación", "Bien 1 día · Fácil 4 días")
                }

                group("DATOS") {
                    Button { restoreSeeds() } label: {
                        row("Restaurar mazos precargados", icon: "arrow.counterclockwise")
                    }
                    Button { confirmReset = true } label: {
                        row("Reiniciar progreso de estudio", icon: "gobackward")
                    }
                    Button { confirmErase = true } label: {
                        row("Borrar todos los datos", icon: "trash", destructive: true)
                    }
                    Button { hasOnboarded = false } label: {
                        row("Ver bienvenida de nuevo", icon: "sparkles")
                    }
                }

                group("ACERCA DE") {
                    HStack(spacing: 14) {
                        AnkoLogo(size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Anko 1.0").font(AnkoFont.titleMedium).foregroundStyle(AnkoColor.onSurface)
                            Text("Proyecto final · Ingeniería en TI · BUAP")
                                .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                        }
                    }
                    Label("Sin cuenta · Sin nube · 100% local", systemImage: "lock.shield")
                        .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                }

                if let message {
                    Text(message).font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.primary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            TopBar(title: "Ajustes") { EmptyView() }.background(AnkoColor.background)
        }
        .background(AnkoColor.background.ignoresSafeArea())
        .confirmationDialog("¿Reiniciar el progreso?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reiniciar progreso", role: .destructive) { resetProgress() }
        } message: { Text("Todas las tarjetas volverán a ser nuevas y se borrará el historial. Los mazos se conservan.") }
        .confirmationDialog("¿Borrar todos los datos?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Borrar mazos, tarjetas e historial", role: .destructive) { eraseAll() }
        } message: { Text("Esta acción no se puede deshacer.") }
    }

    private func group<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).sectionLabelStyle().padding(.leading, 4)
            VStack(alignment: .leading, spacing: 16) { content() }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .ankoCard(AnkoColor.surface2)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
            Spacer()
            Text(value).font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurface)
        }
    }

    private func row(_ title: String, icon: String, destructive: Bool = false) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).frame(width: 22)
            Text(title).font(AnkoFont.bodyLarge)
            Spacer()
        }
        .foregroundStyle(destructive ? Color(hex: 0xFFB4AB) : AnkoColor.onSurface)
        .contentShape(Rectangle())
    }

    private func restoreSeeds() {
        let existing = Set(decks.map(\.name))
        let missing = Set(SeedData.decks.filter { !existing.contains(DeckPath.normalize($0.name)) }.map(\.id))
        SeedData.install(missing, in: context)
        message = missing.isEmpty ? "Los mazos precargados ya están instalados." : "Se restauraron \(missing.count) mazos."
    }

    private func resetProgress() {
        for card in decks.flatMap(\.cards) {
            card.state = .new; card.due = .now; card.interval = 0; card.ease = 2.5
            card.reps = 0; card.lapses = 0; card.step = 0; card.lastReviewedAt = nil
        }
        try? context.delete(model: ReviewLog.self)
        try? context.save()
        message = "Progreso reiniciado."
    }

    private func eraseAll() {
        try? context.delete(model: Card.self)
        try? context.delete(model: Deck.self)
        try? context.delete(model: ReviewLog.self)
        try? context.save()
        message = "Se borraron todos los datos."
    }
}
