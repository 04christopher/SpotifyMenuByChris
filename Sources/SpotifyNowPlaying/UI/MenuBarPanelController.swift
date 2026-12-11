import AppKit
import Combine
import SwiftUI

private final class DropdownPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PanelVisibilityState: ObservableObject {
    @Published var isVisible: Bool = false
}

@MainActor
final class MenuBarPanelController: NSObject {
    private let panel: DropdownPanel
    private let visibilityState = PanelVisibilityState()
    private let hostingView: NSHostingView<PopoverPlayerView>
    private weak var controller: SpotifyController?
    private var cancellables = Set<AnyCancellable>()

    private var glassBackingView: NSView?
    private var fallbackVisualEffectView: NSVisualEffectView?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var statusButtonProvider: (() -> NSStatusBarButton?)?
    private var settingsWindowRectProvider: (() -> NSRect?)?
    private var anchoredX: CGFloat?

    var isShown: Bool {
        panel.isVisible
    }

    init(
        controller: SpotifyController,
        updateChecker: UpdateChecker,
        statusButtonProvider: @escaping () -> NSStatusBarButton?,
        settingsWindowRectProvider: @escaping () -> NSRect?,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.controller = controller
        self.statusButtonProvider = statusButtonProvider
        self.settingsWindowRectProvider = settingsWindowRectProvider

        let rootView = PopoverPlayerView(
            controller: controller,
            updateChecker: updateChecker,
            visibilityState: visibilityState,
            onOpenSettings: onOpenSettings,
            onQuit: onQuit
        )
        self.hostingView = NSHostingView(rootView: rootView)
        let initialHeight = max(220, hostingView.fittingSize.height)
        let initialRect = NSRect(x: 0, y: 0, width: 320, height: initialHeight)

        self.panel = DropdownPanel(
            contentRect: initialRect,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        super.init()

        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false

        hostingView.frame = initialRect
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView(frame: initialRect)
            glassView.contentView = hostingView
            self.glassBackingView = glassView
            panel.contentView = glassView
        } else {
            let vfx = NSVisualEffectView(frame: initialRect)
            vfx.material = .popover
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = controller.theme.cornerRadius
            vfx.layer?.masksToBounds = true
            vfx.addSubview(hostingView)
            self.fallbackVisualEffectView = vfx
            panel.contentView = vfx
        }

        applyThemeAppearance()
        bindUpdates(controller: controller)
    }

    deinit {
        if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
        if let localClickMonitor { NSEvent.removeMonitor(localClickMonitor) }
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
    }

    private func bindUpdates(controller: SpotifyController) {
        Publishers.CombineLatest3(
            controller.$theme,
            controller.$accentNSColor,
            controller.$currentTrack
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _, _ in
            self?.applyThemeAppearance()
            if self?.panel.isVisible == true {
                self?.layoutBelowMenuBar(recomputeAnchor: false)
            }
        }
        .store(in: &cancellables)

        Publishers.CombineLatest(
            controller.$isSpotifyRunning,
            controller.$permissionDenied
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _ in
            if self?.panel.isVisible == true {
                self?.layoutBelowMenuBar(recomputeAnchor: false)
            }
        }
        .store(in: &cancellables)
    }

    private func applyThemeAppearance() {
        guard let controller else { return }
        controller.theme.applyBackdrop(
            glassView: glassBackingView,
            fallbackVisualEffectView: fallbackVisualEffectView,
            panel: panel,
            accentNSColor: controller.accentNSColor,
            hasTrack: controller.isSpotifyRunning && controller.currentTrack != nil,
            isDropdown: true
        )
    }

    func toggle() {
        if isShown {
            close()
        } else {
            show()
        }
    }

    func show() {
        visibilityState.isVisible = true
        controller?.setDropdownVisible(true)
        applyThemeAppearance()
        anchoredX = nil
        layoutBelowMenuBar(recomputeAnchor: true)

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            panel.animator().alphaValue = 1
        }

        installDismissMonitors()
    }

    func close() {
        removeDismissMonitors()
        anchoredX = nil
        visibilityState.isVisible = false
        controller?.setDropdownVisible(false)
        guard panel.isVisible else { return }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.11
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                self?.panel.orderOut(nil)
                self?.panel.alphaValue = 1
            }
        })
    }

    /// Places the dropdown directly below the Now Playing menu bar item at a fixed static distance
    /// below the menu bar, locking X while open so track title changes never shift it under the cursor.
    private func layoutBelowMenuBar(recomputeAnchor: Bool = false) {
        hostingView.layoutSubtreeIfNeeded()
        let fittedHeight = max(210, ceil(hostingView.fittingSize.height))
        let panelSize = NSSize(width: 320, height: fittedHeight)

        let buttonRect = statusButtonScreenRect()
        let referencePoint = buttonRect.map { NSPoint(x: $0.midX, y: $0.midY) } ?? NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(referencePoint) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visible = screen?.visibleFrame else { return }

        let minX = visible.minX + 12
        let maxX = visible.maxX - panelSize.width - 12

        let x: CGFloat
        if recomputeAnchor || anchoredX == nil {
            let desiredX: CGFloat
            if let buttonRect {
                desiredX = buttonRect.midX - panelSize.width / 2
            } else {
                desiredX = maxX
            }
            let clamped = min(maxX, max(minX, desiredX.rounded()))
            anchoredX = clamped
            x = clamped
        } else {
            x = min(maxX, max(minX, anchoredX ?? maxX))
        }

        // Strictly pinned at a static 8pt gap below the menu bar (never overlaps menu bar)
        let y = (visible.maxY - panelSize.height - 8).rounded()
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: panelSize), display: true)
    }

    private func statusButtonScreenRect() -> NSRect? {
        guard let button = statusButtonProvider?(),
              let buttonWindow = button.window else { return nil }
        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        return buttonWindow.convertToScreen(buttonRectInWindow)
    }

    private func shouldIgnoreDismissClick(at screenPoint: NSPoint) -> Bool {
        if let rect = statusButtonScreenRect(), rect.contains(screenPoint) {
            return true
        }
        if let settingsRect = settingsWindowRectProvider?(), settingsRect.contains(screenPoint) {
            return true
        }
        return false
    }

    private func installDismissMonitors() {
        removeDismissMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.panel.isVisible else { return }
                let loc = NSEvent.mouseLocation
                if !self.panel.frame.contains(loc) && !self.shouldIgnoreDismissClick(at: loc) {
                    self.close()
                }
            }
        }

        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.panel.isVisible else { return event }
            let loc = NSEvent.mouseLocation
            if !self.panel.frame.contains(loc) && !self.shouldIgnoreDismissClick(at: loc) {
                self.close()
            }
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape key
                self?.close()
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }
}
