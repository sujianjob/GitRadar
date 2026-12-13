import SwiftUI

struct ReadmeOverviewSectionView: View {
    enum PanelTab: String, CaseIterable {
        case summary = "项目摘要"
        case readme = "README"
    }

    let repoKey: String
    let repoName: String
    let description: String?
    let language: String?
    let topics: [String]
    let readmeFileName: String?
    let readmeExcerpt: String?
    let readmeFullText: String?
    let readmeIsChinese: Bool?
    let isHydrating: Bool
    let hideWhenEmpty: Bool
    var docTabTitle: String = "README"
    @ObservedObject var store: RadarStore

    @State private var activeTab: PanelTab = .summary
    @State private var isReadmeExpanded: Bool = false
    @State private var showOriginalReadme: Bool = false

    private var effectiveReadmeFull: String? {
        guard let text = readmeFullText?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        return text
    }

    private var effectiveReadmeExcerpt: String? {
        if let excerpt = readmeExcerpt?.trimmingCharacters(in: .whitespacesAndNewlines), !excerpt.isEmpty {
            return excerpt
        }
        return effectiveReadmeFull
    }

    private var effectiveDescription: String? {
        guard let desc = description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty else {
            return nil
        }
        return desc
    }

    private var hasAnyContent: Bool {
        effectiveReadmeFull != nil || effectiveDescription != nil
    }

    /// 判断当前已读取到的 README 本身是否为原生中文
    private var isNativeChineseReadme: Bool {
        if let explicit = readmeIsChinese {
            return explicit
        }
        if let full = effectiveReadmeFull {
            return ProjectMetadataInspector.isPrimarilyChinese(full)
        }
        return false
    }

    /// 用于缓存校验的内容哈希（基于 README 全文 + description）
    private var contentHash: String {
        let seed = (effectiveReadmeFull ?? "") + "\n---\n" + (effectiveDescription ?? "")
        return ProjectMetadataInspector.contentHash(for: seed)
    }

    private var cachedSummary: String? {
        store.cachedSummary(for: repoKey)
    }

    private var cachedTranslation: String? {
        store.cachedTranslatedReadme(for: repoKey)
    }

    private var isGeneratingSummary: Bool {
        store.generatingSummaryKeys.contains(repoKey)
    }

    private var isTranslatingReadme: Bool {
        store.translatingReadmeKeys.contains(repoKey)
    }

    private var summaryError: String? {
        store.aiErrorMap["\(repoKey)::summary"]
    }

    private var translateError: String? {
        store.aiErrorMap["\(repoKey)::translate"]
    }

    private var summaryTriggerID: String {
        "\(repoKey)|\(contentHash)|\(isHydrating)|\(store.aiConfig.isConfigured)|\(store.aiConfig.trimmedModel)"
    }

    var body: some View {
        Group {
            if hideWhenEmpty && !hasAnyContent && !isHydrating {
                Color.clear
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    headerBar
                    Rectangle()
                        .fill(AppTheme.subtleBorder)
                        .frame(height: 1)
                    contentBody
                }
                .background(AppTheme.cardBackground)
            }
        }
        .onChange(of: repoKey) { _, _ in
            activeTab = .summary
            isReadmeExpanded = false
            showOriginalReadme = false
        }
        .task(id: summaryTriggerID) {
            guard cachedSummary == nil, !isHydrating, hasAnyContent, store.aiConfig.isConfigured else { return }
            // 若远程仓库尚未拉回 README，短暂等待父视图启动 hydrate，避免刚发起 AI 请求就被 README 到达取消
            if effectiveReadmeFull == nil {
                try? await Task.sleep(nanoseconds: 180_000_000)
                if Task.isCancelled || isHydrating { return }
            }
            await store.ensureProjectSummary(
                repoKey: repoKey,
                repoName: repoName,
                description: effectiveDescription,
                language: language,
                topics: topics,
                readmeText: effectiveReadmeFull,
                contentHash: contentHash
            )
        }
    }

    // MARK: - 顶部栏（编辑风纯文字底线 Tab，去除装饰性星星图标）
    private var headerBar: some View {
        HStack(spacing: 12) {
            // 左侧主模式切换：默认「项目摘要」
            HStack(spacing: 20) {
                ForEach(PanelTab.allCases, id: \.self) { tab in
                    let isSelected = activeTab == tab
                    Button {
                        withAnimation(AppTheme.quickMotion) {
                            activeTab = tab
                        }
                    } label: {
                        VStack(spacing: 8) {
                            Text(tab == .summary ? tab.rawValue : docTabTitle)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: true)

                            Rectangle()
                                .fill(isSelected ? AppTheme.textPrimary : Color.clear)
                                .frame(height: 2)
                        }
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                }
            }
            .fixedSize()
            .layoutPriority(2)

            // 状态/来源小标签
            statusBadge
                .padding(.bottom, 8)
                .layoutPriority(0)

            Spacer(minLength: 8)

            // 右侧操作按钮组
            trailingControls
                .padding(.bottom, 8)
                .fixedSize()
                .layoutPriority(2)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .background(AppTheme.cardBackground)
    }

    @ViewBuilder
    private var statusBadge: some View {
        if activeTab == .summary {
            if isGeneratingSummary {
                HStack(spacing: 4) {
                    ProgressView().controlSize(.mini)
                    Text("AI 生成中...")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            } else if let model = store.cachedAIModelName(for: repoKey),
                      cachedSummary != nil {
                Text(model)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(AppTheme.canvasBackground)
                    )
                    .help("生成模型：\(model)")
            }
        } else {
            if isTranslatingReadme {
                HStack(spacing: 4) {
                    ProgressView().controlSize(.mini)
                    Text("AI 翻译中...")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            } else if effectiveReadmeFull != nil {
                if isNativeChineseReadme {
                    let label = readmeFileName != nil ? "中文原版 · \(readmeFileName!)" : "中文原版"
                    badgePill(text: label, color: AppTheme.statusClean)
                } else if cachedTranslation != nil && !showOriginalReadme {
                    badgePill(text: "AI 中文翻译", color: AppTheme.accent)
                } else {
                    let label = readmeFileName != nil ? "原文 · \(readmeFileName!)" : "原文"
                    badgePill(text: label, color: .secondary)
                }
            }
        }
    }

    private func badgePill(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 3.5)
                    .fill(color.opacity(0.11))
            )
            .help(text)
    }

    @ViewBuilder
    private var trailingControls: some View {
        if activeTab == .summary {
            if store.aiConfig.isConfigured && hasAnyContent {
                Button {
                    Task {
                        await store.ensureProjectSummary(
                            repoKey: repoKey,
                            repoName: repoName,
                            description: effectiveDescription,
                            language: language,
                            topics: topics,
                            readmeText: effectiveReadmeFull,
                            contentHash: contentHash,
                            force: true
                        )
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 9.5))
                        Text("重新生成")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundStyle(AppTheme.accent)
                }
                .buttonStyle(.plain)
                .disabled(isGeneratingSummary)
                .help("重新调用 AI 生成项目摘要")
            } else if !store.aiConfig.isConfigured {
                Button("AI 设置") {
                    store.openSettings(tab: .ai)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(AppTheme.accent)
            }
        } else {
            HStack(spacing: 10) {
                if !isNativeChineseReadme, let full = effectiveReadmeFull {
                    if cachedTranslation != nil {
                        Button {
                            showOriginalReadme.toggle()
                        } label: {
                            Text(showOriginalReadme ? "看中文译文" : "看原文")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showOriginalReadme = false
                            Task {
                                await store.ensureReadmeTranslation(
                                    repoKey: repoKey,
                                    repoName: repoName,
                                    readmeText: full,
                                    contentHash: contentHash,
                                    force: true
                                )
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(isTranslatingReadme)
                        .help("重新使用 AI 翻译中文 README")
                    } else if store.aiConfig.isConfigured {
                        Button {
                            showOriginalReadme = false
                            Task {
                                await store.ensureReadmeTranslation(
                                    repoKey: repoKey,
                                    repoName: repoName,
                                    readmeText: full,
                                    contentHash: contentHash,
                                    force: true
                                )
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "character.book.closed")
                                    .font(.system(size: 11))
                                Text("翻译中文")
                                    .font(AppTheme.Typography.label)
                            }
                            .foregroundStyle(AppTheme.accent)
                        }
                        .buttonStyle(.plain)
                        .disabled(isTranslatingReadme)
                    } else {
                        Button("配置 AI 翻译") {
                            store.openSettings(tab: .ai)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                    }
                }

                if canToggleExpand {
                    Button {
                        withAnimation(AppTheme.quickMotion) {
                            isReadmeExpanded.toggle()
                        }
                    } label: {
                        Text(isReadmeExpanded ? "收起简介" : "展开全文")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var displayedReadmeFull: String? {
        if !isNativeChineseReadme && !showOriginalReadme, let translated = cachedTranslation {
            return translated
        }
        return effectiveReadmeFull
    }

    private var displayedReadmeExcerpt: String? {
        if !isNativeChineseReadme && !showOriginalReadme, let translated = cachedTranslation {
            return ProjectMetadataInspector.buildBriefIntro(from: translated)
        }
        return effectiveReadmeExcerpt
    }

    private var canToggleExpand: Bool {
        guard let full = displayedReadmeFull, let excerpt = displayedReadmeExcerpt else {
            return false
        }
        return full.count > excerpt.count
    }

    // MARK: - 主体内容区
    private var contentBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if activeTab == .summary {
                    summaryContent
                } else {
                    readmeContent
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Tab 1: AI 项目摘要
    @ViewBuilder
    private var summaryContent: some View {
        if let summary = cachedSummary {
            VStack(alignment: .leading, spacing: 8) {
                Text(summary)
                    .font(AppTheme.Typography.body)
                    .lineSpacing(6)
                    .foregroundStyle(AppTheme.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if isHydrating {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("正在获取仓库 README，完成后将自动生成 AI 项目摘要...")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 12)
        } else if isGeneratingSummary {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("AI 正在阅读并提炼项目摘要...")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                if let desc = effectiveDescription {
                    Text(desc)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(AppTheme.subtleSurface)
                        )
                }
            }
            .padding(.top, 6)
        } else if !store.aiConfig.isConfigured {
            VStack(alignment: .leading, spacing: 10) {
                if let desc = effectiveDescription {
                    Text(desc)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(AppTheme.subtleSurface)
                        )
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "cpu")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.accent)
                        Text("配置 AI 接口以生成项目摘要")
                            .font(AppTheme.Typography.bodyMedium)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    Text("支持 DeepSeek、OpenAI、通义千问、硅基流动及本地 Ollama 等 OpenAI 兼容接口，配置后自动总结项目核心价值并按需翻译英文 README。")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineSpacing(5)

                    HStack(spacing: 8) {
                        Button("前往 AI 助手设置...") {
                            store.openSettings(tab: .ai)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .controlSize(.small)

                        if effectiveReadmeFull != nil {
                            Button("直接查看 README") {
                                activeTab = .readme
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(AppTheme.subtleSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )
            }
        } else if let err = summaryError {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.statusDirty)
                        Text("AI 摘要重试后仍失败，已自动切换本地兜底摘要")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.statusDirty)
                        Spacer()
                        Button("重试 AI") {
                            Task {
                                await store.ensureProjectSummary(
                                    repoKey: repoKey,
                                    repoName: repoName,
                                    description: effectiveDescription,
                                    language: language,
                                    topics: topics,
                                    readmeText: effectiveReadmeFull,
                                    contentHash: contentHash,
                                    force: true
                                )
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .controlSize(.mini)

                        Button("AI 设置") {
                            store.openSettings(tab: .ai)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }

                    Text(err)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .textSelection(.enabled)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(AppTheme.statusDirty.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(AppTheme.statusDirty.opacity(0.25), lineWidth: 1)
                )

                let fallback = AIService.buildLocalFallbackSummary(
                    repoName: repoName,
                    description: effectiveDescription,
                    language: language,
                    topics: topics,
                    readmeText: effectiveReadmeFull
                )
                if !fallback.isEmpty {
                    Text(fallback)
                        .font(.system(size: 12))
                        .lineSpacing(4.5)
                        .foregroundStyle(Color.primary.opacity(0.88))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } else if !hasAnyContent {
            Text("暂无 README 或项目描述内容，无法生成摘要。")
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
                .padding(.top, 8)
        } else {
            HStack(spacing: 8) {
                Button("立即生成 AI 项目摘要") {
                    Task {
                        await store.ensureProjectSummary(
                            repoKey: repoKey,
                            repoName: repoName,
                            description: effectiveDescription,
                            language: language,
                            topics: topics,
                            readmeText: effectiveReadmeFull,
                            contentHash: contentHash,
                            force: true
                        )
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .controlSize(.small)
            }
            .padding(.top, 8)
        }
    }

    // MARK: - Tab 2: 中文优先 README
    @ViewBuilder
    private var readmeContent: some View {
        if let err = translateError, !isNativeChineseReadme, !showOriginalReadme, cachedTranslation == nil {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.statusDirty)
                Text("AI 中文翻译失败（已回退显示原文）：\(err)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
                if let full = effectiveReadmeFull {
                    Button("重试") {
                        Task {
                            await store.ensureReadmeTranslation(
                                repoKey: repoKey,
                                repoName: repoName,
                                readmeText: full,
                                contentHash: contentHash,
                                force: true
                            )
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(AppTheme.statusDirty.opacity(0.08))
            )
        }

        if let desc = effectiveDescription, activeTab == .readme {
            Text(desc)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.primary)
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(AppTheme.subtleSurface)
                )
        }

        if let content = isReadmeExpanded ? displayedReadmeFull : (displayedReadmeExcerpt ?? displayedReadmeFull),
           !content.isEmpty {
            Text(content)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.textPrimary)
                .lineSpacing(5.5)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if isHydrating {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("正在从 GitHub 加载 README 与最新 Release...")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 12)
        } else {
            Text("暂无更多 README 预览内容。")
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
                .padding(.top, 8)
        }
    }
}
