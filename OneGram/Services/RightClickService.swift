//
//  RightClickService.swift
//  OneGram
//
//  【Service 层】「启动右键服务」开关的封装。
//
//  通过内置的 Finder Sync 扩展（com.max.OneGram.FinderSync）在访达文件右键菜单
//  顶层直接显示「复制文件绝对路径」；通过 pluginkit 异步控制扩展的启用与停用，
//  避免在主线程或 App 启动阶段阻塞。
//

import AppKit
import Combine
import Foundation
import SwiftUI

@MainActor
final class RightClickService: ObservableObject {

    /// 当前 Finder 扩展是否处于启用状态（以 pluginkit 返回的真实状态为准）。
    @Published private(set) var isEnabled = false

    /// 启用或停用失败时的错误提示。
    @Published private(set) var errorMessage: String?

    static let extensionBundleID = "com.max.OneGram.FinderSync"
    private static let extensionBundleName = "OneGramFinderSync.appex"
    nonisolated private static let legacyWorkflowName = "OneGramCopyAbsolutePath.workflow"

    private var activeTask: Task<Void, Never>?

    init() {}

    func setEnabled(_ enabled: Bool) {
        activeTask?.cancel()
        isEnabled = enabled
        errorMessage = nil

        let appexPath = embeddedExtensionPath()
        let bundleID = Self.extensionBundleID

        activeTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                Self.removeLegacyWorkflowIfNeeded()
                do {
                    if enabled {
                        if let appexPath {
                            _ = try Self.runPluginkit(arguments: ["-a", appexPath])
                        }
                        _ = try Self.runPluginkit(arguments: ["-e", "use", "-i", bundleID])
                    } else {
                        _ = try Self.runPluginkit(arguments: ["-e", "ignore", "-i", bundleID])
                    }
                    let actualEnabled = Self.queryIsEnabled(bundleID: bundleID)
                    return Result<Bool, Error>.success(actualEnabled)
                } catch {
                    return Result<Bool, Error>.failure(error)
                }
            }.value

            guard !Task.isCancelled else { return }

            switch result {
            case .success(let actualEnabled):
                isEnabled = actualEnabled
                errorMessage = nil
            case .failure(let error):
                errorMessage = error.localizedDescription
                refresh()
            }
        }
    }

    func refresh() {
        activeTask?.cancel()
        let bundleID = Self.extensionBundleID

        activeTask = Task {
            let actualEnabled = await Task.detached(priority: .utility) {
                Self.removeLegacyWorkflowIfNeeded()
                return Self.queryIsEnabled(bundleID: bundleID)
            }.value

            guard !Task.isCancelled else { return }
            isEnabled = actualEnabled
        }
    }

    var binding: Binding<Bool> {
        Binding(
            get: { [weak self] in self?.isEnabled ?? false },
            set: { [weak self] in self?.setEnabled($0) }
        )
    }

    // MARK: - Private

    private func embeddedExtensionPath() -> String? {
        guard let plugInsURL = Bundle.main.builtInPlugInsURL else { return nil }
        let appexURL = plugInsURL.appendingPathComponent(Self.extensionBundleName, isDirectory: true)
        return FileManager.default.fileExists(atPath: appexURL.path) ? appexURL.path : nil
    }

    nonisolated private static func queryIsEnabled(bundleID: String) -> Bool {
        guard let output = try? runPluginkit(arguments: ["-m", "-i", bundleID]) else {
            return false
        }
        return output
            .split(whereSeparator: \.isNewline)
            .contains { line in
                line.contains(bundleID) && line.hasPrefix("+")
            }
    }

    nonisolated private static func removeLegacyWorkflowIfNeeded() {
        let fileManager = FileManager.default
        let libraryURL = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library", isDirectory: true)
        let workflowURL = libraryURL
            .appendingPathComponent("Services", isDirectory: true)
            .appendingPathComponent(legacyWorkflowName, isDirectory: true)
        if fileManager.fileExists(atPath: workflowURL.path) {
            try? fileManager.removeItem(at: workflowURL)
            NSUpdateDynamicServices()
        }
    }

    @discardableResult
    nonisolated private static func runPluginkit(arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()

        let outData = stdout.fileHandleForReading.readDataToEndOfFile()
        let errData = stderr.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        let outText = String(data: outData, encoding: .utf8) ?? ""
        let errText = String(data: errData, encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            let message = errText.trimmingCharacters(in: .whitespacesAndNewlines)
            throw NSError(
                domain: "OneGram.RightClickService",
                code: Int(process.terminationStatus),
                userInfo: [
                    NSLocalizedDescriptionKey: message.isEmpty ? "pluginkit exited with code \(process.terminationStatus)" : message
                ]
            )
        }

        return outText
    }
}
