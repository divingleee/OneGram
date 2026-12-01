import CoreServices
import CryptoKit
import Foundation

nonisolated struct AppUpdate: Equatable, Sendable {
    let tag: String
    let pageURL: URL
    let downloadURL: URL
    let filename: String
    let size: Int
    let sha256: String
}

nonisolated enum GitHubUpdates {
    private static let feedURL = URL(string: "https://api.github.com/repos/divingleee/OneGram/releases?per_page=100")!
    private static let releasesURL = URL(string: "https://github.com/divingleee/OneGram/releases")!

    enum DownloadError: Error {
        case invalidPackage
    }

    @concurrent
    static func latest(after current: ReleaseVersion) async throws -> AppUpdate? {
        var request = URLRequest(url: feedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response)
        return try selectUpdate(from: data, after: current)
    }

    static func selectUpdate(from data: Data, after current: ReleaseVersion) throws -> AppUpdate? {
        let releases = try JSONDecoder().decode([Release].self, from: data)
        var latestVersion = current
        var update: AppUpdate?

        for release in releases where !release.draft {
            guard let version = ReleaseVersion(release.tag), version > latestVersion,
                  current.isPrerelease || (!release.prerelease && !version.isPrerelease) else { continue }

            let filename = "OneGram-\(release.tag).dmg"
            guard let asset = release.assets.first(where: {
                $0.name == filename && $0.state == "uploaded" && $0.size > 0
            }), let digest = asset.digest,
                digest.range(of: #"\Asha256:[a-fA-F0-9]{64}\z"#, options: .regularExpression) != nil else { continue }

            latestVersion = version
            update = AppUpdate(
                tag: release.tag,
                pageURL: releasesURL.appending(path: "tag").appending(component: release.tag),
                downloadURL: releasesURL.appending(path: "download").appending(component: release.tag)
                    .appending(component: filename),
                filename: filename,
                size: asset.size,
                sha256: String(digest.dropFirst("sha256:".count)).lowercased()
            )
        }
        return update
    }

    @concurrent
    static func download(_ update: AppUpdate) async throws -> URL {
        let request = URLRequest(url: update.downloadURL, timeoutInterval: 60)
        let (downloadedURL, response) = try await URLSession.shared.download(for: request)
        var temporaryURL = downloadedURL
        let files = FileManager.default
        defer { try? files.removeItem(at: temporaryURL) }
        try validate(response)

        guard try temporaryURL.resourceValues(forKeys: [.fileSizeKey]).fileSize == update.size,
              try sha256(of: temporaryURL) == update.sha256 else {
            throw DownloadError.invalidPackage
        }

        var values = URLResourceValues()
        values.quarantineProperties = [
            kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload as String,
            kLSQuarantineAgentNameKey as String: "OneGram",
            kLSQuarantineOriginURLKey as String: update.pageURL,
            kLSQuarantineDataURLKey as String: update.downloadURL
        ]
        try temporaryURL.setResourceValues(values)

        let directory = try files.url(for: .downloadsDirectory, in: .userDomainMask,
                                      appropriateFor: nil, create: true)
        let name = (update.filename as NSString).deletingPathExtension
        var packageURL = directory.appending(component: update.filename)
        var copyNumber = 2
        while true {
            do {
                try files.moveItem(at: temporaryURL, to: packageURL)
                return packageURL
            } catch CocoaError.fileWriteFileExists {
                packageURL = directory.appending(component: "\(name) (\(copyNumber)).dmg")
                copyNumber += 1
            }
        }
    }

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url?.scheme == "https" else {
            throw URLError(.badServerResponse)
        }
    }

    private static func sha256(of url: URL) throws -> String {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var sha256 = SHA256()
        while let chunk = try file.read(upToCount: 64 * 1024), !chunk.isEmpty {
            sha256.update(data: chunk)
        }
        return sha256.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private struct Release: Decodable {
        let tag: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]

        private enum CodingKeys: String, CodingKey {
            case tag = "tag_name"
            case draft, prerelease, assets
        }
    }

    private struct Asset: Decodable {
        let name: String
        let state: String
        let size: Int
        let digest: String?
    }
}
