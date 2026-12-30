import SwiftUI

struct RepoCardView: View {
    let repo: GitRepository
    let isSelected: Bool
    let isBusy: Bool
    @ObservedObject var store: RadarStore
    @State private var isHovered: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // MARK: 1. 顶部：项目图标 + 仓库名称 + 静默状态点
            HStack(alignment: .center, spacing: 12) {
                ProjectAvatarView(repo: repo, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(repo.name)
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        if repo.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.statusDirty)
                        }

                        if isBusy {
                            ProgressView()
                                .controlSize(.mini)
                        }
                    }

                    Text(repo.displayPath)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                // 签名细节：6px 实心状态点 + 语义色短标签（去胶囊框）
                HStack(spacing: 4) {
                    Circle()
                        .fill(repo.healthState.color)
                        .frame(width: 6, height: 6)
                    Text(repo.healthState.rawValue)
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(repo.isDirty || repo.conflictCount > 0 ? repo.healthState.color : AppTheme.textSecondary)
                        .lineLimit(1)
                }
                .fixedSize()
            }

            // MARK: 2. 签名刻度行：等宽分支 + 同步计数 + 工作区改动（去多余胶囊堆砌）
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.branch")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textMuted)
                    Text(repo.currentBranch)
                        .font(AppTheme.Typography.codeMedium)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: AppTheme.tagRadius, style: .continuous)
                        .fill(AppTheme.subtleSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.tagRadius, style: .continuous)
                        .stroke(AppTheme.subtleBorder, lineWidth: 1)
                )

                if repo.aheadCount > 0 || repo.behindCount > 0 {
                    HStack(spacing: 4) {
                        if repo.aheadCount > 0 {
                            Text("↑\(repo.aheadCount)")
                                .foregroundStyle(AppTheme.statusSync)
                        }
                        if repo.behindCount > 0 {
                            Text("↓\(repo.behindCount)")
                                .foregroundStyle(AppTheme.statusSync)
                        }
                    }
                    .font(AppTheme.Typography.codeMedium)
                    .monospacedDigit()
                    .fixedSize()
                }

                if repo.stagedCount > 0 {
                    subtleCountTag(text: "暂存 \(repo.stagedCount)", dotColor: AppTheme.statusClean)
                }
                if repo.modifiedCount > 0 {
                    subtleCountTag(text: "修改 \(repo.modifiedCount)", dotColor: AppTheme.statusDirty)
                }
                if repo.untrackedCount > 0 {
                    subtleCountTag(text: "未跟踪 \(repo.untrackedCount)", dotColor: AppTheme.statusNeutral)
                }

                Spacer(minLength: 4)

                Text(repo.primaryProvider.rawValue)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(1)
                    .fixedSize()
            }

            // MARK: 3. 项目简介单行预览 或 最后一次提交信息
            HStack(spacing: 8) {
                if let excerpt = repo.readmeExcerpt,
                   let firstMeaningfulLine = excerpt
                       .components(separatedBy: .newlines)
                       .map({ $0.trimmingCharacters(in: .whitespaces) })
                       .first(where: { !$0.isEmpty && $0.lowercased() != repo.name.lowercased() }) {
                    Text(firstMeaningfulLine)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                } else if let msg = repo.lastCommitMessage {
                    Text(msg)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                } else {
                    Text("暂无提交记录")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.textMuted)
                }

                Spacer(minLength: 8)

                if let rel = repo.lastCommitRelativeTime {
                    Text(rel)
                        .font(AppTheme.Typography.code)
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textMuted)
                        .fixedSize()
                }
            }

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            // MARK: 4. 底部工具栏
            HStack(alignment: .center, spacing: 8) {
                toolButton(title: "Finder", icon: "folder") {
                    ExternalLauncher.openInFinder(path: repo.path)
                }

                if let editor = store.preferredEditor {
                    toolButton(title: editor.name, icon: editor.sfSymbol) {
                        ExternalLauncher.openRepository(path: repo.path, with: editor)
                    }
                    .help("在 \(editor.name) 中打开")
                }

                if let terminal = store.preferredTerminal {
                    toolButton(title: terminal.name, icon: terminal.sfSymbol) {
                        ExternalLauncher.openRepository(path: repo.path, with: terminal)
                    }
                    .help("在 \(terminal.name) 中打开")
                }

                if let webURL = repo.primaryWebURL {
                    toolButton(title: "远程主页", icon: "safari") {
                        ExternalLauncher.openInBrowser(urlString: webURL)
                    }
                }

                Spacer(minLength: 8)

                if let fullRepoAddress = repo.primaryWebURL ?? repo.remotes.first?.fetchURL {
                    Text(fullRepoAddress)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .help(fullRepoAddress)
                } else {
                    Text(repo.path)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .help(repo.path)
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
            repoContextMenu
        }
    }

    private func subtleCountTag(text: String, dotColor: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 5, height: 5)
            Text(text)
                .font(AppTheme.Typography.caption)
                .monospacedDigit()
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
        .fixedSize(horizontal: true, vertical: true)
    }

    @ViewBuilder
    var repoContextMenu: some View {
        Button {
            store.toggleFavorite(for: repo.id)
        } label: {
            Label(repo.isFavorite ? "取消星标收藏" : "设为星标收藏", systemImage: repo.isFavorite ? "star.slash" : "star.fill")
        }

        Menu("归入虚拟分组") {
            ForEach(store.groups) { grp in
                let isIn = repo.groupIDs.contains(grp.id)
                Button {
                    store.toggleGroup(grp.id, for: repo.id)
                } label: {
                    Label(grp.name, systemImage: isIn ? "checkmark.circle.fill" : "circle")
                }
            }
        }

        Divider()

        if let editor = store.preferredEditor {
            Button {
                ExternalLauncher.openRepository(path: repo.path, with: editor)
            } label: {
                Label("在 \(editor.name) 中打开", systemImage: editor.sfSymbol)
            }
        }

        if let terminal = store.preferredTerminal {
            Button {
                ExternalLauncher.openRepository(path: repo.path, with: terminal)
            } label: {
                Label("在 \(terminal.name) 中打开", systemImage: terminal.sfSymbol)
            }
        }

        if !store.installedEditors.isEmpty {
            Menu("用其他编辑器打开") {
                ForEach(store.installedEditors) { app in
                    Button {
                        ExternalLauncher.openRepository(path: repo.path, with: app)
                    } label: {
                        Label(app.name, systemImage: app.sfSymbol)
                    }
                }
            }
        }

        if !store.installedTerminals.isEmpty {
            Menu("用其他终端打开") {
                ForEach(store.installedTerminals) { app in
                    Button {
                        ExternalLauncher.openRepository(path: repo.path, with: app)
                    } label: {
                        Label(app.name, systemImage: app.sfSymbol)
                    }
                }
            }
        }

        Button {
            ExternalLauncher.openInFinder(path: repo.path)
        } label: {
            Label("在 Finder 中显示", systemImage: "folder")
        }

        if let webURL = repo.primaryWebURL {
            Button {
                ExternalLauncher.openInBrowser(urlString: webURL)
            } label: {
                Label("打开远程主页 (\(repo.primaryProvider.rawValue))", systemImage: "safari")
            }
        }

        Divider()

        Button {
            Task { await store.refreshRepository(id: repo.id) }
        } label: {
            Label("刷新本地状态", systemImage: "arrow.clockwise")
        }

        Divider()

        Button {
            ExternalLauncher.copyToPasteboard(repo.path)
            store.showBanner("已复制本地路径：\(repo.path)")
        } label: {
            Label("复制本地目录路径", systemImage: "doc.on.doc")
        }

        if let remoteURL = repo.remotes.first?.fetchURL {
            Button {
                ExternalLauncher.copyToPasteboard(remoteURL)
                store.showBanner("已复制 Remote URL：\(remoteURL)")
            } label: {
                Label("复制 Remote URL", systemImage: "link")
            }
        }

        Divider()

        Menu("过滤与屏蔽（不显示）") {
            Button {
                store.hideRepository(repo)
            } label: {
                Label("隐藏此仓库 (\(repo.name))", systemImage: "eye.slash")
            }

            if let org = repo.primaryOrganization, !org.isEmpty {
                Button {
                    store.hideRemoteOrganization(host: repo.primaryHost, org: org)
                } label: {
                    Label("屏蔽组织「\(org)」下所有仓库", systemImage: "person.2.slash")
                }
            }

            if let host = repo.primaryHost, !host.isEmpty {
                Button {
                    store.hideRemoteHost(host)
                } label: {
                    Label("屏蔽域名「\(host)」下所有仓库", systemImage: "network.slash")
                }
            }

            Divider()

            Button {
                store.openSettings(tab: .filter)
            } label: {
                Label("打开域名与过滤管理面板...", systemImage: "line.3.horizontal.decrease.circle")
            }
        }
    }
}
