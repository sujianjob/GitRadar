import SwiftUI

struct RankedRepoDetailView: View {
    let repo: RankedRepository
    let localRepo: GitRepository?
    let starredAccounts: [String]
    @ObservedObject var store: RadarStore

    enum RankedInspectorTab: String, CaseIterable {
        case radar = "雷达评估"
        case release = "最新版本动态"
        case metadata = "仓库与克隆"
    }

    @State private var selectedTab: RankedInspectorTab = .radar

    var isCloning: Bool {
        store.cloningStarredIDs.contains(repo.id)
    }

    var isHydrating: Bool {
        store.hydratingRankedIDs.contains(repo.id)
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                // MARK: 1. 顶部榜单项目信息与操作栏
                headerSection
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .frame(width: geo.size.width)
                    .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // MARK: 2. 上方 AI 项目摘要与中文优先 README 区域（占约 42% 高度）
                ReadmeOverviewSectionView(
                    repoKey: "remote:\(repo.fullName.lowercased())",
                    repoName: repo.name,
                    description: repo.description,
                    language: repo.language,
                    topics: repo.topics,
                    readmeFileName: localRepo?.readmeFileName ?? repo.readmeFileName,
                    readmeExcerpt: localRepo?.readmeExcerpt ?? repo.readmeExcerpt,
                    readmeFullText: localRepo?.readmeFullText ?? repo.readmeFullText,
                    readmeIsChinese: localRepo != nil ? localRepo?.readmeIsChinese : repo.readmeIsChinese,
                    isHydrating: isHydrating,
                    hideWhenEmpty: false,
                    store: store
                )
                .frame(width: geo.size.width, height: max(220, geo.size.height * 0.42))
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // MARK: 3. 下方标签页切换器（编辑风底线 Tab）
                HStack(spacing: 20) {
                    rankedInspectorTabButton(
                        title: repo.radarEvaluation != nil ? "雷达评估 (\(repo.radarEvaluation!.totalScore)分)" : "雷达评估",
                        tab: .radar
                    )
                    rankedInspectorTabButton(
                        title: repo.latestReleaseTag != nil ? "Release (\(repo.latestReleaseTag!))" : "最新版本动态",
                        tab: .release
                    )
                    rankedInspectorTabButton(
                        title: localRepo != nil ? "本地已克隆" : "仓库与克隆",
                        tab: .metadata
                    )
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .frame(width: geo.size.width)
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // MARK: 4. 下方详情内容区
                Group {
                    switch selectedTab {
                    case .radar:
                        radarEvaluationTab
                    case .release:
                        releaseDetailTab
                    case .metadata:
                        metadataAndCloneTab
                    }
                }
                .frame(width: geo.size.width)
                .frame(maxHeight: .infinity)
                .background(AppTheme.cardBackground)
            }
            .background(AppTheme.cardBackground)
        }
        .task(id: repo.id) {
            await store.hydrateRankedRepoDetailsIfNeeded(repo)
        }
    }

    private func rankedInspectorTabButton(title: String, tab: RankedInspectorTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(AppTheme.quickMotion) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                Rectangle()
                    .fill(isSelected ? AppTheme.textPrimary : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
    }

    // MARK: - 1. 顶部栏
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                ProjectAvatarView(
                    rankedRepo: repo,
                    localIconPath: localRepo?.projectIconPath,
                    size: 38
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text("NO.\(repo.rank)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.statusDirty)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(AppTheme.statusDirty.opacity(0.14))
                            )

                        Text(repo.name)
                            .font(.system(size: 15, weight: .bold))
                            .lineLimit(1)
                            .truncationMode(.tail)

                        if isCloning || isHydrating {
                            ProgressView()
                                .controlSize(.mini)
                        }
                    }

                    HStack(spacing: 4) {
                        Text(repo.fullName)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        Button {
                            ExternalLauncher.copyToPasteboard(repo.htmlURL)
                            store.showBanner("已复制地址：\(repo.htmlURL)")
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("复制 GitHub 链接")
                    }
                }

                Spacer(minLength: 6)

                // 右上角主操作
                HStack(spacing: 5) {
                    if let local = localRepo {
                        compactActionButton(
                            title: "已克隆",
                            icon: "checkmark.circle.fill",
                            highlightColor: AppTheme.statusClean
                        ) {
                            store.selectedFilter = .all
                            store.selectedRepoID = local.id
                        }
                    } else {
                        compactActionButton(
                            title: isCloning ? "正在克隆..." : "一键 Clone",
                            icon: "arrow.down.circle.fill",
                            highlightColor: AppTheme.accent,
                            disabled: isCloning
                        ) {
                            store.cloneRankedRepository(repo)
                        }
                    }

                    compactActionButton(
                        title: "刷新",
                        icon: "arrow.clockwise",
                        disabled: isHydrating
                    ) {
                        Task { await store.hydrateRankedRepoDetailsIfNeeded(repo, force: true) }
                    }
                }
            }

            // 第二行：快捷跳转与榜单热度指标
            HStack(spacing: 6) {
                if let local = localRepo {
                    compactActionButton(title: "Finder", icon: "folder") {
                        ExternalLauncher.openInFinder(path: local.path)
                    }

                    if let editor = store.preferredEditor {
                        compactActionButton(title: editor.name, icon: editor.sfSymbol) {
                            ExternalLauncher.openRepository(path: local.path, with: editor)
                        }
                    }
                }

                compactActionButton(title: "GitHub 主页", icon: "safari") {
                    ExternalLauncher.openInBrowser(urlString: repo.htmlURL)
                }

                let isShortlisted = store.radarShortlistIDs.contains(repo.id)
                compactActionButton(
                    title: isShortlisted ? "待测中" : "加入待测",
                    icon: isShortlisted ? "bookmark.fill" : "bookmark",
                    highlightColor: isShortlisted ? AppTheme.accent : nil
                ) {
                    store.toggleRadarShortlist(repo)
                }

                Spacer(minLength: 4)

                // 榜单飙升指标 + 总 Star / Fork
                HStack(spacing: 8) {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(AppTheme.statusDirty)
                        Text(repo.deltaBadgeText)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.statusDirty)
                    }

                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(AppTheme.statusDirty)
                        Text(repo.formattedStars)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    }
                }
            }
        }
    }

    // MARK: - 3. Tab 1: 最新 Release 动态
    private var releaseDetailTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let tag = repo.latestReleaseTag, !tag.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center, spacing: 8) {
                            HStack(spacing: 4) {
                                Image(systemName: "tag.fill")
                                    .font(.system(size: 10))
                                Text(tag)
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                            }
                            .foregroundStyle(AppTheme.statusSync)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(AppTheme.statusSync.opacity(0.12))
                            )

                            if let relName = repo.latestReleaseName, !relName.isEmpty, relName != tag {
                                Text(relName)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .lineLimit(1)
                            }

                            Spacer()

                            if let pubDate = repo.latestReleasePublishedAt {
                                Text(StarredRepository.formatRelativeDate(pubDate))
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if let relURL = repo.latestReleaseHTMLURL {
                            Button {
                                ExternalLauncher.openInBrowser(urlString: relURL)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.up.right.square")
                                        .font(.system(size: 10))
                                    Text("在 GitHub 查看完整 Release 页面")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundStyle(AppTheme.accent)
                            }
                            .buttonStyle(.plain)
                        }

                        Divider()

                        if let body = repo.latestReleaseBody, !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(ProjectMetadataInspector.cleanMarkdownForPreview(body))
                                .font(.system(size: 11.5))
                                .foregroundStyle(Color.primary.opacity(0.86))
                                .lineSpacing(3.5)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text("该版本未填写详细 Release Notes。")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(AppTheme.cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                    )
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.circle")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.statusDirty)
                            Text("榜单指标：\(repo.deltaBadgeText)")
                                .font(.system(size: 12, weight: .semibold))
                        }

                        Text("该项目暂未发布正式 GitHub Release（或正在加载），可通过主分支 `\(repo.defaultBranch)` 直接克隆体验。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineSpacing(3)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(AppTheme.cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                    )
                }

                // Topics 标签展示
                if !repo.topics.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("主题标签 (Topics)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(repo.topics, id: \.self) { topic in
                                Text("#\(topic)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(AppTheme.subtleSurface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(AppTheme.hairlineBorder, lineWidth: 0.8)
                                    )
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(AppTheme.cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                    )
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 20)
            .padding(.vertical, 12)
        }
    }

    // MARK: - 4. Tab 2: 仓库元数据与一键 Clone 配置
    private var metadataAndCloneTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // 本地状态卡片
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("本机克隆状态")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("修改默认目录...") {
                            store.openSettings(tab: .githubStars)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                    }

                    if let local = localRepo {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(AppTheme.statusClean)
                                .frame(width: 7, height: 7)
                            Text("已克隆在本机：\(local.displayPath)")
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .lineLimit(1)
                        }

                        HStack(spacing: 8) {
                            Button("在 Finder 中打开") {
                                ExternalLauncher.openInFinder(path: local.path)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button("在 VS Code 中打开") {
                                ExternalLauncher.openInVSCode(path: local.path)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button("在 Antigravity 中打开") {
                                ExternalLauncher.openInAntigravity(path: local.path)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.top, 2)
                    } else {
                        if let defaultDir = store.formattedDefaultCloneDirectory {
                            Text("默认保存目录：\(defaultDir)/\(repo.name)（点击「一键 Clone」将直接克隆，不弹窗）")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        } else {
                            Text("当前未设置默认 Clone 目录，点击「一键 Clone」时将弹窗供你选择文件夹。")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }

                        Button {
                            store.cloneRankedRepository(repo)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.down.circle.fill")
                                Text(isCloning ? "正在 Clone 到本地..." : "立即 Clone 到本地")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .controlSize(.small)
                        .disabled(isCloning)
                        .padding(.top, 2)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 榜单与远程信息
                VStack(alignment: .leading, spacing: 8) {
                    Text("榜单指标与仓库信息")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    infoRow(label: "当前榜单排名", value: "#\(repo.rank)")
                    infoRow(label: "热度指标", value: repo.deltaBadgeText)
                    infoRow(label: "总 Star / Fork", value: "★ \(repo.formattedStars) · ⑂ \(repo.formattedForks)")
                    if !starredAccounts.isEmpty {
                        infoRow(label: "已收藏账号", value: starredAccounts.map { "@\($0)" }.joined(separator: ", "))
                    }
                    infoRow(label: "HTTPS Clone", value: repo.cloneURL, copyable: true)
                    infoRow(label: "SSH Clone", value: repo.sshURL, copyable: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )
            }
            .padding(.leading, 16)
            .padding(.trailing, 20)
            .padding(.vertical, 12)
        }
    }

    // MARK: - 雷达评估 Tab（零 Token 本地 9 维证据模型 + 部署门槛 + 风险与实测建议）
    private var radarEvaluationTab: some View {
        let eval = repo.radarEvaluation ?? RepoScoringService.evaluate(repo: repo, tracks: store.radarTrackPresets)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 1. 部署门槛分级卡片
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("部署门槛：\(eval.deployTier.badgeText)")
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(eval.deployTier == .a ? AppTheme.statusClean : AppTheme.textPrimary)
                        Spacer()
                        Text("\(eval.totalScore) / 100")
                            .font(AppTheme.Typography.codeMedium)
                            .monospacedDigit()
                            .foregroundStyle(eval.totalScore >= 75 ? AppTheme.statusClean : AppTheme.accent)
                    }
                    Text(eval.deployReason)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.panelRadius, style: .continuous)
                        .fill(AppTheme.subtleSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.panelRadius, style: .continuous)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 2. 拦截 / 风险提示
                if !eval.penaltyReason.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(eval.isBlocked ? AppTheme.statusDanger : AppTheme.statusDirty)
                            .padding(.top, 2)
                        Text(eval.penaltyReason)
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(eval.isBlocked ? AppTheme.statusDanger : AppTheme.statusDirty)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                            .fill((eval.isBlocked ? AppTheme.statusDanger : AppTheme.statusDirty).opacity(0.08))
                    )
                }

                // 3. 多维本地证据评分条
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("本地证据评分拆解")
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("赛道：\(eval.primaryTrack)")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textMuted)
                    }

                    ForEach(eval.breakdown) { dim in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(dim.label)
                                    .font(AppTheme.Typography.label)
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Text("\(dim.score) / \(dim.maxScore)")
                                    .font(AppTheme.Typography.code)
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            GeometryReader { barGeo in
                                let ratio = dim.maxScore > 0 ? min(1.0, max(0.0, Double(dim.score) / Double(dim.maxScore))) : 0
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(AppTheme.elevatedSurface)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(AppTheme.accent)
                                        .frame(width: barGeo.size.width * ratio)
                                }
                            }
                            .frame(height: 5)

                            Text(dim.reason)
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.textMuted)
                                .lineLimit(2)
                        }
                    }
                }

                // 4. 协议边界与脱敏实测建议
                VStack(alignment: .leading, spacing: 8) {
                    Text("协议边界与实测建议")
                        .font(AppTheme.Typography.sectionTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    if !eval.caveats.isEmpty {
                        Text("边界：\(eval.caveats)")
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineSpacing(3)
                    }

                    Text("实测建议：\(eval.testHint)")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineSpacing(3)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.panelRadius, style: .continuous)
                        .fill(AppTheme.subtleSurface)
                )
            }
            .padding(16)
        }
    }

    private func infoRow(label: String, value: String, copyable: Bool = false) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 86, alignment: .leading)

            Text(value)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            if copyable {
                Button {
                    ExternalLauncher.copyToPasteboard(value)
                    store.showBanner("已复制：\(value)")
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func compactActionButton(
        title: String,
        icon: String,
        highlightColor: Color? = nil,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(highlightColor != nil ? Color.white : AppTheme.textSecondary)
                Text(title)
                    .font(AppTheme.Typography.label)
                    .foregroundStyle(highlightColor != nil ? Color.white : AppTheme.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                    .fill(highlightColor ?? AppTheme.subtleSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                    .stroke(highlightColor != nil ? Color.clear : AppTheme.hairlineBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .fixedSize()
    }
}
