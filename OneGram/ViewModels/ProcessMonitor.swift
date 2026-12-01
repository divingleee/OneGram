import Combine
import Darwin
import Foundation

@MainActor
final class ProcessMonitor: ObservableObject {
    @Published private(set) var snapshot: ProcessCollector.Snapshot?
    private let settings: AppSettings
    private var samplingTask: Task<Void, Never>?

    init(settings: AppSettings) {
        self.settings = settings
    }

    deinit {
        samplingTask?.cancel()
    }

    func setVisible(_ visible: Bool) {
        guard visible else {
            guard let samplingTask else { return }
            samplingTask.cancel()
            self.samplingTask = nil
            snapshot = nil
            return
        }
        guard samplingTask == nil else { return }
        let settings = self.settings

        samplingTask = Task { [weak self] in
            let collector = ProcessCollector()
            let clock = ContinuousClock()

            if let baseline = await ProcessMonitorCommands.processes(), !Task.isCancelled {
                _ = await collector.capture(baseline)
            }

            while !Task.isCancelled {
                let deadline = clock.now.advanced(by: .seconds(settings.processRefreshInterval))
                let network = await ProcessMonitorCommands.network()
                guard !Task.isCancelled else { break }
                async let ports = ProcessMonitorCommands.ports()
                let processes = await ProcessMonitorCommands.processes()
                let portOutput = await ports
                guard !Task.isCancelled else { break }
                let sample = await collector.capture(processes ?? Data(), network: network, ports: portOutput)
                guard !Task.isCancelled else { break }
                self?.snapshot = sample

                try? await clock.sleep(until: deadline, tolerance: .milliseconds(120))
            }
        }
    }

    func terminate(_ process: ProcessSample, force: Bool) async -> String {
        if let restriction = process.terminationRestriction { return restriction }
        // 系统可能重用 PID。发送信号前核对进程的启动时间和所属用户。
        guard let current = await ProcessMonitorCommands.processes(pid: process.id.pid),
              ProcessCollector.matches(process, output: current) else {
            return "该进程已退出或已更换，请刷新后再试。"
        }
        let action = force ? "强制结束" : "结束"
        guard kill(process.id.pid, force ? SIGKILL : SIGTERM) == 0 else {
            return "无法\(action) \(process.name)。"
        }
        return "已向 \(process.name) 发送\(action)请求。"
    }
}
