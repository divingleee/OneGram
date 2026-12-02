import Darwin
import Foundation

nonisolated struct ProcessIdentity: Hashable, Sendable {
    let pid: pid_t
    let startTime: String
}

nonisolated struct ProcessSample: Identifiable, Sendable {
    let id: ProcessIdentity
    let name: String
    let appName: String?
    let user: String
    let userID: uid_t
    let cpuPercent: Double?
    let memoryBytes: Int64
    let downloadRate: UInt64?
    let localPorts: [UInt16]

    var terminationRestriction: LocalizedStringResource? {
        if id.pid <= 1 { return "这是 macOS 的系统启动进程。" }
        if id.pid == getpid() { return "这是 OneGram 自身，请使用应用的退出入口。" }
        if userID != getuid() { return "此进程属于 \(user)，只能结束当前用户拥有的进程。" }
        return nil
    }
}
