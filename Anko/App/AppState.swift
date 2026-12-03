import SwiftUI
import Observation

enum AppTab: Int, CaseIterable {
    case decks, progress, settings
    var title: String {
        switch self {
        case .decks: "Mazos"
        case .progress: "Progreso"
        case .settings: "Ajustes"
        }
    }
    var icon: String {
        switch self {
        case .decks: "rectangle.stack"
        case .progress: "chart.bar"
        case .settings: "gearshape"
        }
    }
    var selectedIcon: String {
        switch self {
        case .decks: "rectangle.stack.fill"
        case .progress: "chart.bar.fill"
        case .settings: "gearshape.fill"
        }
    }
}

enum Route: Hashable {
    case folder([String])
    case deck(UUID)
}

/// Estado de navegación compartido entre pantallas.
@Observable
final class AppState {
    var tab: AppTab = .decks
    var decksPath: [Route] = []
    var showImport = false
}
