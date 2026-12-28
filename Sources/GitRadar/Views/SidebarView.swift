import SwiftUI

struct SidebarView: View {
    @ObservedObject var store: RadarStore
    @State private var newGroupName: String = ""
    @State private var newGroupIcon: String = "folder"
    @State private var newGroupColor: String = "blue"

    @State private var newAccountUsername: String = ""
    @State private var newAccountToken: String = ""
    @State private var newAccountNote: String = ""
    @State private var showAccountTokenPlaintext: Bool = false
    @State private var isTestingAccountToken: Bool = false
    @State private var accountTokenTestMessage: String? = nil
    @State private var accountTokenTestSuccess: Bool = false

    private let availableIcons = [
        "folder", "bookmark", "briefcase", "wrench.and.screwdriver",
        "globe", "cpu", "terminal", "cube.box", "bolt", "star"
    ]
    private let availableColors = ["blue", "purple", "orange", "green", "pink", "teal", "indigo", "red"]

    var body: some View {
        List {
            // MARK: 1. 仓库视图
            Section {
                sidebarRow(
                    filter: .all,
                    title: "全部仓库",
                    icon: "square.stack.3d.up",
                    dotColor: nil,
                    count: store.visibleRepositories.count
                )
                sidebarRow(
                    filter: .dirty,
                    title: "未提交改动",
                    icon: "pencil.line",
                    dotColor: store.dirtyReposCount > 0 ? AppTheme.statusDirty : nil,
                    count: store.dirtyReposCount
                )
                sidebarRow(
                    filter: .unpushed,
                    title: "待推送提交",
                    icon: "arrow.up.right",
                    dotColor: store.unpushedReposCount > 0 ? AppTheme.statusSync : nil,
                    count: store.unpushedReposCount
                )
                sidebarRow(
                    filter: .needsPull,
                    title: "待拉取更新",
                    icon: "arrow.down.left",
                    dotColor: store.behindReposCount > 0 ? AppTheme.statusSync : nil,
                    count: store.behindReposCount
                )
                sidebarRow(
                    filter: .favorites,
                    title: "星标常用",
                    icon: "star",
                    dotColor: nil,
                    count: store.favoriteReposCount
                )
            } header: {
                Text("仓库视图")
                    .font(AppTheme.Typography.label)
                    .foregroundStyle(AppTheme.textMuted)
            }

            // MARK: 2. 远程 Star 仓库
            Section {
                sidebarRow(
                    filter: .starredAll,
                    title: "全部远程 Star",
                    icon: "star.circle",
                    dotColor: nil,
                    count: store.starredAllCount
                )
                sidebarRow(
                    filter: .starredRecentUpdated,
                    title: "近期版本更新",
                    icon: "clock",
                    dotColor: store.starredRecentUpdatedCount > 0 ? AppTheme.statusSync : nil,
                    count: store.starredRecentUpdatedCount
                )
                sidebarRow(
                    filter: .starredCloned,
                    title: "本机已克隆",
                    icon: "checkmark.circle",
                    dotColor: store.starredClonedCount > 0 ? AppTheme.statusClean : nil,
                    count: store.starredClonedCount
                )

                ForEach(store.githubStarAccounts) { account in
                    sidebarRow(
                        filter: .starredAccount(account.username),
                        title: "@\(account.username)",
                        icon: "person",
                        dotColor: account.lastSyncError != nil ? AppTheme.statusDanger : nil,
                        count: store.countForStarredAccount(account.username),
                        isMonospacedTitle: true
                    )
                    .help(account.note.isEmpty ? "@\(account.username)" : "@\(account.username) · \(account.note)")
                    .contextMenu {
                        Button {
                            store.beginEditingGitHubAccount(account)
                        } label: {
                            Label("编辑账号 (@\(account.username))...", systemImage: "pencil")
                        }
                        Button {
                            Task { await store.syncGitHubStars(for: account) }
                        } label: {
                            Label("同步 @\(account.username) 的 Star", systemImage: "arrow.clockwise")
                        }
                        Button {
                            ExternalLauncher.openInBrowser(urlString: "https://github.com/\(account.username)?tab=stars")
                        } label: {
                            Label("打开 GitHub Star 页面", systemImage: "safari")
                        }
                        Button {
                            store.openSettings(tab: .githubStars)
                        } label: {
                            Label("管理账号与默认 Clone 目录...", systemImage: "gearshape")
                        }
                        Divider()
                        Button(role: .destructive) {
                            store.removeGitHubAccount(account)
                        } label: {
                            Label("移除账号 @\(account.username)", systemImage: "trash")
                        }
                    }
                }
            } header: {
                HStack(spacing: 8) {
                    Text("远程 Star 仓库")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    if !store.githubStarAccounts.isEmpty {
                        Button {
                            Task { await store.syncAllGitHubStars() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isSyncingStars)
                        .help("同步全部账号的 GitHub Star")
                    }
                    Button {
                        store.beginAddGitHubAccount()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("添加 GitHub 账号")
                }
            }

            // MARK: 3. GitHub 排行榜
            Section {
                ForEach(GitHubRankingBoard.allCases) { board in
                    sidebarRow(
                        filter: .ranking(board),
                        title: board.title,
                        icon: board.sfSymbol,
                        dotColor: nil,
                        count: store.countForRankingBoard(board)
                    )
                    .help(board.subtitle)
                    .contextMenu {
                        Button {
                            store.selectedFilter = .ranking(board)
                            Task { await store.ensureRankingLoaded(board: board, force: true) }
                        } label: {
                            Label("立即刷新「\(board.title)」", systemImage: "arrow.clockwise")
                        }
                        Button {
                            ExternalLauncher.openInBrowser(urlString: "https://github.com/trending")
                        } label: {
                            Label("在浏览器打开 GitHub Trending", systemImage: "safari")
                        }
                    }
                }
            } header: {
                HStack(spacing: 8) {
                    Text("GitHub 排行榜")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    if store.selectedFilter.isRankingSection {
                        Button {
                            Task { await store.refreshCurrentRanking() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isFetchingRanking)
                        .help("刷新当前排行榜")
                    }
                }
            }

            // MARK: 4. Skill 管理（本地 / 远程 Skill）
            Section {
                sidebarRow(
                    filter: .localSkills,
                    title: "本地 Skill",
                    icon: "cube.box",
                    dotColor: nil,
                    count: store.localSkills.count
                )
                sidebarRow(
                    filter: .remoteSkills,
                    title: "远程 Skill",
                    icon: "icloud.and.arrow.down",
                    dotColor: nil,
                    count: store.remoteSkills.count
                )
            } header: {
                HStack(spacing: 8) {
                    Text("Skill 管理")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    if store.selectedFilter == .remoteSkills {
                        Button {
                            Task { await store.syncAllRemoteSkills() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isSyncingRemoteSkills)
                        .help("同步远程 Skill 源")
                    }
                    Button {
                        store.showImportCreateSkillSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("导入或新建 Skill")
                }
            }

            // MARK: 5. 扫描目录（单行等宽路径，按原型精简）
            Section {
                if store.watchedDirectories.isEmpty {
                    Button {
                        store.promptAddDirectory()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "folder.badge.plus")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.textMuted)
                                .frame(width: 16)
                            Text("添加本地目录...")
                                .font(AppTheme.Typography.body)
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(store.watchedDirectories) { dir in
                        sidebarRow(
                            filter: .rootDirectory(dir.path),
                            title: abbreviatedPath(dir.path),
                            icon: "folder",
                            dotColor: nil,
                            count: store.countForRootDirectory(dir.path),
                            isMonospacedTitle: true
                        )
                        .help(dir.path)
                        .contextMenu {
                            Button {
                                ExternalLauncher.openInFinder(path: dir.path)
                            } label: {
                                Label("在 Finder 中显示", systemImage: "folder")
                            }
                            Button {
                                Task { await store.scanAndRefreshAll() }
                            } label: {
                                Label("重新扫描此目录", systemImage: "arrow.clockwise")
                            }
                            Divider()
                            Button(role: .destructive) {
                                store.removeWatchedDirectory(dir)
                            } label: {
                                Label("移除扫描目录", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                HStack(spacing: 8) {
                    Text("扫描目录")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                    Button {
                        store.promptAddDirectory()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("添加扫描目录")
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(AppTheme.canvasBackground)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                if store.shouldShowUpdateBadge, let release = store.availableUpdateRelease {
                    Button {
                        store.showUpdateSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.accent)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("发现新版本 v\(release.version)")
                                    .font(AppTheme.Typography.label)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .lineLimit(1)
                                Text("点击查看更新日志并一键升级")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppTheme.accentSubtle)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(AppTheme.accent.opacity(0.28), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .background(AppTheme.canvasBackground)
                }

                HStack(spacing: 8) {
                    if store.isScanning {
                        ProgressView()
                            .controlSize(.mini)
                        Text("正在扫描仓库...")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textMuted)
                    } else {
                        Circle()
                            .fill(AppTheme.statusClean)
                            .frame(width: 6, height: 6)
                        if store.excludedRepositories.isEmpty {
                            Text("已同步 \(store.visibleRepositories.count) 个仓库")
                                .font(AppTheme.Typography.caption)
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.textMuted)
                        } else {
                            Text("显示 \(store.visibleRepositories.count) · 已过滤 \(store.excludedRepositories.count)")
                                .font(AppTheme.Typography.caption)
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                    Spacer()
                    Button {
                        store.showSettingsSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(4)
                            .contentShape(RoundedRectangle(cornerRadius: AppTheme.controlRadius))
                    }
                    .buttonStyle(.plain)
                    .help("偏好设置与执行日志")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(AppTheme.canvasBackground)
            }
        }
        .sheet(isPresented: $store.showNewGroupSheet) {
            newGroupSheet
        }
        .sheet(isPresented: $store.showAddGitHubAccountSheet) {
            addGitHubAccountSheet
        }
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = NSHomeDirectory()
        if path == home {
            return "~"
        }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    @ViewBuilder
    private func sidebarRow(
        filter: SidebarFilter,
        title: String,
        icon: String,
        dotColor: Color?,
        count: Int,
        isMonospacedTitle: Bool = false
    ) -> some View {
        SidebarItemButton(
            title: title,
            icon: icon,
            dotColor: dotColor,
            count: count,
            isSelected: store.selectedFilter == filter,
            isMonospacedTitle: isMonospacedTitle
        ) {
            store.selectedFilter = filter
        }
        .listRowInsets(EdgeInsets(top: 1, leading: 2, bottom: 1, trailing: 2))
        .listRowBackground(Color.clear)
    }

    private var newGroupSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新建分组")
                .font(.headline)

            TextField("分组名称", text: $newGroupName)
                .textFieldStyle(.roundedBorder)

            VStack(alignment: .leading, spacing: 6) {
                Text("图标")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach(availableIcons, id: \.self) { icon in
                        Button {
                            newGroupIcon = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 13))
                                .frame(width: 28, height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(newGroupIcon == icon ? AppTheme.elevatedSurface : Color.clear)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(newGroupIcon == icon ? AppTheme.selectedBorder : AppTheme.hairlineBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("标识色")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(availableColors, id: \.self) { colorHex in
                        let dummy = RepoGroup(name: "", icon: "", colorHex: colorHex)
                        Button {
                            newGroupColor = colorHex
                        } label: {
                            Circle()
                                .fill(dummy.color)
                                .frame(width: 18, height: 18)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: newGroupColor == colorHex ? 1.5 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") {
                    store.showNewGroupSheet = false
                }
                Button("创建") {
                    store.createGroup(name: newGroupName, icon: newGroupIcon, colorHex: newGroupColor)
                    newGroupName = ""
                    store.showNewGroupSheet = false
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 380)
        .background(AppTheme.cardBackground)
    }

    private var addGitHubAccountSheet: some View {
        let isEditing = store.editingGitHubAccount != nil
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: isEditing ? "pencil.circle.fill" : "star.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(AppTheme.accent)
                Text(isEditing ? "编辑 GitHub 账号 (@\(store.editingGitHubAccount?.username ?? ""))" : "添加 GitHub 账号同步 Star")
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("GitHub 用户名")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("例如：octocat", text: $newAccountUsername)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("备注说明（可选，支持配置多个账号区分用途）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("例如：个人主号 / 团队账号 / 大神关注", text: $newAccountNote)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Personal Access Token（可选，突破 60 次/小时限流）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        ExternalLauncher.openInBrowser(urlString: GitHubStarService.tokenCreationURL)
                    } label: {
                        HStack(spacing: 3) {
                            Text("获取 GitHub Token")
                            Image(systemName: "arrow.up.right.square")
                        }
                        .font(.caption)
                        .foregroundStyle(AppTheme.accent)
                    }
                    .buttonStyle(.plain)
                    .help("在浏览器打开 GitHub Token 创建页面（已预填只读权限）")
                }

                HStack(spacing: 8) {
                    ZStack(alignment: .trailing) {
                        Group {
                            if showAccountTokenPlaintext {
                                TextField("ghp_... 或 github_pat_...", text: $newAccountToken)
                            } else {
                                SecureField("ghp_... 或 github_pat_...", text: $newAccountToken)
                            }
                        }
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: newAccountToken) { _, _ in
                            accountTokenTestMessage = nil
                        }

                        Button {
                            showAccountTokenPlaintext.toggle()
                        } label: {
                            Image(systemName: showAccountTokenPlaintext ? "eye.slash" : "eye")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textMuted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 2)
                        .help(showAccountTokenPlaintext ? "隐藏 Token" : "查看明文 Token")
                    }

                    Button {
                        let tokenToTest = newAccountToken
                        isTestingAccountToken = true
                        accountTokenTestMessage = nil
                        Task {
                            let res = await GitHubStarService.verifyToken(tokenToTest)
                            isTestingAccountToken = false
                            accountTokenTestSuccess = res.isValid
                            accountTokenTestMessage = res.message
                            if res.isValid,
                               newAccountUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                               let login = res.authenticatedLogin {
                                newAccountUsername = login
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if isTestingAccountToken {
                                ProgressView()
                                    .controlSize(.mini)
                            }
                            Text(isTestingAccountToken ? "测试中..." : "测试 Token")
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(newAccountToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isTestingAccountToken)
                }

                if let testMsg = accountTokenTestMessage {
                    HStack(spacing: 5) {
                        Image(systemName: accountTokenTestSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 11))
                        Text(testMsg)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(2)
                    }
                    .foregroundStyle(accountTokenTestSuccess ? AppTheme.statusClean : AppTheme.statusDanger)
                    .padding(.top, 2)
                }
            }

            HStack {
                Button("打开更多设置...") {
                    store.editingGitHubAccount = nil
                    store.showAddGitHubAccountSheet = false
                    store.openSettings(tab: .githubStars)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(AppTheme.accent)

                Spacer()

                Button("取消") {
                    store.editingGitHubAccount = nil
                    store.showAddGitHubAccountSheet = false
                }
                Button(isEditing ? "保存修改并同步" : "添加并同步") {
                    let originalUser = store.editingGitHubAccount?.username
                    let user = newAccountUsername
                    let tok = newAccountToken
                    let note = newAccountNote
                    newAccountUsername = ""
                    newAccountToken = ""
                    newAccountNote = ""
                    store.editingGitHubAccount = nil
                    store.showAddGitHubAccountSheet = false
                    store.addOrUpdateGitHubAccount(
                        originalUsername: originalUser,
                        username: user,
                        token: tok,
                        note: note
                    )
                    let cleanedUser = user.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
                    if !cleanedUser.isEmpty {
                        store.selectedFilter = .starredAccount(cleanedUser)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(newAccountUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 440)
        .background(AppTheme.cardBackground)
        .onAppear {
            accountTokenTestMessage = nil
            isTestingAccountToken = false
            showAccountTokenPlaintext = false
            if let editing = store.editingGitHubAccount {
                newAccountUsername = editing.username
                newAccountNote = editing.note
                newAccountToken = editing.token
            } else {
                newAccountUsername = ""
                newAccountNote = ""
                newAccountToken = ""
            }
        }
    }
}

// MARK: - 独立侧边栏行组件（局部悬停态 + 全宽命中区域，避免父视图重绘吞掉点击）
private struct SidebarItemButton: View {
    let title: String
    let icon: String
    let dotColor: Color?
    let count: Int
    let isSelected: Bool
    let isMonospacedTitle: Bool
    let action: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                    .frame(width: 16)

                Text(title)
                    .font(isMonospacedTitle ? AppTheme.Typography.code : (isSelected ? AppTheme.Typography.bodyMedium : AppTheme.Typography.body))
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 4)

                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6, height: 6)
                }

                if count > 0 {
                    Text("\(count)")
                        .font(AppTheme.Typography.code)
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? AppTheme.textSecondary : AppTheme.textMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                    .fill(
                        isSelected
                            ? AppTheme.elevatedSurface
                            : (isHovered ? AppTheme.elevatedSurface.opacity(0.55) : Color.clear)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
