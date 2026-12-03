import SwiftUI
import SwiftData

struct RootView: View {
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    var body: some View {
        ZStack {
            AnkoColor.background.ignoresSafeArea()
            if hasOnboarded {
                MainShell()
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: hasOnboarded)
    }
}

/// Contenedor principal: contenido de la pestaña + barra de navegación inferior.
struct MainShell: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        VStack(spacing: 0) {
            ZStack {
                switch state.tab {
                case .decks:
                    NavigationStack(path: $state.decksPath) {
                        HomeView()
                            .navigationDestination(for: Route.self) { route in
                                switch route {
                                case .folder(let path): FolderView(path: path)
                                case .deck(let id): DeckDetailView(deckID: id)
                                }
                            }
                    }
                case .progress:
                    StatsView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if state.tab != .decks || state.decksPath.isEmpty {
                NavigationBar(selection: $state.tab)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.decksPath.isEmpty)
        .background(AnkoColor.background.ignoresSafeArea())
        .sheet(isPresented: $state.showImport) {
            ImportView()
        }
    }
}

/// Barra de navegación inferior Material 3 (indicador en forma de píldora).
struct NavigationBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let selected = tab == selection
                Button {
                    withAnimation(.snappy) { selection = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: selected ? tab.selectedIcon : tab.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 64, height: 32)
                            .background(selected ? AnkoColor.primaryContainer : .clear, in: Capsule())
                            .foregroundStyle(selected ? AnkoColor.onPrimaryContainer : AnkoColor.onSurfaceVariant)
                        Text(tab.title)
                            .font(AnkoFont.labelMedium)
                            .foregroundStyle(selected ? AnkoColor.onSurface : AnkoColor.onSurfaceVariant)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(AnkoColor.surface1.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(AnkoColor.outlineVariant).frame(height: 0.5) }
    }
}
