import Foundation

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

    static var toggleMenuTitle: String {
        isChinese ? "启用（触控板自然 · 鼠标传统）" : "Enable (Trackpad Natural · Mouse Classic)"
    }

    static var grantPermissionMenuTitle: String {
        isChinese ? "授予辅助功能权限..." : "Grant Accessibility Permission..."
    }

    static var launchAtLoginMenuTitle: String {
        isChinese ? "开机自动启动" : "Launch at Login"
    }

    static var quitMenuTitle: String {
        isChinese ? "退出 ScrollSplit" : "Quit ScrollSplit"
    }
}
