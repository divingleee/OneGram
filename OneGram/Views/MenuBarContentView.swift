import AppKit
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var settings: AppSettings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if settings.showQuickMenu {
            VStack(spacing: 5) {
                Button {
                    NSApp.activate()
                    openWindow(id: ProcessMonitorView.windowID)
                } label: {
                    actionLabel("进程监控", icon: "waveform.path")
                }

                Button {
                    NSApp.activate()
                    openSettings()
                } label: {
                    actionLabel("偏好设置", icon: "gearshape")
                }

                Button(role: .destructive) {
                    NSApp.terminate(nil)
                } label: {
                    actionLabel("结束", icon: "power")
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .padding(10)
            .frame(width: 174)
        } else {
            ProcessMonitorView(settings: settings)
        }
    }

    private func actionLabel(_ title: LocalizedStringKey, icon: String) -> some View {
        Label(title, systemImage: icon)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
