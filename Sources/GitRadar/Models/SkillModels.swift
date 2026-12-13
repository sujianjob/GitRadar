import Foundation

// MARK: - 本机 AI 工具 Skill 目录定义
struct SkillToolDirectory: Identifiable, Hashable, Sendable {
    var id: String { expandedPath }
    let toolName: String
    let displayPath: String
    let expandedPath: String
    let sfSymbol: String

    static var defaultToolDirectories: [SkillToolDirectory] {
        let home = NSHomeDirectory()
        return [
            SkillToolDirectory(
                toolName: "Claude Code",
                displayPath: "~/.claude/skills",
                expandedPath: "\(home)/.claude/skills",
                sfSymbol: "terminal"
            ),
            SkillToolDirectory(
                toolName: "Antigravity",
                displayPath: "~/.gemini/config/skills",
                expandedPath: "\(home)/.gemini/config/skills",
                sfSymbol: "cpu"
            ),
            SkillToolDirectory(
                toolName: "Agents 通用",
                displayPath: "~/.agents/skills",
                expandedPath: "\(home)/.agents/skills",
                sfSymbol: "cube.box"
            ),
            SkillToolDirectory(
                toolName: "Cursor",
                displayPath: "~/.cursor/skills",
                expandedPath: "\(home)/.cursor/skills",
                sfSymbol: "chevron.left.forwardslash.chevron.right"
            ),
            SkillToolDirectory(
                toolName: "Codex CLI",
                displayPath: "~/.codex/skills",
                expandedPath: "\(home)/.codex/skills",
                sfSymbol: "command"
            )
        ]
    }
}

// MARK: - 本地 Skill 作用域筛选
enum LocalSkillScopeFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case global = "全局"
    case project = "项目级"

    var id: String { rawValue }
}

// MARK: - 本地 Skill 实体
struct LocalSkill: Identifiable, Hashable, Sendable {
    var id: String { directoryPath }
    let name: String
    let description: String
    let directoryPath: String
    let skillFilePath: String
    let scope: String           // "全局" 或 "项目级"
    let toolName: String        // "Claude Code" / "Antigravity" / "Agents 通用" / "Cursor" / "Codex CLI" / "项目仓库"
    let isSymlink: Bool
    let fileCount: Int
    let modifiedAt: Date?
    let markdownContent: String

    var displayPath: String {
        let home = NSHomeDirectory()
        if directoryPath.hasPrefix(home + "/") {
            return "~" + directoryPath.dropFirst(home.count)
        }
        return directoryPath
    }

    var monogram: String {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "SK" }
        let parts = cleaned.split { $0 == "-" || $0 == "_" || $0 == " " }
        if parts.count >= 2, let a = parts[0].first, let b = parts[1].first {
            return "\(a)\(b)".uppercased()
        }
        return String(cleaned.prefix(2)).uppercased()
    }

    var relativeModifiedTime: String {
        guard let date = modifiedAt else { return "—" }
        return StarredRepository.formatRelativeDate(date)
    }
}

// MARK: - 远程 Skill 源仓库配置
struct RemoteSkillSource: Identifiable, Codable, Hashable, Sendable {
    var id: String { repoSlug.lowercased() }
    var repoSlug: String        // 例如 "anthropics/skills"
    var note: String
    var lastSyncedAt: Date?
    var lastSyncError: String?
    var skillCount: Int

    init(
        repoSlug: String,
        note: String = "",
        lastSyncedAt: Date? = nil,
        lastSyncError: String? = nil,
        skillCount: Int = 0
    ) {
        self.repoSlug = repoSlug
        self.note = note
        self.lastSyncedAt = lastSyncedAt
        self.lastSyncError = lastSyncError
        self.skillCount = skillCount
    }

    static var defaultSources: [RemoteSkillSource] {
        [
            RemoteSkillSource(repoSlug: "anthropics/skills", note: "Anthropic 官方精选 Skill 库"),
            RemoteSkillSource(repoSlug: "vercel-labs/agent-skills", note: "Vercel 前端与 Agent 规则集")
        ]
    }
}

// MARK: - 远程 Skill 实体
struct RemoteSkill: Identifiable, Hashable, Codable, Sendable {
    var id: String { "\(repoSlug.lowercased())::\(subPath.lowercased())" }
    let name: String
    let description: String
    let repoSlug: String        // e.g. "anthropics/skills"
    let subPath: String         // e.g. "skills/frontend-design"
    let defaultBranch: String
    let htmlURL: String
    let rawSkillURL: String
    var markdownContent: String?

    var monogram: String {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return "SK" }
        let parts = cleaned.split { $0 == "-" || $0 == "_" || $0 == " " }
        if parts.count >= 2, let a = parts[0].first, let b = parts[1].first {
            return "\(a)\(b)".uppercased()
        }
        return String(cleaned.prefix(2)).uppercased()
    }
}
