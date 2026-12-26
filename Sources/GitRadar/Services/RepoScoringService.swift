import Foundation

// MARK: - 雷达评估与反刷星引擎（零 Token 本地规则模型）

enum RadarDeployTier: String, Codable, Hashable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
    case e = "E"

    var label: String {
        switch self {
        case .a: return "开箱即用"
        case .b: return "Skill / 桌面端"
        case .c: return "Python / 脚本"
        case .d: return "Docker 部署"
        case .e: return "高配 / 源码"
        }
    }

    var badgeText: String {
        "\(rawValue) · \(label)"
    }
}

struct RadarScoreDimension: Codable, Hashable, Identifiable, Sendable {
    var id: String { label }
    let label: String
    let score: Int
    let maxScore: Int
    let reason: String
}

struct RadarEvaluation: Codable, Hashable, Sendable {
    let totalScore: Int
    let deployTier: RadarDeployTier
    let deployReason: String
    let primaryTrack: String
    let isBlocked: Bool
    let penaltyReason: String
    let caveats: String
    let testHint: String
    let breakdown: [RadarScoreDimension]
}

struct RadarTrackPreset: Identifiable, Codable, Hashable, Sendable {
    var id: String { key }
    var key: String
    var title: String
    var subtitle: String
    var keywords: [String]
    var isBuiltIn: Bool = false

    static let defaults: [RadarTrackPreset] = [
        RadarTrackPreset(
            key: "ai_general",
            title: "全能 AI 与效率",
            subtitle: "文档、表格、智能助手与自动化",
            keywords: ["excel", "csv", "pdf", "ocr", "invoice", "dashboard", "agent skills", "mcp server", "computer use", "ai agent", "deep research", "rag", "workflow", "automation"],
            isBuiltIn: true
        ),
        RadarTrackPreset(
            key: "developer",
            title: "开发者与 Agent",
            subtitle: "编程助手、工具协议、测试与本地推理",
            keywords: ["coding agent", "code review", "developer tools", "cli", "mcp", "claude", "codex", "local llm", "ollama", "debugger", "vector database", "embeddings", "sdk"],
            isBuiltIn: true
        ),
        RadarTrackPreset(
            key: "creator",
            title: "自媒体与知识库",
            subtitle: "订阅、写作排版、字幕与知识检索",
            keywords: ["obsidian", "knowledge base", "rss", "wechat", "markdown", "writing", "subtitle", "speech to text", "video", "remotion", "podcast", "xiaohongshu"],
            isBuiltIn: true
        ),
        RadarTrackPreset(
            key: "ecommerce",
            title: "电商与跨境运营",
            subtitle: "选品、商品视觉、评论分析与订单报表",
            keywords: ["ecommerce", "shopify", "amazon", "sku", "review analysis", "competitor", "product photography", "background removal", "comfyui", "poster", "电商", "选品"],
            isBuiltIn: true
        )
    ]
}

enum RankingSortOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case decayVelocity = "日增防霸榜"
    case dailyGain = "今日真实日增"
    case radarScore = "9 维综合分"
    case newestCreated = "最新创建"
    case starsTotal = "总 Star 热度"

    var id: String { rawValue }
}

struct RankingDailySnapshot: Codable, Sendable {
    let dateString: String // YYYY-MM-DD
    var capturedAt: Date
    var starsByRepo: [String: Int] // fullName.lowercased() -> stars
    var itemsByBoardKey: [String: [RankedRepository]] // boardCacheKey -> items
}

enum RepoScoringService {
    // 已知批量刷星 / SEO 仿冒仓库名关键词
    private static let spamRepoNames: [String] = [
        "milvus", "qdrant", "turbopuffer", "semantic-kernel",
        "multi-on", "runpod-cli", "llm-cli-simonw", "prometheus-prompts",
        "refact-ai", "fabfilter", "waves-", "cherry-audio", "softube",
        "u-he-", "eventide-", "exponential-audio", "gta6", "prompthub-ai"
    ]

    private static let spamDescRegex = try? NSRegularExpression(
        pattern: #"^(?:For [^,]{3,70}, [A-Z][\w\s.\-]{2,60} is the |[A-Z][\w\s.\-]{2,60}; (?:a |an |the |command|digital|structured|vocal|dynamics|audio))"#,
        options: [.caseInsensitive]
    )

    private static let spamRoleRegex = try? NSRegularExpression(
        pattern: #"Windows (?:plugin|desktop|app)|mixing (?:and mastering )?engineers|synthesizer players|post-production sound mixers|modular synth newcomers|synth and DAW users|developers who script against LLM APIs"#,
        options: [.caseInsensitive]
    )

    private static let multiGPURegex = try? NSRegularExpression(
        pattern: #"(?:requires?|needs?|必须|需要)\s*(?:at least\s*)?(?:[2-9]|\d{2,})\s*(?:x|×|张|块)?\s*(?:gpus?|a100|h100|显卡)"#,
        options: [.caseInsensitive]
    )

    private static let hardBlacklist: [String] = [
        "绕过风控", "破解", "账号凭据窃取", "credential stealer", "credential theft",
        "password stealer", "bypass risk control", "requires multi-gpu", "必须多卡"
    ]

    private static let softDowngrade: [String] = [
        "论文复现", "paper reproduction", "linux kernel", "terminal theme", "终端美化", "chatgpt clone"
    ]

    // MARK: - 1. 反刷星检测
    static func detectSpam(
        name: String,
        owner: String,
        description: String?,
        forks: Int,
        openIssues: Int?,
        sizeKB: Int?,
        homepage: String?,
        topics: [String]
    ) -> (isSpam: Bool, reason: String?) {
        let lowerName = name.lowercased()
        let desc = (description ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let lowerHome = (homepage ?? "").lowercased()
        let issues = openIssues ?? 0
        let size = sizeKB ?? 9999
        let lowerTopics = topics.map { $0.lowercased() }
        let isLegitSkillRepo = lowerTopics.contains { $0.contains("skill") || $0.contains("mcp") || $0.contains("prompt") }

        // 1. 个人主页 Profile 仓库
        if owner.lowercased() == lowerName {
            return (true, "个人主页 Profile 仓库，非独立开源项目")
        }

        // 2. 模板刷星网络：0 fork + 0 issue + 小体积（<= 2MB），对真实小型 Skill/MCP 仓库若含描述且有话题稍放宽
        if forks == 0 && issues == 0 && size <= 2000 && !isLegitSkillRepo {
            return (true, "0 Fork · 0 Issue · 体积 ≤2MB（疑似模板刷星库）")
        }

        // 3. .github.io 自动落地页配合低互动
        if lowerHome.contains(".github.io/") && forks <= 1 && issues == 0 {
            return (true, ".github.io 落地页且近乎零互动（疑似引流刷星）")
        }

        // 4. 仿冒知名产品名（且互动极低）
        if forks <= 2 && spamRepoNames.contains(where: { lowerName.contains($0) }) {
            return (true, "命中仿冒知名产品名黑名单且低互动")
        }

        // 5. 批量 SEO 描述句式
        let nsRange = NSRange(desc.startIndex..<desc.endIndex, in: desc)
        if let re = spamDescRegex, re.firstMatch(in: desc, options: [], range: nsRange) != nil {
            return (true, "命中批量生成 SEO 模板描述特征")
        }
        if let re = spamRoleRegex, re.firstMatch(in: desc, options: [], range: nsRange) != nil {
            return (true, "命中批量引流人群描述特征")
        }

        return (false, nil)
    }

    // MARK: - 2. 9 维本地证据评分 + 部署门槛分级
    static func evaluate(
        repo: RankedRepository,
        tracks: [RadarTrackPreset]
    ) -> RadarEvaluation {
        let desc = (repo.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let topicsStr = repo.topics.joined(separator: " ")
        let readme = repo.readmeFullText ?? repo.readmeExcerpt ?? ""
        let mainText = "\(repo.name) \(desc) \(topicsStr)"
        let fullText = "\(mainText) \(readme.prefix(8000)) \(repo.language ?? "")"

        // 匹配最契合赛道
        var bestTrackTitle = repo.radarTrackTitle ?? "综合开源"
        var bestHits: [String] = []
        for t in tracks {
            let matched = matchKeywords(in: mainText, keywords: t.keywords)
            if matched.count > bestHits.count {
                bestHits = matched
                bestTrackTitle = t.title
            }
        }
        if bestHits.isEmpty {
            for t in tracks {
                let matched = matchKeywords(in: String(readme.prefix(4000)), keywords: t.keywords)
                if matched.count > bestHits.count {
                    bestHits = matched
                    bestTrackTitle = t.title
                }
            }
        }

        // 硬拦截与软降权
        var hardHits = matchKeywords(in: fullText, keywords: hardBlacklist)
        let fullRange = NSRange(fullText.startIndex..<fullText.endIndex, in: fullText)
        let needsMultiGPU = multiGPURegex?.firstMatch(in: fullText, options: [], range: fullRange) != nil
        if needsMultiGPU {
            hardHits.append("要求多卡 GPU")
        }
        let isSpam = repo.isSuspectedSpam == true
        let softHits = matchKeywords(in: fullText, keywords: softDowngrade)

        let isBlocked = isSpam || !hardHits.isEmpty
        var penaltyReason = ""
        if isSpam {
            penaltyReason = "反刷星拦截：\(repo.spamReason ?? "疑似刷星仓库")"
        } else if !hardHits.isEmpty {
            penaltyReason = "硬拦截（总分归零）：\(hardHits.joined(separator: "、"))"
        } else if !softHits.isEmpty {
            penaltyReason = "软降权 -30 分：\(softHits.joined(separator: "、"))"
        }

        var dims: [RadarScoreDimension] = []

        // 维度 1：场景需求匹配 (25)
        let trackScore = bestHits.count >= 2 ? 25 : (bestHits.count == 1 ? 20 : 8)
        let trackReason = bestHits.isEmpty
            ? "通用开源项目，未命中特定赛道关键词"
            : "命中「\(bestHits.prefix(3).joined(separator: "、"))」，归属\(bestTrackTitle)"
        dims.append(RadarScoreDimension(label: "场景需求匹配", score: trackScore, maxScore: 25, reason: trackReason))

        // 维度 2：成果可验证性 (15)
        let artifactHits = matchKeywords(in: fullText, keywords: [
            "excel", "csv", "pdf", "dashboard", "report", "cli", "gui", "app", "extension",
            "mcp", "skill", "template", "subtitle", "表格", "报告", "插件", "工具"
        ])
        let exampleHits = matchKeywords(in: fullText, keywords: ["example", "demo", "sample", "screenshot", "示例", "演示"])
        let verifyScore = (artifactHits.isEmpty ? 0 : 11) + (exampleHits.isEmpty ? 0 : 4)
        let verifyReason = artifactHits.isEmpty
            ? "暂未检出明确成品形式"
            : "明确产出「\(artifactHits.prefix(3).joined(separator: "、"))」\(exampleHits.isEmpty ? "" : "，附示例/演示")"
        dims.append(RadarScoreDimension(label: "成果可验证性", score: verifyScore, maxScore: 15, reason: verifyReason))

        // 维度 3：上手与部署门槛 (15)
        let (tier, deployScore, deployReason) = evaluateDeployTier(repo: repo, text: fullText, multiGPU: needsMultiGPU)
        dims.append(RadarScoreDimension(label: "上手与部署门槛", score: deployScore, maxScore: 15, reason: "\(tier.badgeText) · \(deployReason)"))

        // 维度 4：工作流复用能力 (15)
        let hostHits = matchKeywords(in: fullText, keywords: ["claude", "codex", "cursor", "antigravity", "obsidian", "mcp", "skill.md", "skills", "lark", "飞书"])
        let autoHits = matchKeywords(in: fullText, keywords: ["workflow", "batch", "automation", "pipeline", "cli", "api", "工作流", "自动化", "批量"])
        let reuseScore = min(15, (hostHits.isEmpty ? 0 : 9) + (autoHits.isEmpty ? 0 : 6))
        let reuseReason = reuseScore > 0
            ? "可复用线索「\((hostHits + autoHits).prefix(3).joined(separator: "、"))」"
            : "偏独立单点工具，未检出明显工作流集成线索"
        dims.append(RadarScoreDimension(label: "工作流复用", score: reuseScore, maxScore: 15, reason: reuseReason))

        // 维度 5：热度与增长势头 (15)
        let gain = repo.realDailyStarsGain ?? repo.periodStarsDelta ?? 0
        let heatScore: Int = {
            if gain >= 200 || repo.stargazersCount >= 1000 { return 15 }
            if gain >= 80 || repo.stargazersCount >= 300 { return 12 }
            if gain >= 30 || repo.stargazersCount >= 90 { return 9 }
            return 5
        }()
        dims.append(RadarScoreDimension(
            label: "热度与增长势头",
            score: heatScore,
            maxScore: 15,
            reason: "总 Star \(repo.stargazersCount)，日增/均速 +\(gain)，Fork \(repo.forksCount)"
        ))

        // 维度 6：维护活跃与协议清晰 (15)
        let isRecentPush: Bool = {
            guard let p = repo.pushedAt else { return false }
            return Date().timeIntervalSince(p) < 31 * 86_400
        }()
        let hasRelease = repo.latestReleaseTag != nil
        let license = repo.licenseSPDX ?? ""
        let licensed = !license.isEmpty && !["NOASSERTION", "NONE", "OTHER"].contains(license.uppercased())
        let costHits = matchKeywords(in: fullText, keywords: ["api key", "paid api", "openai_api_key", "付费", "credit card", "gpu", "显卡"])
        let maintScore = (repo.isArchived == true ? 0 : (isRecentPush ? 6 : 2) + (hasRelease ? 3 : 0))
            + (licensed ? 4 : 0)
            + (costHits.isEmpty ? 2 : 0)
        var maintNote = licensed ? "协议 \(license)" : "协议未明确（商用前需核实）"
        if !costHits.isEmpty {
            maintNote += "；需核对费用/硬件（\(costHits.prefix(2).joined(separator: "、"))）"
        } else {
            maintNote += "；未检出强制付费门槛"
        }
        dims.append(RadarScoreDimension(label: "维护与协议清晰", score: min(15, maintScore), maxScore: 15, reason: maintNote))

        let rawTotal = dims.reduce(0) { $0 + $1.score }
        let finalScore = isBlocked ? 0 : max(0, min(100, rawTotal - (softHits.isEmpty ? 0 : 30)))

        let caveatParts = [penaltyReason, maintNote].filter { !$0.isEmpty }
        let testHint = buildTestHint(trackTitle: bestTrackTitle, tier: tier)

        return RadarEvaluation(
            totalScore: finalScore,
            deployTier: tier,
            deployReason: deployReason,
            primaryTrack: bestTrackTitle,
            isBlocked: isBlocked,
            penaltyReason: penaltyReason,
            caveats: caveatParts.joined(separator: "。"),
            testHint: testHint,
            breakdown: dims
        )
    }

    private static func evaluateDeployTier(
        repo: RankedRepository,
        text: String,
        multiGPU: Bool
    ) -> (RadarDeployTier, Int, String) {
        if multiGPU {
            return (.e, 0, "检测到多卡 GPU 硬件要求")
        }
        let easyHits = matchKeywords(in: text, keywords: [
            "chrome extension", "browser extension", "浏览器插件", "online demo", "try online", "在线使用", ".dmg", ".pkg", "brew install"
        ])
        if !easyHits.isEmpty {
            return (.a, 15, "发现开箱即用线索「\(easyHits[0])」")
        }
        let skillHits = matchKeywords(in: text, keywords: [
            "skill.md", "agent skills", "mcp server", "desktop app", "macos app", "electron", "tauri", "swiftui", "桌面端"
        ])
        if !skillHits.isEmpty {
            return (.b, 12, "检测到桌面端或 Skill/MCP 线索「\(skillHits[0])」")
        }
        let dockerHits = matchKeywords(in: text, keywords: ["docker", "dockerfile", "docker-compose", "容器部署"])
        if !dockerHits.isEmpty {
            return (.d, 6, "提及 Docker 容器部署，需核对是否强制")
        }
        let scriptHits = matchKeywords(in: text, keywords: ["python", "pip", "uv ", "npm", "npx", "pnpm", "cargo", "go install", "typescript", "node"])
        if !scriptHits.isEmpty {
            return (.c, 9, "基于 \(scriptHits[0]) 运行，需本地命令行安装")
        }
        return (.c, 4, "未在简介/README 检出明确安装方式，暂按脚本估算")
    }

    private static func buildTestHint(trackTitle: String, tier: RadarDeployTier) -> String {
        if trackTitle.contains("AI") || trackTitle.contains("效率") {
            return "建议先用 5~10 条脱敏样例数据验证输出格式、耗时与 Token 消耗。"
        }
        if trackTitle.contains("开发者") || trackTitle.contains("Agent") {
            return "建议在空白测试仓库或只读目录下验证工具调用与文件写入边界。"
        }
        if trackTitle.contains("自媒体") || trackTitle.contains("知识库") {
            return "建议用 2~3 篇自有文章或 15 秒短音频测试导入导出与去重效果。"
        }
        if trackTitle.contains("电商") {
            return "建议用无商标商品图或模拟评论数据核对生成质量与结构化字段。"
        }
        return tier == .a
            ? "优先体验官方在线 Demo 或发行版安装包，确认满足场景后再 Clone。"
            : "先核对官方 Quick Start 与依赖清单，再在独立目录试跑最小样例。"
    }

    static func matchKeywords(in text: String, keywords: [String]) -> [String] {
        let lower = text.lowercased()
        var matched: [String] = []
        for kw in keywords {
            let trimmed = kw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if lower.contains(trimmed.lowercased()) {
                matched.append(trimmed)
            }
        }
        return matched
    }

    // MARK: - 3. 排序流速计算（日增防霸榜软衰减）
    static func effectiveDailyVelocity(for repo: RankedRepository) -> Double {
        if let real = repo.realDailyStarsGain, real > 0 {
            return Double(real)
        }
        if let delta = repo.periodStarsDelta, delta > 0 {
            return Double(delta)
        }
        if let created = repo.createdAt {
            let ageDays = max(1.0, Date().timeIntervalSince(created) / 86_400.0)
            return Double(repo.stargazersCount) / ageDays
        }
        return Double(repo.stargazersCount) / 30.0
    }

    static func decayedVelocity(for repo: RankedRepository) -> Double {
        let base = effectiveDailyVelocity(for: repo)
        let streak = max(0, (repo.streakDays ?? 1) - 1)
        let decay = max(0.3, pow(0.75, Double(streak)))
        return base * decay
    }
}

// MARK: - 日报导出引擎（Markdown / 单文件离线 HTML）
enum RadarReportExporter {
    static func exportMarkdown(
        dateString: String,
        boardTitle: String,
        items: [RankedRepository],
        summaryLookup: (RankedRepository) -> String?
    ) -> String {
        var lines: [String] = [
            "# GitRadar · \(boardTitle)（\(dateString)）",
            "",
            "> 共收录 **\(items.count)** 个项目 · 由 GitRadar 本地生成",
            ""
        ]

        for (idx, repo) in items.enumerated() {
            let eval = repo.radarEvaluation
            let scoreText = eval.map { " · \($0.totalScore) 分" } ?? ""
            let tierText = eval.map { "｜门槛：\($0.deployTier.badgeText)" } ?? ""
            let trackText = repo.radarTrackTitle.map { "｜赛道：\($0)" } ?? ""
            let gain = repo.realDailyStarsGain ?? repo.periodStarsDelta
            let gainText = (gain ?? 0) > 0 ? "（日增 +\(gain!)）" : ""
            let summary = summaryLookup(repo)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? repo.description?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? "暂无简介"

            lines.append("### \(idx + 1). [\(repo.fullName)](\(repo.htmlURL))\(scoreText)")
            lines.append("- **热度**：★ \(repo.stargazersCount)\(gainText)｜Fork \(repo.forksCount)\(tierText)\(trackText)")
            lines.append("- **摘要**：\(summary.replacingOccurrences(of: "\n", with: " "))")
            if let caveats = eval?.caveats, !caveats.isEmpty {
                lines.append("- **边界**：\(caveats)")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    static func exportOfflineHTML(
        dateString: String,
        boardTitle: String,
        items: [RankedRepository],
        summaryLookup: (RankedRepository) -> String?
    ) -> String {
        struct ExportItem: Encodable {
            let rank: Int
            let fullName: String
            let name: String
            let htmlURL: String
            let description: String
            let summary: String
            let language: String
            let track: String
            let stars: Int
            let dailyGain: Int
            let forks: Int
            let score: Int
            let tier: String
            let caveats: String
            let streakDays: Int
        }

        let payloadItems = items.enumerated().map { idx, r in
            ExportItem(
                rank: idx + 1,
                fullName: r.fullName,
                name: r.name,
                htmlURL: r.htmlURL,
                description: r.description ?? "",
                summary: summaryLookup(r) ?? r.description ?? "暂无简介",
                language: r.language ?? "Unknown",
                track: r.radarTrackTitle ?? boardTitle,
                stars: r.stargazersCount,
                dailyGain: r.realDailyStarsGain ?? r.periodStarsDelta ?? 0,
                forks: r.forksCount,
                score: r.radarEvaluation?.totalScore ?? 0,
                tier: r.radarEvaluation?.deployTier.badgeText ?? "待评估",
                caveats: r.radarEvaluation?.caveats ?? "",
                streakDays: r.streakDays ?? 1
            )
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        let jsonStr = (try? encoder.encode(payloadItems))
            .flatMap { String(data: $0, encoding: .utf8) }?
            .replacingOccurrences(of: "</", with: "<\\/") ?? "[]"

        return """
        <!doctype html>
        <html lang="zh-CN">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <title>GitRadar · \(escapeHTML(boardTitle)) · \(escapeHTML(dateString))</title>
        <style>
        :root{--bg:#f6f8fa;--card:#fff;--ink:#1f2328;--muted:#57606a;--line:#d8dee4;--accent:#0969da;--soft:#f4f9ff;--warn:#9a6700;--ok:#1a7f37}
        @media(prefers-color-scheme:dark){:root{--bg:#161618;--card:#232326;--ink:#f4f4f5;--muted:#a1a1aa;--line:#323236;--accent:#3b82f6;--soft:#1e2736;--warn:#fbbf24;--ok:#4ade80}}
        *{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.6 -apple-system,BlinkMacSystemFont,"PingFang SC","Segoe UI",sans-serif}
        .wrap{max-width:1160px;margin:0 auto;padding:24px 20px 48px}
        header{display:flex;justify-content:space-between;align-items:flex-end;flex-wrap:wrap;gap:12px;padding-bottom:16px;border-bottom:1px solid var(--line);margin-bottom:20px}
        h1{margin:0;font-size:24px}
        .sub{color:var(--muted);font-size:13px;margin-top:4px}
        .bar{display:flex;gap:10px;flex-wrap:wrap;margin-bottom:18px}
        input,select{padding:8px 12px;border:1px solid var(--line);border-radius:8px;background:var(--card);color:var(--ink);font-size:13px}
        input{flex:1;min-width:200px}
        .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(340px,1fr));gap:14px}
        .card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:16px;display:flex;flex-direction:column;gap:8px}
        .top{display:flex;justify-content:space-between;gap:8px;align-items:flex-start}
        .name{font-size:16px;font-weight:700;color:var(--ink);text-decoration:none}.name:hover{color:var(--accent)}
        .slug{font:12px ui-monospace,SFMono-Regular,Menlo,monospace;color:var(--muted)}
        .score{font:700 13px ui-monospace,SFMono-Regular,Menlo,monospace;background:var(--soft);color:var(--accent);padding:3px 8px;border-radius:6px;white-space:nowrap}
        .meta{display:flex;gap:8px;flex-wrap:wrap;font-size:12px;color:var(--muted)}
        .chip{padding:2px 7px;border-radius:5px;border:1px solid var(--line);background:var(--bg)}
        .gain{color:var(--warn);font-weight:600}
        .sum{font-size:13px;color:var(--ink);margin:0}
        .cav{font-size:12px;color:var(--muted);border-top:1px dashed var(--line);padding-top:8px;margin-top:auto}
        </style>
        </head>
        <body>
        <div class="wrap">
          <header>
            <div>
              <h1>GitRadar · \(escapeHTML(boardTitle))</h1>
              <div class="sub">日期 \(escapeHTML(dateString)) · 共 \(items.count) 个项目 · 离线单文件版（可直接双击打开或部署 Pages）</div>
            </div>
          </header>
          <div class="bar">
            <input id="q" type="search" placeholder="搜索项目名、摘要、赛道或编程语言…">
            <select id="track"><option value="">全部赛道</option></select>
          </div>
          <div id="grid" class="grid"></div>
        </div>
        <script id="radar-data" type="application/json">\(jsonStr)</script>
        <script>
        const items=JSON.parse(document.getElementById('radar-data').textContent);
        const esc=s=>String(s||'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
        const trackSel=document.getElementById('track');
        [...new Set(items.map(i=>i.track))].forEach(t=>{const o=document.createElement('option');o.value=t;o.textContent=t;trackSel.appendChild(o);});
        const q=document.getElementById('q');
        function draw(){
          const kw=q.value.trim().toLowerCase(), tr=trackSel.value;
          const rows=items.filter(i=>(!tr||i.track===tr)&&(!kw||(i.fullName+' '+i.summary+' '+i.language+' '+i.track).toLowerCase().includes(kw)));
          document.getElementById('grid').innerHTML=rows.map(r=>`<article class="card">
            <div class="top"><div><a class="name" href="${esc(r.htmlURL)}" target="_blank" rel="noopener">#${r.rank} ${esc(r.name)}</a><div class="slug">${esc(r.fullName)} · ${esc(r.track)}</div></div><span class="score">${r.score} 分</span></div>
            <div class="meta"><span class="chip">★ ${r.stars.toLocaleString()}</span>${r.dailyGain?`<span class="chip gain">日增 +${r.dailyGain}</span>`:''}<span class="chip">${esc(r.tier)}</span><span class="chip">${esc(r.language)}</span></div>
            <p class="sum">${esc(r.summary)}</p>
            ${r.caveats?`<div class="cav">边界：${esc(r.caveats)}</div>`:''}
          </article>`).join('')||'<p style="color:var(--muted)">暂无匹配项目</p>';
        }
        q.oninput=draw; trackSel.onchange=draw; draw();
        </script>
        </body>
        </html>
        """
    }

    private static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
