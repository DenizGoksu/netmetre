import SwiftUI
import SwiftData

@main
struct NetmetreApp: App {
    @State private var state: AppState
    private let container: ModelContainer

    init() {
        let state = AppState()
        // Denemeler cihazda saklanır. iCloud eşitlemesi sonraki sürümde.
        container = try! ModelContainer(for: Deneme.self, configurations: ModelConfiguration(cloudKitDatabase: .none))
        _state = State(initialValue: state)
        #if DEBUG
        DebugSupport.seedIfRequested(state: state, container: container)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if state.isOnboarded {
                    MainTabView()
                } else {
                    OnboardingView()
                }
            }
            .environment(state)
            .tint(Theme.ink)
            .animation(.default, value: state.isOnboarded)
            .task { await state.refreshCatalog() }
        }
        .modelContainer(container)
    }
}

struct MainTabView: View {
    enum Tab: String { case home, denemeler, calis, ayarlar }
    @State private var tab: Tab = {
        #if DEBUG
        DebugSupport.initialTab.flatMap(Tab.init(rawValue:)) ?? .home
        #else
        .home
        #endif
    }()

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("Ana sayfa", systemImage: "house") }
                .tag(Tab.home)
            DenemelerView()
                .tabItem { Label("Denemeler", systemImage: "chart.bar") }
                .tag(Tab.denemeler)
            ComingSoonView(title: "Çalış", text: "Pomodoro, süreli soru çözme ve soru sayacı bir sonraki adımda geliyor.")
                .tabItem { Label("Çalış", systemImage: "timer") }
                .tag(Tab.calis)
            SettingsView()
                .tabItem { Label("Ayarlar", systemImage: "slider.horizontal.3") }
                .tag(Tab.ayarlar)
        }
    }
}

/// Henüz yazılmamış sekmeler için.
struct ComingSoonView: View {
    let title: String
    let text: String

    var body: some View {
        ContentUnavailableView(title, systemImage: "hammer", description: Text(text))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
    }
}
