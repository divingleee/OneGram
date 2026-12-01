import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var launchAtLogin: LaunchAtLogin
    @ObservedObject var updater: AppUpdater
    @State private var selection: Pane? = .menuBar

    private enum Pane: String, CaseIterable, Identifiable {
        case menuBar = "菜单栏显示"
        case sampling = "采样"
        case general = "通用"

        var id: Self { self }

        var icon: String {
            switch self {
            case .menuBar: return "menubar.rectangle"
            case .sampling: return "waveform.path"
            case .general: return "gearshape"
            }
        }
    }

    var body: some View {
        let pane = selection ?? .menuBar
        NavigationSplitView {
            List(Pane.allCases, selection: $selection) { item in
                Label(item.rawValue, systemImage: item.icon)
                    .tag(item)
            }
            .listStyle(.sidebar)
            .accessibilityLabel("设置分类")
            .navigationSplitViewColumnWidth(min: 140, ideal: 154, max: 180)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                detail(for: pane)
            }
            .formStyle(.grouped)
            .id(pane)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(width: 660, height: 500)
    }

    @ViewBuilder
    private func detail(for pane: Pane) -> some View {
        switch pane {
        case .menuBar:
            Section("菜单栏显示") {
                MetricToggles(settings: settings)

                Picker("文字颜色", selection: $settings.menuBarTextColor) {
                    ForEach(MenuBarTextColor.allCases) { color in
                        Text(color.title).tag(color)
                    }
                }
                .pickerStyle(.segmented)
            }

        case .sampling:
            Section("采样") {
                Picker("刷新间隔", selection: $settings.refreshInterval) {
                    Text("1 秒").tag(1.0)
                    Text("2 秒").tag(2.0)
                    Text("3 秒").tag(3.0)
                    Text("5 秒").tag(5.0)
                }
                .pickerStyle(.inline)

                Text("只采集已勾选的指标；全部关闭时应用不做任何采样。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

        case .general:
            Section("通用") {
                Toggle("登录时启动", isOn: launchAtLogin.binding)

                if launchAtLogin.needsApproval {
                    Text("请到「系统设置 → 通用 → 登录项」中允许 OneGram。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let error = launchAtLogin.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Toggle("在 Dock 中显示图标", isOn: $settings.showDockIcon)

                Text("关闭后本应用只保留菜单栏图标，不占用 Dock 和 ⌘Tab。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            SoftwareUpdateSection(updater: updater)

            Section("反馈") {
                LabeledContent("联系邮箱") {
                    Text(verbatim: "meiyoudidedizhu@gmail.com")
                        .textSelection(.enabled)
                }
            }
        }
    }
}
