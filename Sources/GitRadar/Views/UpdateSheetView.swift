import AppKit
import SwiftUI

struct UpdateSheetView: View {
    @ObservedObject var store: RadarStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // MARK: 顶部标题区
            HStack(spacing: 12) {
                if let appIcon = NSApp.applicationIconImage {
                    Image(nsImage: appIcon)
                        .resizable()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(headerTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(headerSubtitle)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                if !store.updateState.isBusy {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.cardBackground)
            .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            // MARK: 主体内容区
            contentBody
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .background(AppTheme.canvasBackground)

            Rectangle()
                .fill(AppTheme.subtleBorder)
                .frame(height: 1)

            // MARK: 底部操作栏
            footerBar
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(AppTheme.cardBackground)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 520, height: sheetHeight)
        .background(AppTheme.canvasBackground)
    }

    private var sheetHeight: CGFloat {
        switch store.updateState {
        case .available, .downloading, .verifying, .installing:
            return 460
        case .failed(_, let release) where release != nil:
            return 460
        default:
            return 310
        }
    }

    private var headerTitle: String {
        switch store.updateState {
        case .idle, .checking:
            return "正在检查 GitRadar 更新"
        case .upToDate:
            return "已是最新版本"
        case .available(let release):
            return "发现新版本 GitRadar v\(release.version)"
        case .downloading(let release, _, _, _):
            return "正在下载 GitRadar v\(release.version)"
        case .verifying(let release):
            return "正在校验与解压 v\(release.version)"
        case .installing(let release):
            return "正在安装 v\(release.version) 并重启"
        case .failed:
            return "更新遇到问题"
        }
    }

    private var headerSubtitle: String {
        let current = "当前版本 v\(store.currentAppVersionString)"
        switch store.updateState {
        case .available(let release),
             .downloading(let release, _, _, _),
             .verifying(let release),
             .installing(let release):
            var parts = [current, "目标版本 v\(release.version)"]
            if release.isPrerelease {
                parts.append("Pre-release")
            }
            if let asset = release.primaryPackageAsset, asset.size > 0 {
                parts.append(formatByteCount(asset.size))
            }
            return parts.joined(separator: " · ")
        case .upToDate(let date):
            return "\(current) · 检查于 \(formatTimestamp(date))"
        default:
            return current
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        switch store.updateState {
        case .idle, .checking:
            VStack(spacing: 12) {
                Spacer(minLength: 0)
                ProgressView()
                    .controlSize(.regular)
                Text("正在连接 GitHub Releases 获取最新版本信息…")
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .upToDate:
            VStack(spacing: 10) {
                Spacer(minLength: 0)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(AppTheme.statusClean)
                Text("GitRadar v\(store.currentAppVersionString) 已是最新版本")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("当前已同步至最新发布的版本，无需升级。")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .available(let release):
            releaseDetailsView(release: release, statusSection: nil)

        case .downloading(let release, let progress, let received, let total):
            releaseDetailsView(
                release: release,
                statusSection: AnyView(
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("正在下载更新包…")
                                .font(AppTheme.Typography.bodyMedium)
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(downloadProgressText(progress: progress, received: received, total: total))
                                .font(AppTheme.Typography.code)
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        ProgressView(value: progress, total: 1.0)
                            .progressViewStyle(.linear)
                            .tint(AppTheme.accent)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(AppTheme.cardBackground))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.hairlineBorder, lineWidth: 1))
                )
            )

        case .verifying(let release):
            releaseDetailsView(
                release: release,
                statusSection: AnyView(
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在校验 SHA-256 完整性并解压应用包…")
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(AppTheme.cardBackground))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.hairlineBorder, lineWidth: 1))
                )
            )

        case .installing(let release):
            releaseDetailsView(
                release: release,
                statusSection: AnyView(
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("校验通过，正在替换旧版应用并自动重启 GitRadar…")
                            .font(AppTheme.Typography.body)
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(AppTheme.cardBackground))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.hairlineBorder, lineWidth: 1))
                )
            )

        case .failed(let message, let release):
            if let release {
                releaseDetailsView(
                    release: release,
                    statusSection: AnyView(errorBannerView(message: message))
                )
            } else {
                VStack(spacing: 12) {
                    Spacer()
                    errorBannerView(message: message)
                    Spacer()
                }
            }
        }
    }

    private func releaseDetailsView(release: AppReleaseInfo, statusSection: AnyView?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let statusSection {
                statusSection
            }

            if !AppUpdateService.isRunningFromAppBundle {
                HStack(spacing: 8) {
                    Image(systemName: "hammer.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.statusDirty)
                    Text("当前为源码调试模式运行，不支持原地替换，请点击下方按钮前往 GitHub 下载安装包。")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8).fill(AppTheme.subtleSurface))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.hairlineBorder, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("更新内容")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    if let date = release.publishedAt {
                        Text("发布于 \(formatDateOnly(date))")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.textMuted)
                    }
                }

                ScrollView {
                    Text(release.releaseNotes.isEmpty ? "该版本未填写详细更新日志，可前往 GitHub Release 页面查看提交记录。" : release.releaseNotes)
                        .font(.system(size: 12.5))
                        .foregroundStyle(AppTheme.textPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 8).fill(AppTheme.cardBackground))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.hairlineBorder, lineWidth: 1))
            }
        }
    }

    private func errorBannerView(message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundStyle(AppTheme.statusDanger)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 4) {
                Text("操作未能完成")
                    .font(AppTheme.Typography.bodyMedium)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(message)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .textSelection(.enabled)
            }
            Spacer()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(AppTheme.statusDanger.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.statusDanger.opacity(0.25), lineWidth: 1))
    }

    @ViewBuilder
    private var footerBar: some View {
        HStack(spacing: 10) {
            switch store.updateState {
            case .idle, .checking:
                Spacer()
                Button("后台等待") {
                    dismiss()
                }
                .controlSize(.regular)

            case .upToDate:
                Button("查看 Releases") {
                    store.openReleasePageInBrowser()
                }
                .buttonStyle(.plain)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.accent)
                .fixedSize()

                Spacer()

                Button("重新检查") {
                    Task { await store.checkForUpdates(userInitiated: true) }
                }
                .controlSize(.regular)
                .fixedSize()

                Button("完成") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .controlSize(.regular)
                .fixedSize()

            case .available(let release):
                Button("跳过此版本") {
                    store.skipUpdateVersion(release)
                }
                .buttonStyle(.plain)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.textMuted)
                .fixedSize()

                Button("在浏览器中查看") {
                    store.openReleasePageInBrowser(release)
                }
                .buttonStyle(.plain)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.accent)
                .fixedSize()

                Spacer()

                Button("稍后提醒") {
                    dismiss()
                }
                .fixedSize()

                if AppUpdateService.isRunningFromAppBundle && release.primaryPackageAsset != nil {
                    Button("立即下载并更新") {
                        store.startDownloadAndInstallUpdate(release)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .fixedSize()
                } else {
                    Button("前往 GitHub 下载") {
                        store.openReleasePageInBrowser(release)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .fixedSize()
                }

            case .downloading:
                Spacer()
                Button("取消下载") {
                    store.cancelUpdateDownload()
                }
                .fixedSize()

            case .verifying, .installing:
                Spacer()
                Text("请勿关闭应用，即将自动重启…")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.textMuted)

            case .failed(_, let release):
                Button("在浏览器中手动下载") {
                    store.openReleasePageInBrowser(release)
                }
                .buttonStyle(.plain)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.accent)

                Spacer()

                Button("关闭") {
                    dismiss()
                }

                if let release, AppUpdateService.isRunningFromAppBundle && release.primaryPackageAsset != nil {
                    Button("重试更新") {
                        store.startDownloadAndInstallUpdate(release)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                } else {
                    Button("重新检查") {
                        Task { await store.checkForUpdates(userInitiated: true) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                }
            }
        }
    }

    private func downloadProgressText(progress: Double, received: Int64, total: Int64) -> String {
        let percent = Int((progress * 100).rounded())
        if total > 0 {
            return "\(formatByteCount(received)) / \(formatByteCount(total)) (\(percent)%)"
        }
        return formatByteCount(received)
    }

    private func formatByteCount(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private func formatDateOnly(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
