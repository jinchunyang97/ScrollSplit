# ScrollSplit

极简原生 macOS 菜单栏工具，彻底解决切换**触控板**与**外接鼠标**时滚动方向冲突的问题。

无需任何复杂配置，只有一个开关：
- **触控板**：自然滚动（双指上推，内容向上）
- **鼠标滚轮**：传统滚动（滚轮向下，页面向下）

无论 macOS 系统设置中的「自然滚动」当前是开启还是关闭，**ScrollSplit** 都会自动读取并适配系统配置，插拔鼠标再也不用手动切方向。

---

## 核心特性

- **极简菜单栏**：只保留一个总开关（`启用（触控板自然 · 鼠标传统）`）、`开机自动启动` 和 `退出`，不驻留 Dock、无多余窗口。
- **零依赖原生实现**：纯 Swift + AppKit + CoreGraphics (`CGEventTap`)，内存占用极低。
- **自动适配系统设置**：监听 `com.apple.swipescrolldirection`（`SwipeScrollDirectionDidChangeNotification`），无论系统「自然滚动」开或关，始终维持「触控板自然 + 鼠标传统」。
- **精准区分设备与全字段更新**：基于 `scrollWheelEventIsContinuous`、`scrollPhase`、`momentumPhase` 区分触控板与离散鼠标滚轮，并完整更新垂直与水平轴的 `DeltaAxis` / `FixedPtDeltaAxis` / `PointDeltaAxis`，兼容原生应用、浏览器、Electron 与终端。
- **休眠/超时自愈 & 单实例保护**：自动处理事件监听超时及休眠唤醒恢复；内置单实例保护，防止重复启动导致双重反转。

---

## 系统要求

- macOS 13.0 (Ventura) 及以上
- 编译需要 Xcode / Swift 6.0+ 命令行工具

---

## 快速构建与安装

```bash
git clone https://github.com/jinchunyang97/ScrollSplit.git
cd ScrollSplit

# 1. 运行单元测试
swift test

# 2. 编译打包并安装到 /Applications/ScrollSplit.app
./scripts/build-app.sh --install

# 3. 启动应用
open /Applications/ScrollSplit.app
```

> `./scripts/build-app.sh` 会自动检测本机钥匙串中的 Apple Development / Developer ID 证书进行签名（若无则回退到 ad-hoc 签名），避免重编译后反复失效辅助功能权限。

---

## 首次权限配置

首次启动时系统会弹出辅助功能授权提示：
1. 在 **系统设置 → 隐私与安全 → 辅助功能（设备控制和数据访问）** 中开启 `ScrollSplit`。
2. 授权后 1.5 秒内自动生效，无需重启。
3. 建议在菜单栏勾选 **「开机自动启动」**，之后即可长期无感运行。

> **说明**：Apple 妙控鼠标（Magic Mouse）表面为连续触控面，与触控板一致，归类为连续触控设备（保持自然滚动）；常规滚轮鼠标（USB / 蓝牙 / 2.4G）自动识别为鼠标滚轮。

---

## 项目结构

```text
ScrollSplit/
├── Package.swift
├── scripts/
│   ├── build-app.sh              # 编译 Release、生成图标、签名打包（支持 --install）
│   └── generate-icon.swift       # 使用 CoreGraphics 生成应用图标 (.icns)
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
