import AppKit
import SwiftUI

private final class AboudiPanel: NSPanel {
    override var canBecomeKey: Bool {
        true
    }
}

@MainActor
final class MenuBarPanelController: NSObject {
    private let panelSize = NSSize(width: 400, height: 560)
    private let assistantViewModel: AssistantViewModel
    private let quitApplication: () -> Void

    private var statusItem: NSStatusItem?
    private var panel: NSPanel?
    private var outsideClickMonitor: Any?

    init(
        assistantViewModel: AssistantViewModel,
        quitApplication: @escaping () -> Void
    ) {
        self.assistantViewModel = assistantViewModel
        self.quitApplication = quitApplication
        super.init()
        configureStatusItem()
    }

    private func configureStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.squareLength
        )

        guard let button = statusItem.button else {
            return
        }

        button.image = NSImage(
            systemSymbolName: "waveform.circle.fill",
            accessibilityDescription: "Open Aboudi"
        )
        button.image?.isTemplate = true
        button.target = self
        button.action = #selector(togglePanel)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        self.statusItem = statusItem
    }

    @objc
    private func togglePanel() {
        if NSApplication.shared.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
            return
        }

        if panel?.isVisible == true {
            if !assistantViewModel.isTranscribing {
                hidePanel()
            }
        } else {
            showPanel()
        }
    }

    func showPanel() {
        if panel == nil {
            panel = makePanel()
        }

        positionPanel()
        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
        installOutsideClickMonitor()
    }

    private func hidePanel() {
        panel?.orderOut(nil)
        removeOutsideClickMonitor()
    }

    private func showStatusMenu() {
        guard let button = statusItem?.button else {
            return
        }

        let menu = NSMenu()
        let openItem = NSMenuItem(
            title: "Open Aboudi",
            action: #selector(openFromStatusMenu),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Aboudi",
            action: #selector(quitFromStatusMenu),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        menu.popUp(
            positioning: nil,
            at: NSPoint(x: 0, y: button.bounds.minY),
            in: button
        )
    }

    @objc
    private func openFromStatusMenu() {
        showPanel()
    }

    @objc
    private func quitFromStatusMenu() {
        quitApplication()
    }

    private func makePanel() -> NSPanel {
        let rootView = AboudiPanelView(
            assistantViewModel: assistantViewModel,
            closePanel: { [weak self] in
                self?.hidePanel()
            }
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: panelSize)

        let panel = AboudiPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.contentView = hostingView
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isExcludedFromWindowsMenu = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        return panel
    }

    private func positionPanel() {
        guard
            let panel,
            let statusButtonWindow = statusItem?.button?.window,
            let screen = statusButtonWindow.screen
        else {
            return
        }

        let statusItemFrame = statusButtonWindow.frame
        let visibleFrame = screen.visibleFrame
        let preferredX = statusItemFrame.midX - (panelSize.width / 2)
        let minimumX = visibleFrame.minX + 8
        let maximumX = visibleFrame.maxX - panelSize.width - 8
        let panelX = min(max(preferredX, minimumX), maximumX)
        let panelY = statusItemFrame.minY - panelSize.height - 7

        panel.setFrameOrigin(NSPoint(x: panelX, y: panelY))
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()

        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            guard
                let self,
                let panel = self.panel,
                !self.assistantViewModel.isTranscribing,
                !panel.frame.contains(NSEvent.mouseLocation)
            else {
                return
            }

            Task { @MainActor in
                self.hidePanel()
            }
        }
    }

    private func removeOutsideClickMonitor() {
        guard let outsideClickMonitor else {
            return
        }

        NSEvent.removeMonitor(outsideClickMonitor)
        self.outsideClickMonitor = nil
    }
}
