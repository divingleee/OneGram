import SwiftUI

struct SoftwareUpdateSection: View {
    @ObservedObject var updater: AppUpdater
    @Environment(\.locale) private var locale

    var body: some View {
        Section("软件更新") {
            Toggle(isOn: $updater.automaticallyChecksForUpdates) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("自动检查更新")
                    Text("每天检查一次")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityLabel("自动检查更新")
            .accessibilityHint("每天检查一次，启动时也会检查。")
            .help("开启后，OneGram 也会在每次启动时检查新版本。")

            LabeledContent {
                updateAction
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("当前版本 \(updater.currentTag)")
                        .monospacedDigit()
                        .textSelection(.enabled)

                    if let status {
                        status
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let update = updater.update {
                Link(destination: update.pageURL) {
                    HStack(spacing: 4) {
                        Text("查看更新说明")
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 8, weight: .medium))
                            .accessibilityHidden(true)
                    }
                    .font(.caption)
                }
            }
        }
    }

    @ViewBuilder
    private var updateAction: some View {
        if updater.update == nil {
            Button {
                Task { await updater.checkForUpdates() }
            } label: {
                actionLabel(updater.checkState == .checking ? "检查中…" : "检查更新")
            }
            .disabled(updater.checkState == .checking)
        } else {
            switch updater.downloadState {
            case .idle, .failed:
                Button {
                    Task { await updater.downloadUpdate() }
                } label: {
                    actionLabel("立即更新")
                }
                .buttonStyle(.borderedProminent)
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(.red)
                        .strokeBorder(.background, lineWidth: 1.5)
                        .frame(width: 10, height: 10)
                        .offset(x: 3, y: -3)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            case .downloading:
                ProgressView()
                    .controlSize(.small)
                    .frame(minWidth: 68)
                    .accessibilityLabel("正在下载安装包")
            case .ready(let package, let opened):
                Button {
                    updater.openInstaller(package)
                } label: {
                    actionLabel(opened ? "再次打开" : "打开安装包")
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func actionLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .frame(minWidth: 68)
    }

    private var status: Text? {
        if let update = updater.update {
            switch updater.downloadState {
            case .idle: return Text("可更新至 \(update.tag)")
            case .downloading: return Text("正在下载安装包…")
            case .ready(_, true): return Text("已保存到「下载」。退出 OneGram 后，将新版拖到「应用程序」替换。")
            case .ready(_, false): return Text("安装包已保存到「下载」。打开失败，可重试。")
            case .failed(var message):
                message.locale = locale
                return Text(verbatim: String(localized: message))
            }
        }

        switch updater.checkState {
        case .idle: return nil
        case .checking: return Text("正在检查新版本…")
        case .complete: return Text("已是最新版本")
        case .failed: return Text("检查失败，请重试")
        }
    }
}
