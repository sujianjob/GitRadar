import AppKit
import CryptoKit
import Foundation

// MARK: - 更新模型
struct ReleaseAsset: Codable, Hashable, Sendable {
    let name: String
    let downloadURL: URL
    let size: Int64
}

struct AppReleaseInfo: Codable, Hashable, Identifiable, Sendable {
    var id: String { tagName }
    let version: String
    let tagName: String
    let name: String
    let releaseNotes: String
    let publishedAt: Date?
    let htmlURL: URL
    let isPrerelease: Bool
    let zipAsset: ReleaseAsset?
    let dmgAsset: ReleaseAsset?
    let checksumsAsset: ReleaseAsset?

    /// 优先使用 .zip 更新包，若 Release 仅上传了 .dmg 则自动兼容回退
    var primaryPackageAsset: ReleaseAsset? {
        zipAsset ?? dmgAsset
    }
}

enum AppUpdateState: Equatable {
    case idle
    case checking
    case upToDate(checkedAt: Date)
    case available(AppReleaseInfo)
    case downloading(release: AppReleaseInfo, progress: Double, receivedBytes: Int64, totalBytes: Int64)
    case verifying(release: AppReleaseInfo)
    case installing(release: AppReleaseInfo)
    case failed(message: String, release: AppReleaseInfo?)

    var isBusy: Bool {
        switch self {
        case .checking, .downloading, .verifying, .installing:
            return true
        default:
            return false
        }
    }

    var availableRelease: AppReleaseInfo? {
        switch self {
        case .available(let release),
             .downloading(let release, _, _, _),
             .verifying(let release),
             .installing(let release):
            return release
        case .failed(_, let release):
            return release
        default:
            return nil
        }
    }
}

enum AppUpdateError: LocalizedError {
    case invalidResponse
    case httpStatus(Int, String)
    case noReleaseFound
    case noDownloadableAsset
    case downloadCancelled
    case checksumMismatch(expected: String, actual: String)
    case extractionFailed(String)
    case invalidAppBundle(String)
    case notRunningFromAppBundle
    case installerLaunchFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "GitHub Releases 响应格式异常"
        case .httpStatus(let code, let detail):
            if code == 403 || code == 429 {
                return "GitHub API 访问受限 (HTTP \(code))，建议在「远程 Star」中配置 GitHub Token 后重试"
            }
            return "检测更新失败 (HTTP \(code))：\(detail)"
        case .noReleaseFound:
            return "当前仓库尚未发布可用的正式版本"
        case .noDownloadableAsset:
            return "该 Release 未包含可安装的 .zip 或 .dmg 更新包"
        case .downloadCancelled:
            return "已取消下载更新"
        case .checksumMismatch(let expected, let actual):
            return "更新包 SHA-256 校验失败，文件可能已损坏（预期 \(expected.prefix(12))…，实际 \(actual.prefix(12))…）"
        case .extractionFailed(let detail):
            return "解压更新包失败：\(detail)"
        case .invalidAppBundle(let detail):
            return "更新包内应用结构异常：\(detail)"
        case .notRunningFromAppBundle:
            return "当前处于源码调试运行模式，不支持原地覆盖安装，请手动下载 DMG 或使用打包后的 .app"
        case .installerLaunchFailed(let detail):
            return "启动自动更新替换进程失败：\(detail)"
        }
    }
}

// MARK: - GitHub Releases API 响应结构
private struct GitHubReleasePayload: Decodable {
    struct AssetPayload: Decodable {
        let name: String
        let browser_download_url: String
        let size: Int64
    }

    let tag_name: String
    let name: String?
    let body: String?
    let html_url: String
    let draft: Bool
    let prerelease: Bool
    let published_at: String?
    let assets: [AssetPayload]
}

// MARK: - 带进度回调的下载器
private final class DownloadProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Double, Int64, Int64) -> Void
    private var continuation: CheckedContinuation<URL, Error>?
    private var hasResumed = false
    private let lock = NSLock()

    init(onProgress: @escaping @Sendable (Double, Int64, Int64) -> Void) {
        self.onProgress = onProgress
    }

    func setContinuation(_ continuation: CheckedContinuation<URL, Error>) {
        lock.lock()
        self.continuation = continuation
        lock.unlock()
    }

    private func resumeOnce(with result: Result<URL, Error>) {
        lock.lock()
        guard !hasResumed, let cont = continuation else {
            lock.unlock()
            return
        }
        hasResumed = true
        continuation = nil
        lock.unlock()
        cont.resume(with: result)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let progress: Double
        if totalBytesExpectedToWrite > 0 {
            progress = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        } else {
            progress = 0
        }
        onProgress(progress, totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        if let httpResp = downloadTask.response as? HTTPURLResponse,
           !(200...299).contains(httpResp.statusCode) {
            resumeOnce(with: .failure(AppUpdateError.httpStatus(httpResp.statusCode, "下载资源失败")))
            return
        }

        // URLSession 在回调返回后会删除 location，必须立即移动到我们的临时目录
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitRadarUpdate-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            let suggestedName = downloadTask.response?.suggestedFilename ?? "GitRadar-update.zip"
            let destURL = tempDir.appendingPathComponent(suggestedName)
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.moveItem(at: location, to: destURL)
            resumeOnce(with: .success(destURL))
        } catch {
            resumeOnce(with: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        if (error as NSError).code == NSURLErrorCancelled {
            resumeOnce(with: .failure(AppUpdateError.downloadCancelled))
        } else {
            resumeOnce(with: .failure(error))
        }
    }
}

// MARK: - 原生应用自更新服务
final class AppUpdateService: @unchecked Sendable {
    static let repoOwner = "sujianjob"
    static let repoName = "GitRadar"
    static let releasesPageURL = URL(string: "https://github.com/sujianjob/GitRadar/releases")!
    static let expectedBundleIdentifier = "com.gitradar.app"

    private let lock = NSLock()
    private var activeDownloadTask: URLSessionDownloadTask?
    private var activeDownloadSession: URLSession?

    static var currentAppVersion: String {
        if let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
           !short.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return normalizeVersion(short)
        }
        return "0.6.2"
    }

    static var isRunningFromAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension.lowercased() == "app"
    }

    static var currentAppBundleURL: URL {
        Bundle.main.bundleURL
    }

    /// 去除前缀 v/V 与空白
    static func normalizeVersion(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        return trimmed
    }

    /// SemVer 版本号比较（支持 0.6.0、1.2.3-beta.1）
    static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let leftParts = splitSemVer(normalizeVersion(lhs))
        let rightParts = splitSemVer(normalizeVersion(rhs))

        let maxCount = max(leftParts.core.count, rightParts.core.count)
        for i in 0..<maxCount {
            let l = i < leftParts.core.count ? leftParts.core[i] : 0
            let r = i < rightParts.core.count ? rightParts.core[i] : 0
            if l < r { return .orderedAscending }
            if l > r { return .orderedDescending }
        }

        // 核心数字一致时：正式版 > 预发布版
        switch (leftParts.prerelease, rightParts.prerelease) {
        case (nil, nil):
            return .orderedSame
        case (nil, .some):
            return .orderedDescending
        case (.some, nil):
            return .orderedAscending
        case (.some(let lp), .some(let rp)):
            return lp.localizedStandardCompare(rp)
        }
    }

    private static func splitSemVer(_ version: String) -> (core: [Int], prerelease: String?) {
        let pieces = version.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreStr = String(pieces.first ?? "")
        let prerelease = pieces.count > 1 ? String(pieces[1]) : nil
        let core = coreStr.split(separator: ".").map { Int($0) ?? 0 }
        return (core, prerelease)
    }

    // MARK: - 1. 检测最新版本
    func checkForUpdates(
        includePrerelease: Bool,
        githubToken: String?
    ) async throws -> AppReleaseInfo? {
        let endpoint: String
        if includePrerelease {
            endpoint = "https://api.github.com/repos/\(Self.repoOwner)/\(Self.repoName)/releases?per_page=10"
        } else {
            endpoint = "https://api.github.com/repos/\(Self.repoOwner)/\(Self.repoName)/releases/latest"
        }

        guard let url = URL(string: endpoint) else {
            throw AppUpdateError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("GitRadar/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")
        if let token = githubToken?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResp = response as? HTTPURLResponse else {
            throw AppUpdateError.invalidResponse
        }

        if httpResp.statusCode == 404 {
            throw AppUpdateError.noReleaseFound
        }
        guard (200...299).contains(httpResp.statusCode) else {
            let bodySnippet = String(data: data.prefix(200), encoding: .utf8) ?? ""
            throw AppUpdateError.httpStatus(httpResp.statusCode, bodySnippet)
        }

        let decoder = JSONDecoder()
        let selectedPayload: GitHubReleasePayload?
        if includePrerelease {
            let payloads = try decoder.decode([GitHubReleasePayload].self, from: data)
            selectedPayload = payloads.first(where: { !$0.draft })
        } else {
            let payload = try decoder.decode(GitHubReleasePayload.self, from: data)
            selectedPayload = payload.draft ? nil : payload
        }

        guard let payload = selectedPayload else {
            throw AppUpdateError.noReleaseFound
        }

        let release = mapPayload(payload)
        let current = Self.currentAppVersion
        if Self.compareVersions(current, release.version) == .orderedAscending {
            return release
        }
        return nil
    }

    private func mapPayload(_ payload: GitHubReleasePayload) -> AppReleaseInfo {
        let isoFormatter = ISO8601DateFormatter()
        let publishedAt = payload.published_at.flatMap { isoFormatter.date(from: $0) }

        let assets: [ReleaseAsset] = payload.assets.compactMap { item in
            guard let url = URL(string: item.browser_download_url) else { return nil }
            return ReleaseAsset(name: item.name, downloadURL: url, size: item.size)
        }

        let zipAsset = assets.first(where: {
            $0.name.lowercased().hasSuffix(".zip") && $0.name.lowercased().contains("gitradar")
        }) ?? assets.first(where: { $0.name.lowercased().hasSuffix(".zip") })

        let dmgAsset = assets.first(where: {
            $0.name.lowercased().hasSuffix(".dmg") && $0.name.lowercased().contains("gitradar")
        }) ?? assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") })

        let checksumsAsset = assets.first(where: {
            let lower = $0.name.lowercased()
            return lower == "checksums.txt" || lower.contains("sha256")
        })

        let htmlURL = URL(string: payload.html_url) ?? Self.releasesPageURL
        let cleanVersion = Self.normalizeVersion(payload.tag_name)
        let displayName = (payload.name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? payload.name!
            : "GitRadar v\(cleanVersion)"

        return AppReleaseInfo(
            version: cleanVersion,
            tagName: payload.tag_name,
            name: displayName,
            releaseNotes: payload.body?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            publishedAt: publishedAt,
            htmlURL: htmlURL,
            isPrerelease: payload.prerelease,
            zipAsset: zipAsset,
            dmgAsset: dmgAsset,
            checksumsAsset: checksumsAsset
        )
    }

    // MARK: - 2. 下载更新包（带进度 & 可取消）
    func downloadAsset(
        _ asset: ReleaseAsset,
        onProgress: @escaping @Sendable (Double, Int64, Int64) -> Void
    ) async throws -> URL {
        cancelActiveDownload()

        let delegate = DownloadProgressDelegate(onProgress: onProgress)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 600
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)

        var request = URLRequest(url: asset.downloadURL)
        request.setValue("GitRadar/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")

        return try await withCheckedThrowingContinuation { continuation in
            delegate.setContinuation(continuation)
            let task = session.downloadTask(with: request)
            self.lock.lock()
            self.activeDownloadSession = session
            self.activeDownloadTask = task
            self.lock.unlock()
            task.resume()
        }
    }

    func cancelActiveDownload() {
        lock.lock()
        let task = activeDownloadTask
        let session = activeDownloadSession
        activeDownloadTask = nil
        activeDownloadSession = nil
        lock.unlock()

        task?.cancel()
        session?.invalidateAndCancel()
    }

    // MARK: - 3. SHA-256 校验
    func verifyChecksumIfAvailable(
        downloadedFileURL: URL,
        assetName: String,
        checksumsAsset: ReleaseAsset?
    ) async throws {
        guard let checksumsAsset else { return }

        var request = URLRequest(url: checksumsAsset.downloadURL)
        request.timeoutInterval = 20
        request.setValue("GitRadar/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResp = response as? HTTPURLResponse,
              (200...299).contains(httpResp.statusCode),
              let content = String(data: data, encoding: .utf8) else {
            return
        }

        guard let expectedHash = parseChecksum(for: assetName, in: content) else {
            return
        }

        let actualHash = try computeSHA256(for: downloadedFileURL)
        if actualHash.lowercased() != expectedHash.lowercased() {
            throw AppUpdateError.checksumMismatch(expected: expectedHash, actual: actualHash)
        }
    }

    private func parseChecksum(for fileName: String, in content: String) -> String? {
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            // 兼容 "hash  filename" 和 "hash *filename"
            let parts = line.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count == 2 else { continue }
            let hash = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            var name = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            if name.hasPrefix("*") { name.removeFirst() }
            if name == fileName || (name as NSString).lastPathComponent == fileName {
                return hash
            }
        }
        return nil
    }

    private func computeSHA256(for fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 1024 * 1024) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - 4. 解压并校验新 .app 结构
    func extractAndValidateApp(from packageURL: URL) throws -> (appURL: URL, stagingDir: URL) {
        let stagingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitRadarStaging-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: stagingDir, withIntermediateDirectories: true)

        let ext = packageURL.pathExtension.lowercased()
        if ext == "zip" {
            let result = try runProcess(
                executable: "/usr/bin/ditto",
                arguments: ["-x", "-k", packageURL.path, stagingDir.path]
            )
            guard result.exitCode == 0 else {
                throw AppUpdateError.extractionFailed(result.stderr.isEmpty ? "ditto 解压返回错误码 \(result.exitCode)" : result.stderr)
            }
        } else if ext == "dmg" {
            let mountDir = stagingDir.appendingPathComponent("dmg_mount", isDirectory: true)
            try FileManager.default.createDirectory(at: mountDir, withIntermediateDirectories: true)
            let attach = try runProcess(
                executable: "/usr/bin/hdiutil",
                arguments: ["attach", packageURL.path, "-nobrowse", "-readonly", "-mountpoint", mountDir.path]
            )
            guard attach.exitCode == 0 else {
                throw AppUpdateError.extractionFailed(attach.stderr.isEmpty ? "挂载 DMG 失败" : attach.stderr)
            }
            defer {
                _ = try? runProcess(
                    executable: "/usr/bin/hdiutil",
                    arguments: ["detach", mountDir.path, "-force"]
                )
            }
            guard let mountedApp = findAppBundle(in: mountDir) else {
                throw AppUpdateError.invalidAppBundle("DMG 镜像中未找到 GitRadar.app")
            }
            let copiedApp = stagingDir.appendingPathComponent("GitRadar.app", isDirectory: true)
            let copyResult = try runProcess(
                executable: "/usr/bin/ditto",
                arguments: [mountedApp.path, copiedApp.path]
            )
            guard copyResult.exitCode == 0 else {
                throw AppUpdateError.extractionFailed("从 DMG 复制应用失败：\(copyResult.stderr)")
            }
        } else {
            throw AppUpdateError.extractionFailed("不支持的安装包格式：.\(ext)")
        }

        guard let extractedApp = findAppBundle(in: stagingDir) else {
            throw AppUpdateError.invalidAppBundle("更新包中未找到 .app 应用目录")
        }

        try validateAppBundle(at: extractedApp)
        return (extractedApp, stagingDir)
    }

    private func findAppBundle(in directory: URL) -> URL? {
        let fm = FileManager.default
        let direct = directory.appendingPathComponent("GitRadar.app", isDirectory: true)
        if fm.fileExists(atPath: direct.path) {
            return direct
        }
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        for case let fileURL as URL in enumerator {
            if fileURL.pathExtension.lowercased() == "app" {
                return fileURL
            }
        }
        return nil
    }

    private func validateAppBundle(at appURL: URL) throws {
        let fm = FileManager.default
        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        guard fm.fileExists(atPath: plistURL.path),
              let plistData = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any] else {
            throw AppUpdateError.invalidAppBundle("缺少有效的 Contents/Info.plist")
        }

        let bundleID = plist["CFBundleIdentifier"] as? String ?? ""
        if bundleID != Self.expectedBundleIdentifier {
            throw AppUpdateError.invalidAppBundle("应用标识不匹配（\(bundleID)）")
        }

        let executableName = plist["CFBundleExecutable"] as? String ?? "GitRadar"
        let executableURL = appURL.appendingPathComponent("Contents/MacOS/\(executableName)")
        guard fm.isExecutableFile(atPath: executableURL.path) else {
            throw AppUpdateError.invalidAppBundle("缺少可执行文件 Contents/MacOS/\(executableName)")
        }
    }

    // MARK: - 5. 拉起独立替换脚本并自动重启
    func launchAtomicInstaller(
        newAppURL: URL,
        stagingDir: URL,
        downloadedPackageURL: URL
    ) throws {
        guard Self.isRunningFromAppBundle else {
            throw AppUpdateError.notRunningFromAppBundle
        }

        let targetAppURL = Self.currentAppBundleURL
        let pid = ProcessInfo.processInfo.processIdentifier
        let scriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("gitradar_updater_\(UUID().uuidString).sh")
        let logDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("GitRadar", isDirectory: true)
        try? FileManager.default.createDirectory(at: logDir, withIntermediateDirectories: true)
        let logURL = logDir.appendingPathComponent("updater.log")

        let scriptLines: [String] = [
            "#!/usr/bin/env bash",
            "set -euo pipefail",
            "",
            "OLD_PID=\(pid)",
            "TARGET_APP=\(shellQuote(targetAppURL.path))",
            "NEW_APP=\(shellQuote(newAppURL.path))",
            "STAGING_DIR=\(shellQuote(stagingDir.path))",
            "DOWNLOAD_DIR=\(shellQuote(downloadedPackageURL.deletingLastPathComponent().path))",
            "SCRIPT_SELF=\(shellQuote(scriptURL.path))",
            "BACKUP_APP=\"${TARGET_APP}.backup.$$\"",
            "",
            "echo \"[$(date '+%Y-%m-%d %H:%M:%S')] GitRadar updater started (OLD_PID=${OLD_PID}, TARGET=${TARGET_APP})\"",
            "",
            "cleanup() {",
            "    rm -rf \"$STAGING_DIR\" \"$DOWNLOAD_DIR\" \"$SCRIPT_SELF\" >/dev/null 2>&1 || true",
            "}",
            "trap cleanup EXIT",
            "",
            "# 1. 等待旧进程完全退出（最长 15 秒）",
            "for _ in $(seq 1 75); do",
            "    if ! kill -0 \"$OLD_PID\" 2>/dev/null; then",
            "        break",
            "    fi",
            "    sleep 0.2",
            "done",
            "",
            "if kill -0 \"$OLD_PID\" 2>/dev/null; then",
            "    echo \"[updater] OLD_PID=${OLD_PID} still alive, sending SIGTERM\"",
            "    kill -TERM \"$OLD_PID\" 2>/dev/null || true",
            "    sleep 1",
            "fi",
            "",
            "PARENT_DIR=\"$(dirname \"$TARGET_APP\")\"",
            "",
            "# 2. 原子备份、替换与失败回滚",
            "if [ -w \"$PARENT_DIR\" ] && [ -w \"$TARGET_APP\" ]; then",
            "    echo \"[updater] Direct replace in writable directory\"",
            "    if [ -e \"$TARGET_APP\" ]; then",
            "        mv \"$TARGET_APP\" \"$BACKUP_APP\"",
            "    fi",
            "    if ditto \"$NEW_APP\" \"$TARGET_APP\"; then",
            "        xattr -rd com.apple.quarantine \"$TARGET_APP\" >/dev/null 2>&1 || true",
            "        rm -rf \"$BACKUP_APP\" >/dev/null 2>&1 || true",
            "        echo \"[updater] Direct replace succeeded\"",
            "    else",
            "        echo \"[updater] Direct replace failed, rolling back\"",
            "        rm -rf \"$TARGET_APP\" >/dev/null 2>&1 || true",
            "        if [ -e \"$BACKUP_APP\" ]; then",
            "            mv \"$BACKUP_APP\" \"$TARGET_APP\"",
            "        fi",
            "        open -a \"$TARGET_APP\" >/dev/null 2>&1 || true",
            "        exit 1",
            "    fi",
            "else",
            "    echo \"[updater] Requesting administrator privileges via osascript\"",
            "    /usr/bin/osascript - \"$TARGET_APP\" \"$NEW_APP\" \"$BACKUP_APP\" <<'APPLESCRIPT'",
            "on run argv",
            "    set targetApp to item 1 of argv",
            "    set newApp to item 2 of argv",
            "    set backupApp to item 3 of argv",
            "    set cmd to \"set -e; \" & ¬",
            "        \"if [ -e \" & quoted form of targetApp & \" ]; then mv \" & quoted form of targetApp & \" \" & quoted form of backupApp & \"; fi; \" & ¬",
            "        \"if ditto \" & quoted form of newApp & \" \" & quoted form of targetApp & \"; then \" & ¬",
            "        \"xattr -rd com.apple.quarantine \" & quoted form of targetApp & \" >/dev/null 2>&1 || true; \" & ¬",
            "        \"rm -rf \" & quoted form of backupApp & \"; \" & ¬",
            "        \"else \" & ¬",
            "        \"rm -rf \" & quoted form of targetApp & \"; \" & ¬",
            "        \"if [ -e \" & quoted form of backupApp & \" ]; then mv \" & quoted form of backupApp & \" \" & quoted form of targetApp & \"; fi; \" & ¬",
            "        \"exit 1; fi\"",
            "    do shell script cmd with administrator privileges",
            "end run",
            "APPLESCRIPT",
            "fi",
            "",
            "# 3. 启动新版 GitRadar.app",
            "echo \"[updater] Launching updated app: $TARGET_APP\"",
            "open -n -a \"$TARGET_APP\" || open \"$TARGET_APP\"",
            "echo \"[updater] Done\""
        ]
        let scriptContent = scriptLines.joined(separator: "\n") + "\n"

        do {
            try scriptContent.write(to: scriptURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

            // 通过 /bin/sh 后台脱离启动，使更新脚本由 launchd (PID 1) 接管，避免主进程退出时被连带终止
            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/sh")
            launcher.arguments = [
                "-c",
                "nohup /bin/bash \"$1\" >\"$2\" 2>&1 </dev/null &",
                "_",
                scriptURL.path,
                logURL.path
            ]
            launcher.standardInput = FileHandle.nullDevice
            launcher.standardOutput = FileHandle.nullDevice
            launcher.standardError = FileHandle.nullDevice
            try launcher.run()
            launcher.waitUntilExit()
        } catch {
            throw AppUpdateError.installerLaunchFailed(error.localizedDescription)
        }
    }

    private func shellQuote(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "'", with: "'\"'\"'")
        return "'\(escaped)'"
    }

    private func runProcess(executable: String, arguments: [String]) throws -> (exitCode: Int32, stdout: String, stderr: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        try process.run()
        process.waitUntilExit()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        return (
            process.terminationStatus,
            String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        )
    }
}
