import AppKit
import CryptoKit
import Foundation

enum ProjectMetadataInspector {
    private static let candidateRelativeIconPaths: [String] = [
        "Resources/AppIcon.png",
        "Resources/AppIcon.icns",
        "AppIcon.png",
        "AppIcon.icns",
        "icon.png",
        "logo.png",
        "logo/apple-touch-icon.png",
        "logo/android-chrome-192x192.png",
        "logo/android-chrome-512x512.png",
        "logo/favicon-32x32.png",
        "logo/favicon.ico",
        "public/apple-touch-icon.png",
        "public/logo.png",
        "public/icon.png",
        "public/favicon.png",
        "public/favicon.ico",
        "web/favicon.png",
        "web/public/logo.png",
        "web/public/favicon.ico",
        "frontend/public/favicon.ico",
        "frontend/public/logo.png",
        "assets/icon.png",
        "assets/logo.png",
        "src/assets/logo.png",
        "src-tauri/icons/128x128.png",
        "src-tauri/icons/icon.png",
        "static/logo.png",
        "static/favicon.png"
    ]

    private static let candidateDefaultReadmeFiles: [String] = [
        "README.md",
        "readme.md",
        "Readme.md",
        "README.MD",
        "README.txt",
        "SKILL.md"
    ]

    static let candidateChineseReadmeFiles: [String] = [
        "README.zh-CN.md",
        "README_zh-CN.md",
        "README-zh-CN.md",
        "README_zh_CN.md",
        "README.zh_CN.md",
        "README_CN.md",
        "README-CN.md",
        "README.CN.md",
        "README.zh.md",
        "README_zh.md",
        "README-zh.md",
        "README.zh-Hans.md",
        "README_zh-Hans.md",
        "README.cn.md",
        "README_cn.md",
        "README-cn.md",
        "docs/README.zh-CN.md",
        "docs/README_zh-CN.md",
        "docs/README-zh-CN.md",
        "docs/README_CN.md",
        "docs/README.zh.md",
        "docs/README_zh.md",
        "docs/README-zh.md"
    ]

    static var avatarCacheDirectory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("GitRadar/Avatars", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: - 1. 检测项目本地图标或已缓存的远程组织头像
    static func resolveProjectIcon(
        repoPath: String,
        primaryProvider: GitProvider,
        primaryRemoteSlug: String?,
        readmeRaw: String?
    ) -> (localIconPath: String?, remoteAvatarURL: String?) {
        let fm = FileManager.default

        // (A) 检查常见的固定图标相对路径
        for rel in candidateRelativeIconPaths {
            let full = (repoPath as NSString).appendingPathComponent(rel)
            if fm.fileExists(atPath: full), isRenderableImage(at: full) {
                return (full, nil)
            }
        }

        // (B) 检查 logo/ 或 Resources/ 文件夹下的首张 png/icns
        for folder in ["logo", "Resources", "assets/icons", "public"] {
            let dirPath = (repoPath as NSString).appendingPathComponent(folder)
            if let items = try? fm.contentsOfDirectory(atPath: dirPath) {
                if let match = items.first(where: { name in
                    let lower = name.lowercased()
                    return (lower.contains("icon") || lower.contains("logo") || lower.contains("favicon")) &&
                           (lower.hasSuffix(".png") || lower.hasSuffix(".icns") || lower.hasSuffix(".jpg") || lower.hasSuffix(".ico"))
                }) {
                    let full = (dirPath as NSString).appendingPathComponent(match)
                    if isRenderableImage(at: full) {
                        return (full, nil)
                    }
                }
            }
        }

        // (C) 从 README 前 40 行中提取本地图片引用（如 ![logo](docs/logo.png) 或 <img src="assets/banner.png">）
        if let readmeRaw, let extractedRel = extractLocalImageFromReadme(readmeRaw) {
            let full = (repoPath as NSString).appendingPathComponent(extractedRel)
            if fm.fileExists(atPath: full), isRenderableImage(at: full) {
                return (full, nil)
            }
        }

        // (D) 如果没有本地图标，尝试基于 Remote Owner 构造远程组织/作者头像 URL 并检查本地磁盘缓存
        if let slug = primaryRemoteSlug, let owner = slug.split(separator: "/").first.map(String.init), !owner.isEmpty {
            let safeOwner = owner.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
            let cachedFile = avatarCacheDirectory.appendingPathComponent("\(primaryProvider.rawValue)_\(safeOwner).png")

            var remoteURL: String? = nil
            switch primaryProvider {
            case .github:
                remoteURL = "https://github.com/\(owner).png?size=128"
            case .gitlab:
                remoteURL = "https://gitlab.com/uploads/-/system/user/avatar/\(owner)/avatar.png"
            default:
                break
            }

            if fm.fileExists(atPath: cachedFile.path), isRenderableImage(at: cachedFile.path) {
                return (cachedFile.path, remoteURL)
            }
            return (nil, remoteURL)
        }

        return (nil, nil)
    }

    static func downloadAndCacheAvatar(from urlString: String, provider: GitProvider, slug: String?) async -> String? {
        guard let slug,
              let owner = slug.split(separator: "/").first.map(String.init),
              !owner.isEmpty,
              let url = URL(string: urlString) else {
            return nil
        }

        let safeOwner = owner.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
        let targetFile = avatarCacheDirectory.appendingPathComponent("\(provider.rawValue)_\(safeOwner).png")

        if FileManager.default.fileExists(atPath: targetFile.path), isRenderableImage(at: targetFile.path) {
            return targetFile.path
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("GitRadar/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  data.count > 100,
                  NSImage(data: data) != nil else {
                return nil
            }
            try data.write(to: targetFile, options: .atomic)
            return targetFile.path
        } catch {
            return nil
        }
    }

    private static func isRenderableImage(at path: String) -> Bool {
        guard let img = NSImage(contentsOfFile: path) else { return false }
        return img.size.width >= 8 && img.size.height >= 8
    }

    private static func extractLocalImageFromReadme(_ raw: String) -> String? {
        let lines = raw.components(separatedBy: .newlines).prefix(40)
        for line in lines {
            // 匹配 Markdown 图片 ![...](path)
            if let range = line.range(of: #"!\[[^\]]*\]\(([^)]+)\)"#, options: .regularExpression) {
                let match = String(line[range])
                if let openParen = match.firstIndex(of: "("),
                   let closeParen = match.lastIndex(of: ")") {
                    let inside = String(match[match.index(after: openParen)..<closeParen])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !inside.hasPrefix("http://") && !inside.hasPrefix("https://") && !inside.hasSuffix(".svg") {
                        return inside.hasPrefix("./") ? String(inside.dropFirst(2)) : inside
                    }
                }
            }
            // 匹配 HTML <img src="path">
            if let range = line.range(of: #"src=["']([^"']+)["']"#, options: .regularExpression) {
                let match = String(line[range])
                let cleaned = match
                    .replacingOccurrences(of: "src=", with: "")
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
                if !cleaned.hasPrefix("http://") && !cleaned.hasPrefix("https://") && !cleaned.hasSuffix(".svg") {
                    return cleaned.hasPrefix("./") ? String(cleaned.dropFirst(2)) : cleaned
                }
            }
        }
        return nil
    }

    // MARK: - 2. 检测项目主要技术栈
    static func detectTechStack(at repoPath: String) -> ProjectTechStack {
        let fm = FileManager.default
        func has(_ name: String) -> Bool {
            fm.fileExists(atPath: (repoPath as NSString).appendingPathComponent(name))
        }

        if has("Package.swift") { return .swift }
        if has("Cargo.toml") { return .rust }
        if has("go.mod") { return .golang }
        if has("pyproject.toml") || has("requirements.txt") || has("setup.py") || has("Pipfile") {
            return .python
        }
        if has("tsconfig.json") || has("next.config.ts") || has("vite.config.ts") {
            return .typescript
        }
        if has("package.json") { return .javascript }
        if has("pom.xml") || has("build.gradle") || has("build.gradle.kts") {
            return .javaKotlin
        }
        if has("SKILL.md") || has(".claude-plugin") {
            return .aiSkill
        }

        // 检查根目录后缀
        if let items = try? fm.contentsOfDirectory(atPath: repoPath) {
            if items.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") || $0.hasSuffix(".swift") }) {
                return .swift
            }
            if items.contains(where: { $0.hasSuffix(".py") || $0.hasSuffix(".ipynb") }) {
                return .python
            }
            if items.contains(where: { $0.hasSuffix(".ts") || $0.hasSuffix(".tsx") }) {
                return .typescript
            }
            if items.contains(where: { $0.hasSuffix(".md") }) && items.count <= 12 {
                return .docs
            }
        }

        return .generic
    }

    // MARK: - 3. 读取并提取 README 前置项目简介（若默认 README 非中文，自动探测中文版 README）
    static func extractReadme(at repoPath: String) -> (fileName: String?, excerpt: String?, fullText: String?, rawText: String?, isChinese: Bool) {
        let fm = FileManager.default

        func readReadmeFile(relativePath: String) -> String? {
            let full = (repoPath as NSString).appendingPathComponent(relativePath)
            guard fm.fileExists(atPath: full),
                  let data = try? Data(contentsOf: URL(fileURLWithPath: full)),
                  let text = String(data: data.prefix(65_536), encoding: .utf8),
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return text
        }

        // 1. 先定位默认 README
        var defaultFileName: String? = nil
        var defaultRaw: String? = nil

        for candidate in candidateDefaultReadmeFiles {
            if let text = readReadmeFile(relativePath: candidate) {
                defaultFileName = candidate
                defaultRaw = text
                break
            }
        }

        if defaultRaw == nil {
            for sub in ["docs/README.md", "web/README.md", "server/README.md"] {
                if let text = readReadmeFile(relativePath: sub) {
                    defaultFileName = sub
                    defaultRaw = text
                    break
                }
            }
        }

        // 2. 若默认 README 本身已经是中文，直接采用
        if let raw = defaultRaw, let fileName = defaultFileName {
            let cleaned = cleanMarkdownForPreview(raw)
            if isPrimarilyChinese(cleaned) {
                let excerpt = buildBriefIntro(from: cleaned)
                return (fileName, excerpt, cleaned, raw, true)
            }
        }

        // 3. 默认 README 非中文（或不存在）时，优先检查默认 README 顶部指向中文版的相对链接
        if let raw = defaultRaw {
            let linkedPaths = extractChineseReadmeRelativePaths(from: raw)
            for relPath in linkedPaths {
                if let cnRaw = readReadmeFile(relativePath: relPath) {
                    let cnCleaned = cleanMarkdownForPreview(cnRaw)
                    if isPrimarilyChinese(cnCleaned) {
                        let excerpt = buildBriefIntro(from: cnCleaned)
                        return (relPath, excerpt, cnCleaned, cnRaw, true)
                    }
                }
            }
        }

        // 4. 按常见中文 README 命名候选列表查找
        for candidate in candidateChineseReadmeFiles {
            if let cnRaw = readReadmeFile(relativePath: candidate) {
                let cnCleaned = cleanMarkdownForPreview(cnRaw)
                if !cnCleaned.isEmpty {
                    let excerpt = buildBriefIntro(from: cnCleaned)
                    return (candidate, excerpt, cnCleaned, cnRaw, isPrimarilyChinese(cnCleaned))
                }
            }
        }

        // 5. 大小写不敏感扫描根目录与 docs/ 目录，匹配任意中文 README 文件名
        for subDir in ["", "docs"] {
            let dirPath = subDir.isEmpty ? repoPath : (repoPath as NSString).appendingPathComponent(subDir)
            if let items = try? fm.contentsOfDirectory(atPath: dirPath) {
                let matched = items.first { name in
                    let lower = name.lowercased()
                    guard lower.hasPrefix("readme"), lower.hasSuffix(".md") else { return false }
                    return lower.contains("zh") || lower.contains("_cn") || lower.contains("-cn") || lower.contains(".cn.")
                }
                if let matched {
                    let relPath = subDir.isEmpty ? matched : "\(subDir)/\(matched)"
                    if let cnRaw = readReadmeFile(relativePath: relPath) {
                        let cnCleaned = cleanMarkdownForPreview(cnRaw)
                        if !cnCleaned.isEmpty {
                            let excerpt = buildBriefIntro(from: cnCleaned)
                            return (relPath, excerpt, cnCleaned, cnRaw, isPrimarilyChinese(cnCleaned))
                        }
                    }
                }
            }
        }

        // 6. 确实不存在中文版 README，回退返回默认 README（isChinese = false，后续可由 AI 翻译）
        guard let raw = defaultRaw else {
            return (nil, nil, nil, nil, false)
        }

        let cleanedFull = cleanMarkdownForPreview(raw)
        let excerpt = buildBriefIntro(from: cleanedFull)
        return (defaultFileName, excerpt, cleanedFull, raw, false)
    }

    /// 计算文本的稳定内容摘要哈希（用于 AI 摘要/翻译缓存失效判断）
    static func contentHash(for text: String) -> String {
        let digest = SHA256.hash(data: Data(text.utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// 判断清洗后的 README 正文是否主要为中文
    static func isPrimarilyChinese(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        // 移除 fenced code blocks 和 URL，避免代码与链接干扰判断
        var stripped = text.replacingOccurrences(
            of: #"```[\s\S]*?```"#,
            with: "",
            options: .regularExpression
        )
        stripped = stripped.replacingOccurrences(
            of: #"https?://\S+"#,
            with: "",
            options: .regularExpression
        )

        var chineseCount = 0
        var latinCount = 0
        var scanned = 0

        for scalar in stripped.unicodeScalars {
            let v = scalar.value
            if (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) {
                chineseCount += 1
                scanned += 1
            } else if (0x0041...0x005A).contains(v) || (0x0061...0x007A).contains(v) {
                latinCount += 1
                scanned += 1
            }
            if scanned >= 4000 { break }
        }

        if chineseCount < 8 { return false }
        let total = chineseCount + latinCount
        guard total > 0 else { return false }
        let ratio = Double(chineseCount) / Double(total)
        // 中文技术文档常夹杂大量英文术语/API，汉字占比 >= 15% 且至少 20 字，或较短文档汉字占比 >= 30% 即视为中文
        return (chineseCount >= 20 && ratio >= 0.15) || ratio >= 0.30
    }

    /// 从 README 前 80 行中提取指向中文版 README 的相对路径（如 `[简体中文](docs/README_zh.md)`）
    static func extractChineseReadmeRelativePaths(from rawMarkdown: String) -> [String] {
        let lines = rawMarkdown.components(separatedBy: .newlines).prefix(80)
        let chineseLabelKeywords = ["中文", "简体", "繁体", "汉语", "chinese", "zh-cn", "zh_cn", "zh-hans"]
        var candidates: [String] = []
        var seen: Set<String> = []

        func consider(label: String, href: String) {
            let lowerLabel = label.lowercased()
            let lowerHref = href.lowercased()
            guard !lowerHref.isEmpty,
                  !lowerHref.hasPrefix("#"),
                  !lowerHref.hasPrefix("mailto:") else {
                return
            }

            // 仅处理相对路径或 GitHub blob 路径
            var relative = href.trimmingCharacters(in: .whitespacesAndNewlines)
            if lowerHref.hasPrefix("http://") || lowerHref.hasPrefix("https://") {
                // 尝试从 https://github.com/owner/repo/blob/<branch>/<path> 提取相对路径
                if let range = relative.range(of: #"/blob/[^/]+/(.+)$"#, options: .regularExpression) {
                    let tail = String(relative[range])
                    let parts = tail.split(separator: "/", maxSplits: 3, omittingEmptySubsequences: true)
                    if parts.count >= 3 {
                        relative = String(parts[2...].joined(separator: "/"))
                    } else {
                        return
                    }
                } else {
                    return
                }
            }

            // 去掉锚点与 query
            if let hashIdx = relative.firstIndex(of: "#") {
                relative = String(relative[..<hashIdx])
            }
            if let queryIdx = relative.firstIndex(of: "?") {
                relative = String(relative[..<queryIdx])
            }
            while relative.hasPrefix("./") {
                relative = String(relative.dropFirst(2))
            }
            while relative.hasPrefix("/") {
                relative = String(relative.dropFirst(1))
            }

            let lowerRel = relative.lowercased()
            guard lowerRel.hasSuffix(".md") || lowerRel.hasSuffix(".markdown") else { return }

            let labelLooksChinese = chineseLabelKeywords.contains { lowerLabel.contains($0) }
            let pathLooksChinese = lowerRel.contains("zh") || lowerRel.contains("_cn") || lowerRel.contains("-cn") || lowerRel.contains(".cn.")
            guard labelLooksChinese || pathLooksChinese else { return }

            if !seen.contains(relative) {
                seen.insert(relative)
                candidates.append(relative)
            }
        }

        let mdLinkRegex = try? NSRegularExpression(pattern: #"\[([^\]]+)\]\(([^)]+)\)"#)
        let htmlLinkRegex = try? NSRegularExpression(pattern: #"<a[^>]+href=["']([^"']+)["'][^>]*>([^<]*)</a>"#, options: .caseInsensitive)

        for line in lines {
            let nsLine = line as NSString
            let fullRange = NSRange(location: 0, length: nsLine.length)

            if let matches = mdLinkRegex?.matches(in: line, range: fullRange) {
                for m in matches where m.numberOfRanges >= 3 {
                    let label = nsLine.substring(with: m.range(at: 1))
                    let href = nsLine.substring(with: m.range(at: 2))
                    consider(label: label, href: href)
                }
            }
            if let matches = htmlLinkRegex?.matches(in: line, range: fullRange) {
                for m in matches where m.numberOfRanges >= 3 {
                    let href = nsLine.substring(with: m.range(at: 1))
                    let label = nsLine.substring(with: m.range(at: 2))
                    consider(label: label, href: href)
                }
            }
        }

        return candidates
    }

    /// 清洗 README 中的徽章盾牌、HTML 标签和 Frontmatter，保留干净易读的介绍文本
    static func cleanMarkdownForPreview(_ raw: String) -> String {
        var text = raw

        // 1. 移除开头的 YAML Frontmatter (--- ... ---)
        if text.hasPrefix("---") {
            let lines = text.components(separatedBy: .newlines)
            if let endIdx = lines.dropFirst().firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "---" }) {
                text = lines[(endIdx + 1)...].joined(separator: "\n")
            }
        }

        var resultLines: [String] = []
        var inCodeBlock = false

        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                inCodeBlock.toggle()
                resultLines.append(line)
                continue
            }

            if !inCodeBlock {
                // 跳过纯徽章行 [![...](...)](...) 或 ![badge](https://img.shields.io...)
                if trimmed.hasPrefix("[![") || trimmed.contains("img.shields.io") || trimmed.contains("badge.svg") {
                    continue
                }
                // 跳过纯图片行
                if trimmed.hasPrefix("![") && trimmed.hasSuffix(")") && !trimmed.contains(" ") {
                    continue
                }
                // 跳过纯 HTML 布局标签行
                if trimmed.hasPrefix("<div") || trimmed.hasPrefix("</div>") ||
                   trimmed.hasPrefix("<p ") || trimmed.hasPrefix("<p>") || trimmed.hasPrefix("</p>") ||
                   trimmed.hasPrefix("<img ") || trimmed.hasPrefix("<picture") || trimmed.hasPrefix("</picture") ||
                   trimmed.hasPrefix("<source ") || trimmed.hasPrefix("<!--") {
                    continue
                }
            }

            // 清理行内简单 HTML 标签与 Markdown 链接包装 [text](url) -> text
            var cleanLine = line
                .replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"!\[[^\]]*\]\([^)]+\)"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)

            // 美化标题符号
            if cleanLine.hasPrefix("# ") {
                cleanLine = String(cleanLine.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if cleanLine.hasPrefix("## ") {
                cleanLine = "▸ " + String(cleanLine.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            } else if cleanLine.hasPrefix("### ") {
                cleanLine = "  • " + String(cleanLine.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            }

            cleanLine = cleanLine.replacingOccurrences(of: "**", with: "")
            resultLines.append(cleanLine)
        }

        // 合并多余空行
        var collapsed: [String] = []
        var previousBlank = true
        for l in resultLines {
            let isBlank = l.trimmingCharacters(in: .whitespaces).isEmpty
            if isBlank {
                if !previousBlank {
                    collapsed.append("")
                }
                previousBlank = true
            } else {
                collapsed.append(l)
                previousBlank = false
            }
        }

        return collapsed.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 截取 README 前面的核心项目简介（适配右侧栏 2/5 高度展示区域）
    static func buildBriefIntro(from cleaned: String) -> String {
        guard !cleaned.isEmpty else { return "" }
        let lines = cleaned.components(separatedBy: .newlines)
        var picked: [String] = []
        var charCount = 0

        for line in lines {
            picked.append(line)
            charCount += line.count
            if charCount >= 1200 || picked.filter({ !$0.isEmpty }).count >= 24 {
                break
            }
        }

        let summary = picked.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if summary.count < cleaned.count {
            return summary + "\n…"
        }
        return summary
    }
}
