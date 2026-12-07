import SwiftUI
import SwiftData
import UserNotifications

@main
struct NetmetreApp: App {
    @State private var state: AppState
    @State private var study: StudyStore
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer

    init() {
        let state = AppState()
        // Denemeler ve çalışma kayıtları cihazda saklanır. iCloud eşitlemesi sonraki sürümde.
        let container = try! ModelContainer(for: Deneme.self, Calisma.self, configurations: ModelConfiguration(cloudKitDatabase: .none))
        self.container = container
        _state = State(initialValue: state)
        _study = State(initialValue: StudyStore(context: container.mainContext))
        UNUserNotificationCenter.current().delegate = ReminderPresenter.shared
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
            .environment(study)
            .tint(Theme.ink)
            .animation(.default, value: state.isOnboarded)
            .task { await state.refreshCatalog() }
            .task {
                // Sayaçlar saniyede bir kontrol edilir; hangi sekmede olunursa olsun biten tur kaydedilir.
                while !Task.isCancelled {
                    study.examID = state.examID ?? ""
                    study.tick()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            .onChange(of: scenePhase) { _, phase in if phase == .active { study.tick() } }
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
            CalisView()
                .tabItem { Label("Çalış", systemImage: "timer") }
                .tag(Tab.calis)
            SettingsView()
                .tabItem { Label("Ayarlar", systemImage: "slider.horizontal.3") }
                .tag(Tab.ayarlar)
        }
    }
}
