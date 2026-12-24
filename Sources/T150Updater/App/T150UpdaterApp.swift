import SwiftUI
import AppKit

@main
struct T150UpdaterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = UpdateModel()

    var body: some Scene {
        Window("T150 Firmware Updater", id: "main") {
            ContentView(model: model)
                .onAppear { delegate.model = model; delegate.protectWindows() }
                .frame(minWidth: 860, minHeight: 640)
        }
        .defaultSize(width: 960, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Choose Installer…", action: model.chooseInstaller)
                    .keyboardShortcut("o").disabled(!model.canChooseInstaller)
            }
            CommandGroup(replacing: .help) {
                Button("T150 Firmware Updater Help") { model.help = model.helpForState }
                Button("Thrustmaster's Support Page", action: model.showSupportPage)
                Button("Show All Backups", action: model.showAllSessions)
            }
        }
    }
}

/// SwiftUI owns all state. AppKit is used only for native lifecycle guards.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    weak var model: UpdateModel?
    private var explaining = false
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        protectWindows()
    }
    func protectWindows() { for window in NSApp.windows where window.canBecomeMain { window.delegate = self } }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard refuse() else { return .terminateNow }
        return .terminateCancel
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { !refuse() }
    /// While something runs the app stays open, and says why: a silent refusal invites a
    /// forced quit, which is worse.
    private func refuse() -> Bool {
        guard let model, model.busy else { return false }
        guard !explaining else { return true }
        explaining = true; defer { explaining = false }
        let alert = NSAlert()
        let writing = model.stage == .updating
        alert.messageText = writing ? "The app is working on the wheel" : "Please wait a moment"
        alert.informativeText = writing
            ? "Do not force it to quit and do not unplug anything. You can close it as soon as the result is shown."
            : "The current step ends by itself. You can close the app after that."
        alert.addButton(withTitle: "OK")
        // Not a sheet: with Help open, a sheet would wait unseen until Help is closed.
        alert.runModal()
        return true
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
