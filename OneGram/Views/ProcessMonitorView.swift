import AppKit
import SwiftUI

struct ProcessMonitorView: View {
    static let windowID = "process-monitor"

    @Environment(\.openSettings) private var openSettings
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var settings: AppSettings
    @StateObject private var monitor: ProcessMonitor
    @State private var isVisible = false
    @State private var search = ""
    @State private var selectedProcessID: ProcessIdentity?
    @State private var hoveredProcessID: ProcessIdentity?
    @State private var pendingTermination: ProcessSample?
    @State private var showsTerminationAlert = false
    @State private var isTerminating = false
    @State private var terminationError: LocalizedStringResource?
    private let columnSpacing: CGFloat = 14
    private let isStandalone: Bool

    init(settings: AppSettings, isStandalone: Bool = false) {
        self.settings = settings
        self.isStandalone = isStandalone
        _monitor = StateObject(wrappedValue: ProcessMonitor(settings: settings))
    }

    private enum ProcessColumn: CaseIterable {
        case name, app, download, cpu, memory, pid, port, user

        var title: LocalizedStringKey {
            switch self {
            case .name: return "进程名称"
            case .app: return "所属 App"
            case .download: return "下载速度"
            case .cpu: return "CPU 使用率"
            case .memory: return "内存占用"
            case .pid: return "PID"
            case .port: return "端口号"
            case .user: return "启动用户"
            }
        }

        var leadingPadding: CGFloat { self == .name ? 8 : 0 }

        var width: CGFloat {
            switch self {
            case .name: return 179
            case .app: return 126
            case .download: return 100
            case .cpu, .memory: return 80
            case .pid: return 57
            case .port: return 156
            case .user: return 108
            }
        }
    }

    private var query: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var status: LocalizedStringKey? {
        monitor.snapshot?.hasNetworkData == false ? "网络速率暂不可用" : nil
    }

    private var showsTerminationError: Binding<Bool> {
        Binding(
            get: { terminationError != nil },
            set: { if !$0 { terminationError = nil } }
        )
    }

    private var selectedProcess: ProcessSample? {
        guard let selectedProcessID else { return nil }
        return monitor.snapshot?.rows.first { $0.id == selectedProcessID }
    }

    private var rows: [ProcessSample] {
        let processes = monitor.snapshot?.rows ?? []
        let query = self.query
        return Array(processes.lazy.filter { process in
            query.isEmpty || process.name.localizedCaseInsensitiveContains(query)
                || process.appName?.localizedCaseInsensitiveContains(query) == true
        }.prefix(settings.processDisplayCount))
    }

    var body: some View {
        let displayedRows = rows
        VStack(alignment: .leading, spacing: 12) {
            header.alert("结束进程失败", isPresented: showsTerminationError, presenting: terminationError) { _ in
                Button("好", role: .cancel) {}
            } message: { error in
                Text(verbatim: settings.language.localized(error))
            }
            processTable(displayedRows)
                .frame(height: 350)
                .overlay {
                    if monitor.snapshot == nil {
                        ProgressView("正在采集进程…").controlSize(.small)
                    } else if monitor.snapshot?.rows.isEmpty == true {
                        ContentUnavailableView("暂时无法读取进程", systemImage: "waveform.path")
                    } else if displayedRows.isEmpty {
                        ContentUnavailableView {
                            Label("未找到「\(query)」", systemImage: "magnifyingglass")
                        } description: {
                            Text("请检查拼写或尝试其他搜索词。")
                        }
                    }
                }
            if !isStandalone || status != nil {
                footer
                    .frame(minHeight: 26)
            }
        }
        .padding(14)
        .frame(width: 1012)
        .background(PopoverVisibility(onChange: visibilityChanged))
        .onDisappear { visibilityChanged(false) }
        .onChange(of: query) {
            selectedProcessID = nil
            hoveredProcessID = nil
            pendingTermination = nil
        }
        .alert("退出所选进程？", isPresented: $showsTerminationAlert, presenting: pendingTermination) { process in
            Button("退出") { terminate(process, force: false) }
                .keyboardShortcut(.defaultAction)
            Button("强制退出") { terminate(process, force: true) }
            Button("取消", role: .cancel) { pendingTermination = nil }
        } message: { process in
            Text("「\(process.name)」 · PID \(String(process.id.pid))")
        }
    }

    private func visibilityChanged(_ visible: Bool) {
        isVisible = visible
        monitor.setVisible(visible)
        if !visible {
            selectedProcessID = nil
            hoveredProcessID = nil
            pendingTermination = nil
            showsTerminationAlert = false
            terminationError = nil
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text("进程监控").font(.headline)
            Spacer()
            if let selectedProcess {
                selectedProcessControls(selectedProcess)
            }
            TextField("搜索进程名称或 App 名称", text: $search)
                .textFieldStyle(.roundedBorder)
                .frame(width: 230)
        }
    }

    private func selectedProcessControls(_ process: ProcessSample) -> some View {
        let title = process.appName.map { "\(process.name)（\($0)）" } ?? process.name
        let restriction = process.terminationRestriction ?? (isTerminating ? "正在发送结束请求，请稍候。" : nil)
        let language = settings.language
        let canTerminate = restriction == nil
        let tint = colorScheme == .dark
            ? Color(red: 0.88, green: 0.59, blue: 0.59)
            : Color(red: 0.62, green: 0.33, blue: 0.34)

        return HStack(spacing: 8) {
            Text(title)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: 420, alignment: .trailing)
                .help(title)

            Button {
                pendingTermination = process
                showsTerminationAlert = isStandalone
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(canTerminate ? tint : Color.secondary)
                    .frame(width: 25, height: 25)
                    .background((canTerminate ? tint : Color.secondary).opacity(0.14), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canTerminate)
            .accessibilityLabel("结束 \(process.name)")
            .help(language.localized(restriction ?? "结束所选进程"))
            .overlay {
                if let restriction {
                    ProcessRestrictionTooltip(text: language.localized(restriction))
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private func processTable(_ rows: [ProcessSample]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: columnSpacing) {
                ForEach(ProcessColumn.allCases, id: \.self) { column in
                    Text(column.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, column.leadingPadding)
                        .frame(width: column.width, height: 26, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            ScrollView {
                processRows(rows)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .id(query)
        }
    }

    private func processRows(_ rows: [ProcessSample]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(rows) { process in
                processRow(process)

                Divider()
                    .opacity(0.5)
            }
        }
    }

    private func processRow(_ process: ProcessSample) -> some View {
        let isSelected = process.id == selectedProcessID
        let ports = process.localPorts.map(String.init).joined(separator: ", ")
        let background = isSelected ? Color.blue.opacity(0.15)
            : Color.primary.opacity(hoveredProcessID == process.id ? 0.05 : 0)

        return Button {
            selectedProcessID = process.id
            pendingTermination = nil
        } label: {
            HStack(spacing: columnSpacing) {
                textCell(.name, process.name).help(process.name)
                textCell(.app, process.appName ?? "—")
                    .help(process.appName ?? settings.language.localized("独立进程"))
                textCell(.download, process.downloadRate.map {
                    if $0 < 1024 { return "\($0) B/s" }
                    return ByteCountFormatter.string(fromByteCount: Int64(clamping: $0), countStyle: .binary) + "/s"
                } ?? "—", numeric: true)
                textCell(.cpu, process.cpuPercent.map { String(format: "%.1f%%", $0) } ?? "—", numeric: true)
                textCell(.memory, ByteCountFormatter.string(fromByteCount: process.memoryBytes, countStyle: .memory),
                         numeric: true)
                textCell(.pid, String(process.id.pid), numeric: true)
                textCell(.port, ports.isEmpty ? "—" : ports, numeric: true)
                    .help(ports.isEmpty ? settings.language.localized("无可显示的本地端口") : ports)
                textCell(.user, process.user).help(process.user)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(background, in: RoundedRectangle(cornerRadius: 4))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onHover { hovered in
            if hovered {
                hoveredProcessID = process.id
            } else if hoveredProcessID == process.id {
                hoveredProcessID = nil
            }
        }
    }

    private func textCell(_ column: ProcessColumn, _ value: String, numeric: Bool = false) -> some View {
        Text(verbatim: value)
            .font(numeric ? .callout.monospacedDigit() : .callout)
            .lineLimit(1)
            .padding(.leading, column.leadingPadding)
            .frame(width: column.width, height: 26, alignment: .leading)
            .accessibilityLabel(column.title)
            .accessibilityValue(value)
    }

    @ViewBuilder
    private var footer: some View {
        if !isStandalone, let process = pendingTermination {
            HStack(spacing: 10) {
                Text("结束 \(process.name)（PID \(String(process.id.pid))）？")
                    .lineLimit(1)
                Spacer()
                Button("取消") { pendingTermination = nil }
                Button("结束进程", role: .destructive) {
                    terminate(process, force: false)
                }
                Button("强制结束", role: .destructive) {
                    terminate(process, force: true)
                }
                .help("立即终止进程，进程无法保存未完成的工作。")
            }
        } else {
            HStack(spacing: 10) {
                if !isStandalone {
                    Button {
                        NSApp.activate()
                        openSettings()
                    } label: {
                        Label("偏好设置", systemImage: "gearshape")
                    }
                }

                if let status {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()
                if !isStandalone {
                    Button(role: .destructive) {
                        NSApp.terminate(nil)
                    } label: {
                        Label("退出", systemImage: "power")
                    }
                }
            }
        }
    }

    private func terminate(_ process: ProcessSample, force: Bool) {
        pendingTermination = nil
        isTerminating = true
        Task {
            let error = await monitor.terminate(process, force: force)
            isTerminating = false
            if isVisible { terminationError = error }
        }
    }
}

private struct ProcessRestrictionTooltip: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        view.toolTip = text
    }
}
