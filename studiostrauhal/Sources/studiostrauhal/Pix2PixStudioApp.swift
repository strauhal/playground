import SwiftUI

@main
struct StudioStrauhalApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var canny = StudioState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(canny)
                .frame(minWidth: 980, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") {
                    switch appState.page {
                    case .canny: canny.choose()
                    case .batch: appState.chooseImageFolder()
                    default: appState.chooseInputImage()
                    }
                }.disabled(appState.isWorking || canny.busy)
                    .keyboardShortcut("o")
            }
            CommandGroup(after: .importExport) {
                Button("Export Folder…") {
                    switch appState.page {
                    case .batch: appState.exportImageFolder(parameters: canny.parameters)
                    case .canny: canny.export(sequence: canny.duration > 0)
                    default: appState.saveResultAs()
                    }
                }.keyboardShortcut("e").disabled(appState.isWorking || canny.busy)

                Button("Reveal Output Folder") { appState.revealOutputFolder() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }
    }
}
