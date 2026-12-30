import AppKit
import CameraKit
import SwiftUI

/// A transient NSPopover gives a definite close callback, including dismissal
/// by clicking outside. The diagnostics window owns a separate lifetime.
@main @MainActor
final class CamPreflightApp: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private let run = RunController(ExternalCameras())
    private let popover = NSPopover()
    private var status: NSStatusItem?
    private var window: NSWindow?
    private var waitingToQuit = false

    static func main() {
        let app = NSApplication.shared
        let delegate = CamPreflightApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status = item
        item.button?.target = self
        item.button?.action = #selector(toggle)
        updateIcon(false)
        run.activityChanged = { [weak self] active in
            self?.updateIcon(active)
            if !active, self?.waitingToQuit == true {
                DispatchQueue.main.async { NSApp.reply(toApplicationShouldTerminate: true) }
            }
        }
        popover.behavior = .transient
        popover.delegate = self
        popover.animates = false
        popover.contentViewController = NSHostingController(rootView: QuickLookView(run: run) { [weak self] in
            self?.showWindow()
        })
    }

    private func updateIcon(_ active: Bool) {
        let label = active ? "CamPreflight · Test or preview active" : "CamPreflight"
        let icon = active ? "video.fill" : "web.camera"
        status?.button?.image = NSImage(systemSymbolName: icon, accessibilityDescription: label)
        status?.button?.imagePosition = .imageLeading
        status?.button?.title = active ? " ON" : ""
        status?.button?.toolTip = label
    }

    @objc private func toggle() {
        guard let button = status?.button else { return }
        if popover.isShown { popover.performClose(nil); return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        Task { await run.refresh() }
    }

    func popoverWillClose(_ notification: Notification) { run.closePreview() }

    private func showWindow() {
        run.closePreview()
        popover.performClose(nil)
        if window == nil {
            let panel = NSWindow(contentViewController: NSHostingController(rootView: PreflightView(run: run)))
            panel.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            panel.title = "CamPreflight"
            panel.isReleasedWhenClosed = false
            panel.isRestorable = false
            panel.delegate = self
            panel.setContentSize(NSSize(width: 650, height: 725))
            panel.center()
            window = panel
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        Task { await run.refresh() }
    }

    func windowWillClose(_ notification: Notification) { run.cancel() }
    func windowWillMiniaturize(_ notification: Notification) { run.cancel() }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard run.busy else { return .terminateNow }
        waitingToQuit = true
        run.cancel()
        return .terminateLater
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
