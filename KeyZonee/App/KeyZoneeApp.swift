import SwiftUI

@main
struct KeyZoneeApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Brand.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            // The keyboard may have been enabled, or may have changed settings, meanwhile.
            if phase == .active { model.refresh() }
        }
    }
}
