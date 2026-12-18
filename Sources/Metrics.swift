import Foundation
import Darwin
import IOKit

let GiB = 1_073_741_824.0
let MiB = 1_048_576.0

enum Level: String {
    case normal = "Normal", warning = "Atenção", high = "Alta", critical = "Crítica", unknown = "Indisponível"

    static func pressure(_ number: Int32?) -> Level {
        switch number {
        case 1: return .normal
        case 2: return .warning
        case 4: return .critical
        default: return .unknown
        }
    }
    static func thermal(_ state: ProcessInfo.ThermalState) -> Level {
        switch state {
        case .nominal: return .normal
        case .fair: return .warning
        case .serious: return .high
        case .critical: return .critical
        @unknown default: return .unknown
        }
    }
}

struct Reading {
    var timestamp = Date()
    var cpu: Double?
    var gpu: Double?
    var used: Double?
    var total = Double(ProcessInfo.processInfo.physicalMemory)
    var compressed: Double?
    var swap: Double?
    var pressure = Level.unknown
    var thermal = Level.unknown
    var uptime: TimeInterval?
    var ram: Double? { used.map { 100 * $0 / total } }
}

struct Ticks {
    let user, system, idle, nice: UInt32
    func usage(since last: Ticks) -> Double? {
        // Mach supplies wrapping 32-bit tick counters.
        let busy = Double(user &- last.user) + Double(system &- last.system) + Double(nice &- last.nice)
        let all = busy + Double(idle &- last.idle)
        return all > 0 ? busy * 100 / all : nil
    }
}

final class Metrics {
    private var previous: Ticks?
    private var gpuEntry: io_service_t = 0
    private var nextGPUAttempt = Date.distantPast
    private let host = mach_host_self()
    private let page = Double(getpagesize())
    static let chip: String = {
        var size = 128
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0) == 0 else { return "Mac" }
        return String(cString: buffer)
    }()

    deinit {
        if gpuEntry != 0 { IOObjectRelease(gpuEntry) }
        mach_port_deallocate(mach_task_self_, host)
    }
    private func sysValue<T>(_ key: String, _ zero: T) -> T? {
        var value = zero
        var size = MemoryLayout<T>.size
        let status = withUnsafeMutablePointer(to: &value) {
            sysctlbyname(key, $0, &size, nil, 0)
        }
        return status == 0 && size == MemoryLayout<T>.size ? value : nil
    }
    private func cpuUsage() -> Double? {
        var load = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: load) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &load) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }
        let values = load.cpu_ticks
        let now = Ticks(user: values.0, system: values.1, idle: values.2, nice: values.3)
        defer { previous = now }
        return previous.flatMap { now.usage(since: $0) }
    }
    private func gpuUsage() -> Double? {
        if gpuEntry == 0 {
            guard nextGPUAttempt <= Date() else { return nil }
            nextGPUAttempt = Date().addingTimeInterval(30)
            gpuEntry = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AGXAccelerator"))
        }
        guard gpuEntry != 0 else { return nil }
        guard let stats = IORegistryEntryCreateCFProperty(gpuEntry, "PerformanceStatistics" as CFString,
                                                          kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
              let number = (stats["Device Utilization %"] as? NSNumber)?.doubleValue,
              (0...100).contains(number) else {
            IOObjectRelease(gpuEntry)
            gpuEntry = 0
            return nil
        }
        return number
    }
    private func readMemory(_ reading: inout Reading) {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: stats) / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }
        // App + wired + physical compressor. File cache and purgeable pages can be reclaimed.
        let apps = max(0, Double(stats.internal_page_count) - Double(stats.purgeable_count))
        let compressed = Double(stats.compressor_page_count)
        reading.used = min(reading.total, page * (apps + Double(stats.wire_count) + compressed))
        reading.compressed = page * compressed
    }

    func read() -> Reading {
        var result = Reading()
        result.cpu = cpuUsage()
        result.gpu = gpuUsage()
        readMemory(&result)
        result.swap = sysValue("vm.swapusage", xsw_usage()).map { Double($0.xsu_used) }
        result.pressure = .pressure(sysValue("kern.memorystatus_vm_pressure_level", Int32(0)))
        result.thermal = .thermal(ProcessInfo.processInfo.thermalState)
        if let boot = sysValue("kern.boottime", timeval()) {
            result.uptime = max(0, result.timestamp.timeIntervalSince1970 - Double(boot.tv_sec))
        }
        return result
    }
}
