import AppKit
import Combine
import SwiftUI

private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class DraggableContentContainer: NSView {
    var onHoverChanged: ((Bool) -> Void)?
    private var trackingArea: NSTrackingArea?

    override var mouseDownCanMoveWindow: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        onHoverChanged?(false)
    }
}

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

@MainActor
final class MiniPlayerHoverState: ObservableObject {
    @Published var isHovered: Bool = false
    @Published var isVisible: Bool = false
}

@MainActor
final class MiniPlayerPanelController: NSObject, NSWindowDelegate {
    private let panel: FloatingPanel
    private let hoverState = MiniPlayerHoverState()
    private weak var controller: SpotifyController?
    private var cancellables = Set<AnyCancellable>()

    private var glassBackingView: NSView?
    private var fallbackVisualEffectView: NSVisualEffectView?

    private let originXKey = "miniPlayerOriginX"
    private let originYKey = "miniPlayerOriginY"

    init(controller: SpotifyController) {
        self.controller = controller
        let initialSize = controller.miniPlayerSize.panelSize
        let initialRect = NSRect(origin: .zero, size: initialSize)
        self.panel = FloatingPanel(
            contentRect: initialRect,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        super.init()

        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = false
        panel.isMovable = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.delegate = self

        let contentContainer = DraggableContentContainer(frame: initialRect)
        contentContainer.autoresizingMask = [.width, .height]
        contentContainer.wantsLayer = true
        contentContainer.layer?.backgroundColor = NSColor.clear.cgColor
        contentContainer.onHoverChanged = { [weak hoverState] hovering in
            Task { @MainActor in
                withAnimation(.easeInOut(duration: 0.14)) {
                    hoverState?.isHovered = hovering
                }
            }
        }

        let rootView = MiniPlayerView(
            controller: controller,
            hoverState: hoverState
        ) { [weak controller] in
            controller?.isMiniPlayerVisible = false
        }

        let hostingView = FirstMouseHostingView(rootView: rootView)
        hostingView.frame = contentContainer.bounds
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        contentContainer.addSubview(hostingView)

        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView(frame: initialRect)
            glassView.contentView = contentContainer
            self.glassBackingView = glassView
            panel.contentView = glassView
        } else {
            let vfx = NSVisualEffectView(frame: initialRect)
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = controller.theme.cornerRadius
            vfx.layer?.masksToBounds = true
            vfx.addSubview(contentContainer)
            self.fallbackVisualEffectView = vfx
            panel.contentView = vfx
        }

        applyThemeAppearance()
        bindAppearanceUpdates(controller: controller)
        restorePosition()
    }

    private func bindAppearanceUpdates(controller: SpotifyController) {
        Publishers.CombineLatest3(
            controller.$theme,
            controller.$accentNSColor,
            controller.$currentTrack
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _, _ in
            self?.applyThemeAppearance()
        }
        .store(in: &cancellables)

        controller.$miniPlayerSize
            .removeDuplicates()
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] newSize in
                self?.resizePanel(to: newSize.panelSize)
            }
            .store(in: &cancellables)
    }

    private func resizePanel(to newSize: CGSize) {
        let oldFrame = panel.frame
        let screen = NSScreen.screens.first(where: { $0.frame.intersects(oldFrame) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        // Anchor to whichever horizontal/vertical half of the screen the widget sits in
        // so resizing near a corner expands inward instead of pushing off-screen.
        var newOrigin = oldFrame.origin
        if let visible = screen?.visibleFrame {
            if oldFrame.midX > visible.midX {
                newOrigin.x = oldFrame.maxX - newSize.width
            }
            if oldFrame.midY > visible.midY {
                newOrigin.y = oldFrame.maxY - newSize.height
            }
            newOrigin.x = min(max(visible.minX + 8, newOrigin.x), visible.maxX - newSize.width - 8)
            newOrigin.y = min(max(visible.minY + 8, newOrigin.y), visible.maxY - newSize.height - 8)
        }

        let targetFrame = NSRect(origin: newOrigin, size: newSize)
        panel.setFrame(targetFrame, display: true, animate: panel.isVisible)
        panel.invalidateShadow()
    }

    private func applyThemeAppearance() {
        guard let controller else { return }
        controller.theme.applyBackdrop(
            glassView: glassBackingView,
            fallbackVisualEffectView: fallbackVisualEffectView,
            panel: panel,
            accentNSColor: controller.accentNSColor,
            hasTrack: controller.isSpotifyRunning && controller.currentTrack != nil,
            isDropdown: false
        )
    }

    func setVisible(_ visible: Bool) {
        hoverState.isVisible = visible
        if visible {
            if !panel.isVisible {
                panel.alphaValue = 0
                panel.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.18
                    panel.animator().alphaValue = 1
                }
            }
        } else {
            if panel.isVisible {
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.14
                    panel.animator().alphaValue = 0
                }, completionHandler: { [weak self] in
                    Task { @MainActor in
                        self?.panel.orderOut(nil)
                        self?.panel.alphaValue = 1
                    }
                })
            }
        }
    }

    func windowDidMove(_ notification: Notification) {
        let origin = panel.frame.origin
        UserDefaults.standard.set(origin.x, forKey: originXKey)
        UserDefaults.standard.set(origin.y, forKey: originYKey)
    }

    private func restorePosition() {
        let defaults = UserDefaults.standard
        let panelSize = panel.frame.size

        if defaults.object(forKey: originXKey) != nil, defaults.object(forKey: originYKey) != nil {
            let saved = NSPoint(
                x: defaults.double(forKey: originXKey),
                y: defaults.double(forKey: originYKey)
            )
            let savedRect = NSRect(origin: saved, size: panelSize)
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(savedRect) }) {
                panel.setFrameOrigin(saved)
                return
            }
        }

        // Default: bottom-right corner with comfortable margin
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            let origin = NSPoint(
                x: visible.maxX - panelSize.width - 20,
                y: visible.minY + 20
            )
            panel.setFrameOrigin(origin)
        }
    }
}
