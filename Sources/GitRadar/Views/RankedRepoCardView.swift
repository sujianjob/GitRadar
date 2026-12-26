import SwiftUI

struct RankedRepoCardView: View {
    let repo: RankedRepository
    let localRepo: GitRepository?
    let starredAccounts: [String]
    let isSelected: Bool
    let isCloning: Bool
    @ObservedObject var store: RadarStore
    @State private var isHovered: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // MARK: 1. 顶部：排名角标 + 头像 + 仓库名/Owner + 右上角飙升热度与总 Star
            HStack(alignment: .center, spacing: 8) {
                rankBadge

                ProjectAvatarView(
                    rankedRepo: repo,
                    localIconPath: localRepo?.projectIconPath,
                    size: 36
                )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(repo.name)
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        if isCloning {
                            ProgressView()
                                .controlSize(.mini)
                        }
                    }

                    Text(repo.fullName)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                // 右上角：静默等宽热度增长 + 总 Star
                VStack(alignment: .trailing, spacing: 2) {
                    Text(repo.deltaBadgeText)
                        .font(AppTheme.Typography.codeMedium)
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.statusDirty)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Circle()
                            .fill(localRepo != nil ? AppTheme.statusClean : AppTheme.statusNeutral)
                            .frame(width: 6, height: 6)
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(AppTheme.statusDirty)
                        Text(repo.formattedStars)
                            .font(AppTheme.Typography.code)
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .fixedSize()
                }
            }

            // MARK: 2. 语言、部署门槛、评分、连榜与已克隆（克制排版）
            HStack(spacing: 10) {
                if let eval = repo.radarEvaluation {
                    Text(eval.deployTier.badgeText)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(eval.deployTier == .a ? AppTheme.statusClean : AppTheme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.tagRadius, style: .continuous)
                                .fill(AppTheme.subtleSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.tagRadius, style: .continuous)
                                .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                        )
                        .lineLimit(1)
                        .fixedSize()

                    Text("\(eval.totalScore)分")
                        .font(AppTheme.Typography.codeMedium)
                        .monospacedDigit()
                        .foregroundStyle(eval.totalScore >= 75 ? AppTheme.statusClean : AppTheme.textSecondary)
                        .fixedSize()
                }

                if let lang = repo.language, !lang.isEmpty {
                    Text(lang)
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }

                if let streak = repo.streakDays, streak > 1 {
                    Text("连榜\(streak)天")
                        .font(AppTheme.Typography.code)
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.statusDirty)
                        .fixedSize()
                }

                if let tag = repo.latestReleaseTag, !tag.isEmpty {
                    Text(tag)
                        .font(AppTheme.Typography.codeMedium)
                        .foregroundStyle(AppTheme.statusSync)
                        .lineLimit(1)
                        .fixedSize()
                }

                if localRepo != nil {
                    subtleBadge(text: "已克隆", dotColor: AppTheme.statusClean)
                }

                if store.radarShortlistIDs.contains(repo.id) {
                    subtleBadge(text: "待测", dotColor: AppTheme.accent)
                }

                if !starredAccounts.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(AppTheme.statusDirty)
                        Text("已收藏")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .fixedSize()
                    .help("已由账号 \(starredAccounts.map { "@\($0)" }.joined(separator: ", ")) 收藏")
                } else if let trackTitle = repo.radarTrackTitle, !trackTitle.isEmpty {
                    Text(trackTitle)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                } else if let firstTopic = repo.topics.first {
                    Text("#\(firstTopic)")
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if repo.forksCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "tuningfork")
                            .font(.system(size: 10))
                        Text(repo.formattedForks)
                            .font(AppTheme.Typography.code)
                            .monospacedDigit()
                    }
                    .foregroundStyle(AppTheme.textMuted)
                    .fixedSize()
                }
            }

            if repo.isSuspectedSpam == true, let reason = repo.spamReason {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.statusDanger)
                    Text("疑似刷星：\(reason)")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.statusDanger)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                        .fill(AppTheme.statusDanger.opacity(0.08))
                )
            }

            // MARK: 3. 项目简介单行预览
            HStack(spacing: 8) {
                if let desc = repo.description?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !desc.isEmpty {
                    Text(desc)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                } else if let excerpt = repo.readmeExcerpt?
                    .components(separatedBy: .newlines)
                    .map({ $0.trimmingCharacters(in: .whitespaces) })
                    .first(where: { !$0.isEmpty }) {
                    Text(excerpt)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                } else {
                    Text("点击查看项目 README")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textMuted)
                }

                Spacer(minLength: 4)
            }

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            // MARK: 4. 底部工具栏：未克隆显示「Clone」，已克隆显示「Finder / IDE」
            HStack(alignment: .center, spacing: 8) {
                if let local = localRepo {
                    toolButton(title: "Finder", icon: "folder") {
                        ExternalLauncher.openInFinder(path: local.path)
                    }

                    if let editor = store.preferredEditor {
                        toolButton(title: editor.name, icon: editor.sfSymbol) {
                            ExternalLauncher.openRepository(path: local.path, with: editor)
                        }
                    }

                    toolButton(title: "GitHub", icon: "safari") {
                        ExternalLauncher.openInBrowser(urlString: repo.htmlURL)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 4) {
                        Circle()
                            .fill(AppTheme.statusClean)
                            .frame(width: 6, height: 6)
                        Text(local.displayPath)
                            .font(AppTheme.Typography.code)
                            .foregroundStyle(AppTheme.textMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .help("本机路径：\(local.path)")
                } else {
                    toolButton(
                        title: isCloning ? "正在 Clone..." : "Clone",
                        icon: "arrow.down.circle",
                        highlight: AppTheme.accent
                    ) {
                        store.cloneRankedRepository(repo)
                    }
                    .disabled(isCloning)

                    toolButton(title: "远程主页", icon: "safari") {
                        ExternalLauncher.openInBrowser(urlString: repo.htmlURL)
                    }

                    Spacer(minLength: 8)

                    Text(repo.fullName)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .fill(isSelected ? AppTheme.accentSubtle : AppTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .stroke(
                    isSelected ? AppTheme.selectedBorder : (isHovered ? AppTheme.hoverBorder : AppTheme.hairlineBorder),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
        .shadow(
            color: isHovered ? AppTheme.cardHoverShadow : AppTheme.cardShadow,
            radius: isHovered ? 4 : 2,
            x: 0,
            y: isHovered ? 2 : 1
        )
        .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .onHover { hovering in
            withAnimation(AppTheme.quickMotion) {
                isHovered = hovering
            }
        }
        .contextMenu {
            rankedContextMenu
        }
    }

    // MARK: - 排名角标（Top 1-3 金银铜牌差异化）
    private var rankBadge: some View {
        let style = rankStyle(for: repo.rank)
        return Text("#\(repo.rank)")
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundStyle(style.fg)
            .frame(minWidth: 28, minHeight: 24)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(style.bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(style.border, lineWidth: 1)
            )
            .fixedSize()
    }

    private func rankStyle(for rank: Int) -> (fg: Color, bg: Color, border: Color) {
        switch rank {
        case 1:
            let gold = Color(red: 0.85, green: 0.58, blue: 0.12)
            return (gold, gold.opacity(0.15), gold.opacity(0.45))
        case 2:
            let silver = Color(red: 0.45, green: 0.52, blue: 0.62)
            return (silver, silver.opacity(0.15), silver.opacity(0.42))
        case 3:
            let bronze = Color(red: 0.72, green: 0.44, blue: 0.26)
            return (bronze, bronze.opacity(0.15), bronze.opacity(0.42))
        default:
            return (.secondary, AppTheme.subtleSurface, AppTheme.hairlineBorder)
        }
    }

    private func subtleBadge(text: String, dotColor: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 5, height: 5)
            Text(text)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(1)
        }
        .fixedSize()
    }

    private func toolButton(title: String, icon: String, highlight: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(highlight != nil ? Color.white : AppTheme.textSecondary)
                Text(title)
                    .font(AppTheme.Typography.label)
                    .foregroundStyle(highlight != nil ? Color.white : AppTheme.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                    .fill(highlight ?? AppTheme.subtleSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                    .stroke(highlight != nil ? Color.clear : AppTheme.hairlineBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    @ViewBuilder
    private var rankedContextMenu: some View {
        if let local = localRepo {
            Button {
                ExternalLauncher.openInVSCode(path: local.path)
            } label: {
                Label("在 VS Code 中打开", systemImage: "chevron.left.forwardslash.chevron.right")
            }

            Button {
                ExternalLauncher.openInAntigravity(path: local.path)
            } label: {
                Label("在 Antigravity IDE 中打开", systemImage: "terminal")
            }

            Button {
                ExternalLauncher.openInFinder(path: local.path)
            } label: {
                Label("在 Finder 中显示本地仓库", systemImage: "folder")
            }

            Button {
                store.selectedFilter = .all
                store.selectedRepoID = local.id
            } label: {
                Label("跳转到本地仓库视图", systemImage: "arrow.right.circle")
            }
        } else {
            Button {
                store.cloneRankedRepository(repo)
            } label: {
                if let defDir = store.formattedDefaultCloneDirectory {
                    Label("一键 Clone 到默认目录 (\(defDir))", systemImage: "arrow.down.circle")
                } else {
                    Label("Clone 到本地（选择目录...）", systemImage: "arrow.down.circle")
                }
            }
            .disabled(isCloning)
        }

        Divider()

        Button {
            ExternalLauncher.openInBrowser(urlString: repo.htmlURL)
        } label: {
            Label("在浏览器中打开 GitHub 主页", systemImage: "safari")
        }

        Button {
            ExternalLauncher.copyToPasteboard("git clone \(repo.cloneURL)")
            store.showBanner("已复制命令：git clone \(repo.cloneURL)")
        } label: {
            Label("复制 git clone 命令", systemImage: "terminal")
        }

        Button {
            ExternalLauncher.copyToPasteboard(repo.cloneURL)
            store.showBanner("已复制 HTTPS 地址：\(repo.cloneURL)")
        } label: {
            Label("复制 HTTPS 仓库地址", systemImage: "doc.on.doc")
        }

        Divider()

        Button {
            store.toggleRadarShortlist(repo)
        } label: {
            Label(
                store.radarShortlistIDs.contains(repo.id) ? "移出待测清单" : "加入待测清单",
                systemImage: store.radarShortlistIDs.contains(repo.id) ? "bookmark.slash" : "bookmark"
            )
        }

        Button(role: .destructive) {
            store.ignoreRankedRepository(repo)
        } label: {
            Label("忽略此项目（不再显示）", systemImage: "eye.slash")
        }

        Divider()

        Button {
            Task { await store.hydrateRankedRepoDetailsIfNeeded(repo, force: true) }
        } label: {
            Label("刷新 Release 与 README 详情", systemImage: "arrow.clockwise")
        }
    }
}
