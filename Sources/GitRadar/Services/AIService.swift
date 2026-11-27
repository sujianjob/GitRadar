import Foundation

// MARK: - AI 配置（OpenAI 兼容接口）
struct AIConfig: Codable, Hashable, Sendable {
    var isEnabled: Bool = true
    var baseURL: String = "https://api.deepseek.com/v1"
    var apiKey: String = ""
    var model: String = "deepseek-chat"

    var trimmedBaseURL: String {
        baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedAPIKey: String {
        apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedModel: String {
        model.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isLocalEndpoint: Bool {
        let lower = trimmedBaseURL.lowercased()
        return lower.contains("localhost") || lower.contains("127.0.0.1") || lower.contains("0.0.0.0")
    }

    var isConfigured: Bool {
        guard isEnabled, !trimmedBaseURL.isEmpty, !trimmedModel.isEmpty else { return false }
        return isLocalEndpoint || !trimmedAPIKey.isEmpty
    }

    struct Preset: Identifiable, Hashable {
        let id: String
        let name: String
        let baseURL: String
        let defaultModel: String
    }

    static let presets: [Preset] = [
        Preset(id: "deepseek", name: "DeepSeek", baseURL: "https://api.deepseek.com/v1", defaultModel: "deepseek-chat"),
        Preset(id: "openai", name: "OpenAI", baseURL: "https://api.openai.com/v1", defaultModel: "gpt-4o-mini"),
        Preset(id: "siliconflow", name: "硅基流动", baseURL: "https://api.siliconflow.cn/v1", defaultModel: "Qwen/Qwen2.5-72B-Instruct"),
        Preset(id: "dashscope", name: "通义千问", baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1", defaultModel: "qwen-plus"),
        Preset(id: "zhipu", name: "智谱 GLM", baseURL: "https://open.bigmodel.cn/api/paas/v4", defaultModel: "glm-4-flash"),
        Preset(id: "ollama", name: "本地 Ollama", baseURL: "http://127.0.0.1:11434/v1", defaultModel: "qwen2.5:7b")
    ]
}

// MARK: - AI 摘要与中文翻译持久化缓存项
struct AICacheEntry: Codable, Hashable, Sendable {
    var contentHash: String
    var summary: String?
    var translatedReadme: String?
    var modelName: String?
    var updatedAt: Date
}

// MARK: - AI 服务错误类型
enum AIServiceError: LocalizedError {
    case notConfigured
    case invalidEndpoint(String)
    case httpError(Int, String)
    case emptyResponse
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "尚未配置 AI 接口，请前往「偏好设置 → AI 助手」填写 Base URL、API Key 与模型名称。"
        case .invalidEndpoint(let url):
            return "AI 接口地址格式无效：\(url)"
        case .httpError(let code, let detail):
            return "AI 接口请求失败 (HTTP \(code))：\(detail)"
        case .emptyResponse:
            return "AI 返回了空内容，请检查模型名称或稍后重试。"
        case .networkError(let msg):
            return "AI 网络请求异常：\(msg)"
        }
    }
}

// MARK: - OpenAI 兼容协议 AI 服务
enum AIService {
    private struct APIErrorResponse: Decodable {
        struct ErrorBody: Decodable {
            let message: String?
        }
        let error: ErrorBody?
        let message: String?
    }

    private struct ModelsListResponse: Decodable {
        struct ModelItem: Decodable {
            let id: String?
            let name: String?
        }
        let data: [ModelItem]?
        let models: [ModelItem]?
    }

    /// 构造 OpenAI 兼容的 `/chat/completions` 接口 URL
    static func resolveChatCompletionsURL(from baseURL: String) -> URL? {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if trimmed.lowercased().hasSuffix("/chat/completions") {
            return URL(string: trimmed)
        }
        return URL(string: "\(trimmed)/chat/completions")
    }

    /// 构造 OpenAI 兼容的 `/models` 接口 URL
    static func resolveModelsURL(from baseURL: String) -> URL? {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        let lower = trimmed.lowercased()
        if lower.hasSuffix("/models") {
            return URL(string: trimmed)
        }
        if lower.hasSuffix("/chat/completions") {
            trimmed = String(trimmed.dropLast("/chat/completions".count))
            while trimmed.hasSuffix("/") {
                trimmed.removeLast()
            }
        }
        return URL(string: "\(trimmed)/models")
    }

    /// 自动从 OpenAI 兼容接口 `GET /models` 拉取可用模型名称列表
    static func fetchAvailableModels(config: AIConfig) async throws -> [String] {
        guard !config.trimmedBaseURL.isEmpty else {
            throw AIServiceError.invalidEndpoint(config.trimmedBaseURL)
        }
        guard config.isLocalEndpoint || !config.trimmedAPIKey.isEmpty else {
            throw AIServiceError.notConfigured
        }
        guard let url = resolveModelsURL(from: config.trimmedBaseURL) else {
            throw AIServiceError.invalidEndpoint(config.trimmedBaseURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("GitRadar/0.4.0", forHTTPHeaderField: "User-Agent")
        if !config.trimmedAPIKey.isEmpty {
            request.setValue("Bearer \(config.trimmedAPIKey)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlErr as URLError where urlErr.code == .cancelled {
            throw CancellationError()
        } catch {
            throw AIServiceError.networkError(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIServiceError.networkError("无效的 HTTP 响应")
        }

        guard (200...299).contains(http.statusCode) else {
            let errDetail: String = {
                if let parsed = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
                    if let m = parsed.error?.message, !m.isEmpty { return m }
                    if let m = parsed.message, !m.isEmpty { return m }
                }
                return "HTTP \(http.statusCode)"
            }()
            throw AIServiceError.httpError(http.statusCode, errDetail)
        }

        let decoded = try JSONDecoder().decode(ModelsListResponse.self, from: data)
        let rawItems = decoded.data ?? decoded.models ?? []
        var seen: Set<String> = []
        var names: [String] = []
        for item in rawItems {
            let candidate = (item.id ?? item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !candidate.isEmpty, !seen.contains(candidate) else { continue }
            seen.insert(candidate)
            names.append(candidate)
        }

        if names.isEmpty {
            throw AIServiceError.emptyResponse
        }
        return names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// 测试 OpenAI 兼容接口连通性
    static func testConnection(config: AIConfig) async -> (success: Bool, message: String) {
        guard !config.trimmedBaseURL.isEmpty, !config.trimmedModel.isEmpty else {
            return (false, "请先填写 API Base URL 和模型名称")
        }
        guard config.isLocalEndpoint || !config.trimmedAPIKey.isEmpty else {
            return (false, "请先填写 API Key")
        }

        do {
            let reply = try await sendChatCompletionWithRetry(
                config: config,
                systemPrompt: "你是一个连接测试助手。",
                userPrompt: "请仅回复：OK",
                temperature: nil,
                maxTokens: nil,
                timeout: 25
            )
            let brief = reply.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)
            return (true, "连接成功（模型：\(config.trimmedModel)，响应：\(brief)）")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    /// 生成中文项目摘要（内置分级重试，兼容推理模型与多种 OpenAI 代理格式）
    static func generateProjectSummary(
        repoName: String,
        description: String?,
        language: String?,
        topics: [String],
        readmeText: String?,
        config: AIConfig
    ) async throws -> String {
        guard config.isConfigured else {
            throw AIServiceError.notConfigured
        }

        var contextParts: [String] = ["项目名称：\(repoName)"]
        if let desc = description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty {
            contextParts.append("仓库简介：\(desc)")
        }
        if let lang = language?.trimmingCharacters(in: .whitespacesAndNewlines), !lang.isEmpty {
            contextParts.append("主要语言：\(lang)")
        }
        if !topics.isEmpty {
            contextParts.append("标签：\(topics.prefix(12).joined(separator: ", "))")
        }

        if let readme = readmeText?.trimmingCharacters(in: .whitespacesAndNewlines), !readme.isEmpty {
            let maxChars = 10_000
            let snippet = readme.count > maxChars ? String(readme.prefix(maxChars)) + "\n...(后续内容已省略)" : readme
            contextParts.append("README 内容：\n\(snippet)")
        }

        let systemPrompt = """
        你是一名资深开源技术分析助手。请基于提供的项目信息与 README，用简洁、准确的简体中文输出「项目摘要」。
        要求：
        1. 直接输出摘要正文，不要有任何开场白、寒暄或 Markdown 代码块包裹。
        2. 结构清晰、重点突出，按以下格式输出（总字数控制在 160～300 字）：
        【一句话定位】用 1 句话概括项目是什么、解决什么核心痛点。
        【核心特性】用 3～4 条简短要点列出最关键的功能或亮点（使用 "• " 开头）。
        【适用场景与技术】简述适合谁/什么场景使用，以及核心技术栈或依赖。
        3. 保留常见技术专有名词（如 MCP、Docker、SwiftUI、CLI 等），不要生硬直译。
        """

        let userPrompt = contextParts.joined(separator: "\n\n")
        return try await sendChatCompletionWithRetry(
            config: config,
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.25,
            maxTokens: nil,
            timeout: 60
        )
    }

    /// 本地规则兜底摘要：当 AI 多次重试仍失败时，基于仓库元数据与 README 生成结构化摘要，保证右侧区域始终可用
    static func buildLocalFallbackSummary(
        repoName: String,
        description: String?,
        language: String?,
        topics: [String],
        readmeText: String?
    ) -> String {
        var sections: [String] = []

        if let desc = description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty {
            sections.append("【项目简介】\(desc)")
        } else {
            sections.append("【项目名称】\(repoName)")
        }

        var metaParts: [String] = []
        if let lang = language?.trimmingCharacters(in: .whitespacesAndNewlines), !lang.isEmpty {
            metaParts.append("主要技术：\(lang)")
        }
        if !topics.isEmpty {
            metaParts.append("主题标签：\(topics.prefix(8).map { "#\($0)" }.joined(separator: " "))")
        }
        if !metaParts.isEmpty {
            sections.append("【技术与标签】" + metaParts.joined(separator: " · "))
        }

        if let readme = readmeText?.trimmingCharacters(in: .whitespacesAndNewlines), !readme.isEmpty {
            let lines = readme
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("```") }
            var picked: [String] = []
            var count = 0
            for line in lines {
                picked.append(line)
                count += line.count
                if count >= 420 || picked.count >= 8 { break }
            }
            if !picked.isEmpty {
                let body = picked.joined(separator: "\n")
                sections.append("【README 节选】\n\(body)\(readme.count > count ? "\n…" : "")")
            }
        }

        return sections.joined(separator: "\n\n")
    }

    /// 理解并将非中文 README 翻译为简体中文（内置分级重试）
    static func translateReadmeToChinese(
        repoName: String,
        readmeText: String,
        config: AIConfig
    ) async throws -> String {
        guard config.isConfigured else {
            throw AIServiceError.notConfigured
        }

        let trimmed = readmeText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AIServiceError.emptyResponse
        }

        let maxChars = 14_000
        let truncated = trimmed.count > maxChars
        let sourceText = truncated ? String(trimmed.prefix(maxChars)) : trimmed

        let systemPrompt = """
        你是一名精通开源软件文档的资深技术翻译专家。请先充分理解该项目 README 的语义，再将其高质量翻译为自然、专业、易读的简体中文版本。
        要求：
        1. 直接输出中文翻译结果，不要加任何开场白、说明或外层代码块包裹。
        2. 保留原有的章节结构与清晰排版（可用 "▸ " 表示二级标题、"• " 表示列表项）。
        3. 代码片段、终端命令、文件路径、环境变量、配置键名、URL 以及通用技术专有名词（如 Git、Docker、API、SDK、MCP 等）保持原样，不要破坏可执行命令。
        4. 表达地道流畅，准确传达原项目的用途、安装步骤与核心用法，避免生硬机翻。
        """

        let userPrompt = "项目名称：\(repoName)\n\n请理解并翻译以下 README 内容为简体中文：\n\n\(sourceText)"

        var translated = try await sendChatCompletionWithRetry(
            config: config,
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.2,
            maxTokens: nil,
            timeout: 90
        )

        if truncated {
            translated += "\n\n（注：原 README 篇幅较长，已优先理解并翻译前 \(maxChars) 字核心内容，可点击右上角切换查看完整原文。）"
        }
        return translated
    }

    // MARK: - 底层 HTTP 请求（带 3 级重试、参数自动降级与多格式响应解析）
    private struct AttemptPlan {
        let temperature: Double?
        let maxTokens: Int?
        let mergeSystemIntoUser: Bool
        let maxUserPromptChars: Int?
        let delayNanoseconds: UInt64
    }

    private static func sendChatCompletionWithRetry(
        config: AIConfig,
        systemPrompt: String,
        userPrompt: String,
        temperature: Double?,
        maxTokens: Int?,
        timeout: TimeInterval
    ) async throws -> String {
        let plans: [AttemptPlan] = [
            // 第 1 次：正常参数请求（默认不限制 max_tokens，避免推理模型思考耗尽额度返回空 content）
            AttemptPlan(temperature: temperature, maxTokens: maxTokens, mergeSystemIntoUser: false, maxUserPromptChars: nil, delayNanoseconds: 0),
            // 第 2 次：去掉 temperature / max_tokens 限制，缩短超长上下文后重试
            AttemptPlan(temperature: nil, maxTokens: nil, mergeSystemIntoUser: false, maxUserPromptChars: 4_500, delayNanoseconds: 800_000_000),
            // 第 3 次：合并 system 到 user（兼容不支持 system role 的推理模型/代理），进一步精简上下文
            AttemptPlan(temperature: nil, maxTokens: nil, mergeSystemIntoUser: true, maxUserPromptChars: 2_200, delayNanoseconds: 1_500_000_000)
        ]

        var lastError: Error = AIServiceError.emptyResponse
        var fallbackReasoning: String? = nil

        for (index, plan) in plans.enumerated() {
            if Task.isCancelled {
                throw CancellationError()
            }
            if plan.delayNanoseconds > 0 {
                try await Task.sleep(nanoseconds: plan.delayNanoseconds)
            }

            let effectiveUserPrompt: String = {
                if let limit = plan.maxUserPromptChars, userPrompt.count > limit {
                    return String(userPrompt.prefix(limit)) + "\n...(内容已精简)"
                }
                return userPrompt
            }()

            do {
                let result = try await sendSingleChatCompletion(
                    config: config,
                    systemPrompt: systemPrompt,
                    userPrompt: effectiveUserPrompt,
                    temperature: plan.temperature,
                    maxTokens: plan.maxTokens,
                    mergeSystemIntoUser: plan.mergeSystemIntoUser,
                    timeout: timeout
                )
                if !result.content.isEmpty {
                    return result.content
                }
                if let reasoning = result.reasoningFallback, !reasoning.isEmpty {
                    fallbackReasoning = reasoning
                }
                lastError = AIServiceError.emptyResponse
            } catch let err as AIServiceError {
                lastError = err
                // 明确是鉴权失败(401)或端点地址错误(404)时不再无意义重试
                if case .httpError(let code, _) = err, (code == 401 || code == 404) {
                    throw err
                }
                if case .invalidEndpoint = err {
                    throw err
                }
                if index == plans.count - 1 {
                    break
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let urlErr as URLError where urlErr.code == .cancelled {
                throw CancellationError()
            } catch {
                lastError = error
                if index == plans.count - 1 {
                    break
                }
            }
        }

        // 若所有重试后 content 依然为空但模型返回了 reasoning_content，则作为最后兜底返回
        if let fallbackReasoning, !fallbackReasoning.isEmpty {
            return fallbackReasoning
        }
        throw lastError
    }

    private struct ParsedCompletion {
        let content: String
        let reasoningFallback: String?
    }

    private static func sendSingleChatCompletion(
        config: AIConfig,
        systemPrompt: String,
        userPrompt: String,
        temperature: Double?,
        maxTokens: Int?,
        mergeSystemIntoUser: Bool,
        timeout: TimeInterval
    ) async throws -> ParsedCompletion {
        guard let url = resolveChatCompletionsURL(from: config.trimmedBaseURL) else {
            throw AIServiceError.invalidEndpoint(config.trimmedBaseURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("GitRadar/0.4.0", forHTTPHeaderField: "User-Agent")
        if !config.trimmedAPIKey.isEmpty {
            request.setValue("Bearer \(config.trimmedAPIKey)", forHTTPHeaderField: "Authorization")
        }

        let messages: [[String: String]] = mergeSystemIntoUser
            ? [["role": "user", "content": "\(systemPrompt)\n\n\(userPrompt)"]]
            : [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]

        var bodyDict: [String: Any] = [
            "model": config.trimmedModel,
            "messages": messages,
            "stream": false
        ]
        if let temperature {
            bodyDict["temperature"] = temperature
        }
        if let maxTokens {
            bodyDict["max_tokens"] = maxTokens
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: bodyDict)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlErr as URLError where urlErr.code == .cancelled {
            throw CancellationError()
        } catch {
            throw AIServiceError.networkError(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIServiceError.networkError("无效的 HTTP 响应")
        }

        guard (200...299).contains(http.statusCode) else {
            let errDetail: String = {
                if let parsed = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
                    if let m = parsed.error?.message, !m.isEmpty { return m }
                    if let m = parsed.message, !m.isEmpty { return m }
                }
                if let raw = String(data: data.prefix(300), encoding: .utf8), !raw.isEmpty {
                    return raw
                }
                return "HTTP \(http.statusCode)"
            }()
            throw AIServiceError.httpError(http.statusCode, errDetail)
        }

        return parseCompletionResponse(data: data)
    }

    /// 兼容解析标准 OpenAI、多段 content 数组、legacy text、以及推理模型 reasoning_content
    private static func parseCompletionResponse(data: Data) -> ParsedCompletion {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return ParsedCompletion(content: "", reasoningFallback: nil)
        }

        var extractedContent = ""
        var extractedReasoning: String? = nil

        if let choices = json["choices"] as? [[String: Any]], let first = choices.first {
            if let message = first["message"] as? [String: Any] {
                if let str = message["content"] as? String {
                    extractedContent = str
                } else if let parts = message["content"] as? [[String: Any]] {
                    let texts = parts.compactMap { part -> String? in
                        if let t = part["text"] as? String { return t }
                        if let nested = part["text"] as? [String: Any], let v = nested["value"] as? String { return v }
                        return nil
                    }
                    extractedContent = texts.joined(separator: "\n")
                }

                if let r = (message["reasoning_content"] as? String) ?? (message["reasoning"] as? String) {
                    let trimmedR = r.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedR.isEmpty {
                        extractedReasoning = trimmedR
                    }
                }
            }

            if extractedContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let legacyText = first["text"] as? String {
                extractedContent = legacyText
            }
        }

        if extractedContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let outputText = json["output_text"] as? String {
                extractedContent = outputText
            } else if let respText = json["response"] as? String {
                extractedContent = respText
            }
        }

        // 移除部分模型在 content 中内联输出的 <think>...</think> 思考过程
        let cleaned = stripThinkTags(extractedContent).trimmingCharacters(in: .whitespacesAndNewlines)
        return ParsedCompletion(content: cleaned, reasoningFallback: extractedReasoning)
    }

    private static func stripThinkTags(_ text: String) -> String {
        let stripped = text.replacingOccurrences(
            of: #"(?s)<think>.*?</think>"#,
            with: "",
            options: .regularExpression
        )
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? text : trimmed
    }
}
