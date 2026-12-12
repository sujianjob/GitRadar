import AppKit
import SwiftUI

// MARK: - GitRadar 自适应 macOS 原生配色体系（浅色：冷灰钢蓝 / 深色：深石墨）
enum AppTheme {
    // 核心表面色（自动跟随 macOS 浅色 / 深色外观）
    static let canvasBackground = Color.adaptive(light: 0xF6F8FA, dark: 0x161618)
    static let cardBackground = Color.adaptive(light: 0xFFFFFF, dark: 0x232326)
    static let subtleSurface = Color.adaptive(light: 0xF3F5F8, dark: 0x1C1C1F)
    static let elevatedSurface = Color.adaptive(light: 0xE6ECF3, dark: 0x2C2C30)

    // 文字层级色
    static let textPrimary = Color.adaptive(light: 0x1F2328, dark: 0xF4F4F5)
    static let textSecondary = Color.adaptive(light: 0x57606A, dark: 0xA1A1AA)
    static let textMuted = Color.adaptive(light: 0x6E7781, dark: 0x8E8E93)

    // 边框线（1px 极细发丝分割线）
    static let hairlineBorder = Color.adaptive(light: 0xD8DEE4, dark: 0x323236)
    static let subtleBorder = Color.adaptive(light: 0xEAEEF2, dark: 0x2A2A2E)
    static let hoverBorder = Color.adaptive(light: 0xB8C2CC, dark: 0x45454B)
    static let selectedBorder = Color.adaptive(light: 0x0969DA, dark: 0x3B82F6)

    // 品牌与交互主色（经典 GitHub 钢蓝，与警告琥珀色彻底分离）
    static let accent = Color.adaptive(light: 0x0969DA, dark: 0x3B82F6)
    static let accentHover = Color.adaptive(light: 0x0757B5, dark: 0x2563EB)
    static let accentSubtle = Color.adaptive(light: 0xF4F9FF, dark: 0x1E2736)
    static let secondaryInk = Color.adaptive(light: 0x1F2328, dark: 0x3A3A40)

    // 语义状态色（浅/深双模式高对比度）
    static let statusClean = Color.adaptive(light: 0x1A7F37, dark: 0x4ADE80)
    static let statusDirty = Color.adaptive(light: 0x9A6700, dark: 0xFBBF24)
    static let statusSync = Color.adaptive(light: 0x0969DA, dark: 0x60A5FA)
    static let statusDanger = Color.adaptive(light: 0xCF222E, dark: 0xF87171)
    static let statusNeutral = Color.adaptive(light: 0x6E7781, dark: 0x8E8E93)

    // 柔和阴影色
    static let cardShadow = Color.adaptive(light: 0x1F2328, lightAlpha: 0.04, dark: 0x000000, darkAlpha: 0.22)
    static let cardHoverShadow = Color.adaptive(light: 0x1F2328, lightAlpha: 0.08, dark: 0x000000, darkAlpha: 0.34)

    // MARK: - 4px 栅格间距与嵌套圆角规范
    static let cardRadius: CGFloat = 12
    static let panelRadius: CGFloat = 10
    static let controlRadius: CGFloat = 6
    static let tagRadius: CGFloat = 4

    // MARK: - 统一缓动曲线 (cubic-bezier(0.22, 1, 0.36, 1))
    static let quickMotion: Animation = .timingCurve(0.22, 1, 0.36, 1, duration: 0.16)
    static let standardMotion: Animation = .timingCurve(0.22, 1, 0.36, 1, duration: 0.24)

    // MARK: - 5 档中文可读字号体系（消除 < 12px 中文）
    enum Typography {
        static let pageTitle = Font.system(size: 16, weight: .semibold)
        static let sectionTitle = Font.system(size: 14, weight: .semibold)
        static let body = Font.system(size: 13, weight: .regular)
        static let bodyMedium = Font.system(size: 13, weight: .medium)
        static let label = Font.system(size: 12, weight: .medium)
        static let caption = Font.system(size: 12, weight: .regular)
        static let code = Font.system(size: 12, weight: .regular, design: .monospaced)
        static let codeMedium = Font.system(size: 12, weight: .medium, design: .monospaced)
    }

    // 仓库头像克制中性石墨/冷岩底色池（浅/深双模式自适应，不抢内容焦点）
    static let avatarPalettes: [(bg: Color, fg: Color)] = [
        (Color.adaptive(light: 0xEEF3F9, dark: 0x252D3A), Color.adaptive(light: 0x1F4B85, dark: 0x93C5FD)), // 钢蓝
        (Color.adaptive(light: 0xEFF2F5, dark: 0x2A2D32), Color.adaptive(light: 0x24292F, dark: 0xE4E4E7)), // 石墨
        (Color.adaptive(light: 0xEDF5F0, dark: 0x223028), Color.adaptive(light: 0x1B5E37, dark: 0x86EFAC)), // 松绿
        (Color.adaptive(light: 0xF1F0F7, dark: 0x2A2836), Color.adaptive(light: 0x4A3F7A, dark: 0xC4B5FD)), // 岩靛
        (Color.adaptive(light: 0xF5F3EE, dark: 0x302C24), Color.adaptive(light: 0x6E5118, dark: 0xFCD34D))  // 暗沙
    ]

    static func palette(for text: String) -> (bg: Color, fg: Color) {
        var hash: UInt64 = 5381
        for byte in text.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        let idx = Int(hash % UInt64(avatarPalettes.count))
        return avatarPalettes[idx]
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static func adaptive(
        light: UInt32,
        lightAlpha: Double = 1.0,
        dark: UInt32,
        darkAlpha: Double = 1.0
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return NSColor(srgbRed: r, green: g, blue: b, alpha: CGFloat(alpha))
        })
    }
}
