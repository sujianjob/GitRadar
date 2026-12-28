import Foundation

enum SkillService {
    // MARK: - 1. 扫描本机所有全局与项目级 Skill
    static func scanLocalSkills(
        customDirectories: [String],
        excludedDefaultDirectories: Set<String> = [],
        repoPaths: [String]
    ) async -> [LocalSkill] {
        await Task.detached(priority: .userInitiated) {
            var results: [LocalSkill] = []
            var seenPaths = Set<String>()
            let fm = FileManager.default

            // 1.1 扫描默认 AI 工具全局 Skill 目录（跳过用户已移除的目录）
            for toolDir in SkillToolDirectory.defaultToolDirectories where !excludedDefaultDirectories.contains(toolDir.expandedPath) {
                let skills = scanDirectory(
                    rootPath: toolDir.expandedPath,
                    scope: "全局",
                    toolName: toolDir.toolName,
                    fm: fm,
                    seenPaths: &seenPaths
                )
                results.append(contentsOf: skills)
            }

            // 1.2 扫描用户自定义 Skill 目录
            for custom in customDirectories {
                let expanded = (custom as NSString).expandingTildeInPath
                let skills = scanDirectory(
                    rootPath: expanded,
                    scope: "全局",
                    toolName: "自定义目录",
                    fm: fm,
                    seenPaths: &seenPaths
                )
                results.append(contentsOf: skills)
            }

            // 1.3 扫描本地 Git 仓库内的项目级 Skill (.claude/skills, .agents/skills)
            let projectSubdirs = [".claude/skills", ".agents/skills"]
            for repoPath in repoPaths {
                let repoName = URL(fileURLWithPath: repoPath).lastPathComponent
                for sub in projectSubdirs {
                    let candidateRoot = (repoPath as NSString).appendingPathComponent(sub)
                    let skills = scanDirectory(
                        rootPath: candidateRoot,
                        scope: "项目级",
                        toolName: repoName,
                        fm: fm,
                        seenPaths: &seenPaths
                    )
                    results.append(contentsOf: skills)
                }
            }

            return results.sorted {
                if $0.scope != $1.scope { return $0.scope == "全局" }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        }.value
    }

    private static func scanDirectory(
        rootPath: String,
        scope: String,
        toolName: String,
        fm: FileManager,
        seenPaths: inout Set<String>
    ) -> [LocalSkill] {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: rootPath, isDirectory: &isDir), isDir.boolValue else {
            return []
        }

        guard let entries = try? fm.contentsOfDirectory(atPath: rootPath) else {
            return []
        }

        var found: [LocalSkill] = []
        for entry in entries where !entry.hasPrefix(".") {
            let fullDir = (rootPath as NSString).appendingPathComponent(entry)
            var entryIsDir: ObjCBool = false
            guard fm.fileExists(atPath: fullDir, isDirectory: &entryIsDir), entryIsDir.boolValue else {
                continue
            }

            let skillMdPath = (fullDir as NSString).appendingPathComponent("SKILL.md")
            guard fm.fileExists(atPath: skillMdPath) else { continue }
            guard !seenPaths.contains(fullDir) else { continue }
            seenPaths.insert(fullDir)

            let rawContent = (try? String(contentsOfFile: skillMdPath, encoding: .utf8)) ?? ""
            let parsed = parseSkillFrontmatter(content: rawContent, fallbackName: entry)

            let attrs = try? fm.attributesOfItem(atPath: fullDir)
            let isSymlink = (attrs?[.type] as? FileAttributeType) == .typeSymbolicLink
            let modAttrs = try? fm.attributesOfItem(atPath: skillMdPath)
            let modifiedAt = modAttrs?[.modificationDate] as? Date
            let subItems = (try? fm.contentsOfDirectory(atPath: fullDir)) ?? []
            let fileCount = subItems.filter { !$0.hasPrefix(".") }.count

            found.append(
                LocalSkill(
                    name: parsed.name,
                    description: parsed.description,
                    directoryPath: fullDir,
                    skillFilePath: skillMdPath,
                    scope: scope,
                    toolName: toolName,
                    isSymlink: isSymlink,
                    fileCount: max(1, fileCount),
                    modifiedAt: modifiedAt,
                    markdownContent: rawContent
                )
            )
        }
        return found
    }

    // MARK: - 2. 解析 SKILL.md YAML Frontmatter
    static func parseSkillFrontmatter(content: String, fallbackName: String) -> (name: String, description: String) {
        var name = fallbackName
        var description = ""

        let lines = content.components(separatedBy: .newlines)
        if lines.first?.trimmingCharacters(in: .whitespaces) == "---" {
            for idx in 1..<lines.count {
                let line = lines[idx]
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed == "---" { break }
                if trimmed.lowercased().hasPrefix("name:") {
                    let val = trimmed.dropFirst(5).trimmingCharacters(in: .whitespacesAndNewlines)
                    let unquoted = val.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                    if !unquoted.isEmpty { name = unquoted }
                } else if trimmed.lowercased().hasPrefix("description:") {
                    let val = trimmed.dropFirst(12).trimmingCharacters(in: .whitespacesAndNewlines)
                    let unquoted = val.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                    if !unquoted.isEmpty { description = unquoted }
                }
            }
        }

        if description.isEmpty {
            // 兜底：取正文第一行非空非标题文字
            var inFrontmatter = lines.first?.trimmingCharacters(in: .whitespaces) == "---"
            for (idx, rawLine) in lines.enumerated() {
                let t = rawLine.trimmingCharacters(in: .whitespaces)
                if idx > 0 && inFrontmatter {
                    if t == "---" { inFrontmatter = false }
                    continue
                }
                if t.isEmpty || t.hasPrefix("#") || t == "---" { continue }
                description = t
                break
            }
        }

        return (name, description.isEmpty ? "暂无 Skill 描述" : description)
    }

    // MARK: - 3. 同步远程 GitHub Skill 源仓库
    static func fetchRemoteSkills(
        from source: RemoteSkillSource,
        token: String?
    ) async throws -> [RemoteSkill] {
        let slug = source.repoSlug
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://github.com/", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard slug.split(separator: "/").count == 2 else {
            throw NSError(domain: "SkillService", code: 1, userInfo: [NSLocalizedDescriptionKey: "仓库格式应为 owner/repo"])
        }

        // 1) 获取默认分支与文件树
        let treeURLString = "https://api.github.com/repos/\(slug)/git/trees/HEAD?recursive=1"
        guard let treeURL = URL(string: treeURLString) else {
            throw NSError(domain: "SkillService", code: 2, userInfo: [NSLocalizedDescriptionKey: "无效的 GitHub 地址"])
        }

        var req = URLRequest(url: treeURL)
        req.timeoutInterval = 20
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("GitRadar-macOS", forHTTPHeaderField: "User-Agent")
        if let token = token?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(
                domain: "SkillService",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "GitHub API 返回 HTTP \(http.statusCode)（可在偏好设置配置 Token 提升额度）"]
            )
        }

        struct TreeResponse: Decodable {
            struct Item: Decodable {
                let path: String
                let type: String
            }
            let tree: [Item]
        }

        let decoded = try JSONDecoder().decode(TreeResponse.self, from: data)
        let skillFiles = decoded.tree.filter {
            $0.type == "blob" && ($0.path == "SKILL.md" || $0.path.hasSuffix("/SKILL.md"))
        }

        // 限制单源最多并发抓取前 40 个 SKILL.md 元数据，保持快速响应
        let limited = Array(skillFiles.prefix(40))
        return await withTaskGroup(of: RemoteSkill?.self) { group in
            for item in limited {
                group.addTask {
                    let subPath: String
                    let folderName: String
                    if item.path == "SKILL.md" {
                        subPath = ""
                        folderName = slug.split(separator: "/").last.map(String.init) ?? slug
                    } else {
                        subPath = String(item.path.dropLast("/SKILL.md".count))
                        folderName = URL(fileURLWithPath: subPath).lastPathComponent
                    }

                    let rawURL = "https://raw.githubusercontent.com/\(slug)/HEAD/\(item.path)"
                    let htmlURL = subPath.isEmpty
                        ? "https://github.com/\(slug)"
                        : "https://github.com/\(slug)/tree/HEAD/\(subPath)"

                    var rawText: String? = nil
                    if let url = URL(string: rawURL) {
                        var r = URLRequest(url: url)
                        r.timeoutInterval = 12
                        if let (mdData, mdResp) = try? await URLSession.shared.data(for: r),
                           let httpResp = mdResp as? HTTPURLResponse,
                           httpResp.statusCode == 200 {
                            rawText = String(data: mdData, encoding: .utf8)
                        }
                    }

                    let parsed = parseSkillFrontmatter(content: rawText ?? "", fallbackName: folderName)
                    return RemoteSkill(
                        name: parsed.name,
                        description: parsed.description,
                        repoSlug: slug,
                        subPath: subPath,
                        defaultBranch: "HEAD",
                        htmlURL: htmlURL,
                        rawSkillURL: rawURL,
                        markdownContent: rawText
                    )
                }
            }

            var list: [RemoteSkill] = []
            for await item in group {
                if let item { list.append(item) }
            }
            return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    // MARK: - Skill 目录名称校验与规范路径边界约束
    private struct ValidatedSkillTarget {
        let folderName: String
        let rootPath: String
        let targetDir: String
    }

    private static func validatedSkillTargetDirectory(
        rawName: String,
        rootDirectory: String
    ) throws -> ValidatedSkillTarget {
        let trimmedRoot = rootDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
        let expandedRoot = (trimmedRoot as NSString).expandingTildeInPath
        guard !expandedRoot.isEmpty else {
            throw NSError(
                domain: "SkillService",
                code: 7,
                userInfo: [NSLocalizedDescriptionKey: "目标 Skill 根目录不能为空"]
            )
        }

        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NSError(
                domain: "SkillService",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Skill 名称不能为空"]
            )
        }

        let hasPathSeparator = trimmed.contains("/") || trimmed.contains("\\")
        let hasControlChar = trimmed.unicodeScalars.contains { scalar in
            scalar.value == 0 || CharacterSet.controlCharacters.contains(scalar)
        }
        guard !hasPathSeparator && !hasControlChar else {
            throw NSError(
                domain: "SkillService",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "Skill 目录名称不合法：不能包含路径分隔符或控制字符"]
            )
        }

        let normalized = trimmed.replacingOccurrences(of: " ", with: "-")
        guard !normalized.isEmpty,
              normalized != ".",
              normalized != "..",
              !normalized.hasPrefix("."),
              normalized.utf8.count <= 255 else {
            throw NSError(
                domain: "SkillService",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "Skill 目录名称不合法：不能为 '.'、'..'、以 '.' 开头或超过长度限制"]
            )
        }

        let canonicalRoot = URL(fileURLWithPath: expandedRoot, isDirectory: true)
            .resolvingSymlinksInPath()
            .standardizedFileURL
        let candidateTarget = canonicalRoot
            .appendingPathComponent(normalized, isDirectory: true)
            .standardizedFileURL

        if let attrs = try? FileManager.default.attributesOfItem(atPath: candidateTarget.path),
           (attrs[.type] as? FileAttributeType) == .typeSymbolicLink {
            throw NSError(
                domain: "SkillService",
                code: 7,
                userInfo: [NSLocalizedDescriptionKey: "目标 Skill 路径不能为符号链接"]
            )
        }

        let resolvedTarget = candidateTarget
            .resolvingSymlinksInPath()
            .standardizedFileURL

        let canonicalRootPath = canonicalRoot.path
        let candidateParentPath = candidateTarget.deletingLastPathComponent().standardizedFileURL.path
        let resolvedParentPath = resolvedTarget.deletingLastPathComponent().standardizedFileURL.path

        guard candidateParentPath == canonicalRootPath,
              resolvedParentPath == canonicalRootPath,
              resolvedTarget.lastPathComponent == normalized else {
            throw NSError(
                domain: "SkillService",
                code: 7,
                userInfo: [NSLocalizedDescriptionKey: "目标路径超出允许的 Skill 根目录范围"]
            )
        }

        return ValidatedSkillTarget(
            folderName: normalized,
            rootPath: canonicalRootPath,
            targetDir: resolvedTarget.path
        )
    }

    // MARK: - 4. 一键安装远程 Skill 到本地目录
    static func installRemoteSkill(
        _ skill: RemoteSkill,
        toRootDirectory rootDir: String
    ) async throws -> String {
        let target = try validatedSkillTargetDirectory(rawName: skill.name, rootDirectory: rootDir)
        let targetFile = (target.targetDir as NSString).appendingPathComponent("SKILL.md")

        var content = skill.markdownContent
        if content == nil, let url = URL(string: skill.rawSkillURL) {
            let (data, _) = try await URLSession.shared.data(from: url)
            content = String(data: data, encoding: .utf8)
        }
        guard let finalContent = content, !finalContent.isEmpty else {
            throw NSError(domain: "SkillService", code: 3, userInfo: [NSLocalizedDescriptionKey: "无法下载 SKILL.md 内容"])
        }

        let fm = FileManager.default
        try fm.createDirectory(atPath: target.targetDir, withIntermediateDirectories: true)
        try finalContent.write(toFile: targetFile, atomically: true, encoding: .utf8)
        return target.targetDir
    }

    // MARK: - 5. 从模板新建本地 Skill
    static func createSkillFromTemplate(
        name: String,
        description: String,
        targetRootDirectory: String
    ) throws -> String {
        let target = try validatedSkillTargetDirectory(rawName: name, rootDirectory: targetRootDirectory)
        let targetFile = (target.targetDir as NSString).appendingPathComponent("SKILL.md")

        let fm = FileManager.default
        try fm.createDirectory(atPath: target.targetDir, withIntermediateDirectories: true)

        let descText = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveDesc = descText.isEmpty ? "自定义 AI Agent Skill 规范与工作流" : descText
        let template = """
        ---
        name: \(target.folderName)
        description: \(effectiveDesc)
        ---

        # \(target.folderName)

        \(effectiveDesc)

        ## 使用场景
        - 在此补充该 Skill 的触发条件与适用范围

        ## 执行规范
        1. 第一步操作说明
        2. 第二步检查要点
        """

        try template.write(toFile: targetFile, atomically: true, encoding: .utf8)
        return target.targetDir
    }

    // MARK: - 6. 从本地文件夹导入 Skill
    static func importLocalSkillFolder(
        sourceFolderPath: String,
        targetRootDirectory: String
    ) throws -> String {
        let fm = FileManager.default
        let expandedSource = (sourceFolderPath as NSString).expandingTildeInPath
        let skillFile = (expandedSource as NSString).appendingPathComponent("SKILL.md")
        guard fm.fileExists(atPath: skillFile) else {
            throw NSError(domain: "SkillService", code: 5, userInfo: [NSLocalizedDescriptionKey: "所选目录中未找到 SKILL.md 文件"])
        }

        let folderName = URL(fileURLWithPath: expandedSource).lastPathComponent
        let target = try validatedSkillTargetDirectory(rawName: folderName, rootDirectory: targetRootDirectory)

        let canonicalSource = URL(fileURLWithPath: expandedSource, isDirectory: true)
            .resolvingSymlinksInPath()
            .standardizedFileURL
        guard canonicalSource.path != target.targetDir else {
            throw NSError(domain: "SkillService", code: 8, userInfo: [NSLocalizedDescriptionKey: "源目录与目标目录相同，无需重复导入"])
        }

        try fm.createDirectory(atPath: target.rootPath, withIntermediateDirectories: true)

        if fm.fileExists(atPath: target.targetDir) {
            try fm.removeItem(atPath: target.targetDir)
        }
        try fm.copyItem(atPath: expandedSource, toPath: target.targetDir)
        return target.targetDir
    }
}
