import SwiftUI

struct StarredRepoDetailView: View {
    let repo: StarredRepository
    let localRepo: GitRepository?
    @ObservedObject var store: RadarStore

    enum StarInspectorTab: String, CaseIterable {
        case release = "最新版本动态"
        case metadata = "仓库与克隆"
    }

    @State private var selectedTab: StarInspectorTab = .release

    var isCloning: Bool {
        store.cloningStarredIDs.contains(repo.id)
    }

    var isHydrating: Bool {
        store.hydratingStarredIDs.contains(repo.id)
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                // MARK: 1. 顶部仓库信息与一键 Clone / 打开操作栏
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
                    starInspectorTabButton(
                        title: repo.latestReleaseTag != nil ? "Release (\(repo.latestReleaseTag!))" : "最新版本动态",
                        tab: .release
                    )
                    starInspectorTabButton(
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
            await store.hydrateStarredRepoDetailsIfNeeded(repo)
        }
    }

    private func starInspectorTabButton(title: String, tab: StarInspectorTab) -> some View {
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
                    starredRepo: repo,
                    localIconPath: localRepo?.projectIconPath,
                    size: 38
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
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

                // 右上角主操作：已克隆则显示「Finder + IDE」，未克隆显示「一键 Clone」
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
                            store.cloneStarredRepository(repo)
                        }
                    }

                    compactActionButton(
                        title: "刷新",
                        icon: "arrow.clockwise",
                        disabled: isHydrating
                    ) {
                        Task { await store.hydrateStarredRepoDetailsIfNeeded(repo, force: true) }
                    }
                }
            }

            // 第二行：快捷跳转与指标胶囊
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

                Spacer(minLength: 4)

                // Star / Fork 指标
                HStack(spacing: 8) {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(AppTheme.statusDirty)
                        Text(repo.formattedStars)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    }

                    HStack(spacing: 3) {
                        Image(systemName: "tuningfork")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                        Text(repo.formattedForks)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.secondary)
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
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Text("最近代码推送：\(repo.relativePushedTime)")
                                .font(.system(size: 12, weight: .semibold))
                        }

                        Text("该项目暂未发布正式 GitHub Release（仅通过主分支 `\(repo.defaultBranch)` 持续提交迭代）。")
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
                            store.cloneStarredRepository(repo)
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

                // 远程信息与所属账号
                VStack(alignment: .leading, spacing: 8) {
                    Text("远程信息与来源账号")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)

                    infoRow(label: "Star 来源账号", value: repo.starredByAccounts.map { "@\($0)" }.joined(separator: ", "))
                    if let starredTime = repo.relativeStarredTime {
                        infoRow(label: "Star 收藏时间", value: starredTime)
                    }
                    infoRow(label: "最近代码推送", value: repo.relativePushedTime)
                    infoRow(label: "默认分支", value: repo.defaultBranch)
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
