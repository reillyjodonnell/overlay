import AppKit
import SwiftUI
import Combine   // <-- add this

final class HUDPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}


@MainActor
final class OverlayController: ObservableObject {
    private let bun: NDJSONClient

       init(bun: NDJSONClient) {
           self.bun = bun
       }
    
    
    
    
    // UI state
    @Published var objective: String = ""
    @Published var activityLine: String = "Idle"
    @Published var isPinned: Bool = false {
        didSet { updateVisibility() }
    }

    // Hover tracking
    @Published var isHoveringHandle: Bool = false {
        didSet { updateVisibility() }
    }
    @Published var isHoveringHUD: Bool = false {
        didSet { updateVisibility() }
    }

    // Windows
    private var handlePanel: NSPanel?
    private var hudPanel: NSPanel?

    // Hide debounce
    private var hideWorkItem: DispatchWorkItem?

    // Layout
    private let handleWidth: CGFloat = 18
    private let hudSize = CGSize(width: 360, height: 260)
    private let revealDelay: TimeInterval = 0.05
    private let hideDelay: TimeInterval = 0.18

    func start() {
        createHandlePanel()
        createHUDPanel()
        positionPanels()

        // Start hidden (HUD offscreen) with handle visible
        hideHUD(animated: false)
        showHandle()

        // If you want it to look "alive" immediately:
        activityLine = "Ready"
    }

    // MARK: - Visibility logic

    func updateVisibility() {
        // Cancel pending hides if user comes back
        hideWorkItem?.cancel()
        hideWorkItem = nil

        if isPinned {
            showHUD(animated: true)
            return
        }

        if isHoveringHandle || isHoveringHUD {
            // slight delay to avoid accidental flicker
            DispatchQueue.main.asyncAfter(deadline: .now() + revealDelay) { [weak self] in
                self?.showHUD(animated: true)
            }
        } else {
            let work = DispatchWorkItem { [weak self] in
                self?.hideHUD(animated: true)
            }
            hideWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + hideDelay, execute: work)
        }
    }

    // MARK: - Panels
    private func createHandlePanel() {
        let panel = makeHandlePanel(size: .init(width: handleWidth, height: 240))
        panel.contentView = NSHostingView(rootView: HandleView().environmentObject(self))
        handlePanel = panel
        panel.orderFrontRegardless()
    }

    private func createHUDPanel() {
        let panel = makeHUDPanel(size: hudSize)
        panel.contentView = NSHostingView(rootView: ContentView().environmentObject(self))
        hudPanel = panel
        panel.orderFrontRegardless()
    }

    private func makePanel(size: CGSize, ignoresMouse: Bool) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = ignoresMouse

        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true

        return panel
    }
    
    private func makeHandlePanel(size: CGSize) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        return panel
    }

    private func makeHUDPanel(size: CGSize) -> NSPanel {
        let panel = HUDPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless], // <-- IMPORTANT: remove nonactivatingPanel
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        return panel
    }

    private func showHandle() {
        guard let handlePanel else { return }
        handlePanel.orderFrontRegardless()
    }

    // MARK: - Positioning + animation

    private func positionPanels() {
        guard let screen = NSScreen.main?.visibleFrame else { return }

        // Handle: right edge, vertically centered-ish but tall enough to hit
        if let handlePanel {
            let handleHeight: CGFloat = 220
            let x = screen.maxX - handleWidth
            let y = screen.midY - handleHeight / 2
            handlePanel.setFrame(NSRect(x: x, y: y, width: handleWidth, height: handleHeight), display: true)
        }

        // HUD: same vertical center as handle
        if let hudPanel, let handlePanel {
            let y = handlePanel.frame.midY - hudSize.height / 2
            // Visible position (drawer open):
            let visibleX = screen.maxX - hudSize.width
            hudPanel.setFrame(NSRect(x: visibleX, y: y, width: hudSize.width, height: hudSize.height), display: true)
        }
    }

    func showHUD(animated: Bool) {
        guard let screen = NSScreen.main?.visibleFrame, let hudPanel, let handlePanel else { return }
        let y = handlePanel.frame.midY - hudSize.height / 2
        let visibleX = screen.maxX - hudSize.width

        let target = NSRect(x: visibleX, y: y, width: hudSize.width, height: hudSize.height)
        animate(panel: hudPanel, to: target, animated: animated)
        
        hudPanel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        hudPanel.makeKey()

    }

    func hideHUD(animated: Bool) {
        guard let screen = NSScreen.main?.visibleFrame, let hudPanel, let handlePanel else { return }
        let y = handlePanel.frame.midY - hudSize.height / 2

        // Move fully offscreen to the right
        let hiddenX = screen.maxX + 2
        let target = NSRect(x: hiddenX, y: y, width: hudSize.width, height: hudSize.height)
        animate(panel: hudPanel, to: target, animated: animated)
    }

    private func animate(panel: NSPanel, to frame: NSRect, animated: Bool) {
        if !animated {
            panel.setFrame(frame, display: true)
            return
        }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(frame, display: true)
        }
    }
    
    // MARK: input
    func submitObjective() {
            let trimmed = objective.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
        
            bun.send(method: "setObjective", params: ["text": trimmed]) { [weak self] result in
                // This completion may be called off-main depending on how your NDJSONClient reads stdout.
                DispatchQueue.main.async {
                    switch result {
                    case .success(let value):
                        self?.activityLine = "Bun ack: \(value)"
                    case .failure(let error):
                        self?.activityLine = "Send failed: \(error)"
                    }
                }
            }
        }
    
}
