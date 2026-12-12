import AppKit
import SwiftUI

@main
enum EntryPoint {
    @MainActor
    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let name = URL(filePath: CommandLine.arguments[0]).lastPathComponent
        if name == "pulso" || !arguments.isEmpty {
            exit(PulsoCLI.run(arguments))
        }
        PulsoApp.main()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = PulsoModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct PulsoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("Pulso", id: "pulso") {
            Dashboard(model: delegate.model)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 980, height: 652)
        .commands {
            CommandGroup(after: .windowArrangement) {
                Button("Abrir Pulso", action: showWindow)
                    .keyboardShortcut(",", modifiers: .command)
            }
        }

        MenuBarExtra("Pulso", systemImage: "waveform") {
            Button("Abrir Pulso", action: showWindow)
            Button("Testar som de conclusão") {
                delegate.model.playSample(delegate.model.preferences[.completed].tone)
            }
            Divider()
            Button("Encerrar Pulso") { NSApp.terminate(nil) }
        }
    }

    private func showWindow() {
        openWindow(id: "pulso")
        NSApp.activate()
    }
}
