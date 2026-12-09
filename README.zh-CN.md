<div align="center">

# ScrollSplit

[English](README.md) | **简体中文**

极简原生 macOS 菜单栏工具，自动保持 **触控板自然滚动** 与 **鼠标滚轮传统滚动** —— 切换设备再也不用反复修改系统设置。

[![macOS 13+](https://img.shields.io/badge/macOS-13.0%2B-blue)](#系统要求)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-orange)](#从源码构建)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)
[![Latest Release](https://img.shields.io/github/v/release/jinchunyang97/ScrollSplit)](https://github.com/jinchunyang97/ScrollSplit/releases/latest)

</div>

---

## 为什么做 ScrollSplit？

macOS 默认将「自然滚动」开关绑定在触控板和外接鼠标上，开或关会同时影响两者。而大多数人的使用习惯是：

- **触控板**：自然滚动（双指上推，内容向上）
- **鼠标滚轮**：传统滚动（滚轮向下，页面向下）

**ScrollSplit** 常驻顶部菜单栏，**只保留一个总开关**，并自动适配当前 macOS 的系统「自然滚动」状态，插拔鼠标无需任何额外操作。

---

## 核心特性

- **极简菜单栏**：只保留 `启用（触控板自然 · 鼠标传统）`、`开机自动启动` 和 `退出`，不驻留 Dock、无多余按钮和弹窗。
- **自动适配系统设置**：监听 `com.apple.swipescrolldirection`（`SwipeScrollDirectionDidChangeNotification`），无论系统「自然滚动」开启还是关闭，都能自动维持「触控板自然 + 鼠标传统」。
- **精准区分设备**：基于 `scrollWheelEventIsContinuous`、`scrollPhase`、`momentumPhase` 区分触控板（连续触摸）与外接鼠标滚轮（离散刻度），完全不干扰触控板原生手势与惯性滚动。
- **全字段精准反转**：按正确顺序同步更新垂直与水平轴的 `DeltaAxis`、`FixedPtDeltaAxis`、`PointDeltaAxis`（兼容 `Shift + 滚轮` 横向滚动），适配浏览器、Electron、VS Code、终端及各类原生应用。
- **轻量稳定**：纯 Swift + AppKit + CoreGraphics 编写（零第三方依赖），内置事件监听超时与休眠唤醒自愈、单实例保护，以及原生 `SMAppService` 开机自启。

---

## 下载与安装

### 方式一：直接下载 App（推荐）

1. 前往 [**Releases 发布页**](https://github.com/jinchunyang97/ScrollSplit/releases/latest) 下载 **`ScrollSplit-v1.0.0-macOS.dmg`**（或 `.zip`），为 **Apple Silicon + Intel 通用版本**。
2. 打开 `.dmg`，将 **`ScrollSplit.app`** 拖入 **`Applications（应用程序）`** 文件夹。
3. 启动 **`ScrollSplit.app`**。

> **关于 macOS 首次打开提示（Gatekeeper）**：由于本开源项目未购买付费 Apple Developer ID 证书进行公证，从网络下载后首次打开可能会提示「已损坏」或「无法验证开发者」。在终端执行一次以下命令移除下载隔离标记即可正常打开：
> ```bash
> xattr -dr com.apple.quarantine /Applications/ScrollSplit.app
> ```
> 或者采用下方方式二本地编译安装（不会触发网络下载隔离）。

### 方式二：从源码构建

需要 macOS 13.0+ 以及 Xcode / Swift 6.0+ 命令行工具：

```bash
git clone https://github.com/jinchunyang97/ScrollSplit.git
cd ScrollSplit

# 1. 运行单元测试
swift test

# 2. 编译签名并安装到 /Applications/ScrollSplit.app
./scripts/build-app.sh --install

# 3. 启动应用
open /Applications/ScrollSplit.app
```

> `./scripts/build-app.sh` 会自动检测本机钥匙串中的 `Apple Development` / `Developer ID Application` 证书进行签名（若无则回退至 ad-hoc 签名），避免本地重新编译后丢失辅助功能权限。

---

## 首次权限配置

1. 首次启动时，系统会弹出**辅助功能**授权提示。
2. 在 **系统设置 → 隐私与安全 → 辅助功能**（新版 macOS 显示为 **设备控制和数据访问**）中打开 **`ScrollSplit`** 开关。
3. 授权后 1.5 秒内自动生效，无需重启。
4. 建议在菜单栏勾选 **「开机自动启动」**，之后即可长期无感运行。

---

## 常见问题

### 能不能不用权限就实现鼠标和触控板独立方向？

**不行，这是 macOS 系统安全架构的硬性限制。**

在 macOS 上，凡是要全局拦截并按设备修改滚轮事件，必须使用 CoreGraphics 主动事件监听（`CGEventTap`），系统强制要求用户授予 **辅助功能（TCC Accessibility）** 权限——LinearMouse、Mos、Scroll Reverser、Mac Mouse Fix 等所有同类工具都需要这一权限。其他层级（如 `IOHIDManager` 只读且受输入监控限制，DriverKit 系统扩展则需要付费开发者权限和更重的系统扩展审批）也无法免权限实现。

真正免权限的办法只有两种：
1. 使用带**板载存储**的鼠标（部分罗技 / 雷蛇型号），在固件层直接写入反转配置；
2. 仅切换系统自带的全局「自然滚动」（会同时改变触控板和鼠标）。

### Apple 妙控鼠标（Magic Mouse）怎么识别？

Apple 妙控鼠标表面为连续触控面而非机械滚轮，系统上报特性与触控板一致，因此默认保持自然滚动；常规 USB / 蓝牙 / 2.4G 滚轮鼠标均自动识别为鼠标滚轮。

---

## 系统要求

- macOS 13.0 (Ventura) 及以上
- 支持 Apple Silicon (M 系列) 与 Intel Mac

---

## 项目结构

```text
ScrollSplit/
├── Package.swift
├── .github/workflows/
│   ├── ci.yml                     # 自动运行 macOS 单元测试
│   └── release.yml                # 打标签后自动构建通用版 .dmg/.zip 并发布 Release
├── scripts/
│   ├── build-app.sh               # Release 构建、图标生成、签名及 .dmg/.zip 打包
│   └── generate-icon.swift        # 使用 CoreGraphics 生成 AppIcon.icns
├── Sources/
│   ├── ScrollSplitCore/
│   │   ├── ScrollDirection.swift       # 滚动方向、设备类型与诊断结构
│   │   ├── ScrollSettings.swift        # 偏好设置持久化与系统自然滚动读取
│   │   ├── ScrollEventProcessor.swift  # 设备分类、反转决策与安全 CGEvent 更新
│   │   └── ScrollEventTap.swift        # CGEventTap 生命周期与超时/休眠自愈
│   └── ScrollSplitApp/
│       ├── main.swift
│       ├── AppDelegate.swift           # 极简菜单栏开关、单实例保护与权限自动激活
│       ├── LaunchAtLoginManager.swift  # SMAppService 开机自启
│       └── Localization.swift          # 中英文自动本地化
└── Tests/
    └── ScrollSplitCoreTests/
        └── ScrollSplitCoreTests.swift  # 核心逻辑与真实 CGEvent 单元测试
```

---

## License

MIT License. See [LICENSE](LICENSE).
