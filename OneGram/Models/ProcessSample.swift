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

    var canTerminate: Bool {
        userID == getuid() && id.pid > 1 && id.pid != getpid()
    }
}
