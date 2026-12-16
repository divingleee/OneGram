import AppKit
import FinderSync

final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        var urls: Set<URL> = [URL(fileURLWithPath: "/")]
        if let mounted = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil,
            options: .skipHiddenVolumes
        ) {
            urls.formUnion(mounted)
        }
        FIFinderSyncController.default().directoryURLs = urls
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        let menu = NSMenu(title: "")
        guard menuKind == .contextualMenuForItems else { return menu }

        let urls = FIFinderSyncController.default().selectedItemURLs() ?? []
        guard !urls.isEmpty else { return menu }

        let item = NSMenuItem(
            title: Self.menuTitle(),
            action: #selector(copyAbsolutePath(_:)),
            keyEquivalent: ""
        )
        item.target = self
        let iconConfig = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
            .applying(.init(paletteColors: [.white]))
        let icon = NSImage(
            systemSymbolName: "signpost.right",
            accessibilityDescription: nil
        )?.withSymbolConfiguration(iconConfig)
        icon?.isTemplate = false
        item.image = icon
        menu.addItem(item)
        return menu
    }

    @objc private func copyAbsolutePath(_ sender: AnyObject?) {
        guard let urls = FIFinderSyncController.default().selectedItemURLs(), !urls.isEmpty else {
            return
        }
        let paths = urls.map(\.path).joined(separator: "\n")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(paths, forType: .string)
    }

    private static func menuTitle() -> String {
        let preferred = Locale.preferredLanguages.first ?? ""
        if preferred.hasPrefix("en") {
            return "Copy Absolute Path"
        }
        return "复制文件绝对路径"
    }
}
