import Darwin
import Foundation

actor ProcessCollector {
    struct Snapshot: Sendable {
        let rows: [ProcessSample]
        let hasNetworkData: Bool
    }

    private var previousCPU: [ProcessIdentity: Double] = [:]
    private var previousTime: TimeInterval?
    private var appNames: [String: String] = [:]

    func capture(_ output: Data, network: Data? = nil, ports: Data? = nil) -> Snapshot {
        let time = ProcessInfo.processInfo.systemUptime
        let elapsed = previousTime.map { time - $0 } ?? 0
        let rates = network.flatMap(Self.downloadRates)
        let localPorts = ports.map(Self.localPorts) ?? [:]
        let records = Self.records(from: output)
        var currentCPU: [ProcessIdentity: Double] = [:]
        let rows = records.map { record in
            currentCPU[record.id] = record.cpuTime
            let percent = previousCPU[record.id].flatMap { previous in
                elapsed > 0 && record.cpuTime >= previous ? 100 * (record.cpuTime - previous) / elapsed : nil
            }
            return ProcessSample(
                id: record.id, name: record.name, appName: appName(for: record.executable),
                user: record.user, userID: record.userID, cpuPercent: percent,
                memoryBytes: record.memoryBytes, downloadRate: rates.map { $0[record.id.pid] ?? 0 },
                localPorts: localPorts[record.id.pid] ?? []
            )
        }

        previousTime = time
        previousCPU = currentCPU
        return Snapshot(rows: rows.sorted { lhs, rhs in
            if lhs.downloadRate != rhs.downloadRate {
                return (lhs.downloadRate ?? 0) > (rhs.downloadRate ?? 0)
            }
            let leftCPU = lhs.cpuPercent ?? 0
            let rightCPU = rhs.cpuPercent ?? 0
            if leftCPU != rightCPU {
                return leftCPU > rightCPU
            }
            if lhs.memoryBytes != rhs.memoryBytes {
                return lhs.memoryBytes > rhs.memoryBytes
            }
            return lhs.id.pid < rhs.id.pid
        }, hasNetworkData: rates != nil)
    }

    private func appName(for path: String) -> String? {
        guard path.hasPrefix("/"), let end = path.range(of: ".app/", options: .caseInsensitive) else {
            return nil
        }
        // 嵌套的 Helper.app 归入最外层应用。
        let bundlePath = String(path[..<end.upperBound].dropLast())
        if let name = appNames[bundlePath] { return name }
        let url = URL(filePath: bundlePath, directoryHint: .isDirectory)
        let bundle = Bundle(url: url)
        let name = bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? url.deletingPathExtension().lastPathComponent
        appNames[bundlePath] = name
        return name
    }

    nonisolated static func matches(_ process: ProcessSample, output: Data) -> Bool {
        records(from: output).contains {
            $0.id == process.id && $0.userID == process.userID && $0.name == process.name
        }
    }

    private nonisolated struct Record {
        let id: ProcessIdentity
        let executable: String
        let user: String
        let userID: uid_t
        let cpuTime: Double
        let memoryBytes: Int64

        var name: String {
            executable.split(separator: "/").last.map(String.init) ?? executable
        }
    }

    private nonisolated static func records(from output: Data) -> [Record] {
        String(decoding: output, as: UTF8.self).split(whereSeparator: \.isNewline).compactMap { line in
            // lstart 在英文区域设置下占五列，最后一列是可包含空格的可执行文件路径。
            let fields = line.split(maxSplits: 10, whereSeparator: \.isWhitespace)
            guard fields.count == 11, let pid = pid_t(fields[0]), pid > 0,
                  let userID = uid_t(fields[1]), let kilobytes = Int64(fields[3]),
                  kilobytes >= 0, kilobytes <= Int64.max / 1024,
                  let cpuTime = cpuSeconds(fields[4]) else { return nil }
            return Record(
                id: ProcessIdentity(pid: pid, startTime: fields[5...9].joined(separator: " ")),
                executable: fields[10].trimmingCharacters(in: .whitespaces),
                user: String(fields[2]), userID: userID,
                cpuTime: cpuTime, memoryBytes: kilobytes * 1024
            )
        }
    }

    private nonisolated static func cpuSeconds(_ time: Substring) -> Double? {
        var seconds: Double = 0
        for component in time.split(separator: ":") {
            guard let value = Double(component), value.isFinite, value >= 0 else { return nil }
            seconds = 60 * seconds + value
        }
        return seconds
    }

    private nonisolated static func downloadRates(from output: Data) -> [pid_t: UInt64]? {
        var sample = 0
        var rates: [pid_t: UInt64] = [:]
        for line in String(decoding: output, as: UTF8.self).split(whereSeparator: \.isNewline) {
            if line == ",bytes_in," {
                sample += 1
                continue
            }
            // nettop 第一帧是累计值，第二帧是 1 秒区间的接收字节数。
            let fields = line.split(separator: ",")
            guard sample == 2, fields.count >= 2, let count = UInt64(fields[fields.count - 1]),
                  let suffix = fields[fields.count - 2].split(separator: ".").last,
                  let pid = pid_t(suffix) else { continue }
            rates[pid] = count
        }
        return sample >= 2 ? rates : nil
    }

    private nonisolated static func localPorts(from output: Data) -> [pid_t: [UInt16]] {
        var ports: [pid_t: Set<UInt16>] = [:]
        var pid: pid_t?
        for field in String(decoding: output, as: UTF8.self).split(whereSeparator: \.isNewline) {
            if field.first == "p" {
                pid = pid_t(field.dropFirst())
            } else if field.first == "n", let pid {
                let endpoint = field.dropFirst()
                let local = endpoint.range(of: "->").map { endpoint[..<$0.lowerBound] } ?? endpoint
                // IPv6 的地址部分也含冒号，端口总是在最后一个冒号之后。
                guard let separator = local.lastIndex(of: ":"),
                      let port = UInt16(local[local.index(after: separator)...]), port > 0 else { continue }
                ports[pid, default: []].insert(port)
            }
        }
        return ports.mapValues { $0.sorted() }
    }
}
