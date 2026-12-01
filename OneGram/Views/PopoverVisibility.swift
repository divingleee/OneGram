import AppKit
import Combine
import SwiftUI

/// 菜单栏弹窗可能被 SwiftUI 复用，使用窗口可见状态控制采集。
struct PopoverVisibility: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> Observer {
        let view = Observer()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: Observer, context: Context) {
        view.onChange = onChange
    }

    final class Observer: NSView {
        var onChange: ((Bool) -> Void)?
        private var subscriptions: Set<AnyCancellable> = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            subscriptions.removeAll()
            if let window {
                for name in [NSWindow.didChangeOcclusionStateNotification, NSWindow.didBecomeKeyNotification,
                             NSWindow.didResignKeyNotification, NSWindow.didDeminiaturizeNotification] {
                    NotificationCenter.default.publisher(for: name, object: window)
                        .sink { [weak self] _ in self?.reportAfterWindowUpdate() }
                        .store(in: &subscriptions)
                }
                for name in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification] {
                    NotificationCenter.default.publisher(for: name, object: window)
                        .sink { [weak self] _ in self?.onChange?(false) }
                        .store(in: &subscriptions)
                }
            }
            reportAfterWindowUpdate()
        }

        private func reportAfterWindowUpdate() {
            Task { @MainActor [weak self] in
                guard let self else { return }
                // AppKit 更新窗口顺序后再读取状态，覆盖关闭、收起和再次打开。
                onChange?(window.map { $0.isVisible && !$0.isMiniaturized } ?? false)
            }
        }
    }
}
