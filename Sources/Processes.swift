import Foundation
import Darwin

struct AppLoad: Identifiable {
    let name: String
    var iconPath: String?
    var cpu: Double = 0
    var bytes: Double = 0
    var pids = [Int32]()
    var id: String { name }
}

struct Rankings {
    var cpu: [AppLoad] = []
    var memory: [AppLoad] = []
    var ready = false
    var error: String?
    var sampledAt = Date()
}

struct ProcessRow {
    let pid: Int32
    let cpu: Double
    let memory: Double
    let command: String

    init?(_ line: String) {
        let parts = line.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
        guard parts.count == 4, let id = Int32(parts[0]), id >= 0,
              let load = Double(parts[1]), load.isFinite, load >= 0 else { return nil }
        let quantity = parts[2].prefix(while: { $0 != "+" && $0 != "-" })
        guard let unit = quantity.last, let value = Double(quantity.dropLast()), value.isFinite, value >= 0 else { return nil }
        let factor: Double
        switch unit {
        case "B": factor = 1
        case "K": factor = 1024
        case "M": factor = MiB
        case "G": factor = GiB
        case "T": factor = GiB * 1024
        default: return nil
        }
        pid = id
        cpu = load
        memory = value * factor
        command = String(parts[3]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct Identity {
    var name: String
    var path: String?
    init(_ name: String, _ path: String? = nil) {
        self.name = name
        self.path = path
    }
}

final class AppResolver {
    private var pathBuffer = [CChar](repeating: 0, count: 4096)
    private var owners = [Int32: Bool]()
    private var cache = [Int32: (String, Identity)]()

    // Virtualization.framework hosts many apps. Only merge a VM after checking its owner.
    private func belongsToDocker(_ pid: Int32) -> Bool {
        if let known = owners[pid] { return known }
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        task.arguments = ["print", "pid/\(pid)"]
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return false }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        let isDocker = String(decoding: data, as: UTF8.self).split(separator: "\n")
            .contains { $0.trimmingCharacters(in: .whitespaces) == "bundle ID = com.docker.docker" }
        owners[pid] = isDocker
        return isDocker
    }

    static func classify(_ path: String, fallback: String) -> Identity {
        if let end = path.range(of: ".app/") {
            let bundle = String(path[..<end.upperBound].dropLast())
            let base = URL(fileURLWithPath: bundle).deletingPathExtension().lastPathComponent
            if base == "ChatGPT" || base == "Codex" { return Identity("ChatGPT + Codex", bundle) }
            return Identity(base == "Brave Browser" ? "Brave" : base, bundle)
        }
        let base = path.isEmpty ? fallback : URL(fileURLWithPath: path).lastPathComponent
        switch base {
        case "com.apple.Virtualization.VirtualMachine": return Identity("Máquina virtual")
        case "codex", "codex-code-mode-host": return Identity("ChatGPT + Codex")
        case "node": return Identity("Node.js")
        case "mds_stores", "mds", "mdworker", "mdworker_shared": return Identity("Spotlight")
        default: return Identity(base)
        }
    }

    func resolve(_ row: ProcessRow) -> Identity {
        if row.pid == 0 { return Identity("kernel_task") }
        if let (command, known) = cache[row.pid], command == row.command { return known }
        let length = proc_pidpath(row.pid, &pathBuffer, UInt32(pathBuffer.count))
        let path = length > 0 ? String(cString: pathBuffer) : ""
        var result = Self.classify(path, fallback: row.command)
        if result.name == "Máquina virtual", belongsToDocker(row.pid) { result = Identity("Docker") }
        cache[row.pid] = (row.command, result)
        return result
    }

    func prune(_ live: Set<Int32>) {
        cache = cache.filter { live.contains($0.key) }
        owners = owners.filter { live.contains($0.key) }
    }
}

// The first top frame has valid footprints but reports zero CPU. With descending
// PIDs, kernel_task is the last row. The header also delimits frames on other OS versions.
final class TopParser {
    private let resolver = AppResolver()
    private var pending = Data()
    private var groups = [String: AppLoad]()
    private var frameNumber = 0
    private var active = false
    private var live = Set<Int32>()

    private func finish() -> Rankings? {
        guard active, !groups.isEmpty else { return nil }
        active = false
        frameNumber += 1
        resolver.prune(live)
        live.removeAll(keepingCapacity: true)
        let all = Array(groups.values)
        groups.removeAll(keepingCapacity: true)
        let cpu = all.filter { $0.cpu > 0 }.sorted { $0.cpu == $1.cpu ? $0.name < $1.name : $0.cpu > $1.cpu }
        let mem = all.sorted { $0.bytes == $1.bytes ? $0.name < $1.name : $0.bytes > $1.bytes }
        return Rankings(cpu: frameNumber > 1 ? Array(cpu.prefix(6)) : [],
                        memory: Array(mem.prefix(6)), ready: frameNumber > 1)
    }

    func ingest(_ data: Data) -> [Rankings] {
        pending.append(data)
        var frames = [Rankings]()
        while let end = pending.firstIndex(of: 10) {
            let line = String(decoding: pending[..<end], as: UTF8.self)
            pending.removeSubrange(...end)
            if line.hasPrefix("Processes:") {
                if let frame = finish() { frames.append(frame) }
                continue
            }
            if line.hasPrefix("PID") { active = true; continue }
            guard active, let row = ProcessRow(line) else { continue }
            let app = resolver.resolve(row)
            live.insert(row.pid)
            var group = groups[app.name] ?? AppLoad(name: app.name)
            group.iconPath = group.iconPath ?? app.path
            group.cpu += row.cpu
            group.bytes += row.memory
            group.pids.append(row.pid)
            groups[app.name] = group
            if row.pid == 0, let frame = finish() { frames.append(frame) }
        }
        if pending.count > 1024 * 1024 { pending.removeAll() }
        return frames
    }
}

// One system sampler, only while the popover is open. No shell and no elevated privileges.
final class ProcessSampler {
    private var task: Process?
    #if INTEGRATION
    var samplerPID: Int32? { task?.processIdentifier }
    #endif
    private let worker = DispatchQueue(label: "Pulso.rankings", qos: .utility)
    func start(_ publish: @escaping (Rankings) -> Void) {
        stop()
        let child = Process(), pipe = Pipe()
        child.executableURL = URL(fileURLWithPath: "/usr/bin/top")
        child.arguments = ["-l", "0", "-s", "3", "-R", "-F", "-o", "pid", "-stats", "pid,cpu,mem,command"]
        child.environment = ["LC_ALL": "C", "PATH": "/usr/bin:/bin"]
        child.standardInput = FileHandle.nullDevice
        child.standardOutput = pipe
        child.standardError = FileHandle.nullDevice
        do { try child.run() } catch {
            publish(Rankings(error: "Não foi possível iniciar o top."))
            return
        }
        task = child
        worker.async { [weak self] in
            let parser = TopParser()
            while true {
                let data = pipe.fileHandleForReading.availableData
                if data.isEmpty { break }
                for frame in parser.ingest(data) {
                    DispatchQueue.main.async { [weak self] in
                        if self?.task === child { publish(frame) }
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in
                if self?.task === child {
                    self?.task = nil
                    publish(Rankings(error: "Coleta interrompida. Reabra o painel para tentar de novo."))
                }
            }
        }
    }
    func stop() {
        if let child = task, child.isRunning { child.terminate() }
        task = nil
    }
    deinit { stop() }
}
