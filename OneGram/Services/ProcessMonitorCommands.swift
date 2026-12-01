import Darwin
import Foundation

@MainActor
enum ProcessMonitorCommands {
    static func processes(pid: pid_t? = nil) async -> Data? {
        let selection = pid.map { ["-p", String($0)] } ?? ["-A"]
        return await run("/bin/ps", selection + ["-ww", "-o", "pid=,ruid=,ruser=,rss=,time=,lstart=,comm="])
    }

    static func network() async -> Data? {
        await run("/usr/bin/nettop", ["-P", "-L", "2", "-d", "-n", "-x", "-J", "bytes_in", "-s", "1"])
    }

    static func ports() async -> Data? {
        await run("/usr/sbin/lsof", ["-nP", "-iTCP", "-iUDP", "-Fpn"])
    }

    private static func run(_ executable: String, _ arguments: [String]) async -> Data? {
        guard !Task.isCancelled else { return nil }
        let process = Process()
        let pipe = Pipe()
        let reader = pipe.fileHandleForReading
        let (stream, continuation) = AsyncStream<Data>.makeStream()

        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        process.environment = ["LC_ALL": "en_US.UTF-8", "TZ": "UTC"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        reader.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                continuation.finish()
            } else {
                continuation.yield(data)
            }
        }
        defer {
            reader.readabilityHandler = nil
            continuation.finish()
            if process.isRunning { process.terminate() }
        }

        do {
            try process.run()
        } catch {
            return nil
        }

        let timeout = Task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled && process.isRunning { process.terminate() }
        }
        defer { timeout.cancel() }

        var output = Data()
        for await chunk in stream {
            output.append(chunk)
        }
        return !Task.isCancelled && !output.isEmpty ? output : nil
    }
}
