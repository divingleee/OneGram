import AppKit
import Combine
import Foundation

@MainActor
final class AppUpdater: ObservableObject {
    enum CheckState: Equatable {
        case idle, checking, complete, failed
    }

    enum DownloadState: Equatable {
        case idle, downloading, ready(URL), failed(String)
    }

    @Published private(set) var update: AppUpdate?
    @Published private(set) var checkState = CheckState.idle
    @Published private(set) var downloadState = DownloadState.idle

    let currentTag: String
    private let currentVersion: ReleaseVersion?
    private var checkLoop: Task<Void, Never>?

    init(bundle: Bundle = .main) {
        let releaseTag = bundle.object(forInfoDictionaryKey: "OneGramReleaseTag") as? String
        let marketingVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        currentTag = releaseTag.flatMap { ReleaseVersion($0) == nil ? nil : $0 } ?? marketingVersion ?? "—"
        currentVersion = ReleaseVersion(currentTag)
    }

    func startAutomaticChecks() {
        guard checkLoop == nil else { return }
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
        guard checkState != .checking else { return }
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
            downloadState = .ready(package)
        } catch {
            guard self.update == update else { return }
            let message: String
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
        if !NSWorkspace.shared.open(package) {
            downloadState = .failed("无法打开安装包，请重新下载。")
        }
    }
}
