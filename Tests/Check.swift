import Foundation
import Darwin

@main
struct Check {
    static func main() {
        let start = Ticks(user: .max - 2, system: 10, idle: 5, nice: 0)
        let end = Ticks(user: 1, system: 11, idle: 20, nice: 0)
        precondition(end.usage(since: start) == 25 && start.usage(since: start) == nil)
        precondition(Level.pressure(1) == .normal && Level.pressure(2) == .warning && Level.pressure(4) == .critical)
        precondition(ProcessRow("35 92.5 384M+ Test 1")?.memory == 384 * MiB)
        precondition(ProcessRow("0 11.4 17K- kernel_task")?.memory == 17 * 1024)
        precondition(ProcessRow("511 124.8 1.5G Name")?.cpu == 124.8)
        precondition(ProcessRow("435 3.4 0B WindowServer")?.memory == 0)
        precondition(ProcessRow("PID %CPU MEM COMMAND") == nil)
        precondition(AppResolver.classify("/Applications/Warp.app/Contents/MacOS/stable", fallback: "stable").name == "Warp")
        precondition(AppResolver.classify("/Applications/Brave Browser.app/Contents/Helpers/Helper.app/Contents/MacOS/helper", fallback: "").name == "Brave")
        let fake = TopParser()
        let block = "Processes: 3 total\nPID %CPU MEM COMMAND\n2000000 13.5 400M foo\n1999999 51.0 2M- foo\n0 30.2 60M kernel_task\n"
        var results = [Rankings]()
        for byte in (block + block).utf8 { results += fake.ingest(Data([byte])) }
        precondition(results.count == 2 && results[0].cpu.isEmpty && results[1].cpu.first?.cpu == 64.5)
        precondition(results[1].memory.first?.bytes == 402 * MiB && results[1].cpu.first?.pids.count == 2)
        print("Parser, grouping, counters and first-sample checks passed.")
        let system = Metrics()
        _ = system.read()
        let sampler = ProcessSampler()
        sampler.start { ranks in
            if let error = ranks.error { print(error); exit(1) }
            print("memory", ranks.memory.map { "\($0.name) \($0.pids.count) \($0.bytes / MiB) MiB" })
            guard ranks.ready else { return }
            print("CPU", ranks.cpu.map { "\($0.name) \($0.cpu)%" })
            let r = system.read()
            print("chip", Metrics.chip, "cpu", r.cpu as Any, "gpu", r.gpu as Any, "used", r.used as Any, "swap", r.swap as Any, "pressure",r.pressure,"thermal",r.thermal,"uptime",r.uptime as Any)
            sampler.stop()
            guard let cpu = r.cpu, (0...100).contains(cpu), let used = r.used, used > 0, used <= r.total,
                !ranks.cpu.isEmpty, !ranks.memory.isEmpty else { exit(2) }
            exit(0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now()+12) { print("Timeout"); sampler.stop(); exit(3) }
        dispatchMain()
    }
}
