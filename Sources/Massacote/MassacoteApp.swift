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
    private var mascotSetup: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if model.preferences.mascot == nil {
            showMascotSetup()
        } else {
            model.start()
        }
    }

    func settingsCanOpen() -> Bool {
        guard model.preferences.mascot != nil else {
            showMascotSetup()
            return false
        }
        return true
    }

    private func showMascotSetup() {
        let window: NSWindow
        if let mascotSetup {
            window = mascotSetup
        } else {
            window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 538),
                              styleMask: [.titled], backing: .buffered, defer: false)
            window.title = "Boas-vindas ao Massacote"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: MascotSetup(model: model) { [weak self] mascot in
                guard let self else { return }
                model.preferences.mascot = mascot
                mascotSetup?.close()
                mascotSetup = nil
                NSApp.setActivationPolicy(.accessory)
                model.start()
            })
            window.center()
            mascotSetup = window
        }
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsCanOpen()
    }
}

struct MassacoteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Massacote", id: "settings") {
            Dashboard(model: delegate.model)
                .preferredColorScheme(.dark)
                .background(SettingsWindowLifecycle())
        }
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 980, height: 652)
        .commands {
            CommandGroup(after: .windowArrangement) {
                SettingsButton(delegate: delegate)
                    .keyboardShortcut(",", modifiers: .command)
            }
        }

        MenuBarExtra("Massacote", systemImage: "pawprint.fill") {
            SettingsButton(delegate: delegate)
            Button("Testar som de conclusão") {
                delegate.model.playSample(delegate.model.preferences[.completed].tone)
            }
            Divider()
            Button("Encerrar Massacote") { NSApp.terminate(nil) }
        }
    }
}

private struct SettingsButton: View {
    let delegate: AppDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Configurações…") {
            guard delegate.settingsCanOpen() else { return }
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
