// Regenerate artwork with Swift on macOS. Finder supplies both draggable icons.
import AppKit

let size = NSSize(width: 720, height: 400)
func color(_ rgb: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

func render(_ scale: Int, preview: Bool = false) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 720 * scale, pixelsHigh: 400 * scale,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!
    let canvas = NSRect(origin: .zero, size: size)
    NSGradient(colors: [color(0xdaf2ff), color(0xf4fbff), .white, .white])!.draw(in: canvas, angle: 90)
    for i in 0..<22 {
        let u = CGFloat(i) / 21
        let path = NSBezierPath()
        path.move(to: NSPoint(x: -1, y: 5 + 46*u))
        path.curve(to: NSPoint(x: 721, y: 22 + 50*u),
                   controlPoint1: NSPoint(x: 258, y: -32 + 142*u),
                   controlPoint2: NSPoint(x: 484, y: 141 - 147*u))
        color(0x2696bb, 0.12 + u*0.09).setStroke()
        path.lineWidth = 0.75
        path.stroke()
    }
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 240, y: 218))
    arrow.curve(to: NSPoint(x: 308, y: 258), controlPoint1: NSPoint(x: 259, y: 237),
                controlPoint2: NSPoint(x: 283, y: 251))
    arrow.move(to: NSPoint(x: 412, y: 258))
    arrow.curve(to: NSPoint(x: 480, y: 218), controlPoint1: NSPoint(x: 437, y: 251),
                controlPoint2: NSPoint(x: 461, y: 237))
    arrow.move(to: NSPoint(x: 478, y: 243))
    arrow.line(to: NSPoint(x: 480, y: 218))
    arrow.line(to: NSPoint(x: 455, y: 217))
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 4
    color(0x183952).setStroke()
    arrow.stroke()
    for (i, height) in [6, 18, 32, 19, 52, 37, 23, 14, 6].enumerated() {
        let h = CGFloat(height)
        let rect = NSRect(x: 317 + CGFloat(i*10), y: 266 - h/2, width: 6, height: h)
        color(0x183952).blended(withFraction: CGFloat(i)/9, of: color(0x009cca))!.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3).fill()
    }
    if preview {
        for (x, label, icon) in [(154, "AirTranslate", NSImage(contentsOfFile: "icon.png")!),
                                 (566, "Applications", NSWorkspace.shared.icon(forFile: "/Applications"))] {
            icon.draw(in: NSRect(x: x-56, y: 154, width: 112, height: 112))
            let title = NSAttributedString(string: label, attributes: [
                .font: NSFont.systemFont(ofSize: 15), .foregroundColor: color(0x152338)])
            title.draw(at: NSPoint(x: CGFloat(x) - title.size().width/2, y: 128))
        }
    }
    return rep
}
let tiff = NSBitmapImageRep.tiffRepresentationOfImageReps(in: [render(1), render(2)], using: .lzw, factor: 1)!
try tiff.write(to: URL(fileURLWithPath: "AirTranslate.tiff"))
if CommandLine.arguments.contains("--preview") {
    try render(1, preview: true).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "preview.png"))
}
