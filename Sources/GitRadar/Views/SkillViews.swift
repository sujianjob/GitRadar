import AppKit
import SwiftUI

// MARK: - 1. 本地 Skill 卡片
struct LocalSkillCardView: View {
    let skill: LocalSkill
    let isSelected: Bool
    @ObservedObject var store: RadarStore
    @State private var isHovered: Bool = false

    var body: some View {
        let palette = AppTheme.palette(for: skill.name)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.bg)
                        .frame(width: 36, height: 36)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(palette.fg.opacity(0.18), lineWidth: 1)
                        )
                    Text(skill.monogram)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.fg)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(skill.name)
                        .font(AppTheme.Typography.sectionTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text(skill.displayPath)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    Circle()
                        .fill(skill.scope == "全局" ? AppTheme.statusClean : AppTheme.statusSync)
                        .frame(width: 6, height: 6)
                    Text(skill.scope)
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .fixedSize()
            }

            Text(skill.description)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            HStack(spacing: 8) {
                Text(skill.toolName)
                    .font(AppTheme.Typography.code)
                    .foregroundStyle(AppTheme.textPrimary)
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

                if skill.isSymlink {
                    Text("软链接")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.statusSync)
                }

                Text("\(skill.fileCount) 个文件")
                    .font(AppTheme.Typography.code)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textMuted)

                Spacer()

                Text(skill.relativeModifiedTime)
                    .font(AppTheme.Typography.code)
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textMuted)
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
            isHovered = hovering
        }
        .contextMenu {
            Button {
                ExternalLauncher.openInFinder(path: skill.directoryPath)
            } label: {
                Label("在 Finder 中显示", systemImage: "folder")
            }
            if let editor = store.preferredEditor {
                Button {
                    ExternalLauncher.openRepository(path: skill.directoryPath, with: editor)
                } label: {
                    Label("在 \(editor.name) 中打开", systemImage: editor.sfSymbol)
                }
            }
            Button {
                ExternalLauncher.copyToPasteboard(skill.directoryPath)
                store.showBanner("已复制路径：\(skill.directoryPath)")
            } label: {
                Label("复制路径", systemImage: "doc.on.doc")
            }
            Divider()
            Button(role: .destructive) {
                store.deleteLocalSkill(skill)
            } label: {
                Label("移至废纸篓", systemImage: "trash")
            }
        }
    }
}

// MARK: - 2. 本地 Skill 右侧详情检查器（含 AI 项目摘要与 SKILL.md 切换）
struct LocalSkillDetailView: View {
    let skill: LocalSkill
    @ObservedObject var store: RadarStore

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                // 顶部信息与操作栏
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        let palette = AppTheme.palette(for: skill.name)
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.bg)
                                .frame(width: 38, height: 38)
                            Text(skill.monogram)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(palette.fg)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(skill.name)
                                .font(AppTheme.Typography.pageTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            HStack(spacing: 4) {
                                Text(skill.displayPath)
                                    .font(AppTheme.Typography.code)
                                    .foregroundStyle(AppTheme.textMuted)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                Button {
                                    ExternalLauncher.copyToPasteboard(skill.directoryPath)
                                    store.showBanner("已复制路径：\(skill.directoryPath)")
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 10))
                                        .foregroundStyle(AppTheme.textMuted)
                                }
                                .buttonStyle(.plain)
                                .help("复制 Skill 目录路径")
                            }
                        }

                        Spacer()
                    }

                    HStack(spacing: 8) {
                        Button {
                            ExternalLauncher.openInFinder(path: skill.directoryPath)
                        } label: {
                            Label("Finder", systemImage: "folder")
                                .font(AppTheme.Typography.label)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        if let editor = store.preferredEditor {
                            Button {
                                ExternalLauncher.openRepository(path: skill.directoryPath, with: editor)
                            } label: {
                                Label(editor.name, systemImage: editor.sfSymbol)
                                    .font(AppTheme.Typography.label)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Spacer()

                        Button(role: .destructive) {
                            store.deleteLocalSkill(skill)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.statusDanger)
                        }
                        .buttonStyle(.plain)
                        .help("将此 Skill 移至废纸篓")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(width: geo.size.width)
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // 中部：AI 项目摘要 + SKILL.md 正文（支持中文摘要缓存与按需翻译）
                ReadmeOverviewSectionView(
                    repoKey: "skill:local:\(skill.directoryPath)",
                    repoName: skill.name,
                    description: skill.description,
                    language: "AI Agent Skill (\(skill.toolName))",
                    topics: [skill.scope, skill.toolName],
                    readmeFileName: "SKILL.md",
                    readmeExcerpt: ProjectMetadataInspector.buildBriefIntro(from: skill.markdownContent),
                    readmeFullText: skill.markdownContent,
                    readmeIsChinese: ProjectMetadataInspector.isPrimarilyChinese(skill.markdownContent),
                    isHydrating: false,
                    hideWhenEmpty: false,
                    docTabTitle: "SKILL.md",
                    store: store
                )
                .frame(width: geo.size.width, height: max(260, geo.size.height * 0.56))
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // 底部：Skill 元信息卡片
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Skill 元信息")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textMuted)

                        skillMetaRow(label: "所属工具", value: skill.toolName)
                        skillMetaRow(label: "作用域", value: skill.isSymlink ? "\(skill.scope)（软链接）" : skill.scope)
                        skillMetaRow(label: "包含文件", value: "\(skill.fileCount) 个")
                        skillMetaRow(label: "最近更新", value: skill.relativeModifiedTime)
                        skillMetaRow(label: "目录路径", value: skill.displayPath)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: geo.size.width)
                .frame(maxHeight: .infinity)
                .background(AppTheme.cardBackground)
            }
            .background(AppTheme.cardBackground)
        }
    }

    private func skillMetaRow(label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.textMuted)
                .frame(width: 64, alignment: .leading)
            Text(value)
                .font(AppTheme.Typography.code)
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
        }
    }
}

// MARK: - 3. 远程 Skill 卡片
struct RemoteSkillCardView: View {
    let skill: RemoteSkill
    let installedLocal: LocalSkill?
    let isSelected: Bool
    let isInstalling: Bool
    @ObservedObject var store: RadarStore
    @State private var isHovered: Bool = false

    var body: some View {
        let palette = AppTheme.palette(for: skill.name)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.bg)
                        .frame(width: 36, height: 36)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(palette.fg.opacity(0.18), lineWidth: 1)
                        )
                    Text(skill.monogram)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.fg)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(skill.name)
                        .font(AppTheme.Typography.sectionTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text(skill.repoSlug)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if installedLocal != nil {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(AppTheme.statusClean)
                            .frame(width: 6, height: 6)
                        Text("已安装")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.statusClean)
                    }
                    .fixedSize()
                }
            }

            Text(skill.description)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.textSecondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            HStack(spacing: 8) {
                if let local = installedLocal {
                    Button {
                        ExternalLauncher.openInFinder(path: local.directoryPath)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "folder")
                                .font(.system(size: 11))
                            Text("Finder")
                                .font(AppTheme.Typography.label)
                        }
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                                .fill(AppTheme.subtleSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                                .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        store.installRemoteSkill(skill)
                    } label: {
                        HStack(spacing: 4) {
                            if isInstalling {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.down.circle")
                                    .font(.system(size: 11))
                            }
                            Text(isInstalling ? "安装中..." : "一键安装")
                                .font(AppTheme.Typography.label)
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                                .fill(AppTheme.accent)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isInstalling)
                }

                Button {
                    ExternalLauncher.openInBrowser(urlString: skill.htmlURL)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "safari")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                        Text("GitHub")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                            .fill(AppTheme.subtleSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                            .stroke(AppTheme.hairlineBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Spacer()

                if !skill.subPath.isEmpty {
                    Text(skill.subPath)
                        .font(AppTheme.Typography.code)
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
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
            isHovered = hovering
        }
    }
}

// MARK: - 4. 远程 Skill 右侧详情检查器（含 AI 项目摘要与 SKILL.md 切换）
struct RemoteSkillDetailView: View {
    let skill: RemoteSkill
    let installedLocal: LocalSkill?
    @ObservedObject var store: RadarStore

    var isInstalling: Bool {
        store.installingRemoteSkillIDs.contains(skill.id)
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        let palette = AppTheme.palette(for: skill.name)
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.bg)
                                .frame(width: 38, height: 38)
                            Text(skill.monogram)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(palette.fg)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(skill.name)
                                .font(AppTheme.Typography.pageTitle)
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            Text(skill.repoSlug)
                                .font(AppTheme.Typography.code)
                                .foregroundStyle(AppTheme.textMuted)
                                .lineLimit(1)
                        }

                        Spacer()
                    }

                    HStack(spacing: 8) {
                        if let local = installedLocal {
                            Button {
                                store.selectedFilter = .localSkills
                                store.selectedLocalSkillID = local.id
                            } label: {
                                Label("已安装 · 查看本地", systemImage: "checkmark.circle.fill")
                                    .font(AppTheme.Typography.label)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.statusClean)
                            .controlSize(.small)
                        } else {
                            Button {
                                store.installRemoteSkill(skill)
                            } label: {
                                Label(isInstalling ? "安装中..." : "一键安装到本地", systemImage: "arrow.down.circle.fill")
                                    .font(AppTheme.Typography.label)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.accent)
                            .controlSize(.small)
                            .disabled(isInstalling)
                        }

                        Button {
                            ExternalLauncher.openInBrowser(urlString: skill.htmlURL)
                        } label: {
                            Label("GitHub", systemImage: "safari")
                                .font(AppTheme.Typography.label)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(width: geo.size.width)
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // 中部：AI 项目摘要 + 远程 SKILL.md 预览
                let fullMarkdown = skill.markdownContent ?? skill.description
                ReadmeOverviewSectionView(
                    repoKey: "skill:remote:\(skill.id)",
                    repoName: skill.name,
                    description: skill.description,
                    language: "Remote AI Skill (\(skill.repoSlug))",
                    topics: [skill.repoSlug],
                    readmeFileName: "SKILL.md",
                    readmeExcerpt: ProjectMetadataInspector.buildBriefIntro(from: fullMarkdown),
                    readmeFullText: fullMarkdown,
                    readmeIsChinese: ProjectMetadataInspector.isPrimarilyChinese(fullMarkdown),
                    isHydrating: false,
                    hideWhenEmpty: false,
                    docTabTitle: "SKILL.md",
                    store: store
                )
                .frame(width: geo.size.width, height: max(260, geo.size.height * 0.56))
                .background(AppTheme.cardBackground)

                Rectangle()
                    .fill(AppTheme.subtleBorder)
                    .frame(height: 1)

                // 底部：来源与安装信息
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("远程来源与安装信息")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textMuted)

                        remoteMetaRow(label: "来源仓库", value: skill.repoSlug)
                        if !skill.subPath.isEmpty {
                            remoteMetaRow(label: "子目录", value: skill.subPath)
                        }
                        remoteMetaRow(
                            label: "本机状态",
                            value: installedLocal != nil ? "已安装 (\(installedLocal!.displayPath))" : "未安装（默认装至 ~/.agents/skills）"
                        )
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: geo.size.width)
                .frame(maxHeight: .infinity)
                .background(AppTheme.cardBackground)
            }
            .background(AppTheme.cardBackground)
        }
    }

    private func remoteMetaRow(label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.textMuted)
                .frame(width: 64, alignment: .leading)
            Text(value)
                .font(AppTheme.Typography.code)
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
        }
    }
}

// MARK: - 5. 导入与新建 Skill 弹窗
struct ImportCreateSkillSheet: View {
    enum Mode: String, CaseIterable, Identifiable {
        case githubSource = "添加 GitHub 源"
        case localFolder = "本地文件夹"
        case template = "新建模板"

        var id: String { rawValue }
    }

    @ObservedObject var store: RadarStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Mode = .template
    @State private var githubRepoInput: String = ""
    @State private var githubNoteInput: String = ""
    @State private var newSkillName: String = ""
    @State private var newSkillDesc: String = ""
    @State private var selectedLocalFolder: String = ""
    @State private var targetRootDirectory: String = ""

    private var targetDirectoryOptions: [SkillToolDirectory] {
        SkillToolDirectory.defaultToolDirectories
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppTheme.accentSubtle)
                        .frame(width: 36, height: 36)
                    Image(systemName: "cube.box")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("导入或新建 Skill")
                        .font(AppTheme.Typography.pageTitle)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("订阅 GitHub Skill 源、导入本地 Skill 目录，或基于模板创建 SKILL.md")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(AppTheme.cardBackground)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            VStack(alignment: .leading, spacing: 16) {
                Picker("", selection: $mode) {
                    ForEach(Mode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                switch mode {
                case .githubSource:
                    VStack(alignment: .leading, spacing: 8) {
                        Text("GitHub Skill 源仓库 (owner/repo)")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textSecondary)
                        TextField("例如：anthropics/skills", text: $githubRepoInput)
                            .textFieldStyle(.roundedBorder)
                            .font(AppTheme.Typography.code)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("备注说明（可选）")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textSecondary)
                        TextField("例如：团队规范 / 官方 Skill 库", text: $githubNoteInput)
                            .textFieldStyle(.roundedBorder)
                            .font(AppTheme.Typography.body)
                    }

                case .localFolder:
                    VStack(alignment: .leading, spacing: 8) {
                        Text("选择包含 SKILL.md 的本地文件夹")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textSecondary)
                        HStack(spacing: 8) {
                            TextField("尚未选择目录...", text: $selectedLocalFolder)
                                .textFieldStyle(.roundedBorder)
                                .font(AppTheme.Typography.code)
                                .disabled(true)
                            Button("选择目录...") {
                                let panel = NSOpenPanel()
                                panel.canChooseDirectories = true
                                panel.canChooseFiles = false
                                panel.allowsMultipleSelection = false
                                if panel.runModal() == .OK, let url = panel.url {
                                    selectedLocalFolder = url.path
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }

                    targetDirectoryPicker

                case .template:
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Skill 名称（目录名，建议使用英文短横线）")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textSecondary)
                        TextField("例如：swiftui-review", text: $newSkillName)
                            .textFieldStyle(.roundedBorder)
                            .font(AppTheme.Typography.code)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("简要描述")
                            .font(AppTheme.Typography.label)
                            .foregroundStyle(AppTheme.textSecondary)
                        TextField("例如：SwiftUI 代码规范与性能检查指南", text: $newSkillDesc)
                            .textFieldStyle(.roundedBorder)
                            .font(AppTheme.Typography.body)
                    }

                    targetDirectoryPicker
                }
            }
            .padding(24)
            .background(AppTheme.cardBackground)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(primaryActionTitle) {
                    submit()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(isSubmitDisabled)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(AppTheme.canvasBackground)
        }
        .frame(width: 480)
        .background(AppTheme.cardBackground)
        .onAppear {
            if targetRootDirectory.isEmpty {
                targetRootDirectory = store.defaultSkillInstallDirectory
            }
        }
    }

    private var targetDirectoryPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("安装目标目录")
                .font(AppTheme.Typography.label)
                .foregroundStyle(AppTheme.textSecondary)
            Picker("", selection: $targetRootDirectory) {
                ForEach(targetDirectoryOptions) { opt in
                    Text("\(opt.toolName) (\(opt.displayPath))").tag(opt.expandedPath)
                }
            }
            .labelsHidden()
        }
    }

    private var primaryActionTitle: String {
        switch mode {
        case .githubSource: return "添加并同步"
        case .localFolder: return "确认导入"
        case .template: return "创建 Skill"
        }
    }

    private var isSubmitDisabled: Bool {
        switch mode {
        case .githubSource:
            return githubRepoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .localFolder:
            return selectedLocalFolder.isEmpty
        case .template:
            return newSkillName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private func submit() {
        switch mode {
        case .githubSource:
            store.addRemoteSkillSource(repoSlug: githubRepoInput, note: githubNoteInput)
            store.selectedFilter = .remoteSkills
        case .localFolder:
            store.importLocalSkillFolder(from: selectedLocalFolder, targetRootDirectory: targetRootDirectory)
            store.selectedFilter = .localSkills
        case .template:
            store.createLocalSkill(name: newSkillName, description: newSkillDesc, targetRootDirectory: targetRootDirectory)
            store.selectedFilter = .localSkills
        }
        dismiss()
    }
}
