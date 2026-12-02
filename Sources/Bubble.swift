import AppKit
import SwiftUI

/// Where the bubble's neck sits, and whether it is blown up or popping.
@MainActor
final class BubbleState: ObservableObject {
    @Published var neckX: CGFloat = PanelView.width / 2
    @Published var shown = false
    @Published var popping = false
}

/// A rounded bubble with a short neck at the top that joins the slime in the menu bar.
struct BubbleShape: Shape {
    static let neck: CGFloat = 12
    var neckX: CGFloat

    func path(in r: CGRect) -> Path {
        let radius: CGFloat = 20, top = r.minY + Self.neck
        let x = min(max(neckX, r.minX + radius + 18), r.maxX - radius - 18)
        var p = Path()
        p.move(to: CGPoint(x: x - 5, y: r.minY))
        p.addLine(to: CGPoint(x: x + 5, y: r.minY))
        p.addCurve(to: CGPoint(x: x + 18, y: top),
                   control1: CGPoint(x: x + 6, y: top - 4), control2: CGPoint(x: x + 9, y: top))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: top), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: radius)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: radius)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: top), radius: radius)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: top), tangent2End: CGPoint(x: x - 18, y: top), radius: radius)
        p.addLine(to: CGPoint(x: x - 18, y: top))
        p.addCurve(to: CGPoint(x: x - 5, y: r.minY),
                   control1: CGPoint(x: x - 9, y: top), control2: CGPoint(x: x - 6, y: top - 4))
        p.closeSubpath()
        return p
    }
}

/// The system's own popover material, cut to the bubble shape. It follows light/dark mode.
struct BubbleMaterial: NSViewRepresentable {
    var neckX: CGFloat

    func makeNSView(context: Context) -> MaskedEffectView {
        let v = MaskedEffectView()
        v.material = .popover
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }

    func updateNSView(_ v: MaskedEffectView, context: Context) { v.neckX = neckX }
}

final class MaskedEffectView: NSVisualEffectView {
    var neckX: CGFloat = 0 { didSet { needsLayout = true } }
    private var maskKey: CGRect = .null

    override func layout() {
        super.layout()
        let key = CGRect(x: neckX, y: 0, width: bounds.width, height: bounds.height)
        guard key != maskKey, bounds.width > 0 else { return }
        maskKey = key
        let shape = BubbleShape(neckX: neckX)
        maskImage = NSImage(size: bounds.size, flipped: true) { rect in
            NSColor.black.setFill()
            NSBezierPath(cgPath: shape.path(in: rect).cgPath).fill()
            return true
        }
    }
}

/// The panel content wrapped in the bubble, with the blow-up and pop animations.
struct BubbleView: View {
    /// Invisible room around the bubble so the springy overshoot (up to ~11%) isn't clipped.
    /// The bubble hangs from its neck at the top, so it only grows sideways and down.
    static let side: CGFloat = 40
    static let bottom: CGFloat = 80

    @ObservedObject var slime: Slime
    @ObservedObject var bubble: BubbleState
    let onSize: @MainActor (CGSize) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = BubbleShape(neckX: bubble.neckX)
        PanelView(slime: slime)
            .padding(.top, BubbleShape.neck)
            .background {
                ZStack(alignment: .topLeading) {
                    BubbleMaterial(neckX: bubble.neckX)
                    shape.stroke(.primary.opacity(0.14), lineWidth: 1)
                    // A soft shine, like light on a bubble.
                    Capsule()
                        .fill(.white.opacity(0.18))
                        .frame(width: 44, height: 6)
                        .rotationEffect(.degrees(-24))
                        .offset(x: 14, y: BubbleShape.neck + 12)
                }
            }
            .scaleEffect(scale, anchor: UnitPoint(x: bubble.neckX / PanelView.width, y: 0))
            .opacity(bubble.shown && !bubble.popping ? 1 : 0)
            .padding(EdgeInsets(top: 0, leading: Self.side, bottom: Self.bottom, trailing: Self.side))
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize($0) }
    }

    private var scale: CGFloat {
        if reduceMotion { return 1 }
        if bubble.popping { return 1.08 }
        return bubble.shown ? 1 : 0.12
    }
}

/// A borderless, see-through panel that floats below the menu bar like a menu.
final class BubblePanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        isMovable = false
        hidesOnDeactivate = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
}
