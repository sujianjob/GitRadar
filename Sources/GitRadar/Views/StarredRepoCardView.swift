import SwiftUI

struct StarredRepoCardView: View {
    let repo: StarredRepository
    let localRepo: GitRepository?
    let isSelected: Bool
    let isCloning: Bool
    @ObservedObject var store: RadarStore
    @State private var isHovered: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // MARK: 1. 顶部：头像 + 仓库名/Owner + 右上角 Star 刻度
            HStack(alignment: .center, spacing: 12) {
                ProjectAvatarView(
                    starredRepo: repo,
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

                // 右上角：状态点 + 等宽 Star 计数（去多余边框胶囊）
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 6, height: 6)

                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.statusDirty)

                        Text(repo.formattedStars)
                            .font(AppTheme.Typography.codeMedium)
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                    }
                }
                .fixedSize()
            }

            // MARK: 2. 语言、最新 Release、所属账号（去胶囊堆砌）
            HStack(spacing: 12) {
                if let lang = repo.language, !lang.isEmpty {
                    Text(lang)
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }

                if let tag = repo.latestReleaseTag, !tag.isEmpty {
                    Text(tag)
                        .font(AppTheme.Typography.codeMedium)
                        .foregroundStyle(AppTheme.statusSync)
                        .lineLimit(1)
                        .fixedSize()
                } else if repo.isArchived {
                    subtleBadge(text: "已归档", dotColor: AppTheme.statusDanger)
                } else if localRepo != nil {
                    subtleBadge(text: "已克隆", dotColor: AppTheme.statusClean)
                } else if repo.isRecentlyUpdated {
                    subtleBadge(text: "近期活跃", dotColor: AppTheme.statusSync)
                }

                if let firstTopic = repo.topics.first {
                    Text("#\(firstTopic)")
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if !repo.starredByAccounts.isEmpty {
                    let accountsLabel = repo.starredByAccounts.map { "@\($0)" }.joined(separator: " ")
                    Text(accountsLabel)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .fixedSize()
                }
            }

            // MARK: 3. 项目简介单行预览 + 最近更新时间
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
                    Text("暂无项目描述")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textMuted)
                }

                Spacer(minLength: 8)

                Text(repo.relativePushedTime)
                    .font(AppTheme.Typography.code)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textMuted)
                    .fixedSize()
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
                        store.cloneStarredRepository(repo)
                    }
                    .disabled(isCloning)

                    toolButton(title: "远程主页", icon: "safari") {
                        ExternalLauncher.openInBrowser(urlString: repo.htmlURL)
                    }

                    Spacer(minLength: 8)

                    Text(repo.htmlURL)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .help(repo.htmlURL)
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
            starredContextMenu
        }
    }

    private var statusDotColor: Color {
        if localRepo != nil {
            return AppTheme.statusClean
        }
        if repo.isArchived {
            return AppTheme.statusDanger
        }
        if repo.isRecentlyUpdated {
            return AppTheme.statusSync
        }
        if repo.isStale {
            return AppTheme.statusDirty
        }
        return AppTheme.statusNeutral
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
    private var starredContextMenu: some View {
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
                store.cloneStarredRepository(repo)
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

        Button {
            ExternalLauncher.copyToPasteboard(repo.sshURL)
            store.showBanner("已复制 SSH 地址：\(repo.sshURL)")
        } label: {
            Label("复制 SSH 仓库地址", systemImage: "key")
        }

        Divider()

        Button {
            Task { await store.hydrateStarredRepoDetailsIfNeeded(repo, force: true) }
        } label: {
            Label("刷新 Release 与 README 详情", systemImage: "arrow.clockwise")
        }
    }
}
