import AppKit
import Combine
import SwiftUI

final class DraggableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = FocusModel()
    let social = SocialModel.createDefault()
    var overlayWindow: NSWindow?
    var controlWindow: NSWindow?
    var dexWindow: NSWindow?
    var friendsWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenu()
        guard let screen = NSScreen.main else { return }

        let overlay = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = false
        overlay.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        overlay.ignoresMouseEvents = true
        overlay.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        overlay.contentView = NSHostingView(rootView: OverlayView(model: model, social: social))
        overlay.setFrame(screen.frame, display: true)
        overlay.orderFrontRegardless()
        self.overlayWindow = overlay

        let panelSize = NSSize(width: 260, height: 280)
        let panelOrigin = NSPoint(
            x: screen.frame.midX - panelSize.width / 2,
            y: screen.frame.midY - panelSize.height / 2
        )
        let control = DraggableWindow(
            contentRect: NSRect(origin: panelOrigin, size: panelSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        control.isOpaque = false
        control.backgroundColor = .clear
        control.hasShadow = true
        control.level = .floating
        control.isMovableByWindowBackground = true
        control.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        control.contentView = NSHostingView(
            rootView: ControlView(model: model, social: social, onQuit: { NSApp.terminate(nil) })
        )
        control.makeKeyAndOrderFront(nil)
        self.controlWindow = control

        let dexSize = NSSize(width: 340, height: 440)
        let dexOrigin = NSPoint(
            x: screen.frame.maxX - dexSize.width - 40,
            y: screen.frame.midY - dexSize.height / 2
        )
        let dex = DraggableWindow(
            contentRect: NSRect(origin: dexOrigin, size: dexSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        dex.isOpaque = false
        dex.backgroundColor = .clear
        dex.hasShadow = true
        dex.level = .floating
        dex.isMovableByWindowBackground = true
        dex.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        dex.contentView = NSHostingView(rootView: DexView(model: model, social: social))
        dex.orderFront(nil)
        self.dexWindow = dex

        let friendsSize = NSSize(width: 320, height: 480)
        let friendsOrigin = NSPoint(
            x: screen.frame.minX + 40,
            y: screen.frame.midY - friendsSize.height / 2
        )
        let friends = DraggableWindow(
            contentRect: NSRect(origin: friendsOrigin, size: friendsSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        friends.isOpaque = false
        friends.backgroundColor = .clear
        friends.hasShadow = true
        friends.level = .floating
        friends.isMovableByWindowBackground = true
        friends.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        friends.contentView = NSHostingView(rootView: FriendsView(model: model, social: social))
        self.friendsWindow = friends

        model.$dexVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                if visible {
                    self?.dexWindow?.orderFront(nil)
                } else {
                    self?.dexWindow?.orderOut(nil)
                }
            }
            .store(in: &cancellables)

        social.$friendsVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                if visible {
                    self?.friendsWindow?.makeKeyAndOrderFront(nil)
                } else {
                    self?.friendsWindow?.orderOut(nil)
                }
            }
            .store(in: &cancellables)

        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(
            NSMenuItem(title: "displayDog 종료",
                       action: #selector(NSApplication.terminate(_:)),
                       keyEquivalent: "q")
        )
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)
        NSApp.mainMenu = mainMenu
    }
}
