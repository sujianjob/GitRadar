import AppKit
import Foundation

struct ExternalApp: Identifiable, Hashable, Codable {
    var id: String { bundlePath }
    let name: String
    let category: Category
    let bundlePath: String
    let sfSymbol: String

    enum Category: String, Codable, Hashable {
        case editor = "编辑器 / IDE"
        case terminal = "终端工具"
        case gitClient = "Git 客户端"
    }
}

@MainActor
enum ExternalLauncher {
    private static let candidateApps: [(name: String, category: ExternalApp.Category, paths: [String], symbol: String)] = [
        // 编辑器 / IDE
        ("VS Code", .editor, ["/Applications/Visual Studio Code.app"], "chevron.left.forwardslash.chevron.right"),
        ("Antigravity IDE", .editor, ["/Applications/Antigravity IDE.app", "/Applications/Antigravity.app"], "sparkles"),
        ("Cursor", .editor, ["/Applications/Cursor.app"], "cursorarrow.rays"),
        ("Zed", .editor, ["/Applications/Zed.app"], "bolt.fill"),
        ("Trae", .editor, ["/Applications/Trae.app"], "wand.and.stars"),
        ("Windsurf", .editor, ["/Applications/Windsurf.app"], "wind"),
        ("IntelliJ IDEA", .editor, ["/Applications/IntelliJ IDEA.app", "/Applications/IntelliJ IDEA CE.app"], "hammer.fill"),
        ("PyCharm", .editor, ["/Applications/PyCharm.app", "/Applications/PyCharm CE.app"], "terminal.fill"),
        ("GoLand", .editor, ["/Applications/GoLand.app"], "cpu.fill"),
        ("Android Studio", .editor, ["/Applications/Android Studio.app"], "iphone"),
        ("DataSpell", .editor, ["/Applications/DataSpell.app"], "chart.bar.doc.horizontal"),
        ("Xcode", .editor, ["/Applications/Xcode.app"], "hammer.circle.fill"),
        ("Typora", .editor, ["/Applications/Typora.app"], "doc.richtext"),
        ("Obsidian", .editor, ["/Applications/Obsidian.app"], "book.closed.fill"),

        // 终端
        ("Otty", .terminal, ["/Applications/Otty.app"], "terminal"),
        ("Warp", .terminal, ["/Applications/Warp.app"], "bolt.horizontal.circle.fill"),
        ("iTerm2", .terminal, ["/Applications/iTerm.app"], "apple.terminal.fill"),
        ("Ghostty", .terminal, ["/Applications/Ghostty.app"], "terminal"),
        ("Kitty", .terminal, ["/Applications/kitty.app", "/Applications/Kitty.app"], "terminal"),
        ("Alacritty", .terminal, ["/Applications/Alacritty.app"], "terminal"),
        ("WezTerm", .terminal, ["/Applications/WezTerm.app"], "terminal"),
        ("Termora", .terminal, ["/Applications/Termora.app"], "terminal"),
        ("系统终端 (Terminal)", .terminal, ["/System/Applications/Utilities/Terminal.app"], "terminal"),

        // 外部 Git GUI
        ("Fork", .gitClient, ["/Applications/Fork.app"], "tuningfork"),
        ("GitHub Desktop", .gitClient, ["/Applications/GitHub Desktop.app"], "desktopcomputer"),
        ("Sourcetree", .gitClient, ["/Applications/Sourcetree.app"], "arrow.triangle.branch")
    ]

    static func expandedCandidatePaths(
        for paths: [String],
        homeDirectory: String = NSHomeDirectory()
    ) -> [String] {
        var expanded: [String] = []
        let userAppsPrefix = (homeDirectory as NSString).appendingPathComponent("Applications")
        for path in paths {
            expanded.append(path)
            if path.hasPrefix("/Applications/") {
                let relativeName = String(path.dropFirst("/Applications/".count))
                let userPath = (userAppsPrefix as NSString).appendingPathComponent(relativeName)
                if !expanded.contains(userPath) {
                    expanded.append(userPath)
                }
            }
        }
        return expanded
    }

    static func installedApps(
        fileManager: FileManager = .default,
        homeDirectory: String = NSHomeDirectory(),
        systemRoot: String = "/"
    ) -> [ExternalApp] {
        var found: [ExternalApp] = []

        for item in candidateApps {
            let pathsToCheck = expandedCandidatePaths(for: item.paths, homeDirectory: homeDirectory)
            let candidates = pathsToCheck.map { path in
                path.hasPrefix("/Applications/") || path.hasPrefix("/System/")
                    ? (systemRoot as NSString).appendingPathComponent(String(path.dropFirst())) : path
            }
            if let existingPath = candidates.first(where: { validBundle($0, fileManager) != nil }) {
                found.append(
                    ExternalApp(
                        name: item.name,
                        category: item.category,
                        bundlePath: existingPath,
                        sfSymbol: item.symbol
                    )
                )
            }
        }
        return found
    }

    static func installedEditors(
        fileManager: FileManager = .default,
        homeDirectory: String = NSHomeDirectory()
    ) -> [ExternalApp] {
        installedApps(fileManager: fileManager, homeDirectory: homeDirectory).filter { $0.category == .editor }
    }

    static func installedTerminals(
        fileManager: FileManager = .default,
        homeDirectory: String = NSHomeDirectory()
    ) -> [ExternalApp] {
        installedApps(fileManager: fileManager, homeDirectory: homeDirectory).filter { $0.category == .terminal }
    }

    private static func validBundle(_ path: String, _ manager: FileManager) -> Bundle? {
        guard path.hasPrefix("/"), path.lowercased().hasSuffix(".app"),
              manager.fileExists(atPath: path), let bundle = Bundle(path: path),
              bundle.infoDictionary?["CFBundlePackageType"] as? String == "APPL",
              let executable = bundle.executableURL,
              (try? executable.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              manager.isExecutableFile(atPath: executable.path) else { return nil }
        return bundle
    }

    static func customApp(
        at rawPath: String,
        category: ExternalApp.Category,
        fileManager: FileManager = .default
    ) -> ExternalApp? {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = (trimmed as NSString).expandingTildeInPath
        guard let bundle = validBundle(normalized, fileManager) else { return nil }
        let bundleDisplayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleName = (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackName = URL(fileURLWithPath: normalized).deletingPathExtension().lastPathComponent
        let displayName = [bundleDisplayName, bundleName, fallbackName]
            .compactMap { $0 }
            .first(where: { !$0.isEmpty }) ?? fallbackName

        let symbol: String
        switch category {
        case .editor:
            symbol = "chevron.left.forwardslash.chevron.right"
        case .terminal:
            symbol = "terminal"
        case .gitClient:
            symbol = "arrow.triangle.branch"
        }

        return ExternalApp(
            name: displayName,
            category: category,
            bundlePath: normalized,
            sfSymbol: symbol
        )
    }

    static func resolvePreferredApp(
        preferredPath: String?,
        installed: [ExternalApp],
        category: ExternalApp.Category,
        fileManager: FileManager = .default
    ) -> ExternalApp? {
        if let rawPath = preferredPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPath.isEmpty {
            let normalized = (rawPath as NSString).expandingTildeInPath
            if let matched = installed.first(where: { $0.bundlePath == normalized || $0.bundlePath == rawPath }),
               validBundle(matched.bundlePath, fileManager) != nil {
                return matched
            }
            if let custom = customApp(at: normalized, category: category, fileManager: fileManager) {
                return custom
            }
        }
        return installed.first { validBundle($0.bundlePath, fileManager) != nil }
    }

    static func openInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.path)
    }

    static func openInBrowser(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }

    static func openInVSCode(path: String) {
        let candidatePaths = [
            "/Applications/Visual Studio Code.app",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/Visual Studio Code.app")
        ]
        if let appPath = candidatePaths.first(where: { FileManager.default.fileExists(atPath: $0) }) {
            let app = ExternalApp(
                name: "VS Code",
                category: .editor,
                bundlePath: appPath,
                sfSymbol: "chevron.left.forwardslash.chevron.right"
            )
            openRepository(path: path, with: app)
        } else {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            proc.arguments = ["-a", "Visual Studio Code", path]
            try? proc.run()
        }
    }

    static func openInAntigravity(path: String) {
        let candidatePaths = [
            "/Applications/Antigravity IDE.app",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/Antigravity IDE.app"),
            "/Applications/Antigravity.app",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/Antigravity.app")
        ]
        if let appPath = candidatePaths.first(where: { FileManager.default.fileExists(atPath: $0) }) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            proc.arguments = ["-a", appPath, path]
            do {
                try proc.run()
            } catch {
                let app = ExternalApp(
                    name: "Antigravity IDE",
                    category: .editor,
                    bundlePath: appPath,
                    sfSymbol: "sparkles"
                )
                openRepository(path: path, with: app)
            }
        } else {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            proc.arguments = ["-a", "/Applications/Antigravity IDE.app", path]
            try? proc.run()
        }
    }

    static func openRepository(path: String, with app: ExternalApp) {
        guard validBundle(app.bundlePath, .default) != nil else { return }
        let repoURL = URL(fileURLWithPath: path)
        let appURL = URL(fileURLWithPath: app.bundlePath)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true

        NSWorkspace.shared.open(
            [repoURL],
            withApplicationAt: appURL,
            configuration: config
        ) { _, error in
            if let error {
                // 回退使用 `open -a`
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
                proc.arguments = ["-a", app.bundlePath, path]
                try? proc.run()
                print("Fallback open -a for \(app.name): \(error.localizedDescription)")
            }
        }
    }

    static func copyToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }
}
