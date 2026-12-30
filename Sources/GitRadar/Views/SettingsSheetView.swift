import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsSheetView: View {
    @ObservedObject var store: RadarStore
    @Environment(\.dismiss) private var dismiss

    @State private var newGroupName: String = ""
    @State private var newGroupIcon: String = "folder"
    @State private var newGroupColor: String = "blue"

    @State private var newStarUsername: String = ""
    @State private var newStarNote: String = ""
    @State private var newStarToken: String = ""
    @State private var showStarTokenPlaintext: Bool = false
    @State private var editingAccountOriginalUsername: String? = nil
    @State private var isTestingStarToken: Bool = false
    @State private var starTokenTestMessage: String? = nil
    @State private var starTokenTestSuccess: Bool = false

    @State private var isTestingAI: Bool = false
    @State private var newSkillSourceRepo: String = ""
    @State private var newSkillSourceNote: String = ""
    @State private var aiTestMessage: String? = nil
    @State private var aiTestSuccess: Bool = false
    @State private var availableAIModels: [String] = []
    @State private var isFetchingAIModels: Bool = false
    @State private var aiModelFetchMessage: String? = nil
    @State private var aiModelFetchSuccess: Bool = false
    @State private var autoFetchModelsTask: Task<Void, Never>? = nil

    private let availableIcons = [
        "folder", "bookmark", "briefcase", "wrench.and.screwdriver",
        "globe", "cpu", "terminal", "cube.box", "bolt", "star"
    ]
    private let availableColors = ["blue", "purple", "orange", "green", "pink", "teal", "indigo", "red"]

    var body: some View {
        HStack(spacing: 0) {
            // MARK: 1. 左侧 macOS 设置导航栏（彻底解决 9 个 Tab 顶部横向溢出拥挤问题）
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("偏好设置")
                        .font(AppTheme.Typography.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 14)

                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(SettingsTab.allCases) { tab in
                            SettingsNavItemButton(
                                title: tab.rawValue,
                                icon: tab.sfSymbol,
                                isSelected: store.selectedSettingsTab == tab
                            ) {
                                store.selectedSettingsTab = tab
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                }

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                HStack {
                    Text("GitRadar v\(appVersionString)")
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .frame(width: 176)
            .frame(maxHeight: .infinity)
            .background(AppTheme.canvasBackground)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(width: 1)

            // MARK: 2. 右侧主内容区（清晰标题头 + 充裕工作区）
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: store.selectedSettingsTab.sfSymbol)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(store.selectedSettingsTab.rawValue)
                        .font(AppTheme.Typography.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)

                    Spacer()

                    Button("完成") {
                        store.saveConfig()
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.secondaryInk)
                    .controlSize(.small)
                    .fixedSize()
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                Group {
                    switch store.selectedSettingsTab {
                    case .appearance:
                        appearanceTab
                    case .directories:
                        directoriesTab
                    case .githubStars:
                        githubStarsTab
                    case .skills:
                        skillSourcesTab
                    case .ai:
                        aiSettingsTab
                    case .filter:
                        FilterRulesContentView(store: store)
                    case .groups:
                        groupsTab
                    case .gitAndCache:
                        gitAndCacheTab
                    case .logs:
                        actionLogsTab
                    case .about:
                        aboutUsTab
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppTheme.canvasBackground)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 980, height: 600)
        .background(AppTheme.canvasBackground)
        .tint(store.accentTheme.accentColor)
        .preferredColorScheme(store.appearanceMode.preferredColorScheme)
    }

    // MARK: - Tab 0: 外观与样式设置
    private var appearanceTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1. 外观模式（跟随系统 / 浅色 / 深色）
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("外观模式")
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("控制主窗口、侧边栏与弹窗的明暗显示模式，选择后实时生效")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    HStack(spacing: 12) {
                        ForEach(AppAppearanceMode.allCases) { mode in
                            let isSelected = store.appearanceMode == mode
                            Button {
                                store.appearanceMode = mode
                                store.saveConfig()
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: mode.sfSymbol)
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(isSelected ? store.accentTheme.accentColor : AppTheme.textSecondary)
                                        Spacer()
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 14))
                                                .foregroundStyle(store.accentTheme.accentColor)
                                        }
                                    }
                                    Text(mode.rawValue)
                                        .font(AppTheme.Typography.bodyMedium)
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Text(mode.subtitle)
                                        .font(AppTheme.Typography.caption)
                                        .foregroundStyle(AppTheme.textMuted)
                                        .lineLimit(1)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? store.accentTheme.accentSubtleColor : AppTheme.subtleSurface)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(isSelected ? store.accentTheme.selectedBorderColor : AppTheme.subtleBorder, lineWidth: isSelected ? 1.5 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 2. 主题强调色
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("主题强调色")
                            .font(AppTheme.Typography.sectionTitle)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("应用于主操作按钮、选中卡片描边与关键交互焦点")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(AppAccentTheme.allCases) { theme in
                            let isSelected = store.accentTheme == theme
                            Button {
                                store.accentTheme = theme
                                store.saveConfig()
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(theme.previewSwatch)
                                        .frame(width: 24, height: 24)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white.opacity(0.4), lineWidth: 1)
                                        )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(theme.rawValue)
                                            .font(AppTheme.Typography.bodyMedium)
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Text(theme.subtitle)
                                            .font(AppTheme.Typography.caption)
                                            .foregroundStyle(AppTheme.textMuted)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 14))
                                            .foregroundStyle(theme.accentColor)
                                    }
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? theme.accentSubtleColor : AppTheme.subtleSurface)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(isSelected ? theme.selectedBorderColor : AppTheme.subtleBorder, lineWidth: isSelected ? 1.5 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 3. 看板默认展示形态
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("默认主看板布局")
                            .font(AppTheme.Typography.bodyMedium)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("设置仓库与 Star 列表默认展示为卡片网格或高密度表格")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Spacer()
                    Picker("", selection: $store.viewMode) {
                        ForEach(DashboardViewMode.allCases, id: \.self) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 140)
                    .onChange(of: store.viewMode) { _, _ in
                        store.saveConfig()
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )
            }
            .padding(20)
        }
    }

    // MARK: - Tab 1: 扫描目录管理
    private var directoriesTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 顶部工具条卡片
            HStack(spacing: 10) {
                Button {
                    store.promptAddDirectory()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 11.5))
                        Text("添加扫描目录")
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .controlSize(.small)
                .fixedSize()

                let availableCandidates = ["~/Projects", "~/Developer", "~/Code", "~/Desktop"].filter { candidate in
                    let expanded = (candidate as NSString).expandingTildeInPath
                    return FileManager.default.fileExists(atPath: expanded)
                        && !store.watchedDirectories.contains(where: { $0.path == expanded })
                }

                if !availableCandidates.isEmpty {
                    Divider()
                        .frame(height: 16)

                    HStack(spacing: 6) {
                        Text("快捷添加")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()

                        ForEach(availableCandidates, id: \.self) { candidate in
                            Button("+ \(candidate)") {
                                store.addQuickDirectory(candidate)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .fixedSize()
                        }
                    }
                }

                Spacer(minLength: 12)

                // 默认递归深度调节器（不折行）
                HStack(spacing: 8) {
                    Text("默认扫描深度")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()

                    Stepper(value: $store.defaultScanDepth, in: 1...8) {
                        Text("\(store.defaultScanDepth) 层")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .fixedSize()
                    .onChange(of: store.defaultScanDepth) { _, newValue in
                        for idx in store.watchedDirectories.indices {
                            store.watchedDirectories[idx].maxDepth = newValue
                        }
                        store.saveConfig()
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )

            // 扫描目录表格卡片
            VStack(alignment: .leading, spacing: 0) {
                // 表头
                HStack(spacing: 12) {
                    Text("目录名称")
                        .frame(width: 150, alignment: .leading)
                    Text("本地完整路径")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("扫描深度")
                        .frame(width: 72, alignment: .center)
                    Text("发现仓库")
                        .frame(width: 80, alignment: .trailing)
                    Text("操作")
                        .frame(width: 130, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(AppTheme.subtleSurface)

                Divider()

                if store.watchedDirectories.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 26))
                            .foregroundStyle(.tertiary)
                        Text("尚未添加本地扫描目录，请点击左上角「添加扫描目录」")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(store.watchedDirectories.enumerated()), id: \.element.id) { idx, dir in
                                HStack(spacing: 12) {
                                    HStack(spacing: 7) {
                                        Image(systemName: "folder.fill")
                                            .font(.system(size: 12))
                                            .foregroundStyle(AppTheme.accent)
                                        Text(dir.displayName)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .lineLimit(1)
                                    }
                                    .frame(width: 150, alignment: .leading)

                                    Text(dir.path)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .help(dir.path)

                                    Text("\(dir.maxDepth) 层")
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(AppTheme.subtleSurface)
                                        )
                                        .frame(width: 72, alignment: .center)

                                    Text("\(store.countForRootDirectory(dir.path)) 个")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(.primary)
                                        .frame(width: 80, alignment: .trailing)

                                    HStack(spacing: 6) {
                                        Button("Finder") {
                                            ExternalLauncher.openInFinder(path: dir.path)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .fixedSize()

                                        Button("移除") {
                                            store.removeWatchedDirectory(dir)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .fixedSize()
                                    }
                                    .frame(width: 130, alignment: .trailing)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)

                                if idx < store.watchedDirectories.count - 1 {
                                    Divider()
                                        .padding(.horizontal, 16)
                                        .opacity(0.5)
                                }
                            }
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(18)
    }

    // MARK: - Tab 1.5: 远程 Star 账号管理与默认 Clone 目录设置
    private var githubStarsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 0. 后台定时自动拉取设置卡片
            HStack(spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(store.starredAutoSyncInterval == .off ? AppTheme.textMuted : AppTheme.accent)

                VStack(alignment: .leading, spacing: 2) {
                    Text("全部远程 Star 后台定时拉取")
                        .font(.system(size: 12.5, weight: .semibold))
                    HStack(spacing: 8) {
                        if let last = store.latestStarredSyncAt {
                            Text("上次同步：\(StarredRepository.formatRelativeDate(last))")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        if let next = store.formattedNextStarredAutoSync {
                            Text("· 下次预计：\(next)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(AppTheme.accent)
                        } else if store.starredAutoSyncInterval == .off {
                            Text("已关闭，仅在点击「同步 Star」时拉取")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                Picker("", selection: Binding(
                    get: { store.starredAutoSyncInterval },
                    set: { store.setStarredAutoSyncInterval($0) }
                )) {
                    ForEach(StarredAutoSyncInterval.allCases) { interval in
                        Text(interval.displayName).tag(interval)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 165)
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

            // 1. 默认 Clone 目录设置卡片（设置后不弹窗，未设置则每次弹窗选择目录）
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "folder.badge.gearshape")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("远程 Star 默认 Clone 保存目录")
                                .font(.system(size: 12.5, weight: .semibold))
                            if store.defaultCloneDirectory != nil {
                                Text("已设置默认目录（直接 Clone 不弹窗）")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(AppTheme.statusClean)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(AppTheme.statusClean.opacity(0.12))
                                    )
                            } else {
                                Text("未设置（每次 Clone 时弹窗选择目录）")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(AppTheme.subtleSurface)
                                    )
                            }
                        }

                        if let dir = store.defaultCloneDirectory, !dir.isEmpty {
                            Text("当前默认路径：\(dir)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text("说明：若设置了默认目录，点击远程 Star 仓库的「一键 Clone」将直接克隆至该目录下；若留空则每次弹窗选目录。")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    if let dir = store.defaultCloneDirectory, !dir.isEmpty {
                        Button("Finder") {
                            ExternalLauncher.openInFinder(path: dir)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button("清除（恢复每次弹窗）") {
                            store.setDefaultCloneDirectory(nil)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Button("选择默认目录...") {
                        store.promptSelectDefaultCloneDirectory()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .controlSize(.small)
                }

                if !store.watchedDirectories.isEmpty {
                    HStack(spacing: 6) {
                        Text("快捷设为已监控根目录：")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                        ForEach(store.watchedDirectories) { dir in
                            let isCurrent = store.defaultCloneDirectory == dir.path
                            Button(isCurrent ? "✓ \(dir.displayName)" : dir.displayName) {
                                store.setDefaultCloneDirectory(dir.path)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .disabled(isCurrent)
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )

            // 2. 添加或编辑 GitHub 账号工具条（含 Token 测试与获取 Token 超链接）
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if let editingUser = editingAccountOriginalUsername {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(AppTheme.accent)
                            Text("正在编辑账号 @\(editingUser)（可直接修改用户名、备注或 Token）")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    } else {
                        HStack(spacing: 5) {
                            Image(systemName: "person.badge.key.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Text("添加或更新 GitHub 账号（公开 Star 免填 Token；填入 Token 可突破 60 次/小时 API 限流）")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button {
                        ExternalLauncher.openInBrowser(urlString: GitHubStarService.tokenCreationURL)
                    } label: {
                        HStack(spacing: 3) {
                            Text("获取 GitHub Token")
                            Image(systemName: "arrow.up.right.square")
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                    }
                    .buttonStyle(.plain)
                    .help("在浏览器打开 GitHub Personal Access Token 创建页面")

                    if editingAccountOriginalUsername != nil {
                        Divider().frame(height: 12)
                        Button("取消编辑") {
                            editingAccountOriginalUsername = nil
                            newStarUsername = ""
                            newStarNote = ""
                            newStarToken = ""
                            starTokenTestMessage = nil
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 8) {
                    TextField("GitHub 用户名（如 octocat）", text: $newStarUsername)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .frame(width: 170)

                    TextField("备注（可选，如 个人主号）", text: $newStarNote)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .frame(width: 145)

                    ZStack(alignment: .trailing) {
                        Group {
                            if showStarTokenPlaintext {
                                TextField("Token（ghp_... 或 github_pat_...）", text: $newStarToken)
                            } else {
                                SecureField("Token（ghp_... 或 github_pat_...）", text: $newStarToken)
                            }
                        }
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .frame(maxWidth: .infinity)
                        .onChange(of: newStarToken) { _, _ in
                            starTokenTestMessage = nil
                        }

                        Button {
                            showStarTokenPlaintext.toggle()
                        } label: {
                            Image(systemName: showStarTokenPlaintext ? "eye.slash" : "eye")
                                .font(.system(size: 11.5))
                                .foregroundStyle(AppTheme.textMuted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 2)
                        .help(showStarTokenPlaintext ? "隐藏 Token" : "查看明文 Token")
                    }

                    Button {
                        let tokenToTest = newStarToken
                        isTestingStarToken = true
                        starTokenTestMessage = nil
                        Task {
                            let res = await GitHubStarService.verifyToken(tokenToTest)
                            isTestingStarToken = false
                            starTokenTestSuccess = res.isValid
                            starTokenTestMessage = res.message
                            if res.isValid,
                               newStarUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                               let login = res.authenticatedLogin {
                                newStarUsername = login
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if isTestingStarToken {
                                ProgressView().controlSize(.mini)
                            }
                            Text(isTestingStarToken ? "测试中..." : "测试 Token")
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .fixedSize()
                    .disabled(newStarToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isTestingStarToken)
                    .help("验证输入的 GitHub Token 是否有效并查看剩余额度")

                    if editingAccountOriginalUsername != nil {
                        Button("取消") {
                            editingAccountOriginalUsername = nil
                            newStarUsername = ""
                            newStarNote = ""
                            newStarToken = ""
                            starTokenTestMessage = nil
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .fixedSize()
                    }

                    Button(editingAccountOriginalUsername != nil ? "保存修改并同步" : "+ 添加账号") {
                        store.addOrUpdateGitHubAccount(
                            originalUsername: editingAccountOriginalUsername,
                            username: newStarUsername,
                            token: newStarToken,
                            note: newStarNote
                        )
                        editingAccountOriginalUsername = nil
                        newStarUsername = ""
                        newStarNote = ""
                        newStarToken = ""
                        starTokenTestMessage = nil
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .controlSize(.small)
                    .fixedSize()
                    .disabled(newStarUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if !store.githubStarAccounts.isEmpty && editingAccountOriginalUsername == nil {
                        Button(store.isSyncingStars ? "同步中..." : "同步全部") {
                            Task { await store.syncAllGitHubStars() }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .fixedSize()
                        .disabled(store.isSyncingStars)
                    }
                }

                if let testMsg = starTokenTestMessage {
                    HStack(spacing: 5) {
                        Image(systemName: starTokenTestSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 11))
                        Text(testMsg)
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Button {
                            starTokenTestMessage = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .foregroundStyle(starTokenTestSuccess ? AppTheme.statusClean : AppTheme.statusDanger)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(editingAccountOriginalUsername != nil ? AppTheme.selectedBorder : AppTheme.hairlineBorder, lineWidth: editingAccountOriginalUsername != nil ? 1.2 : 1)
            )

            // 3. 多账号列表表格
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text("GitHub 账号")
                        .frame(width: 150, alignment: .leading)
                    Text("备注与认证方式")
                        .frame(width: 170, alignment: .leading)
                    Text("Star 仓库数")
                        .frame(width: 85, alignment: .trailing)
                    Text("最近同步状态")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("操作")
                        .frame(width: 215, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(AppTheme.subtleSurface)

                Divider()

                if store.githubStarAccounts.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "person.crop.circle.badge.plus")
                            .font(.system(size: 26))
                            .foregroundStyle(.tertiary)
                        Text("尚未添加任何 GitHub 账号，请在上方输入 GitHub 用户名后点击「+ 添加账号」")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(store.githubStarAccounts.enumerated()), id: \.element.id) { idx, acc in
                                let isSyncingThis = store.syncingAccountIDs.contains(acc.id)
                                let isEditingThis = editingAccountOriginalUsername?.caseInsensitiveCompare(acc.username) == .orderedSame
                                HStack(spacing: 12) {
                                    HStack(spacing: 7) {
                                        Image(systemName: "person.crop.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundStyle(AppTheme.accent)
                                        Text("@\(acc.username)")
                                            .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                            .lineLimit(1)
                                    }
                                    .frame(width: 150, alignment: .leading)

                                    HStack(spacing: 6) {
                                        Text(acc.token.isEmpty ? "公开免密" : "已配 Token")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(acc.token.isEmpty ? .secondary : AppTheme.statusClean)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(
                                                RoundedRectangle(cornerRadius: 4)
                                                    .fill(AppTheme.subtleSurface)
                                            )
                                        if !acc.note.isEmpty {
                                            Text(acc.note)
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    .frame(width: 170, alignment: .leading)

                                    Text("\(store.countForStarredAccount(acc.username)) 个")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .frame(width: 85, alignment: .trailing)

                                    Group {
                                        if isSyncingThis {
                                            HStack(spacing: 6) {
                                                ProgressView().controlSize(.mini)
                                                Text("正在拉取 Star...")
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(.secondary)
                                            }
                                        } else if let err = acc.lastSyncError, !err.isEmpty {
                                            HStack(spacing: 5) {
                                                Circle().fill(AppTheme.statusDanger).frame(width: 6, height: 6)
                                                Text(err)
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(AppTheme.statusDanger)
                                                    .lineLimit(1)
                                            }
                                        } else if let syncedAt = acc.lastSyncedAt {
                                            HStack(spacing: 5) {
                                                Circle().fill(AppTheme.statusClean).frame(width: 6, height: 6)
                                                Text("同步于 \(StarredRepository.formatRelativeDate(syncedAt))")
                                                    .font(.system(size: 11, design: .monospaced))
                                                    .foregroundStyle(.secondary)
                                            }
                                        } else {
                                            Text("尚未同步")
                                                .font(.system(size: 11))
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    HStack(spacing: 6) {
                                        Button("编辑") {
                                            editingAccountOriginalUsername = acc.username
                                            newStarUsername = acc.username
                                            newStarNote = acc.note
                                            newStarToken = acc.token
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("同步") {
                                            Task { await store.syncGitHubStars(for: acc) }
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .disabled(isSyncingThis)

                                        Button("主页") {
                                            ExternalLauncher.openInBrowser(urlString: "https://github.com/\(acc.username)?tab=stars")
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("移除") {
                                            if isEditingThis {
                                                editingAccountOriginalUsername = nil
                                                newStarUsername = ""
                                                newStarNote = ""
                                                newStarToken = ""
                                            }
                                            store.removeGitHubAccount(acc)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                    .frame(width: 215, alignment: .trailing)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(isEditingThis ? AppTheme.selectedBorder.opacity(0.08) : Color.clear)

                                if idx < store.githubStarAccounts.count - 1 {
                                    Divider()
                                        .padding(.horizontal, 16)
                                        .opacity(0.5)
                                }
                            }
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(18)
    }

    // MARK: - Tab 1.8: Skill 源与本机目录管理
    private var skillSourcesTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1. 本机 AI 工具 Skill 目录
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("本机 AI 工具 Skill 目录")
                                .font(AppTheme.Typography.sectionTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("自动扫描以下全局路径及各监控仓库下的 .claude/skills 与 .agents/skills")
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        if !store.disabledDefaultSkillDirectories.isEmpty {
                            Button("恢复默认") {
                                store.restoreDefaultSkillDirectories()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        Button("+ 自定义目录") {
                            store.promptAddCustomSkillDirectory()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    if !store.activeDefaultSkillDirectories.isEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                            ForEach(store.activeDefaultSkillDirectories) { dir in
                                let exists = FileManager.default.fileExists(atPath: dir.expandedPath)
                                let count = store.countLocalSkills(in: dir.expandedPath)
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(dir.toolName)
                                            .font(AppTheme.Typography.bodyMedium)
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(exists ? "已发现 \(count)" : "未创建")
                                            .font(AppTheme.Typography.code)
                                            .monospacedDigit()
                                            .foregroundStyle(exists ? AppTheme.statusClean : AppTheme.textMuted)
                                        Button {
                                            store.removeDefaultSkillDirectory(dir)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.system(size: 11))
                                                .foregroundStyle(AppTheme.textMuted)
                                        }
                                        .buttonStyle(.plain)
                                        .help("移除此扫描目录（不会删除磁盘文件）")
                                    }
                                    Text(dir.displayPath)
                                        .font(AppTheme.Typography.code)
                                        .foregroundStyle(AppTheme.textMuted)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(AppTheme.subtleSurface)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(AppTheme.subtleBorder, lineWidth: 1)
                                )
                            }
                        }
                    } else if store.customSkillDirectories.isEmpty {
                        Text("已移除全部默认目录，可点击右上角「恢复默认」或「+ 自定义目录」重新添加")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(.vertical, 8)
                    }

                    if !store.customSkillDirectories.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(store.customSkillDirectories, id: \.self) { path in
                                HStack {
                                    Image(systemName: "folder")
                                        .foregroundStyle(AppTheme.accent)
                                    Text(path)
                                        .font(AppTheme.Typography.code)
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Button("移除") {
                                        store.removeCustomSkillDirectory(path)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(AppTheme.subtleSurface)
                                )
                            }
                        }
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 2. 远程 Skill 源仓库
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("远程 Skill 源仓库")
                                .font(AppTheme.Typography.sectionTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("订阅 GitHub 上的 Skill 集合仓库，支持一键安装到本地 AI 工具目录")
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Button(store.isSyncingRemoteSkills ? "同步中..." : "同步全部") {
                            Task { await store.syncAllRemoteSkills() }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(store.isSyncingRemoteSkills)
                    }

                    HStack(spacing: 8) {
                        TextField("GitHub 仓库（如 owner/repo）", text: $newSkillSourceRepo)
                            .textFieldStyle(.roundedBorder)
                            .font(AppTheme.Typography.code)
                            .frame(width: 240)
                        TextField("备注（可选）", text: $newSkillSourceNote)
                            .textFieldStyle(.roundedBorder)
                            .font(AppTheme.Typography.body)
                        Button("+ 添加 Skill 源") {
                            store.addRemoteSkillSource(repoSlug: newSkillSourceRepo, note: newSkillSourceNote)
                            newSkillSourceRepo = ""
                            newSkillSourceNote = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .controlSize(.small)
                        .disabled(newSkillSourceRepo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    VStack(spacing: 0) {
                        ForEach(Array(store.skillSources.enumerated()), id: \.element.id) { idx, src in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(src.repoSlug)
                                        .font(AppTheme.Typography.codeMedium)
                                        .foregroundStyle(AppTheme.textPrimary)
                                    if !src.note.isEmpty {
                                        Text(src.note)
                                            .font(AppTheme.Typography.caption)
                                            .foregroundStyle(AppTheme.textMuted)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Text("\(src.skillCount) 个")
                                    .font(AppTheme.Typography.code)
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .frame(width: 60, alignment: .trailing)

                                Group {
                                    if let err = src.lastSyncError {
                                        Text(err)
                                            .font(AppTheme.Typography.caption)
                                            .foregroundStyle(AppTheme.statusDanger)
                                            .lineLimit(1)
                                    } else if let synced = src.lastSyncedAt {
                                        Text("同步于 \(StarredRepository.formatRelativeDate(synced))")
                                            .font(AppTheme.Typography.code)
                                            .foregroundStyle(AppTheme.statusClean)
                                    } else {
                                        Text("未同步")
                                            .font(AppTheme.Typography.caption)
                                            .foregroundStyle(AppTheme.textMuted)
                                    }
                                }
                                .frame(width: 150, alignment: .leading)

                                HStack(spacing: 6) {
                                    Button("同步") {
                                        Task { await store.syncRemoteSkillSource(src) }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .disabled(store.isSyncingRemoteSkills)

                                    Button("移除") {
                                        store.removeRemoteSkillSource(src)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                            .padding(.vertical, 10)

                            if idx < store.skillSources.count - 1 {
                                Rectangle()
                                    .fill(AppTheme.subtleBorder)
                                    .frame(height: 1)
                            }
                        }
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )
            }
            .padding(20)
        }
    }

    // MARK: - Tab 2: AI 助手设置（OpenAI 兼容接口）
    private var aiSettingsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 1. 总开关与功能说明卡片
                HStack(spacing: 12) {
                    Image(systemName: "cpu")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppTheme.accentSubtle)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("AI 项目摘要与 README 中文翻译")
                                .font(.system(size: 13, weight: .semibold))
                            Text(store.aiConfig.isConfigured ? "已就绪" : "待配置")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(store.aiConfig.isConfigured ? AppTheme.statusClean : AppTheme.statusDirty)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill((store.aiConfig.isConfigured ? AppTheme.statusClean : AppTheme.statusDirty).opacity(0.12))
                                )
                        }

                        Text("仅支持 OpenAI 兼容协议（/chat/completions）。选中仓库时自动生成中文摘要；查看非中文且无中文版 README 时按需翻译，结果自动缓存本地。")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("启用 AI", isOn: $store.aiConfig.isEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .onChange(of: store.aiConfig.isEnabled) { _, _ in
                            store.saveConfig()
                        }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 2. 接口配置卡片
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text("OpenAI 兼容接口配置")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("快捷预设：")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        ForEach(AIConfig.presets) { preset in
                            Button(preset.name) {
                                store.aiConfig.baseURL = preset.baseURL
                                store.aiConfig.model = preset.defaultModel
                                aiTestMessage = nil
                                availableAIModels = []
                                aiModelFetchMessage = nil
                                store.saveConfig()
                                scheduleFetchAIModels(debounced: false, autoSelectIfMismatch: true)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }

                    Divider()

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("API Base URL")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .trailing)

                            TextField("例如：https://api.deepseek.com/v1", text: $store.aiConfig.baseURL)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                                .onChange(of: store.aiConfig.baseURL) { _, _ in
                                    aiTestMessage = nil
                                    store.saveConfig()
                                    scheduleFetchAIModels(debounced: true, autoSelectIfMismatch: true)
                                }
                        }

                        GridRow {
                            Text("API Key")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .trailing)

                            SecureField(
                                store.aiConfig.isLocalEndpoint ? "本地接口可留空" : "输入 sk-... 密钥（仅保存在本机配置文件）",
                                text: $store.aiConfig.apiKey
                            )
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))
                            .onChange(of: store.aiConfig.apiKey) { _, _ in
                                aiTestMessage = nil
                                store.saveConfig()
                                scheduleFetchAIModels(debounced: true, autoSelectIfMismatch: true)
                            }
                        }

                        GridRow {
                            Text("模型名称 (Model)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 100, alignment: .trailing)

                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    TextField("自动获取或手动输入模型名称", text: $store.aiConfig.model)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(size: 12, design: .monospaced))
                                        .onChange(of: store.aiConfig.model) { _, _ in
                                            aiTestMessage = nil
                                            store.saveConfig()
                                        }

                                    if !availableAIModels.isEmpty {
                                        Menu {
                                            ForEach(availableAIModels, id: \.self) { modelID in
                                                Button {
                                                    store.aiConfig.model = modelID
                                                    aiTestMessage = nil
                                                    store.saveConfig()
                                                } label: {
                                                    HStack {
                                                        Text(modelID)
                                                        if modelID == store.aiConfig.trimmedModel {
                                                            Image(systemName: "checkmark")
                                                        }
                                                    }
                                                }
                                            }
                                        } label: {
                                            HStack(spacing: 4) {
                                                Text("选择模型 (\(availableAIModels.count))")
                                                    .font(.system(size: 11, weight: .medium))
                                                Image(systemName: "chevron.up.chevron.down")
                                                    .font(.system(size: 9))
                                            }
                                        }
                                        .menuStyle(.borderedButton)
                                        .controlSize(.small)
                                        .fixedSize()
                                    }

                                    Button {
                                        scheduleFetchAIModels(debounced: false, autoSelectIfMismatch: true)
                                    } label: {
                                        HStack(spacing: 4) {
                                            if isFetchingAIModels {
                                                ProgressView().controlSize(.mini)
                                            } else {
                                                Image(systemName: "arrow.clockwise")
                                                    .font(.system(size: 10.5))
                                            }
                                            Text(isFetchingAIModels ? "获取中..." : "获取模型")
                                                .font(.system(size: 11, weight: .medium))
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .fixedSize()
                                    .disabled(isFetchingAIModels || store.aiConfig.trimmedBaseURL.isEmpty || (!store.aiConfig.isLocalEndpoint && store.aiConfig.trimmedAPIKey.isEmpty))
                                    .help("从接口 /models 自动拉取可用模型列表")
                                }

                                if let hint = aiModelFetchMessage {
                                    Text(hint)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(aiModelFetchSuccess ? .secondary : AppTheme.statusDirty)
                                        .lineLimit(2)
                                }
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Spacer()
                        Button {
                            store.saveConfig()
                            let cfg = store.aiConfig
                            isTestingAI = true
                            aiTestMessage = nil
                            Task {
                                let res = await AIService.testConnection(config: cfg)
                                isTestingAI = false
                                aiTestSuccess = res.success
                                aiTestMessage = res.message
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if isTestingAI {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "bolt.horizontal.circle")
                                        .font(.system(size: 11.5))
                                }
                                Text(isTestingAI ? "正在测试连接..." : "测试连接")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .controlSize(.small)
                        .disabled(isTestingAI)
                    }

                    if let msg = aiTestMessage {
                        HStack(spacing: 6) {
                            Image(systemName: aiTestSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.system(size: 11.5))
                            Text(msg)
                                .font(.system(size: 11.5, weight: .medium))
                                .textSelection(.enabled)
                            Spacer()
                            Button {
                                aiTestMessage = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .foregroundStyle(aiTestSuccess ? AppTheme.statusClean : AppTheme.statusDanger)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill((aiTestSuccess ? AppTheme.statusClean : AppTheme.statusDanger).opacity(0.08))
                        )
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 3. 本地 AI 缓存管理卡片
                HStack(spacing: 12) {
                    Image(systemName: "internaldrive")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("本地 AI 摘要与翻译缓存")
                            .font(.system(size: 12, weight: .semibold))
                        let summaryCount = store.aiCacheMap.values.filter { $0.summary != nil }.count
                        let transCount = store.aiCacheMap.values.filter { $0.translatedReadme != nil }.count
                        Text("当前已缓存 \(summaryCount) 份项目摘要、\(transCount) 份中文 README 译文（README 内容不变时直接复用，不重复消耗 Token）。")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("清空 AI 缓存") {
                        store.clearAICache()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(store.aiCacheMap.isEmpty)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )
            }
            .padding(18)
        }
        .onAppear {
            if availableAIModels.isEmpty {
                scheduleFetchAIModels(debounced: false, autoSelectIfMismatch: store.aiConfig.trimmedModel.isEmpty)
            }
        }
        .onDisappear {
            autoFetchModelsTask?.cancel()
            autoFetchModelsTask = nil
        }
    }

    private func scheduleFetchAIModels(debounced: Bool, autoSelectIfMismatch: Bool) {
        autoFetchModelsTask?.cancel()
        let snapshot = store.aiConfig
        guard !snapshot.trimmedBaseURL.isEmpty,
              snapshot.isLocalEndpoint || !snapshot.trimmedAPIKey.isEmpty else {
            availableAIModels = []
            aiModelFetchMessage = nil
            return
        }

        autoFetchModelsTask = Task {
            if debounced {
                try? await Task.sleep(nanoseconds: 650_000_000)
                if Task.isCancelled { return }
            }

            let cfg = store.aiConfig
            guard !cfg.trimmedBaseURL.isEmpty,
                  cfg.isLocalEndpoint || !cfg.trimmedAPIKey.isEmpty else {
                return
            }

            isFetchingAIModels = true
            defer { isFetchingAIModels = false }

            do {
                let models = try await AIService.fetchAvailableModels(config: cfg)
                if Task.isCancelled { return }
                availableAIModels = models
                aiModelFetchSuccess = true

                let currentModel = store.aiConfig.trimmedModel
                if currentModel.isEmpty || (autoSelectIfMismatch && !models.contains(currentModel)) {
                    if let first = models.first {
                        store.aiConfig.model = first
                        store.saveConfig()
                        aiModelFetchMessage = "已自动获取 \(models.count) 个可用模型，已自动填入「\(first)」，可在右侧下拉切换"
                    }
                } else {
                    aiModelFetchMessage = "已自动获取 \(models.count) 个可用模型，可在右侧下拉切换"
                }
            } catch {
                if Task.isCancelled { return }
                availableAIModels = []
                aiModelFetchSuccess = false
                aiModelFetchMessage = "自动获取模型列表失败（可手动填写模型名称）：\(error.localizedDescription)"
            }
        }
    }

    // MARK: - Tab 3: 虚拟分组管理
    private var groupsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 顶部新建分组卡片
            HStack(spacing: 12) {
                TextField("输入新分组名称...", text: $newGroupName)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .frame(width: 190)

                Divider()
                    .frame(height: 16)

                HStack(spacing: 4) {
                    ForEach(availableIcons, id: \.self) { icon in
                        Button {
                            newGroupIcon = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 11))
                                .frame(width: 24, height: 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 5)
                                        .fill(newGroupIcon == icon ? AppTheme.elevatedSurface : Color.clear)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .stroke(newGroupIcon == icon ? AppTheme.selectedBorder : AppTheme.hairlineBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .fixedSize()

                Divider()
                    .frame(height: 16)

                HStack(spacing: 6) {
                    ForEach(availableColors, id: \.self) { colorHex in
                        let dummy = RepoGroup(name: "", icon: "", colorHex: colorHex)
                        Button {
                            newGroupColor = colorHex
                        } label: {
                            Circle()
                                .fill(dummy.color)
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: newGroupColor == colorHex ? 1.5 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .fixedSize()

                Spacer(minLength: 8)

                Button("+ 新建分组") {
                    store.createGroup(name: newGroupName, icon: newGroupIcon, colorHex: newGroupColor)
                    newGroupName = ""
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .controlSize(.small)
                .fixedSize()
                .disabled(newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )

            // 分组表格卡片
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text("分组名称")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("颜色标识")
                        .frame(width: 90, alignment: .center)
                    Text("关联仓库数")
                        .frame(width: 100, alignment: .trailing)
                    Text("操作")
                        .frame(width: 80, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(AppTheme.subtleSurface)

                Divider()

                if store.groups.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "folder.badge.gearshape")
                            .font(.system(size: 26))
                            .foregroundStyle(.tertiary)
                        Text("暂无自定义虚拟分组")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(store.groups.enumerated()), id: \.element.id) { idx, group in
                                HStack(spacing: 12) {
                                    HStack(spacing: 8) {
                                        Image(systemName: group.icon)
                                            .font(.system(size: 12))
                                            .foregroundStyle(group.color)
                                            .frame(width: 18)
                                        Text(group.name)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(group.color)
                                            .frame(width: 7, height: 7)
                                        Text(group.colorHex)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(width: 90, alignment: .center)

                                    Text("\(store.countForGroup(group.id)) 个")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .frame(width: 100, alignment: .trailing)

                                    HStack {
                                        Spacer()
                                        Button("删除") {
                                            store.deleteGroup(group)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .fixedSize()
                                    }
                                    .frame(width: 80, alignment: .trailing)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)

                                if idx < store.groups.count - 1 {
                                    Divider()
                                        .padding(.horizontal, 16)
                                        .opacity(0.5)
                                }
                            }
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(18)
    }

    // MARK: - Tab 4: Git 参数与缓存管理
    private var gitAndCacheTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text("设置项")
                        .frame(width: 170, alignment: .leading)
                    Text("当前策略与路径说明")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("配置操作")
                        .frame(width: 220, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(AppTheme.subtleSurface)

                Divider()

                ScrollView {
                    VStack(spacing: 0) {
                        settingCardRow(
                            icon: "arrow.down.to.line",
                            title: "Git Pull 拉取策略",
                            subtitle: store.pullUseRebase ? "git pull --rebase --autostash（推荐，保持线性历史）" : "git pull（默认合并模式）"
                        ) {
                            Toggle("使用 Rebase", isOn: $store.pullUseRebase)
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .fixedSize()
                                .onChange(of: store.pullUseRebase) { _, _ in store.saveConfig() }
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "arrow.triangle.2.circlepath",
                            title: "Git Fetch 清理引用",
                            subtitle: store.fetchUsePrune ? "git fetch --all --prune（自动清理远程已删除分支）" : "git fetch --all（保留全部远程引用）"
                        ) {
                            Toggle("启用 --prune", isOn: $store.fetchUsePrune)
                                .toggleStyle(.switch)
                                .controlSize(.small)
                                .fixedSize()
                                .onChange(of: store.fetchUsePrune) { _, _ in store.saveConfig() }
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "square.grid.2x2",
                            title: "默认主看板布局",
                            subtitle: "设置主窗口仓库列表默认展示为卡片网格或紧凑表格"
                        ) {
                            Picker("", selection: $store.viewMode) {
                                ForEach(DashboardViewMode.allCases, id: \.self) { m in
                                    Text(m.rawValue).tag(m)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 120)
                            .onChange(of: store.viewMode) { _, _ in store.saveConfig() }
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "arrow.up.arrow.down",
                            title: "默认排序规则",
                            subtitle: "当前按「\(store.sortOption.rawValue)」排序"
                        ) {
                            Picker("", selection: $store.sortOption) {
                                ForEach(RepoSortOption.allCases, id: \.self) { opt in
                                    Text(opt.rawValue).tag(opt)
                                }
                            }
                            .labelsHidden()
                            .controlSize(.small)
                            .frame(width: 150)
                            .onChange(of: store.sortOption) { _, _ in store.saveConfig() }
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "chevron.left.forwardslash.chevron.right",
                            title: "默认编辑器 / IDE",
                            subtitle: preferredAppSubtitle(
                                savedPath: store.preferredEditorPath,
                                resolvedApp: store.preferredEditor,
                                emptyMessage: "未检测到已安装的编辑器，请点击右侧选择自定义 .app"
                            )
                        ) {
                            HStack(spacing: 6) {
                                if !store.selectableEditors.isEmpty {
                                    Picker("", selection: preferredEditorSelectionBinding) {
                                        ForEach(store.selectableEditors) { app in
                                            Text(app.name).tag(app.bundlePath)
                                        }
                                    }
                                    .labelsHidden()
                                    .controlSize(.small)
                                    .frame(width: 146)
                                }

                                Button(store.selectableEditors.isEmpty ? "选择 .app..." : "选择...") {
                                    chooseCustomApp(for: .editor)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .fixedSize()
                                .help("选择自定义编辑器 .app 应用")
                            }
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "terminal",
                            title: "默认终端工具",
                            subtitle: preferredAppSubtitle(
                                savedPath: store.preferredTerminalPath,
                                resolvedApp: store.preferredTerminal,
                                emptyMessage: "未检测到已安装的终端工具，请点击右侧选择自定义 .app"
                            )
                        ) {
                            HStack(spacing: 6) {
                                if !store.selectableTerminals.isEmpty {
                                    Picker("", selection: preferredTerminalSelectionBinding) {
                                        ForEach(store.selectableTerminals) { app in
                                            Text(app.name).tag(app.bundlePath)
                                        }
                                    }
                                    .labelsHidden()
                                    .controlSize(.small)
                                    .frame(width: 146)
                                }

                                Button(store.selectableTerminals.isEmpty ? "选择 .app..." : "选择...") {
                                    chooseCustomApp(for: .terminal)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .fixedSize()
                                .help("选择自定义终端 .app 应用")
                            }
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "photo.stack",
                            title: "项目图标与头像缓存",
                            subtitle: ProjectMetadataInspector.avatarCacheDirectory.path
                        ) {
                            Button("清空缓存并重扫") {
                                store.clearAvatarCacheAndReload()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .fixedSize()
                        }

                        Divider().padding(.horizontal, 16).opacity(0.5)

                        settingCardRow(
                            icon: "doc.badge.gearshape",
                            title: "本地配置文件路径",
                            subtitle: store.configFileURL.path
                        ) {
                            Button("在 Finder 中打开") {
                                ExternalLauncher.openInFinder(path: store.configFileURL.deletingLastPathComponent().path)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .fixedSize()
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(18)
        .onAppear {
            store.refreshInstalledApps()
        }
    }

    private var preferredEditorSelectionBinding: Binding<String> {
        Binding(
            get: { store.preferredEditor?.bundlePath ?? "" },
            set: { newPath in
                guard !newPath.isEmpty else { return }
                store.preferredEditorPath = newPath
                store.saveConfig()
            }
        )
    }

    private var preferredTerminalSelectionBinding: Binding<String> {
        Binding(
            get: { store.preferredTerminal?.bundlePath ?? "" },
            set: { newPath in
                guard !newPath.isEmpty else { return }
                store.preferredTerminalPath = newPath
                store.saveConfig()
            }
        )
    }

    private func preferredAppSubtitle(
        savedPath: String?,
        resolvedApp: ExternalApp?,
        emptyMessage: String
    ) -> String {
        guard let app = resolvedApp else {
            return emptyMessage
        }
        if let saved = savedPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !saved.isEmpty {
            let normalizedSaved = (saved as NSString).expandingTildeInPath
            if normalizedSaved != app.bundlePath {
                return "原路径已失效，已回退至：\(app.bundlePath)"
            }
        }
        return app.bundlePath
    }

    private func chooseCustomApp(for category: ExternalApp.Category) {
        let panel = NSOpenPanel()
        panel.title = category == .editor ? "选择自定义编辑器 (.app)" : "选择自定义终端 (.app)"
        panel.message = category == .editor
            ? "选择一个 macOS .app 应用作为默认编辑器"
            : "选择一个 macOS .app 应用作为默认终端工具"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard ExternalLauncher.customApp(at: url.path, category: category) != nil else {
            store.showBanner("所选项目不是有效的 .app 应用包", isError: true)
            return
        }

        switch category {
        case .editor:
            store.preferredEditorPath = url.path
        case .terminal:
            store.preferredTerminalPath = url.path
        case .gitClient:
            return
        }
        store.saveConfig()
    }

    private func settingCardRow<Control: View>(
        icon: String,
        title: String,
        subtitle: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
            }
            .frame(width: 170, alignment: .leading)

            Text(subtitle)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(subtitle)

            HStack {
                Spacer()
                control()
            }
            .frame(width: 220, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    // MARK: - Tab 5: Git 执行日志
    private var actionLogsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("共记录 \(store.actionLogs.count) 条 Git 命令执行记录")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if !store.actionLogs.isEmpty {
                    Button("清空执行日志") {
                        store.clearActionLogs()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .fixedSize()
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text("状态")
                        .frame(width: 56, alignment: .leading)
                    Text("执行时间")
                        .frame(width: 82, alignment: .leading)
                    Text("仓库名称")
                        .frame(width: 130, alignment: .leading)
                    Text("Git 命令")
                        .frame(width: 190, alignment: .leading)
                    Text("输出摘要")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(AppTheme.subtleSurface)

                Divider()

                if store.actionLogs.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "terminal")
                            .font(.system(size: 26))
                            .foregroundStyle(.tertiary)
                        Text("暂无手动 Git 命令执行记录")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(store.actionLogs.enumerated()), id: \.element.id) { idx, log in
                                HStack(spacing: 12) {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(log.success ? AppTheme.statusClean : AppTheme.statusDanger)
                                            .frame(width: 6, height: 6)
                                        Text(log.success ? "成功" : "失败")
                                            .font(.system(size: 11, weight: .medium))
                                            .lineLimit(1)
                                    }
                                    .frame(width: 56, alignment: .leading)

                                    Text(log.timestamp.formatted(date: .omitted, time: .standard))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .frame(width: 82, alignment: .leading)

                                    Text(log.repoName)
                                        .font(.system(size: 12, weight: .medium))
                                        .lineLimit(1)
                                        .frame(width: 130, alignment: .leading)

                                    Text(log.command)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                        .frame(width: 190, alignment: .leading)
                                        .help(log.command)

                                    Text(log.output.isEmpty ? "—" : log.output.replacingOccurrences(of: "\n", with: " "))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .help(log.output)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .contextMenu {
                                    Button("复制完整输出") {
                                        ExternalLauncher.copyToPasteboard(log.output)
                                    }
                                }

                                if idx < store.actionLogs.count - 1 {
                                    Divider().padding(.horizontal, 16).opacity(0.5)
                                }
                            }
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(AppTheme.hairlineBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(18)
    }

    private var appVersionString: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.6.3"
    }

    // MARK: - Tab 6: 关于我们与版本信息
    private var aboutUsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 顶部品牌卡片
                HStack(spacing: 16) {
                    if let appIcon = NSApp.applicationIconImage {
                        Image(nsImage: appIcon)
                            .resizable()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("GitRadar")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("v\(appVersionString)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 4).fill(AppTheme.subtleSurface))
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(AppTheme.hairlineBorder, lineWidth: 1))
                        }

                        Text("macOS 原生全平台本地 Git 仓库全景管理工具")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        Text("GitHub · GitLab · Gitee · Bitbucket · Gitea/Codeberg · 自建 Git · 本地仓库")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer(minLength: 12)

                    Button {
                        dismiss()
                        Task {
                            try? await Task.sleep(nanoseconds: 150_000_000)
                            await store.checkForUpdates(userInitiated: true)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if case .checking = store.updateState {
                                ProgressView()
                                    .controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            Text(store.availableUpdateRelease != nil ? "查看新版本" : "检查更新")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .controlSize(.small)
                    .fixedSize()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 应用在线更新偏好卡片
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Label("应用在线更新", systemImage: "arrow.down.circle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        if let release = store.availableUpdateRelease {
                            Button("发现 v\(release.version) · 立即升级") {
                                dismiss()
                                Task {
                                    try? await Task.sleep(nanoseconds: 150_000_000)
                                    store.showUpdateSheet = true
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AppTheme.accent)
                            .fixedSize()
                        } else if let checkedAt = store.lastUpdateCheckAt {
                            Text("上次检查：\(formatUpdateCheckTime(checkedAt))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("启动时自动检查更新")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("每 24 小时静默查询 GitHub Releases，发现新版本时在左下角提示，不打断工作流")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 12)
                        Toggle("", isOn: Binding(
                            get: { store.autoCheckUpdates },
                            set: { newValue in
                                store.autoCheckUpdates = newValue
                                store.saveConfig()
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }

                    Divider().opacity(0.5)

                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("接收预发布版本 (Pre-release)")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("提前体验 Beta / RC 测试版功能，默认仅接收稳定正式版")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 12)
                        Toggle("", isOn: Binding(
                            get: { store.includePrereleaseUpdates },
                            set: { newValue in
                                store.includePrereleaseUpdates = newValue
                                store.saveConfig()
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }

                    if let skipped = store.skippedUpdateVersion, !skipped.isEmpty {
                        Divider().opacity(0.5)
                        HStack {
                            Text("已忽略版本提示：v\(skipped)")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("恢复提醒") {
                                store.skippedUpdateVersion = nil
                                store.saveConfig()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundStyle(AppTheme.accent)
                            .fixedSize()
                        }
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )

                // 版本与环境详情表格卡片
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 12) {
                        Text("属性项")
                            .frame(width: 170, alignment: .leading)
                        Text("详细信息")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(AppTheme.subtleSurface)

                    Divider()

                    VStack(spacing: 0) {
                        aboutTableRow(label: "应用标识", value: "GitRadar (com.gitradar.app)")
                        Divider().padding(.horizontal, 16).opacity(0.5)
                        aboutTableRow(label: "当前版本", value: "v\(appVersionString) (Release · Tag v\(appVersionString))")
                        Divider().padding(.horizontal, 16).opacity(0.5)
                        aboutTableRow(label: "技术架构", value: "macOS Native · Swift 6 + SwiftUI + AppKit (Universal)")
                        Divider().padding(.horizontal, 16).opacity(0.5)
                        aboutTableRow(label: "操作系统版本", value: ProcessInfo.processInfo.operatingSystemVersionString)
                        Divider().padding(.horizontal, 16).opacity(0.5)
                        aboutTableRow(label: "当前监控统计", value: "共扫描 \(store.repositories.count) 个仓库（可见 \(store.visibleRepositories.count) 个，已过滤 \(store.excludedRepositories.count) 个）")
                        Divider().padding(.horizontal, 16).opacity(0.5)
                        aboutTableRow(label: "隐私与安全机制", value: "纯本地离线运行，配置与缓存仅存储于本机，不上传任何代码或仓库信息")
                        Divider().padding(.horizontal, 16).opacity(0.5)
                        aboutTableRow(label: "开源协议与版权", value: "MIT License · © 2026 GitRadar")
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(AppTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(18)
        }
    }

    private func formatUpdateCheckTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private func aboutTableRow(label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 170, alignment: .leading)

            Text(value)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }
}

private struct SettingsNavItemButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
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
                    .font(isSelected ? AppTheme.Typography.bodyMedium : AppTheme.Typography.body)
                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textSecondary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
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
