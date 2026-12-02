import AppKit
import SwiftUI

/// The slime's shape in an 18×18 box, y pointing up. Shared by the menu bar icon and the checkboxes.
enum SlimeGeometry {
    static let lift: CGFloat = 2.1                       // centers the shape vertically
    static let base: CGFloat = 2.0 + lift                // where the slime sits
    static let dripTip = CGPoint(x: 10.3, y: 0.4 + lift)

    nonisolated(unsafe) static let body: CGPath = {
        let p = CGMutablePath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y + lift) }
        p.move(to: pt(0.8, 3.4))
        p.addCurve(to: pt(9, 13.4), control1: pt(0.8, 9.6), control2: pt(4.2, 13.4))
        p.addCurve(to: pt(17.2, 3.4), control1: pt(13.8, 13.4), control2: pt(17.2, 9.6))
        p.addCurve(to: pt(14.6, 2.0), control1: pt(17.2, 2.2), control2: pt(16.0, 1.8))
        p.addCurve(to: pt(11.4, 2.3), control1: pt(13.4, 2.2), control2: pt(12.4, 2.4))
        p.addCurve(to: pt(10.3, 0.4), control1: pt(10.7, 2.2), control2: pt(11.2, 0.4))
        p.addCurve(to: pt(9.2, 2.2), control1: pt(9.4, 0.4), control2: pt(9.8, 2.0))
        p.addCurve(to: pt(3.4, 2.0), control1: pt(7.2, 2.6), control2: pt(5.0, 1.8))
        p.addCurve(to: pt(0.8, 3.4), control1: pt(1.8, 2.2), control2: pt(0.8, 2.4))
        p.closeSubpath()
        return p
    }()

    /// Eyes, shine and smile: cut out of the filled slime, drawn on the outlined one.
    nonisolated(unsafe) static let face: CGPath = {
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: 5.3, y: 5.9 + lift, width: 1.9, height: 2.6))
        p.addEllipse(in: CGRect(x: 10.8, y: 5.9 + lift, width: 1.9, height: 2.6))
        p.addEllipse(in: CGRect(x: 3.0, y: 8.4 + lift, width: 1.3, height: 1.9))
        let smile = CGMutablePath()
        smile.move(to: CGPoint(x: 8.0, y: 5.3 + lift))
        smile.addCurve(to: CGPoint(x: 10.0, y: 5.3 + lift),
                       control1: CGPoint(x: 8.5, y: 4.3 + lift), control2: CGPoint(x: 9.5, y: 4.3 + lift))
        p.addPath(smile.copy(strokingWithWidth: 0.9, lineCap: .round, lineJoin: .round, miterLimit: 1))
        return p
    }()
}

/// Menu bar icon frames. Template images, so macOS tints them for light and dark menu bars.
@MainActor
enum SlimeIcon {
    static let still = image()

    /// `squish` > 0 makes it wider and shorter. `drip` 0…1 is a drop falling from the drip.
    static func image(squish: CGFloat = 0, drip: CGFloat = 0) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            cg.saveGState()
            cg.translateBy(x: 9, y: SlimeGeometry.base)
            cg.scaleBy(x: 1 + squish, y: 1 - squish)
            cg.translateBy(x: -9, y: -SlimeGeometry.base)
            cg.addPath(SlimeGeometry.body)
            cg.setFillColor(.black)
            cg.fillPath()
            cg.setBlendMode(.destinationOut)
            cg.addPath(SlimeGeometry.face)
            cg.fillPath()
            cg.restoreGState()
            if drip > 0 && drip < 1 {
                let r = 0.8 * (1 - drip * 0.4)
                let c = CGPoint(x: SlimeGeometry.dripTip.x, y: SlimeGeometry.dripTip.y - drip * 2.4)
                cg.setFillColor(CGColor(gray: 0, alpha: 1 - drip * drip))
                cg.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// The slime drawn in SwiftUI: filled with a cut-out face, or as an outline.
struct SlimeGlyph: View {
    var filled: Bool

    var body: some View {
        Canvas { ctx, size in
            let s = size.width / 18
            let flip = CGAffineTransform(translationX: 0, y: size.height).scaledBy(x: s, y: -s)
            let body = Path(SlimeGeometry.body).applying(flip)
            let face = Path(SlimeGeometry.face).applying(flip)
            if filled {
                ctx.fill(body, with: .foreground)
                ctx.blendMode = .destinationOut
                ctx.fill(face, with: .foreground)
            } else {
                ctx.stroke(body, with: .foreground, lineWidth: 1.1)
                ctx.fill(face, with: .foreground)
            }
        }
    }
}

/// Checkboxes drawn as slimes: filled when on, outlined when off, with a small squish on change.
struct SlimeToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 8) {
                SlimeCheck(isOn: configuration.isOn)
                configuration.label
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

private struct SlimeCheck: View {
    var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SlimeGlyph(filled: isOn)
            .frame(width: 17, height: 17)
            .foregroundStyle(isOn ? .primary : .secondary)
            .phaseAnimator([0, 1, 2], trigger: isOn) { glyph, phase in
                glyph.scaleEffect(x: phase == 1 && !reduceMotion ? 1.22 : 1,
                                  y: phase == 1 && !reduceMotion ? 0.8 : 1, anchor: .bottom)
            } animation: { _ in .spring(duration: 0.16, bounce: 0.5) }
    }
}
