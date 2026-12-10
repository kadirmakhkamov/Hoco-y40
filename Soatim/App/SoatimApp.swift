import SwiftUI

@main
struct SoatimApp: App {
    @StateObject private var store = WatchStore.shared
    @StateObject private var findPhone = FindPhoneService.shared
    @StateObject private var weather = WeatherService.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        WatchStore.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(store.db)
                .environmentObject(findPhone)
                .environmentObject(weather)
                .tint(Color.brand)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active, store.isReady {
                store.refreshBattery()
                store.refreshToday()
            }
        }
    }
}
