import SwiftUI
import SwiftData

/// Pantalla 1: bienvenida y selección de mazos precargados.
struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @AppStorage("hasOnboarded") private var hasOnboarded = false
    @State private var selected: Set<String> = Set(SeedData.decks.map(\.id))

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 10) {
                    AnkoLogo(size: 72)
                        .padding(.top, 16)
                    Text("Anko")
                        .font(AnkoFont.displaySmall)
                        .foregroundStyle(AnkoColor.onSurface)
                    Text("Aprende hoy. Recuérdalo mañana.")
                        .font(AnkoFont.titleMedium)
                        .foregroundStyle(AnkoColor.onPrimaryContainer)
                    Text("Repetición espaciada para estudiantes de TI")
                        .font(AnkoFont.bodyMedium)
                        .foregroundStyle(AnkoColor.onSurfaceVariant)
                }
                .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("MAZOS PRECARGADOS").sectionLabelStyle()
                        Spacer()
                        Text("\(selected.count) de \(SeedData.decks.count)")
                            .font(AnkoFont.labelMedium)
                            .foregroundStyle(AnkoColor.onSurfaceVariant)
                    }
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(SeedData.decks) { seed in
                            SeedTile(seed: seed, selected: selected.contains(seed.id)) {
                                if selected.contains(seed.id) { selected.remove(seed.id) } else { selected.insert(seed.id) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Acciones fijas: siempre visibles sin desplazar.
            VStack(spacing: 10) {
                Button("Comenzar a estudiar") { finish(importAfter: false) }
                    .buttonStyle(FilledButtonStyle())
                    .disabled(selected.isEmpty)
                Button {
                    finish(importAfter: true)
                } label: {
                    Label("Importar un mazo .apkg", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(OutlinedButtonStyle())
                Label("Sin cuenta · Sin nube · 100% local", systemImage: "lock.shield")
                    .font(AnkoFont.bodyMedium)
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .background(AnkoColor.background.opacity(0.97).ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { Rectangle().fill(AnkoColor.outlineVariant).frame(height: 0.5) }
        }
        .background(AnkoColor.background.ignoresSafeArea())
    }

    private func finish(importAfter: Bool) {
        let existing = (try? context.fetchCount(FetchDescriptor<Deck>())) ?? 0
        if existing == 0 { SeedData.install(selected, in: context) }
        hasOnboarded = true
        if importAfter {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { appState.showImport = true }
        }
    }
}

private struct SeedTile: View {
    let seed: SeedDeck
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    IconTile(systemName: seed.icon, size: 36)
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(selected ? AnkoColor.primary : AnkoColor.outline)
                }
                Text(seed.shortPath)
                    .font(AnkoFont.labelLarge)
                    .foregroundStyle(AnkoColor.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
                Text("\(seed.count) tarjetas")
                    .font(AnkoFont.bodyMedium)
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
            }
            .padding(12)
            .background(selected ? AnkoColor.surface3 : AnkoColor.surface1,
                        in: RoundedRectangle(cornerRadius: AnkoRadius.large, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AnkoRadius.large, style: .continuous)
                .strokeBorder(selected ? AnkoColor.primary.opacity(0.6) : AnkoColor.outlineVariant, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: selected)
    }
}
