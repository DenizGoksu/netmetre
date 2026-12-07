import SwiftUI

@main
struct NetmetreApp: App {
    @State private var state = AppState()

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
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Ana sayfa", systemImage: "house") }
            ComingSoonView(title: "Denemeler", text: "Deneme ekleme, net grafikleri ve ders ders analiz bir sonraki adımda geliyor.")
                .tabItem { Label("Denemeler", systemImage: "chart.bar") }
            ComingSoonView(title: "Çalış", text: "Pomodoro, süreli soru çözme ve soru sayacı bir sonraki adımda geliyor.")
                .tabItem { Label("Çalış", systemImage: "timer") }
            SettingsView()
                .tabItem { Label("Ayarlar", systemImage: "slider.horizontal.3") }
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
