import Foundation
import ScrollSplitCore

/// Lightweight bilingual localization (Chinese / English) matching system language automatically.
enum L10n {
    static var isChinese: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") ?? false
    }

    static var appName: String { "ScrollSplit" }

    static var statusRunning: String {
        isChinese ? "ScrollSplit · 运行中" : "ScrollSplit · Active"
    }

    static var statusPaused: String {
        isChinese ? "ScrollSplit · 已暂停" : "ScrollSplit · Paused"
    }

    static var statusNeedsPermission: String {
        isChinese ? "ScrollSplit · 等待辅助功能权限" : "ScrollSplit · Accessibility Required"
    }

    static var statusTapFailed: String {
        isChinese ? "ScrollSplit · 事件监听启动失败" : "ScrollSplit · Event Tap Failed"
    }

    static func directionLabel(_ direction: ScrollDirection) -> String {
        switch direction {
        case .natural:
            return isChinese ? "自然滚动" : "Natural"
        case .classic:
            return isChinese ? "传统滚动" : "Classic"
        }
    }

    static func summaryLine(trackpad: ScrollDirection, mouse: ScrollDirection) -> String {
        if isChinese {
            return "触控板：\(directionLabel(trackpad))  ·  鼠标：\(directionLabel(mouse))"
        }
        return "Trackpad: \(directionLabel(trackpad))  ·  Mouse: \(directionLabel(mouse))"
    }

    static func systemNaturalLine(_ enabled: Bool) -> String {
        if isChinese {
            return enabled ? "macOS 系统自然滚动：已开启" : "macOS 系统自然滚动：已关闭"
        }
        return enabled ? "macOS Natural Scrolling: On" : "macOS Natural Scrolling: Off"
    }

    static var enableMenuTitle: String {
        isChinese ? "启用 ScrollSplit" : "Enable ScrollSplit"
    }

    static var grantPermissionMenuTitle: String {
        isChinese ? "授予辅助功能权限..." : "Grant Accessibility Permission..."
    }

    static var trackpadNaturalMenuTitle: String {
        isChinese ? "触控板：自然滚动（正常）" : "Trackpad: Natural Scrolling"
    }

    static var mouseVerticalClassicMenuTitle: String {
        isChinese ? "鼠标垂直滚轮：传统滚动（正常）" : "Mouse Vertical Wheel: Classic"
    }

    static var mouseHorizontalClassicMenuTitle: String {
        isChinese ? "鼠标水平滚轮：传统滚动（正常）" : "Mouse Horizontal Wheel: Classic"
    }

    static var openTesterMenuTitle: String {
        isChinese ? "打开滚动测试窗口..." : "Open Scroll Tester..."
    }

    static var launchAtLoginMenuTitle: String {
        isChinese ? "开机自动启动" : "Launch at Login"
    }

    static var resetDefaultsMenuTitle: String {
        isChinese ? "恢复默认设置（正常模式）" : "Reset to Normal Defaults"
    }

    static var aboutMenuTitle: String {
        isChinese ? "关于 ScrollSplit" : "About ScrollSplit"
    }

    static var quitMenuTitle: String {
        isChinese ? "退出 ScrollSplit" : "Quit ScrollSplit"
    }

    static var testerWindowTitle: String {
        isChinese ? "ScrollSplit 滚动测试" : "ScrollSplit Scroll Tester"
    }

    static var testerSubtitle: String {
        isChinese
            ? "在下方列表分别用「鼠标滚轮」和「触控板」滚动，实时查看设备识别与反转结果。"
            : "Scroll below using your Mouse Wheel and Trackpad to verify live device detection and direction."
    }

    static var permissionBannerText: String {
        isChinese
            ? "尚未获得辅助功能权限：请在「系统设置 → 隐私与安全性 → 辅助功能」中勾选 ScrollSplit，授权后会自动生效。"
            : "Accessibility permission not granted yet. Enable ScrollSplit in System Settings → Privacy & Security → Accessibility; it activates automatically."
    }

    static var openAccessibilityButton: String {
        isChinese ? "打开辅助功能设置" : "Open Accessibility Settings"
    }

    static var runSelfCheckButton: String {
        isChinese ? "运行核心逻辑自检" : "Run Core Self-Check"
    }

    static var waitingForScrollEvent: String {
        isChinese ? "等待滚动事件… 请在下方区域滑动触控板或滚动鼠标滚轮。" : "Waiting for scroll events… Scroll below with a mouse or trackpad."
    }

    static func deviceName(_ kind: ScrollDeviceKind) -> String {
        switch kind {
        case .mouse:
            return isChinese ? "鼠标滚轮" : "Mouse Wheel"
        case .trackpad:
            return isChinese ? "触控板" : "Trackpad"
        }
    }

    static func selfCheckResult(passed: Bool, details: String) -> String {
        if isChinese {
            return (passed ? "✅ 核心逻辑自检通过：" : "❌ 自检失败：") + details
        }
        return (passed ? "✅ Core self-check passed: " : "❌ Self-check failed: ") + details
    }

    static var aboutBody: String {
        if isChinese {
            return """
            版本 1.0.0

            轻量级原生 macOS 菜单栏工具，自动区分触控板与鼠标滚轮，让触控板保持自然滚动、鼠标滚轮保持传统滚动，切换设备无需再手动更改系统设置。

            无论 macOS 系统「自然滚动」是开启还是关闭，ScrollSplit 都会自动适配。
            """
        }
        return """
        Version 1.0.0

        A lightweight native macOS menu bar utility that keeps Trackpad scrolling Natural and Mouse wheel scrolling Classic automatically—no more toggling System Settings when switching devices.

        Automatically adapts regardless of whether macOS Natural Scrolling is On or Off.
        """
    }
}
