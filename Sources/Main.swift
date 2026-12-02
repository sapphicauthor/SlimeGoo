import AppKit
import SwiftUI

@main
struct Main {
    @MainActor static func main() {
        let app = NSApplication.shared
        let controller = AppController()
        app.delegate = controller
        app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
        withExtendedLifetime(controller) { app.run() }
    }
}

/// Owns the menu bar slime and the bubble panel.
@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    private let slime = Slime()
    private let bubble = BubbleState()
    private let panel = BubblePanel()
    private var item: NSStatusItem!
    private var host: NSHostingView<BubbleView>!
    private var monitors: [Any] = []
    private var jiggleTimer: Timer?
    private var jiggleStart = Date.now
    private var contentSize = CGSize.zero   // last size the bubble content reported

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = SlimeIcon.still
            button.setAccessibilityLabel("SlimeGoo")
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
            let hover = HoverView(frame: button.bounds)
            hover.autoresizingMask = [.width, .height]
            hover.onEnter = { [weak self] in self?.jiggle() }
            button.addSubview(hover)
        }
        host = NSHostingView(rootView: BubbleView(slime: slime, bubble: bubble) { [weak self] in self?.fit($0) })
        host.sizingOptions = []   // the panel is sized by fit(_:), keeping its top under the menu bar
        panel.contentView = host
    }

    // MARK: Bubble

    @objc private func toggle() {
        jiggle()
        if panel.isVisible && !bubble.popping { close() } else { open() }
    }

    private func open() {
        slime.refresh()
        place()
        bubble.popping = false
        bubble.shown = false
        panel.hasShadow = false
        panel.orderFrontRegardless()
        panel.makeKey()
        item.button?.highlight(true)
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        withAnimation(reduce ? .easeOut(duration: 0.12) : .spring(response: 0.42, dampingFraction: 0.55)) {
            bubble.shown = true
        }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard let self, self.bubble.shown, !self.bubble.popping else { return }
            self.panel.hasShadow = true
            self.panel.invalidateShadow()
        }
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            } as Any,
            NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard event.keyCode == 53 else { return event }   // Esc
                MainActor.assumeIsolated { self?.close() }
                return nil
            } as Any,
        ]
    }

    private func close() {
        guard panel.isVisible, !bubble.popping else { return }
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        item.button?.highlight(false)
        panel.hasShadow = false
        withAnimation(.easeOut(duration: 0.12)) { bubble.popping = true }   // pop
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(130))
            guard let self, self.bubble.popping else { return }
            self.panel.orderOut(nil)
            self.bubble.shown = false
            self.bubble.popping = false
        }
    }

    /// Puts the bubble right under the slime, kept on screen.
    private func place() {
        guard let button = item.button, let window = button.window else { return }
        let icon = window.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = (window.screen ?? NSScreen.main)?.frame ?? .zero
        let size = contentSize == .zero ? host.fittingSize : contentSize
        // Keep the visible bubble on screen; the invisible margin around it may hang off the edge.
        let bubbleWidth = size.width - 2 * BubbleView.side
        let bubbleX = min(max(icon.midX - bubbleWidth / 2, screen.minX + 6), screen.maxX - bubbleWidth - 6)
        let x = bubbleX - BubbleView.side
        panel.setFrame(NSRect(x: x, y: icon.minY - size.height, width: size.width, height: size.height), display: false)
        bubble.neckX = icon.midX - bubbleX
    }

    /// Grows or shrinks the panel downward when the content changes size.
    private func fit(_ size: CGSize) {
        guard size.width > 0 else { return }
        contentSize = size
        var frame = panel.frame
        guard frame.size != size, size.width > 0 else { return }
        frame.origin.y = frame.maxY - size.height
        frame.size = size
        panel.setFrame(frame, display: true)
        if panel.hasShadow { panel.invalidateShadow() }
    }

    // MARK: Jiggle

    /// A short squish-and-drip, on hover or click. Skipped when Reduce Motion is on.
    private func jiggle() {
        guard jiggleTimer == nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        jiggleStart = .now
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.jiggleFrame() }
        }
        RunLoop.main.add(timer, forMode: .common)
        jiggleTimer = timer
    }

    private func jiggleFrame() {
        let t = min(Date.now.timeIntervalSince(jiggleStart) / 0.8, 1)
        let squish = sin(t * .pi * 4) * pow(1 - t, 1.6) * 0.13
        let drip = max(0, min(1, (t - 0.2) / 0.7))
        if t >= 1 {
            jiggleTimer?.invalidate()
            jiggleTimer = nil
            item.button?.image = SlimeIcon.still
        } else {
            item.button?.image = SlimeIcon.image(squish: squish, drip: drip)
        }
    }
}

/// Watches the mouse entering the menu bar slime without blocking clicks.
final class HoverView: NSView {
    var onEnter: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { onEnter?() }
}
