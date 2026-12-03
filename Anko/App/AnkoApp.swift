import SwiftUI
import SwiftData

@main
struct AnkoApp: App {
    /// Contenedor SwiftData local (sin CloudKit).
    let container: ModelContainer = {
        let schema = Schema([Deck.self, Card.self, ReviewLog.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false,
                                        cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("No se pudo crear el almacenamiento local: \(error)")
        }
    }()

    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .preferredColorScheme(.dark)
                .tint(AnkoColor.primary)
        }
        .modelContainer(container)
    }
}
