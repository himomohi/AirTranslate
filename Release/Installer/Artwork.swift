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
    NSGradient(colors: [color(0xF1F7FC), color(0xFAFCFF), .white])!.draw(in: canvas, angle: 90)
    let center = NSPoint(x: 566, y: 210)
    let glow = NSGradient(colors: [color(0x79CAFF, 0.26), color(0x9BD7FF, 0.10), color(0xBDE6FF, 0)])!
    glow.draw(fromCenter: center, radius: 0, toCenter: center, radius: 207, options: [])
    let amplitudes: [CGFloat] = [4,8,16,10,26,42,19,29,62,40,23,47,31,15,24,35,22,12,18,10,7,5]
    let leftInk = color(0x19283D), blueInk = color(0x0075DE)
    for (i,h) in amplitudes.enumerated() {
     let t = CGFloat(i) / CGFloat(amplitudes.count - 1)
     let x = 236 + CGFloat(i)*8
     (leftInk.blended(withFraction:t,of:blueInk) ?? leftInk).setFill()
     NSBezierPath(roundedRect:NSRect(x:x-2,y:210-h/2,width:4,height:h),xRadius:2,yRadius:2).fill()
    }
    let line = NSBezierPath()
    line.move(to:NSPoint(x:412,y:210))
    line.line(to:NSPoint(x:483,y:210))
    line.move(to:NSPoint(x:467,y:226))
    line.line(to:NSPoint(x:483,y:210))
    line.line(to:NSPoint(x:467,y:194))
    line.lineWidth=4
    line.lineCapStyle = .round
    line.lineJoinStyle = .round
    blueInk.setStroke()
    line.stroke()
    if preview {
        for (x, label, icon) in [(154, "AirTranslate", NSImage(contentsOfFile: "../../Resources/AppIcon.png")!),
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
