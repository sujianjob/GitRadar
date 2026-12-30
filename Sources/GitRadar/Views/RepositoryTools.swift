import SwiftUI

struct RepositoryTools: View {
    let repo: GitRepository
    @ObservedObject var store: RadarStore

    var body: some View {
        ViewThatFits(in: .horizontal) {
            tools(.full)
            tools(.compact)
            tools(.icons)
        }
    }

    private enum ToolMode { case full, compact, icons }

    private func tools(_ mode: ToolMode) -> some View {
        HStack(spacing: 8) {
            toolButton(mode, title: "Finder", icon: "folder") {
                ExternalLauncher.openInFinder(path: repo.path)
            }

            if let editor = store.preferredEditor {
                toolButton(mode, title: editor.name, shortTitle: "IDE", icon: editor.sfSymbol) {
                    ExternalLauncher.openRepository(path: repo.path, with: editor)
                }
                .help("在 \(editor.name) 中打开")
            }

            if let terminal = store.preferredTerminal {
                toolButton(mode, title: terminal.name, shortTitle: "终端", icon: terminal.sfSymbol) {
                    ExternalLauncher.openRepository(path: repo.path, with: terminal)
                }
                .help("在 \(terminal.name) 中打开")
            }

            if let webURL = repo.primaryWebURL {
                toolButton(mode, title: "远程主页", icon: "safari") {
                    ExternalLauncher.openInBrowser(urlString: webURL)
                }
            }
        }
        .fixedSize()
    }

    private func toolButton(_ mode: ToolMode, title: String, shortTitle: String? = nil,
                            icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textSecondary)
                if mode != .icons {
                    Text(mode == .compact ? (shortTitle ?? title) : title)
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                }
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
        .accessibilityLabel(Text(title))
        .help(title)
    }
}
