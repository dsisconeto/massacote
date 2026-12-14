import AppKit
import SwiftUI

@main
enum EntryPoint {
    @MainActor
    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let name = URL(filePath: CommandLine.arguments[0]).lastPathComponent
        if name == "massacote" || !arguments.isEmpty {
            exit(MassacoteCLI.run(arguments))
        }
        MassacoteApp.main()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = MassacoteModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if model.preferences.mascot == nil {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            model.start()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct MassacoteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Massacote", id: "settings") {
            SettingsContent(model: delegate.model)
                .preferredColorScheme(.dark)
                .background(SettingsWindowLifecycle())
        }
        .defaultLaunchBehavior(delegate.model.preferences.mascot == nil ? .presented : .suppressed)
        .restorationBehavior(.disabled)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 980, height: 652)
        .commands {
            CommandGroup(after: .windowArrangement) {
                SettingsButton()
                    .keyboardShortcut(",", modifiers: .command)
            }
        }

        MenuBarExtra("Massacote", systemImage: "pawprint.fill") {
            SettingsButton()
            Button("Testar som de conclusão") {
                delegate.model.playSample(delegate.model.preferences[.completed].tone)
            }
            Divider()
            Button("Encerrar Massacote") { NSApp.terminate(nil) }
        }
    }
}

private struct SettingsContent: View {
    @ObservedObject var model: MassacoteModel
    @State private var startsAtIntegration = false

    var body: some View {
        if model.preferences.mascot == nil {
            MascotSetup(model: model) { mascot in
                startsAtIntegration = true
                model.preferences.mascot = mascot
                model.start()
            }
        } else {
            Dashboard(model: model, startsAtIntegration: startsAtIntegration)
        }
    }
}

private struct SettingsButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Configurações…") {
            NSApp.setActivationPolicy(.regular)
            Task { @MainActor in
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }
}

private struct SettingsWindowLifecycle: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowObserver { WindowObserver() }

    func updateNSView(_ nsView: WindowObserver, context: Context) {}

    final class WindowObserver: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
            guard let window else { return }
            center.addObserver(self, selector: #selector(windowWillClose),
                               name: NSWindow.willCloseNotification, object: window)
        }

        @objc private func windowWillClose() {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
