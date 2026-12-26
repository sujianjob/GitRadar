import AppKit
import CoreGraphics
import Foundation

enum AppIconRenderer {
    static func resolveIsDark(for mode: AppAppearanceMode) -> Bool {
        switch mode {
        case .light:
            return false
        case .dark:
            return true
        case .system:
            let appearance = NSApp?.effectiveAppearance ?? NSAppearance.currentDrawing()
            return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
    }

    @MainActor
    static func applyAppIcon(appearanceMode: AppAppearanceMode, accentTheme: AppAccentTheme) {
        guard let app = NSApp else { return }
        let isDark = resolveIsDark(for: appearanceMode)
        app.applicationIconImage = renderIcon(isDark: isDark, accentTheme: accentTheme, size: 512)
    }

    static func renderIcon(isDark: Bool, accentTheme: AppAccentTheme, size: Int = 512) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size))
        img.lockFocus()
        defer { img.unlockFocus() }

        guard let ctx = NSGraphicsContext.current?.cgContext else {
            return img
        }

        let s = CGFloat(size)
        let pad = s * 0.08
        let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
        let corner = rect.width * 0.225
        let bgPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        // 根据当前强调色计算主色与辅助点缀色
        let palette = colors(isDark: isDark, accent: accentTheme)

        // 1. macOS 柔光投影 + 圆角背景渐变
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.015),
            blur: s * 0.035,
            color: CGColor(red: 0, green: 0, blue: 0, alpha: isDark ? 0.42 : 0.16)
        )
        ctx.addPath(bgPath)
        ctx.setFillColor(palette.bgTop)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(bgPath)
        ctx.clip()

        let bgColors = [palette.bgTop, palette.bgBottom] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.minX, y: rect.maxY),
                end: CGPoint(x: rect.maxX, y: rect.minY),
                options: []
            )
        }

        let center = CGPoint(x: s * 0.5, y: s * 0.5)

        // 2. 雷达扫描扇形光晕
        ctx.saveGState()
        ctx.move(to: center)
        ctx.addArc(
            center: center,
            radius: rect.width * 0.42,
            startAngle: .pi * 0.12,
            endAngle: .pi * 0.55,
            clockwise: false
        )
        ctx.closePath()
        ctx.setFillColor(palette.sweepFill)
        ctx.fillPath()
        ctx.restoreGState()

        // 3. 同心雷达圆环
        for factor in [0.16, 0.28, 0.40] {
            let r = rect.width * CGFloat(factor)
            let ringRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            ctx.setStrokeColor(palette.ringStroke)
            ctx.setLineWidth(max(1.5, s * 0.0085))
            ctx.strokeEllipse(in: ringRect)
        }

        // 4. Git 分支拓扑线条与节点
        let pMainBottom = CGPoint(x: s * 0.38, y: s * 0.28)
        let pMainMid = CGPoint(x: s * 0.38, y: s * 0.50)
        let pMainTop = CGPoint(x: s * 0.38, y: s * 0.72)
        let pBranchNode = CGPoint(x: s * 0.64, y: s * 0.62)

        ctx.setStrokeColor(palette.trunkStroke)
        ctx.setLineWidth(max(2.0, s * 0.038))
        ctx.setLineCap(.round)
        ctx.move(to: pMainBottom)
        ctx.addLine(to: pMainTop)
        ctx.strokePath()

        ctx.setStrokeColor(palette.branchStroke)
        ctx.move(to: pMainMid)
        ctx.addCurve(
            to: pBranchNode,
            control1: CGPoint(x: s * 0.38, y: s * 0.60),
            control2: CGPoint(x: s * 0.52, y: s * 0.62)
        )
        ctx.strokePath()

        let nodes: [(CGPoint, CGColor)] = [
            (pMainBottom, palette.trunkStroke),
            (pMainMid, palette.trunkStroke),
            (pMainTop, palette.trunkStroke),
            (pBranchNode, palette.highlightNode)
        ]
        let nodeR = s * 0.049
        for (pt, color) in nodes {
            let nr = CGRect(x: pt.x - nodeR, y: pt.y - nodeR, width: nodeR * 2, height: nodeR * 2)
            ctx.setFillColor(color)
            ctx.fillEllipse(in: nr)
            ctx.setStrokeColor(palette.nodeBorder)
            ctx.setLineWidth(max(1.5, s * 0.014))
            ctx.strokeEllipse(in: nr)
        }

        ctx.restoreGState()

        // 5. 外框极细描边
        ctx.addPath(bgPath)
        ctx.setStrokeColor(palette.outerBorder)
        ctx.setLineWidth(max(1.5, s * 0.01))
        ctx.strokePath()

        return img
    }

    private struct IconPalette {
        let bgTop: CGColor
        let bgBottom: CGColor
        let sweepFill: CGColor
        let ringStroke: CGColor
        let trunkStroke: CGColor
        let branchStroke: CGColor
        let highlightNode: CGColor
        let nodeBorder: CGColor
        let outerBorder: CGColor
    }

    private static func colors(isDark: Bool, accent: AppAccentTheme) -> IconPalette {
        if isDark {
            switch accent {
            case .slateBlue:
                return IconPalette(
                    bgTop: CGColor(red: 0.08, green: 0.11, blue: 0.18, alpha: 1),
                    bgBottom: CGColor(red: 0.11, green: 0.18, blue: 0.30, alpha: 1),
                    sweepFill: CGColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 0.24),
                    ringStroke: CGColor(red: 0.38, green: 0.65, blue: 0.98, alpha: 0.26),
                    trunkStroke: CGColor(red: 0.24, green: 0.85, blue: 0.70, alpha: 0.96),
                    branchStroke: CGColor(red: 0.38, green: 0.68, blue: 1.0, alpha: 0.96),
                    highlightNode: CGColor(red: 0.98, green: 0.70, blue: 0.24, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.92),
                    outerBorder: CGColor(red: 0.45, green: 0.72, blue: 1.0, alpha: 0.28)
                )
            case .graphite:
                return IconPalette(
                    bgTop: CGColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1),
                    bgBottom: CGColor(red: 0.17, green: 0.17, blue: 0.20, alpha: 1),
                    sweepFill: CGColor(red: 0.80, green: 0.82, blue: 0.86, alpha: 0.16),
                    ringStroke: CGColor(red: 0.70, green: 0.72, blue: 0.76, alpha: 0.24),
                    trunkStroke: CGColor(red: 0.92, green: 0.93, blue: 0.95, alpha: 0.96),
                    branchStroke: CGColor(red: 0.64, green: 0.67, blue: 0.72, alpha: 0.96),
                    highlightNode: CGColor(red: 0.96, green: 0.68, blue: 0.28, alpha: 1),
                    nodeBorder: CGColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 0.9),
                    outerBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.18)
                )
            case .terracotta:
                return IconPalette(
                    bgTop: CGColor(red: 0.15, green: 0.11, blue: 0.09, alpha: 1),
                    bgBottom: CGColor(red: 0.24, green: 0.16, blue: 0.12, alpha: 1),
                    sweepFill: CGColor(red: 0.85, green: 0.42, blue: 0.15, alpha: 0.25),
                    ringStroke: CGColor(red: 0.92, green: 0.56, blue: 0.34, alpha: 0.26),
                    trunkStroke: CGColor(red: 0.94, green: 0.52, blue: 0.26, alpha: 0.96),
                    branchStroke: CGColor(red: 0.98, green: 0.75, blue: 0.46, alpha: 0.96),
                    highlightNode: CGColor(red: 0.36, green: 0.84, blue: 0.66, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.9),
                    outerBorder: CGColor(red: 0.95, green: 0.62, blue: 0.40, alpha: 0.28)
                )
            case .emerald:
                return IconPalette(
                    bgTop: CGColor(red: 0.07, green: 0.14, blue: 0.11, alpha: 1),
                    bgBottom: CGColor(red: 0.10, green: 0.22, blue: 0.16, alpha: 1),
                    sweepFill: CGColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 0.24),
                    ringStroke: CGColor(red: 0.32, green: 0.84, blue: 0.54, alpha: 0.26),
                    trunkStroke: CGColor(red: 0.22, green: 0.86, blue: 0.48, alpha: 0.96),
                    branchStroke: CGColor(red: 0.45, green: 0.92, blue: 0.72, alpha: 0.96),
                    highlightNode: CGColor(red: 0.98, green: 0.74, blue: 0.24, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.9),
                    outerBorder: CGColor(red: 0.40, green: 0.88, blue: 0.58, alpha: 0.28)
                )
            }
        } else {
            // 浅色模式：纯净白/浅冷灰 macOS 原生质感画布 + 高对比度拓扑图形
            switch accent {
            case .slateBlue:
                return IconPalette(
                    bgTop: CGColor(red: 0.99, green: 0.995, blue: 1.0, alpha: 1),
                    bgBottom: CGColor(red: 0.91, green: 0.94, blue: 0.98, alpha: 1),
                    sweepFill: CGColor(red: 0.04, green: 0.41, blue: 0.85, alpha: 0.16),
                    ringStroke: CGColor(red: 0.04, green: 0.41, blue: 0.85, alpha: 0.20),
                    trunkStroke: CGColor(red: 0.04, green: 0.41, blue: 0.85, alpha: 0.96),
                    branchStroke: CGColor(red: 0.09, green: 0.62, blue: 0.52, alpha: 0.96),
                    highlightNode: CGColor(red: 0.88, green: 0.48, blue: 0.10, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.98),
                    outerBorder: CGColor(red: 0.74, green: 0.80, blue: 0.88, alpha: 0.72)
                )
            case .graphite:
                return IconPalette(
                    bgTop: CGColor(red: 0.99, green: 0.99, blue: 0.995, alpha: 1),
                    bgBottom: CGColor(red: 0.92, green: 0.93, blue: 0.94, alpha: 1),
                    sweepFill: CGColor(red: 0.15, green: 0.16, blue: 0.19, alpha: 0.12),
                    ringStroke: CGColor(red: 0.20, green: 0.22, blue: 0.26, alpha: 0.18),
                    trunkStroke: CGColor(red: 0.12, green: 0.13, blue: 0.15, alpha: 0.96),
                    branchStroke: CGColor(red: 0.34, green: 0.37, blue: 0.42, alpha: 0.96),
                    highlightNode: CGColor(red: 0.86, green: 0.48, blue: 0.12, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.98),
                    outerBorder: CGColor(red: 0.76, green: 0.78, blue: 0.82, alpha: 0.72)
                )
            case .terracotta:
                return IconPalette(
                    bgTop: CGColor(red: 1.0, green: 0.99, blue: 0.98, alpha: 1),
                    bgBottom: CGColor(red: 0.97, green: 0.93, blue: 0.90, alpha: 1),
                    sweepFill: CGColor(red: 0.72, green: 0.29, blue: 0.08, alpha: 0.15),
                    ringStroke: CGColor(red: 0.72, green: 0.29, blue: 0.08, alpha: 0.20),
                    trunkStroke: CGColor(red: 0.72, green: 0.29, blue: 0.08, alpha: 0.96),
                    branchStroke: CGColor(red: 0.84, green: 0.46, blue: 0.18, alpha: 0.96),
                    highlightNode: CGColor(red: 0.10, green: 0.56, blue: 0.38, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.98),
                    outerBorder: CGColor(red: 0.86, green: 0.76, blue: 0.70, alpha: 0.72)
                )
            case .emerald:
                return IconPalette(
                    bgTop: CGColor(red: 0.985, green: 1.0, blue: 0.99, alpha: 1),
                    bgBottom: CGColor(red: 0.90, green: 0.96, blue: 0.92, alpha: 1),
                    sweepFill: CGColor(red: 0.06, green: 0.46, blue: 0.21, alpha: 0.15),
                    ringStroke: CGColor(red: 0.06, green: 0.46, blue: 0.21, alpha: 0.20),
                    trunkStroke: CGColor(red: 0.06, green: 0.46, blue: 0.21, alpha: 0.96),
                    branchStroke: CGColor(red: 0.12, green: 0.64, blue: 0.42, alpha: 0.96),
                    highlightNode: CGColor(red: 0.86, green: 0.52, blue: 0.10, alpha: 1),
                    nodeBorder: CGColor(red: 1, green: 1, blue: 1, alpha: 0.98),
                    outerBorder: CGColor(red: 0.72, green: 0.84, blue: 0.76, alpha: 0.72)
                )
            }
        }
    }
}
