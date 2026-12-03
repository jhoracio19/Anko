import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Pantalla 7: importar .apkg.
struct ImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState

    enum Phase: Equatable {
        case idle
        case importing(Double)
        case success(count: Int, deckName: String, deckID: UUID)
        case failure(String)
    }

    @State private var showPicker = false
    @State private var fileName: String?
    @State private var fileSize: Int64 = 0
    @State private var phase: Phase = .idle

    private static let apkgTypes: [UTType] = [UTType(filenameExtension: "apkg"), .zip, .data].compactMap { $0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    ImportIllustration()
                        .padding(.top, 12)

                    VStack(spacing: 6) {
                        Text("Trae tus mazos a Anko")
                            .font(AnkoFont.headlineSmall)
                            .foregroundStyle(AnkoColor.onSurface)
                        Text("Importa un archivo .apkg exportado desde Anki. Anko leerá sus tarjetas, plantillas e imágenes.")
                            .font(AnkoFont.bodyMedium)
                            .foregroundStyle(AnkoColor.onSurfaceVariant)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        showPicker = true
                    } label: {
                        Label("Seleccionar archivo", systemImage: "folder")
                    }
                    .buttonStyle(FilledButtonStyle())
                    .disabled(isImporting)

                    if let fileName { fileCard(fileName) }

                    switch phase {
                    case .success(let count, let name, let id):
                        successCard(count: count, name: name, id: id)
                    case .failure(let message):
                        errorCard(message)
                    default:
                        EmptyView()
                    }

                    Label("Todo se guarda localmente en este dispositivo", systemImage: "lock.iphone")
                        .font(AnkoFont.bodyMedium)
                        .foregroundStyle(AnkoColor.onSurfaceVariant)
                        .padding(.top, 4)
                }
                .padding(20)
            }
            .background(AnkoColor.background.ignoresSafeArea())
            .navigationTitle("Importar .apkg")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .disabled(isImporting)
                }
            }
            .fileImporter(isPresented: $showPicker, allowedContentTypes: Self.apkgTypes) { result in
                switch result {
                case .success(let url): start(url)
                case .failure(let error): phase = .failure(error.localizedDescription)
                }
            }
        }
        .interactiveDismissDisabled(isImporting)
        .presentationBackground(AnkoColor.background)
    }

    private var isImporting: Bool { if case .importing = phase { true } else { false } }

    // MARK: Tarjetas de estado

    private func fileCard(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: "doc.zipper")
                    .font(.system(size: 22))
                    .foregroundStyle(AnkoColor.onPrimaryContainer)
                    .frame(width: 44, height: 44)
                    .background(AnkoColor.primaryContainer, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(AnkoFont.titleMedium).foregroundStyle(AnkoColor.onSurface).lineLimit(1)
                    Text(ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file))
                        .font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                }
                Spacer()
            }
            if case .importing(let p) = phase {
                HStack {
                    Text("Importando tarjetas…").font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
                    Spacer()
                    Text("\(Int(p * 100))%").font(AnkoFont.labelLarge).monospacedDigit().foregroundStyle(AnkoColor.primary)
                }
                LinearBar(progress: p, height: 6)
            }
        }
        .padding(16)
        .ankoCard(AnkoColor.surface2)
    }

    private func successCard(count: Int, name: String, id: UUID) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(AnkoColor.primary)
                Text("\(count) tarjetas importadas en «\(name)»")
                    .font(AnkoFont.titleMedium)
                    .foregroundStyle(AnkoColor.onPrimaryContainer)
            }
            Button("Ver mazo") {
                dismiss()
                appState.tab = .decks
                appState.decksPath = [.deck(id)]
            }
            .buttonStyle(TonalButtonStyle())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AnkoColor.primaryContainer.opacity(0.6), in: RoundedRectangle(cornerRadius: AnkoRadius.large))
        .overlay(RoundedRectangle(cornerRadius: AnkoRadius.large).strokeBorder(AnkoColor.primary.opacity(0.4)))
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color(hex: 0xFFB4AB))
            Text(message)
                .font(AnkoFont.bodyMedium)
                .foregroundStyle(AnkoColor.onSurface)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ankoCard(AnkoColor.surface2)
    }

    // MARK: Importación

    private func start(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        // Copia local para no depender del acceso con alcance de seguridad.
        let local = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".apkg")
        do {
            try FileManager.default.copyItem(at: url, to: local)
        } catch {
            if access { url.stopAccessingSecurityScopedResource() }
            phase = .failure("No se pudo leer el archivo: \(error.localizedDescription)")
            return
        }
        if access { url.stopAccessingSecurityScopedResource() }

        fileName = url.lastPathComponent
        fileSize = (try? FileManager.default.attributesOfItem(atPath: local.path)[.size] as? Int64) ?? 0
        phase = .importing(0)

        Task {
            do {
                let decks = try await Task.detached(priority: .userInitiated) {
                    try ApkgImporter.parse(url: local) { p in
                        Task { @MainActor in
                            if case .importing = phase { phase = .importing(p) }
                        }
                    }
                }.value
                try? FileManager.default.removeItem(at: local)
                try await save(decks)
            } catch {
                try? FileManager.default.removeItem(at: local)
                phase = .failure(error.localizedDescription)
            }
        }
    }

    @MainActor
    private func save(_ imported: [ImportedDeck]) async throws {
        let total = imported.reduce(0) { $0 + $1.cards.count }
        var inserted = 0
        var first: Deck?
        for item in imported {
            let deck = Deck(name: item.name, icon: "square.stack.3d.up.fill", css: item.css, isImported: true)
            context.insert(deck)
            if first == nil { first = deck }
            for (i, c) in item.cards.enumerated() {
                let card = Card(front: c.front, back: c.back, isHTML: true, ordinal: i + 1)
                card.deck = deck
                context.insert(card)
                inserted += 1
                if inserted % 200 == 0 {
                    phase = .importing(0.9 + 0.1 * Double(inserted) / Double(total))
                    await Task.yield()
                }
            }
        }
        try context.save()
        guard let first else { throw ApkgError.empty }
        let name = imported.count == 1 ? first.title : (DeckPath.split(first.name).first ?? first.title)
        withAnimation { phase = .success(count: total, deckName: name, deckID: first.id) }
    }
}

/// Ilustración: archivo .APKG → Anko.
private struct ImportIllustration: View {
    var body: some View {
        HStack(spacing: 18) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AnkoColor.surface3)
                        .frame(width: 64, height: 80)
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AnkoColor.outline))
                    Image(systemName: "doc.zipper")
                        .font(.system(size: 26))
                        .foregroundStyle(AnkoColor.onSurfaceVariant)
                        .frame(width: 64, height: 80)
                }
                Text(".APKG").font(AnkoFont.labelMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
            }
            Image(systemName: "arrow.right")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(AnkoColor.primary)
            VStack(spacing: 6) {
                AnkoLogo(size: 80)
                Text("Anko").font(AnkoFont.labelMedium).foregroundStyle(AnkoColor.onPrimaryContainer)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(AnkoColor.surface1, in: RoundedRectangle(cornerRadius: AnkoRadius.xl))
    }
}
