import AppKit
import Combine
import Foundation

@MainActor
final class AppUpdater: ObservableObject {
    enum CheckState: Equatable {
        case idle, checking, complete, failed
    }

    enum DownloadState: Equatable {
        case idle, downloading, ready(URL, opened: Bool), failed(LocalizedStringResource)
    }

    @Published private(set) var update: AppUpdate?
    @Published private(set) var checkState = CheckState.idle
    @Published private(set) var downloadState = DownloadState.idle
    @Published var automaticallyChecksForUpdates: Bool {
        didSet {
            guard automaticallyChecksForUpdates != oldValue else { return }
            defaults.set(automaticallyChecksForUpdates, forKey: Self.automaticChecksKey)
            if automaticallyChecksForUpdates {
                startAutomaticChecks()
            } else {
                checkLoop?.cancel()
                checkLoop = nil
            }
        }
    }

    let currentTag: String
    private let currentVersion: ReleaseVersion?
    private let defaults: UserDefaults
    private static let automaticChecksKey = "automaticallyChecksForUpdates"
    private var checkLoop: Task<Void, Never>?
    private var activeCheck: Task<Void, Never>?

    init(bundle: Bundle = .main, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        automaticallyChecksForUpdates = defaults.object(forKey: Self.automaticChecksKey) as? Bool ?? true
        let releaseTag = bundle.object(forInfoDictionaryKey: "OneGramReleaseTag") as? String
        let marketingVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        currentTag = releaseTag.flatMap { ReleaseVersion($0) == nil ? nil : $0 } ?? marketingVersion ?? "—"
        currentVersion = ReleaseVersion(currentTag)
    }

    func startAutomaticChecks() {
        guard automaticallyChecksForUpdates, checkLoop == nil else { return }
        checkLoop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.checkForUpdates()
                guard let state = self?.checkState else { return }
                try? await Task.sleep(for: state == .failed ? .seconds(3600) : .seconds(86_400),
                                      tolerance: .seconds(60))
            }
        }
    }

    deinit {
        checkLoop?.cancel()
    }

    func checkForUpdates() async {
        if let activeCheck {
            await activeCheck.value
            return
        }

        // 自动和手动检查共用正在进行的请求。关闭开关后只停止后续定时检查。
        let task = Task { await performCheck() }
        activeCheck = task
        await task.value
    }

    private func performCheck() async {
        defer { activeCheck = nil }
        guard let currentVersion else {
            checkState = .failed
            return
        }
        checkState = .checking
        do {
            let latest = try await GitHubUpdates.latest(after: currentVersion)
            if latest != update {
                update = latest
                downloadState = .idle
            }
            checkState = .complete
        } catch {
            // 离线时保留上次已确认的更新。
            checkState = .failed
        }
    }

    func downloadUpdate() async {
        guard let update, downloadState != .downloading else { return }
        downloadState = .downloading
        do {
            let package = try await GitHubUpdates.download(update)
            guard self.update == update else { return }
            openInstaller(package)
        } catch {
            guard self.update == update else { return }
            let message: LocalizedStringResource
            switch error {
            case GitHubUpdates.DownloadError.invalidPackage:
                message = "安装包校验失败，请重新下载。"
            case CocoaError.fileWriteNoPermission:
                message = "无法保存到「下载」文件夹，请检查写入权限。"
            default:
                message = "下载失败，请稍后重试。"
            }
            downloadState = .failed(message)
        }
    }

    func openInstaller(_ package: URL) {
        guard FileManager.default.fileExists(atPath: package.path) else {
            downloadState = .failed("找不到安装包，请重新下载。")
            return
        }
        downloadState = .ready(package, opened: NSWorkspace.shared.open(package))
    }
}
