import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var launchAtLogin: LaunchAtLogin
    @ObservedObject var rightClickService: RightClickService
    @ObservedObject var updater: AppUpdater
    @State private var selection: Pane? = .menuBar

    private enum Pane: CaseIterable, Identifiable {
        case menuBar, sampling, general

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .menuBar: return "菜单栏显示"
            case .sampling: return "采样"
            case .general: return "通用"
            }
        }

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
                Label(item.title, systemImage: item.icon)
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
        .navigationTitle(settings.language.localized("OneGram 偏好设置"))
        .frame(width: 660, height: 500)
        .onAppear {
            rightClickService.refresh()
        }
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

            Section("点击菜单栏图标") {
                Toggle("在独立窗口打开进程监控", isOn: $settings.showQuickMenu)

                Text("开启后，点击菜单栏图标，再选择「进程监控」打开窗口。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

        case .sampling:
            Section("菜单栏指标") {
                Picker("刷新间隔", selection: $settings.refreshInterval) {
                    ForEach(AppSettings.refreshIntervalOptions, id: \.self) { seconds in
                        Text("\(seconds) 秒").tag(Double(seconds))
                    }
                }
                .pickerStyle(.inline)

                Text("关闭全部指标时，停止采集菜单栏指标。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("进程监控") {
                Picker("刷新间隔", selection: $settings.processRefreshInterval) {
                    ForEach(AppSettings.refreshIntervalOptions, id: \.self) { seconds in
                        Text("\(seconds) 秒").tag(seconds)
                    }
                }
                .pickerStyle(.inline)

                Picker("展示进程数", selection: $settings.processDisplayCount) {
                    ForEach(AppSettings.processDisplayCountOptions, id: \.self) { count in
                        Text(count, format: .number).tag(count)
                    }
                }
                .pickerStyle(.inline)
            }

        case .general:
            Section("通用") {
                Picker("语言", selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(verbatim: language.displayName).tag(language)
                    }
                }
                .pickerStyle(.menu)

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

                Toggle("启动右键服务", isOn: rightClickService.binding)

                Text("开启后，在访达中右键点击文件即可复制文件绝对路径。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if let error = rightClickService.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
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
