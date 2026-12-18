import AppKit
import Darwin

enum Integration {
    static func run(_ status: NSStatusItem, _ panel: NSPopover, _ model: DashboardModel,
                    _ sampler: ProcessSampler, toggle: @escaping () -> Void) {
        func verify(_ check: Bool, _ description: String) {
            print(check ? "PASS" : "FAIL", description)
            fflush(stdout)
            if !check { sampler.stop(); exit(1) }
        }
        func after(_ delay: Double, _ action: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: action)
        }
        after(1.5) {
            let bar = status.button?.window
            print("status frame", bar?.frame as Any, "screen", bar?.screen?.frame as Any,
                  "safe area", bar?.screen?.auxiliaryTopRightArea as Any)
            verify(status.isVisible && status.button?.image != nil && bar != nil, "status item created")
            verify(sampler.samplerPID == nil && !panel.isShown, "no process sampler in background")
            toggle()
            verify(panel.isShown && sampler.samplerPID != nil, "first open starts process sampler")
            let pid = sampler.samplerPID!
            after(5.8) {
                print("panel", panel.contentSize, "history", model.history.count)
                print("memory", model.rankings.memory.map(\.name), "cpu", model.rankings.cpu.map(\.name))
                verify(!model.rankings.cpu.isEmpty && model.rankings.memory.count == 6, "two live rankings")
                verify(model.latest.cpu != nil && model.latest.ram != nil, "dashboard metrics")
                toggle()
                after(1) {
                    verify(!panel.isShown && sampler.samplerPID == nil && kill(pid, 0) != 0, "close reaped top")
                    toggle()
                    verify(panel.isShown && sampler.samplerPID != nil, "second open starts new sampler")
                    let nextPID = sampler.samplerPID!
                    after(1.6) {
                        toggle()
                        after(1.2) {
                            verify(!panel.isShown && sampler.samplerPID == nil && kill(nextPID, 0) != 0, "early close reaped top")
                            NSApp.terminate(nil)
                        }
                    }
                }
            }
        }
    }
}
