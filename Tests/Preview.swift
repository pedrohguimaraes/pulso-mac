import AppKit
import SwiftUI

@main
struct Preview {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let model = DashboardModel()
        let sampler = ProcessSampler()
        let metrics = Metrics()
        model.record(metrics.read())
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in model.record(metrics.read()) }
        sampler.start { rankings in
            model.rankings = rankings
            guard rankings.ready else { return }
            sampler.stop()
            for (scheme, title) in [(ColorScheme.light, "light"), (.dark, "dark")] {
                let appearance: NSAppearance.Name = scheme == .light ? .aqua : .darkAqua
                NSApp.appearance = NSAppearance(named: appearance)
                let view = NSHostingView(rootView: Dashboard(model: model, openSettings: {}, openMonitor: {})
                    .background(Color(nsColor: .windowBackgroundColor)).environment(\.colorScheme, scheme))
                let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.borderless],
                                      backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: appearance)
                window.contentView = view
                view.layoutSubtreeIfNeeded()
                print(title, view.fittingSize)
                guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
                view.cacheDisplay(in: view.bounds, to: bitmap)
                try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/\(title).png"))
            }
            let img = BarStyle.full.image(model.latest)!
            let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 204, pixelsHigh: 44, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            bitmap.size = NSSize(width: 102, height: 22)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            NSColor.white.setFill()
            NSRect(origin: .zero, size: bitmap.size).fill()
            img.draw(in: NSRect(origin: .zero, size: bitmap.size))
            NSGraphicsContext.restoreGraphicsState()
            try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/bar.png"))
            exit(0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now()+15) { sampler.stop(); exit(2) }
        withExtendedLifetime((model, sampler, metrics)) { app.run() }
    }
}
