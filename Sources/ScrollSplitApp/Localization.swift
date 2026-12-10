import Foundation

/// Lightweight bilingual localization (Chinese / English) matching system language automatically.
enum L10n {
    static var isChinese: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") ?? false
    }

    static var appName: String { "ScrollSplit" }

    static var statusRunning: String {
        isChinese ? "ScrollSplit · 已开启" : "ScrollSplit · On"
    }

    static var statusPaused: String {
        isChinese ? "ScrollSplit · 已暂停" : "ScrollSplit · Paused"
    }

    static var statusNeedsPermission: String {
        isChinese ? "ScrollSplit · 需要开启权限" : "ScrollSplit · Permission Needed"
    }

    static var toggleMenuTitle: String {
        isChinese ? "启用（触控板自然 · 鼠标传统）" : "Enable (Trackpad Natural · Mouse Classic)"
    }

    static var grantPermissionMenuTitle: String {
        isChinese ? "去系统设置开启权限..." : "Open System Settings..."
    }

    static var launchAtLoginMenuTitle: String {
        isChinese ? "开机自动启动" : "Launch at Login"
    }

    static var quitMenuTitle: String {
        isChinese ? "退出 ScrollSplit" : "Quit ScrollSplit"
    }

    // MARK: - Minimal Consumer Popover Card

    static var guideNeedsPermissionTitle: String {
        isChinese ? "还差一步就能用" : "One Quick Step"
    }

    static var guideNeedsPermissionDesc: String {
        isChinese
            ? "点下方按钮，在系统设置里打开 ScrollSplit 开关即可自动生效"
            : "Click below and turn on ScrollSplit in System Settings"
    }

    static var guideOpenSettingsButton: String {
        isChinese ? "去系统设置打开" : "Open System Settings"
    }

    static var guideActiveTitle: String {
        isChinese ? "已开启" : "Active"
    }

    static var guidePausedTitle: String {
        isChinese ? "已暂停" : "Paused"
    }

    static var guideModeSummary: String {
        isChinese ? "触控板自然 · 外接鼠标传统" : "Trackpad Natural · Mouse Classic"
    }

    static var guideEnableRow: String {
        isChinese ? "启用" : "Enabled"
    }

    static var guideLaunchAtLoginRow: String {
        isChinese ? "开机自动启动" : "Launch at Login"
    }

    static var guideDoneButton: String {
        isChinese ? "完成" : "Done"
    }
}
