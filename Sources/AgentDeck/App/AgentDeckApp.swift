import SwiftUI

@main
struct AgentDeckApp: App {
    @State private var model: AppModel

    init() {
        let model = AppModel()
        model.start()
        _model = State(initialValue: model)
    }

    var body: some Scene {
        MenuBarExtra {
            SessionMenu(model: model)
        } label: {
            MenuBarLabel(needsYouCount: model.store.needsYouCount)
        }
        .menuBarExtraStyle(.window)
    }
}
