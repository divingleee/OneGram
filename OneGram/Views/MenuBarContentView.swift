import AppKit
import SwiftUI

struct MenuBarContentView: View {
    @Environment(\.openSettings) private var openSettings
    @StateObject private var monitor = ProcessMonitor()
    @State private var isVisible = false
    @State private var search = ""
    @State private var pendingTermination: ProcessSample?
    @State private var isTerminating = false
    @State private var notice: String?

    private var query: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var rows: [ProcessSample] {
        let processes = monitor.snapshot?.rows ?? []
        guard !query.isEmpty else { return Array(processes.prefix(10)) }
        return Array(processes.lazy.filter { process in
            process.name.localizedCaseInsensitiveContains(query)
                || process.appName?.localizedCaseInsensitiveContains(query) == true
        }.prefix(10))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            processTable(rows)
                .frame(height: 292)
                .overlay {
                    if monitor.snapshot == nil {
                        ProgressView("正在采集进程…").controlSize(.small)
                    } else if monitor.snapshot?.rows.isEmpty == true {
                        ContentUnavailableView("暂时无法读取进程", systemImage: "waveform.path")
                    } else if rows.isEmpty {
                        ContentUnavailableView.search(text: query)
                    }
                }
            footer
                .frame(minHeight: 26)
        }
        .padding(14)
        .frame(width: 920)
        .background(PopoverVisibility(onChange: visibilityChanged))
        .onDisappear { visibilityChanged(false) }
    }

    private func visibilityChanged(_ visible: Bool) {
        isVisible = visible
        monitor.setVisible(visible)
        if !visible {
            pendingTermination = nil
            notice = nil
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("进程监视").font(.headline)
                Text("前 10 个进程 · 按下载速度、CPU 和内存排序")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            TextField("搜索进程名称或 App 名称", text: $search)
                .textFieldStyle(.roundedBorder)
                .frame(width: 230)
        }
    }

    private func processTable(_ rows: [ProcessSample]) -> some View {
        Table(rows) {
            TableColumn("进程名称") { process in
                Text(process.name).lineLimit(1).help(process.name)
            }
            .width(165)
            TableColumn("所属 App") { process in
                Text(process.appName ?? "—").lineLimit(1).help(process.appName ?? "独立进程")
            }
            .width(120)
            TableColumn("下载速度") { process in
                Text(process.downloadRate.map {
                    if $0 < 1024 { return "\($0) B/s" }
                    return ByteCountFormatter.string(fromByteCount: Int64(clamping: $0), countStyle: .binary) + "/s"
                } ?? "—")
                .monospacedDigit()
            }
            .width(95)
            TableColumn("CPU 使用率") { process in
                Text(process.cpuPercent.map { String(format: "%.1f%%", $0) } ?? "—")
                    .monospacedDigit()
            }
            .width(80)
            TableColumn("内存占用") { process in
                Text(ByteCountFormatter.string(fromByteCount: process.memoryBytes, countStyle: .memory))
                    .monospacedDigit()
            }
            .width(80)
            TableColumn("PID") { process in
                Text(verbatim: String(process.id.pid)).monospacedDigit()
            }
            .width(58)
            TableColumn("启动用户") { process in
                Text(process.user).lineLimit(1).help(process.user)
            }
            .width(85)
            TableColumn("操作") { process in
                Button("结束") {
                    notice = nil
                    pendingTermination = process
                }
                .controlSize(.small)
                .disabled(!process.canTerminate || isTerminating)
                .accessibilityLabel("结束 \(process.name)")
                .help(process.canTerminate ? "结束此进程" : "此进程无法从 OneGram 结束")
            }
            .width(58)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: rows.count > 1))
    }

    @ViewBuilder
    private var footer: some View {
        if let process = pendingTermination {
            HStack(spacing: 10) {
                Text("结束 \(process.name)（PID \(String(process.id.pid))）？")
                    .lineLimit(1)
                Spacer()
                Button("取消") { pendingTermination = nil }
                Button("结束进程", role: .destructive) {
                    pendingTermination = nil
                    isTerminating = true
                    Task {
                        let result = await monitor.terminate(process)
                        isTerminating = false
                        if isVisible { notice = result }
                    }
                }
            }
        } else {
            HStack(spacing: 10) {
                Button {
                    NSApp.activate()
                    openSettings()
                } label: {
                    Label("偏好设置", systemImage: "gearshape")
                }

                if let status = notice ?? (monitor.snapshot?.hasNetworkData == false ? "网络速率暂不可用" : nil) {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()
                Button(role: .destructive) {
                    NSApp.terminate(nil)
                } label: {
                    Label("退出", systemImage: "power")
                }
            }
        }
    }
}
