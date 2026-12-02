// Renders Resources/AppIcon.icns from the slime shape in Sources/SlimeIcon.swift.
//   swiftc tools/make-icon/main.swift Sources/SlimeIcon.swift -o build/make-icon && build/make-icon <out-dir>
import AppKit

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let cg = NSGraphicsContext.current!.cgContext
    let u = CGFloat(px) / 1024   // drawn on Apple's 1024-pt icon grid

    // Rounded-square tile with a soft shadow, light gray like Apple's own utility icons.
    let tile = CGPath(roundedRect: CGRect(x: 100 * u, y: 100 * u, width: 824 * u, height: 824 * u),
                      cornerWidth: 185 * u, cornerHeight: 185 * u, transform: nil)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10 * u), blur: 28 * u, color: CGColor(gray: 0, alpha: 0.3))
    cg.addPath(tile); cg.setFillColor(CGColor(gray: 0.93, alpha: 1)); cg.fillPath()
    cg.restoreGState()
    cg.saveGState()
    cg.addPath(tile); cg.clip()
    let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                        colors: [CGColor(gray: 0.99, alpha: 1), CGColor(gray: 0.87, alpha: 1)] as CFArray,
                        locations: [0, 1])!
    cg.drawLinearGradient(bg, start: CGPoint(x: 0, y: 924 * u), end: CGPoint(x: 0, y: 100 * u), options: [])
    cg.restoreGState()

    // The slime, near-black, with its face cut out so the tile shows through.
    let k = 560 * u / 18
    cg.saveGState()
    cg.translateBy(x: 512 * u - 9 * k, y: 512 * u - 9 * k)
    cg.scaleBy(x: k, y: k)
    cg.beginTransparencyLayer(auxiliaryInfo: nil)
    cg.addPath(SlimeGeometry.body); cg.setFillColor(CGColor(gray: 0.11, alpha: 1)); cg.fillPath()
    cg.setBlendMode(.destinationOut)
    cg.addPath(SlimeGeometry.face); cg.fillPath()
    cg.endTransparencyLayer()
    // A falling droplet under the drip.
    let tip = SlimeGeometry.dripTip
    cg.setFillColor(CGColor(gray: 0.11, alpha: 1))
    cg.fillEllipse(in: CGRect(x: tip.x - 0.55, y: tip.y - 2.3, width: 1.1, height: 1.3))
    cg.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let set = out.appending(path: "AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for pt in [16, 32, 128, 256, 512] {
    try! render(pt).write(to: set.appending(path: "icon_\(pt)x\(pt).png"))
    try! render(pt * 2).write(to: set.appending(path: "icon_\(pt)x\(pt)@2x.png"))
}
