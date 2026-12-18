import AppKit

let target = URL(fileURLWithPath: ".build/Pulso.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
for dimension in [16,32,128,256,512] {
    for scale in 1...2 {
        let px = dimension * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!
        bitmap.size = NSSize(width: 1024, height: 1024)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let background = NSBezierPath(roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840), xRadius: 198, yRadius: 198)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 29
        shadow.shadowOffset = NSSize(width: 0, height: -15)
        shadow.shadowColor = .black.withAlphaComponent(0.28)
        shadow.set()
        NSColor.systemBlue.setFill()
        background.fill()
        NSGraphicsContext.restoreGraphicsState()
        let first = NSColor(srgbRed: 0.04, green: 0.83, blue: 0.75, alpha: 1)
        let last = NSColor(srgbRed: 0.07, green: 0.32, blue: 0.96, alpha: 1)
        NSGradient(starting: first, ending: last)!.draw(in: background, angle: -58)
        NSColor.white.withAlphaComponent(0.26).setStroke()
        background.lineWidth = 4
        background.stroke()
        let wave = NSBezierPath()
        wave.move(to: .init(x: 219,y: 490))
        for (x,y) in [(346,490),(427,760),(538,268),(631,625),(692,490),(805,490)] {
            wave.line(to: NSPoint(x: x, y: y))
        }
        wave.lineJoinStyle = .round
        wave.lineCapStyle = .round
        wave.lineWidth = 64
        NSColor.white.setStroke()
        wave.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(dimension)x\(dimension)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: target.appendingPathComponent(name))
    }
}
