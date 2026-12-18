import AppKit

enum BarStyle: Int, CaseIterable {
    case full, compact, icon
    var title: String {
        switch self {
        case .full: return "CPU, GPU e RAM"
        case .compact: return "CPU e RAM"
        case .icon: return "Só o ícone"
        }
    }
    func image(_ reading: Reading) -> NSImage? {
        if self == .icon {
            return NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "Pulso")
        }
        let entries: [(String, Double?)] = self == .full
            ? [("CPU", reading.cpu), ("GPU", reading.gpu), ("RAM", reading.ram)]
            : [("CPU", reading.cpu), ("RAM", reading.ram)]
        let width: CGFloat = 34
        let size = NSSize(width: CGFloat(entries.count) * width, height: 22)
        let image = NSImage(size: size, flipped: false) { _ in
            func draw(_ text: String, _ center: CGFloat, _ y: CGFloat, _ font: NSFont, _ opacity: CGFloat) {
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black.withAlphaComponent(opacity)]
                let bounds = (text as NSString).size(withAttributes: attributes)
                let point = NSPoint(x: (center - bounds.width / 2).rounded(), y: (y - bounds.height / 2).rounded())
                (text as NSString).draw(at: point, withAttributes: attributes)
            }
            for (index, entry) in entries.enumerated() {
                let mid = (CGFloat(index) + 0.5) * width
                draw(entry.0, mid, 16.6, .systemFont(ofSize: 8.5, weight: .semibold), 0.84)
                draw(Format.percent(entry.1), mid, 6.1, .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold), 1)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
