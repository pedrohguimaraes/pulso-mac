import AppKit
import SwiftUI

enum Format {
    static func number(_ amount: Double, places: Int) -> String {
        String(format: "%.*f", places, amount).replacingOccurrences(of: ".", with: ",")
    }
    static func percent(_ value: Double?) -> String {
        value.map { "\(Int($0.rounded()))%" } ?? "—"
    }
    static func load(_ value: Double) -> String {
        number(value, places: value >= 100 ? 0 : 1) + "%"
    }
    static func size(_ bytes: Double?) -> String {
        guard let bytes else { return "—" }
        return bytes >= GiB ? number(bytes / GiB, places: 1) + " GB" : number(bytes / MiB, places: 0) + " MB"
    }
    static func uptime(_ interval: TimeInterval?) -> String {
        guard let seconds = interval else { return "—" }
        let minutes = Int(seconds / 60), hours = minutes / 60
        if hours >= 24 { return "\(hours / 24) d \(hours % 24) h" }
        return hours > 0 ? "\(hours) h \(minutes % 60) min" : "\(minutes) min"
    }
    static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}

final class DashboardModel: ObservableObject {
    @Published var history: [Reading] = []
    @Published var rankings = Rankings()
    var latest: Reading { history.last ?? Reading() }
    func record(_ reading: Reading) {
        history = history.filter { reading.timestamp.timeIntervalSince($0.timestamp) < 60 } + [reading]
    }
}

enum Palette {
    static let cpu = Color(nsColor: .systemBlue)
    static let gpu = Color(nsColor: .systemOrange)
    static let memory = Color(nsColor: .systemTeal)
    static func status(_ level: Level) -> Color {
        switch level {
        case .normal: return Color(nsColor: .systemGreen)
        case .warning: return Color(nsColor: .systemOrange)
        case .critical, .high: return Color(nsColor: .systemRed)
        case .unknown: return .secondary
        }
    }
}

private struct Trace: View {
    var points: [Reading]
    var key: KeyPath<Reading, Double?>
    var tint: Color
    var body: some View {
        Canvas { ctx, size in
            let latest = points.last?.timestamp ?? Date()
            let span = max(1, latest.timeIntervalSince(points.first?.timestamp ?? latest))
            var trace = Path()
            var first: CGPoint?
            var last: CGPoint?
            for point in points {
                guard let value = point[keyPath: key] else { continue }
                let x = max(0, 1 - latest.timeIntervalSince(point.timestamp) / span) * (size.width - 5) + 2
                let y = (1 - max(0, min(100, value)) / 100) * (size.height - 6) + 3
                let p = CGPoint(x: x, y: y)
                if first == nil { first = p; trace.move(to: p) }
                else { trace.addLine(to: p) }
                last = p
            }
            var axis = Path()
            axis.move(to: CGPoint(x: 0, y: size.height - 1))
            axis.addLine(to: CGPoint(x: size.width, y: size.height - 1))
            ctx.stroke(axis, with: .color(tint.opacity(0.22)), lineWidth: 1)
            guard let first, let last else { return }
            var fill = trace
            fill.addLine(to: CGPoint(x: last.x, y: size.height))
            fill.addLine(to: CGPoint(x: first.x, y: size.height))
            fill.closeSubpath()
            ctx.fill(fill, with: .linearGradient(Gradient(colors: [tint.opacity(0.32), tint.opacity(0.035)]),
                                              startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            ctx.stroke(trace, with: .color(tint), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: last.x - 2.4, y: last.y - 2.4, width: 4.8, height: 4.8)), with: .color(tint))
        }.accessibilityHidden(true)
    }
}

private struct GaugeCard: View {
    let title: String
    let symbol: String
    let detail: String
    let tint: Color
    let key: KeyPath<Reading, Double?>
    let points: [Reading]
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: symbol).foregroundColor(tint)
                Text(title).fontWeight(.semibold)
            }.font(.system(size: 12))
            Text(Format.percent(points.last?[keyPath: key]))
                .font(.system(size: 26, weight: .semibold, design: .rounded)).monospacedDigit()
            Text(detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.85)
            Trace(points: points, key: key, tint: tint).frame(height: 28).padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.085)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(tint.opacity(0.14), lineWidth: 0.7))
        .accessibilityElement(children: .combine)
        .help("Histórico de utilização de até 60 segundos")
    }
}

private struct Detail: View {
    let label: String
    var level: Level? = nil
    var value: String = ""
    var body: some View {
        HStack(spacing: 5) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 1)
            if let level { Circle().fill(Palette.status(level)).frame(width: 7, height: 7) }
            Text(level?.rawValue ?? value).fontWeight(.medium).monospacedDigit()
        }.font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.85)
    }
}

private enum IconCache {
    static let icons = NSCache<NSString, NSImage>()
    static func get(_ path: String) -> NSImage {
        if let known = icons.object(forKey: path as NSString) { return known }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 20, height: 20)
        icons.countLimit = 60
        icons.setObject(icon, forKey: path as NSString)
        return icon
    }
}

private struct AppIcon: View {
    let item: AppLoad
    var symbol: String {
        switch item.name {
        case "kernel_task": return "cpu"
        case "WindowServer": return "macwindow"
        case "Spotlight": return "magnifyingglass"
        case "Node.js": return "terminal"
        case "Máquina virtual": return "desktopcomputer"
        default: return "gearshape"
        }
    }
    var body: some View {
        Group {
            if let path = item.iconPath {
                Image(nsImage: IconCache.get(path)).resizable().interpolation(.high)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.13))
                    Image(systemName: symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                }.padding(1)
            }
        }.frame(width: 21, height: 21).accessibilityHidden(true)
    }
}

private struct Ranking: View {
    let title: String
    let color: Color
    let list: [AppLoad]
    let isCPU: Bool
    let loading: Bool
    private func tooltip(_ item: AppLoad) -> String {
        let count = item.pids.count
        let pids = item.pids.prefix(10).map(String.init).joined(separator: ", ") + (count > 10 ? "…" : "")
        return "\(item.name) · \(count) \(count == 1 ? "processo" : "processos")\nPID \(pids)"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 6)
            if loading {
                VStack(spacing: 9) {
                    ProgressView().controlSize(.small)
                    Text(isCPU ? "Medindo CPU…" : "Lendo processos…")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, minHeight: 184)
            } else if list.isEmpty {
                Text("Sem atividade").font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 184)
            } else {
                ForEach(list) { item in
                    HStack(spacing: 6) {
                        AppIcon(item: item)
                        VStack(spacing: 4) {
                            HStack(spacing: 4) {
                                Text(item.name).font(.system(size: 12)).lineLimit(1).truncationMode(.tail)
                                Spacer(minLength: 1)
                                Text(isCPU ? Format.load(item.cpu) : Format.size(item.bytes))
                                    .font(.system(size: 11.5, weight: .medium)).monospacedDigit()
                                    .fixedSize()
                            }
                            GeometryReader { proxy in
                                let amount = isCPU ? item.cpu : item.bytes
                                let peak = isCPU ? list.first?.cpu : list.first?.bytes
                                Capsule().fill(Color.secondary.opacity(0.10))
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(color.opacity(0.78))
                                            .frame(width: proxy.size.width * min(1, amount / max(0.001, peak ?? 1)))
                                    }
                            }.frame(height: 2.5).accessibilityHidden(true)
                        }
                    }
                    .frame(height: 33)
                    .contentShape(Rectangle()).help(tooltip(item))
                    .accessibilityElement(children: .combine)
                }
            }
        }.frame(maxWidth: .infinity, minHeight: 224, alignment: .topLeading)
    }
}

struct Dashboard: View {
    @ObservedObject var model: DashboardModel
    var openSettings: () -> Void
    var openMonitor: () -> Void
    static let width: CGFloat = 464
    private var reading: Reading { model.latest }
    private var peak: String {
        guard reading.gpu != nil, let max = model.history.compactMap(\.gpu).max() else { return "Indisponível" }
        return "Pico de " + Format.percent(max)
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 33, height: 33)
                    .background(LinearGradient(colors: [.teal, .blue], startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Pulso").font(.system(size: 16, weight: .semibold))
                    Text("\(Metrics.chip)  ·  \(Int(reading.total / GiB)) GB  ·  Ligado há \(Format.uptime(reading.uptime))")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: openSettings) {
                    Image(systemName: "gearshape").font(.system(size: 15)).frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(.secondary).help("Ajustes do Pulso").accessibilityLabel("Ajustes")
            }.padding(.bottom, 15)
            HStack(spacing: 9) {
                GaugeCard(title: "CPU", symbol: "cpu", detail: "\(ProcessInfo.processInfo.processorCount) núcleos",
                          tint: Palette.cpu, key: \.cpu, points: model.history)
                GaugeCard(title: "GPU", symbol: "square.3.layers.3d", detail: peak,
                          tint: Palette.gpu, key: \.gpu, points: model.history)
                GaugeCard(title: "Memória", symbol: "memorychip",
                          detail: reading.used.map { "\(Format.number($0/GiB, places: 1)) de \(Int(reading.total/GiB)) GB" } ?? "Indisponível",
                          tint: Palette.memory, key: \.ram, points: model.history)
            }
            HStack(spacing: 24) {
                VStack(spacing: 9) {
                    Detail(label: "Estado térmico", level: reading.thermal)
                    Detail(label: "Swap", value: Format.size(reading.swap))
                }.frame(maxWidth: .infinity)
                VStack(spacing: 9) {
                    Detail(label: "Pressão da RAM", level: reading.pressure)
                    Detail(label: "Comprimida", value: Format.size(reading.compressed))
                }.frame(maxWidth: .infinity)
            }.padding(.vertical, 15)
            Divider()
            if let error = model.rankings.error {
                Text(error).foregroundStyle(.secondary).frame(height: 248)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    Ranking(title: "Maior uso de CPU", color: Palette.cpu, list: model.rankings.cpu,
                            isCPU: true, loading: !model.rankings.ready)
                    Divider().frame(height: 220)
                    Ranking(title: "Maior uso de memória", color: Palette.memory, list: model.rankings.memory,
                            isCPU: false, loading: model.rankings.memory.isEmpty)
                }.padding(.top, 14).padding(.bottom, 8)
            }
            Text("100% de CPU por núcleo  ·  Processos agrupados por aplicativo")
                .font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                .help("A CPU geral considera todos os núcleos. As barras comparam cada item ao primeiro da lista. A memória por app inclui páginas comprimidas e pode ultrapassar a RAM física na soma.")
                .padding(.bottom, 13)
            Divider()
            HStack {
                Button(action: openMonitor) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.forward.square")
                        Text("Monitor de Atividade")
                    }
                }.buttonStyle(.link)
                Spacer()
                Text("Atualizado às \(Format.time.string(from: reading.timestamp))")
                    .foregroundStyle(.secondary).monospacedDigit()
            }.font(.system(size: 12)).padding(.top, 12)
        }.padding(.horizontal, 17).padding(.top, 16).padding(.bottom, 14)
            .frame(width: Self.width)
    }
}
