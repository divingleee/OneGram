import AppKit
import SwiftUI

@MainActor
enum WindowActivator {
    static func openSettings(_ openSettings: OpenSettingsAction) {
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate()
        openSettings()

        DispatchQueue.main.async {
            bringToFront { window in
                let id = window.identifier?.rawValue ?? ""
                return id.localizedCaseInsensitiveContains("settings")
            }
        }
    }

    static func openWindow(id: String, using openWindow: OpenWindowAction) {
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate()
        openWindow(id: id)

        DispatchQueue.main.async {
            bringToFront { window in
                let identifier = window.identifier?.rawValue ?? ""
                return identifier.localizedCaseInsensitiveContains(id)
            }
        }
    }

    private static func bringToFront(matching predicate: (NSWindow) -> Bool) {
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate()

        let target = NSApp.windows.first(where: { window in
            window.level == .normal && window.canBecomeKey && predicate(window)
        }) ?? NSApp.windows.first(where: { window in
            window.level == .normal && window.canBecomeKey && window.isVisible
        })

        guard let target else { return }
        if target.isMiniaturized {
            target.deminiaturize(nil)
        }
        target.orderFrontRegardless()
        target.makeKeyAndOrderFront(nil)
    }
}
