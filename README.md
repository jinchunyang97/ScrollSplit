# ScrollSplit

轻量级原生 macOS 菜单栏工具，彻底解决切换**触控板**与**外接鼠标**时滚动方向冲突的问题。

开箱即用，默认即可实现最符合直觉的组合：
- **触控板**：自然滚动（双指上推，内容向上）
- **鼠标滚轮**：传统滚动（滚轮向下，页面向下）

无论 macOS 系统设置中的「自然滚动」当前是开启还是关闭，**ScrollSplit** 都会自动读取系统配置并计算是否需要反转，插拔鼠标或切换设备再也不需要手动调整系统设置。

---

## 核心特性

- **零依赖原生实现**：纯 Swift + AppKit + CoreGraphics (`CGEventTap`)，内存占用极低，不驻留 Dock。
- **自动适配系统设置**：监听 `com.apple.swipescrolldirection`（`SwipeScrollDirectionDidChangeNotification`），不管系统「自然滚动」是开还是关，默认始终保持「触控板自然 + 鼠标传统」。
- **精准区分设备**：基于 `scrollWheelEventIsContinuous`、`scrollPhase` 与 `momentumPhase` 区分触控板（连续触摸）与外接鼠标滚轮（离散刻度），触控板原生手势与惯性滚动不受干扰。
- **全字段无损反转**：同时正确更新 `DeltaAxis`、`FixedPtDeltaAxis` 与 `PointDeltaAxis`（垂直与水平轴），兼容 Safari、Chrome、Electron、VS Code、终端与各类原生应用。
- **休眠/超时自愈**：自动处理 macOS 事件监听超时（`tapDisabledByTimeout`）及休眠唤醒恢复。
- **内置滚动测试窗口**：实时显示识别到的设备类型与反转前后的滚动增量，并附带滚动测试区与核心逻辑自检。
- **开机自启 & 单实例保护**：使用原生 `SMAppService` 管理开机自启；内置单实例保护，防止重复启动导致双重反转。

---

## 系统要求

- macOS 13.0 (Ventura) 及以上
- 编译需要 Xcode / Swift 6.0+ 命令行工具

---

## 快速构建与运行

```bash
git clone https://github.com/jinchunyang97/ScrollSplit.git
cd ScrollSplit

# 1. 运行单元测试
swift test

# 2. 构建并打包 ScrollSplit.app（输出到 dist/ScrollSplit.app）
./scripts/build-app.sh

# 3. 启动应用
open dist/ScrollSplit.app
```

如需长期使用，可将 `dist/ScrollSplit.app` 拖入 `/Applications` 文件夹，并在菜单栏勾选「开机自动启动」。

---

## 首次权限配置

由于拦截并修改全局滚轮事件需要 macOS 辅助功能权限：

1. 启动 `ScrollSplit.app` 后，点击顶部菜单栏图标 → 选择 **「授予辅助功能权限...」**。
2. 在 **系统设置 → 隐私与安全性 → 辅助功能** 中开启 `ScrollSplit`。
3. 授权完成后应用会在 1.5 秒内自动激活，无需重启。

> **说明**：Apple 妙控鼠标（Magic Mouse）表面为连续触控面，与触控板一致，归类为连续触控设备（默认保持自然滚动）。常规滚轮鼠标（USB / 蓝牙 / 2.4G）自动识别为鼠标滚轮。

---

## 项目结构

```text
ScrollSplit/
├── Package.swift
├── scripts/
│   ├── build-app.sh              # 编译 Release 二进制、生成图标、打包并签名 .app
│   └── generate-icon.swift       # 使用 CoreGraphics 生成应用图标 (.iconset -> .icns)
├── Sources/
│   ├── ScrollSplitCore/
│   │   ├── ScrollDirection.swift       # 滚动方向、设备类型与诊断数据结构
│   │   ├── ScrollSettings.swift        # 偏好设置持久化与系统自然滚动读取
│   │   ├── ScrollEventProcessor.swift  # 纯函数设备分类、反转决策与安全 CGEvent 字段更新
│   │   └── ScrollEventTap.swift        # CGEventTap 生命周期管理与超时/休眠自愈
│   └── ScrollSplitApp/
│       ├── main.swift
│       ├── AppDelegate.swift                 # 菜单栏图标、菜单交互与权限轮询
│       ├── ScrollTesterWindowController.swift # 实时滚动测试与诊断窗口
│       ├── LaunchAtLoginManager.swift        # SMAppService 开机自启
│       └── Localization.swift                # 中英文自动本地化
└── Tests/
    └── ScrollSplitCoreTests/
        └── ScrollSplitCoreTests.swift  # 核心逻辑与真实 CGEvent 单元测试
```

---

## License

MIT License. See [LICENSE](LICENSE).
