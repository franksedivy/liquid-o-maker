import SwiftUI
import LiquidOSurface

@main
struct LiquidOMakerApp: App {
    @State private var studio = Studio()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("Liquid O Maker", id: "editor") {
            Controls(studio: studio)
                .onAppear { openWindow(id: "phone-preview") }
        }
        .defaultSize(width: 720, height: 510)
        .defaultPosition(.leading)
        .restorationBehavior(.disabled)

        Window("Phone Preview", id: "phone-preview") {
            PhonePreview(studio: studio)
        }
        .defaultSize(width: 560, height: 690)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.trailing)
        .restorationBehavior(.disabled)
    }
}
