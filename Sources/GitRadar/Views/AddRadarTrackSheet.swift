import SwiftUI

struct AddRadarTrackSheet: View {
    @ObservedObject var store: RadarStore
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var subtitle: String = ""
    @State private var keywordsText: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("新增自定义雷达赛道")
                    .font(AppTheme.Typography.pageTitle)
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("赛道名称")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                    TextField("例如：量化与金融分析 / macOS 独立开发", text: $title)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("一句话描述（可选）")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                    TextField("例如：回测框架、因子挖掘与行情数据工具", text: $subtitle)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("匹配关键词（用 | 或逗号分隔）")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                    TextField("例如：quant|backtest|stock|trading|akshare|因子", text: $keywordsText)
                        .textFieldStyle(.roundedBorder)
                        .font(AppTheme.Typography.code)
                }

                HStack(spacing: 12) {
                    Text("最低 Star 门槛：")
                        .font(AppTheme.Typography.label)
                        .foregroundStyle(AppTheme.textSecondary)
                    Stepper(value: $store.radarMinStars, in: 10...500, step: 10) {
                        Text("≥ \(store.radarMinStars) ★")
                            .font(AppTheme.Typography.codeMedium)
                            .monospacedDigit()
                    }
                    .onChange(of: store.radarMinStars) { _, _ in
                        store.saveConfig()
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("添加赛道") {
                    store.addCustomRadarTrack(
                        title: title,
                        subtitle: subtitle,
                        keywordsText: keywordsText
                    )
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    keywordsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .background(AppTheme.cardBackground)
    }
}
