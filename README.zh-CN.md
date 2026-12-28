# CastRemote

[English](README.md) · [简体中文](README.zh-CN.md)

把 ¥15 / $3 的 **Chromecast 语音遥控器（G9N9N）** 变成 macOS 躺平 Vibe Coding 控制器（按住说话写代码 + 回车发送 + 退格 + 切应用 + 侧键连滚 + 一键直达常用 App）——**连全网劝退的 `A0 / FW 26.7-GLOBAL` 固件也能零花钱在 macOS 26.2 上完整救活，单 App 开箱即用、零遥测、零付费驱动。**

<!--
10 秒实拍 GIF 预留位（建议分镜）：
1. 0–3s：按遥控器语音键口述写代码，展示自动切虚拟麦并上屏、松手自动恢复 MacBook 麦
2. 3–6s：按住侧面音量 +/- 键，丝滑连续滚动长代码或文档
3. 6–10s：点按 YouTube / Netflix / 信源键，一键秒切 Chrome / 微信 / Obsidian（或 Cursor）
录制完成后保存为 Resources/demo.gif 并嵌入此处。
-->

## 为什么做 CastRemote

| 能力 | macOS 26.2 原生 + `FW 26.7` | 常见通用映射工具 / 付费方案 | CastRemote（MIT，纯本地） |
| --- | --- | --- | --- |
| `FW 26.7-GLOBAL` 1 字节短报文 | 在 `IOHID` 之前被系统丢弃 | macOS 26.2 上按键失灵 | 纯内存 `BTLEServer` 日志流兜底救活 |
| 合盖休眠 / 待机自动重连 | 经常断连需手动重配 | 不稳定 | CoreBluetooth pending connect 持久等待重连 |
| 侧键连续滚轮 | 只能调音量 | 在 165ms 脉冲下卡顿/连发失败 | 针对 165ms 脉冲调优（120px 首步 + 90ms 连滚） |
| 平时 MacBook / AirPods 麦克风 | 无 | 常被长期占用或混音 | 独立麦自动切换：说话才切、说完即恢复 |
| 语音输入工具支持 | 无 | 单一输入法 | 豆包（自动对齐）/ 系统听写 / Typeless / Superwhisper / 自定义 |
| 一键直达 App | 需另装脚本/常驻进程 | 需额外配置热键工具 | 内置 `NSWorkspace` 启动器，UI 里直接选任意 `.app` |
| 隐私与遥测 | 无 | 视工具而定 | 零网络请求、零埋点统计 |

## 我们如何零花钱救活被全网劝退的 `A0 / FW 26.7-GLOBAL` 遥控器

在闲鱼/二手市场花十几块钱买到的 Google TV Chromecast 遥控器（`VID 0x18D1`, `PID 0x9450`），很多都是 `A0 / FW 26.7-GLOBAL` 批次。在 macOS 26.2 上，它的 ATVV 蓝牙语音能连上，但所有按键几乎全灭。我们在真机上逐层抓包、对照系统日志和 IOKit 源码，逐个打通了 4 处底层卡点：

```mermaid
flowchart LR
    Remote["Chromecast G9N9N (FW 26.7-GLOBAL)"] -->|ATVV BLE 语音| BLE["BLEBridge + ADPCMDecoder"]
    BLE -->|16kHz PCM| Pipe["AudioPipe (独立麦自动切换)"]
    Pipe -->|vRemoteDr 2ch| Voice["豆包 / 系统听写 / Typeless / Superwhisper"]

    Remote -->|BLE GATT Report ID #1| Stack["bluetoothd + BTLEServer"]
    Stack -->|原生 HID 可用| IOHID["ChromecastRemoteHIDBridge (IOHIDManager)"]
    Stack -->|macOS 26.2 丢弃短包| Log["ChromecastBTLEServerLogMonitor (纯内存 NDJSON)"]
    Log -->|150ms 双向乱序缓冲| IOHID
    IOHID -->|CGEvent + 绑定鼠标坐标| Scroll["ContinuousScrollSession & 按键事件"]
    IOHID -->|NSWorkspace| Apps["内置一键打开 App"]
```

### 1. 绕过 macOS 26.2 加密死锁与 `IOHIDFamily` 短报文丢弃

实机抓取 `com.apple.bluetooth` 日志发现，macOS 26.2 对 `FW 26.7` 会报 `Not creating HID device as the link is not encrypted`，同时 `IOHIDFamily` 会把遥控器发出的 1 字节 Report ID #1 短报文在进入用户态 `IOHIDManager` 前直接丢弃。

- **59 行纯内存描述文件**：App 内置 [`Profiles/CastRemote-Bluetooth-Logging.mobileconfig`](Profiles/CastRemote-Bluetooth-Logging.mobileconfig)，只对 `com.apple.bluetooth` 子系统开启内存级 `Debug` 与 `Enable-Private-Data`，**不含任何 `Persist` 写盘配置**，随时可在「系统设置 → 设备管理」一键删除。
- **0–1ms `BTLEServer` 实时流 + 150ms 双向对称乱序缓冲**：[`ChromecastBTLEServerLogMonitor.swift`](Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift) 用窄过滤谓词实时读取 `/usr/bin/log stream --level debug --style ndjson`，严格按已保存的遥控器 UUID 归属设备；针对 `bluetoothd` 与 `BTLEServer` 异步输出导致的日志行倒序及 `-1ms` 时间戳抖动，在两侧对称维护 150ms 匹配窗口，避免漏按和松手包丢失导致的卡键。
- **原生 HID 自动让位 + `<private>` 状态灯**：只要原生 `IOHIDDevice` 恢复挂载，日志兜底通道立即停止，绝不双发；UI 的「语音与系统」页会直接检查 `/Library/Preferences/Logging/Subsystems/com.apple.bluetooth.plist` 与实时 `<private>` 信号，明确提示兼容状态。

### 2. 修复 `0x01` 电源键在短包里被误吞的边界 Bug

原生 `IOHID` 回调里的报文常带 Report ID 前缀（`0x01`），常规代码会切掉首字节 `0x01`。但 `BTLEServer` 日志把 Report ID 单独打印（`Updated input report for ID #1`），报文体是纯 payload（电源键为 `0x01` 或 `0x0100`）。如果复用同一段去前缀逻辑，电源键会被直接吞掉。[`ChromecastRemoteHIDBridge.swift`](Sources/CastRemote/ChromecastRemoteHIDBridge.swift) 将两条通道拆清，`BTLEServer` 路径保留原始 payload，确保电源键可靠触发锁屏。

### 3. 实机时间戳逆向 `FW 26.7` 侧键 165ms 脉冲，调出丝滑连滚

逐毫秒抓包发现：`FW 26.7` 长按侧面音量＋/－键时，硬件不会维持持续按下状态，而是每 300ms 循环发送一次 **165ms 按下（DOWN）+ 135ms 松手（UP）** 脉冲。传统 180ms 连发延迟在每个脉冲结束前根本来不及触发。

[`ContinuousScrollSession`](Sources/CastRemote/RemoteMappingSupport.swift) 针对该脉冲参数调优：
- **120 px 首步**：按下瞬间立刻滚动约 5–6 行，轻点也有清晰反馈；
- **90 ms 连滚起步**：稳定落在 165ms 脉冲窗口内，按住立刻进入连续滚动；
- **32 px / 25 ms 步进（约 40Hz）**：连续滚动顺手不飘；
- **显式绑定鼠标当前坐标**（`event.location = cursorLocation`），支持 UI 一键反转滚动方向，并内置 10 秒安全超时与断连立即停止机制，防止蓝牙丢松手包导致失控滚动。

### 4. 原生左右 Option 硬件位对齐 + 独立麦无感切换

豆包输入法等工具会校验 `IOKit/hidsystem/IOLLEvent.h` 中的设备级左右修饰位（左 Option 为 `0x3A / 0x80020`，右 Option 为 `0x3D / 0x80040`），仅发通用 `.maskAlternate` 无法命中左右区分快捷键。

- [`InputTrigger.swift`](Sources/CastRemote/InputTrigger.swift) 原生补全 Option / Command / Control / Shift 的左右硬件位，同时支持组合键（如 Superwhisper 的 `⌥Space`）与双击 Fn（macOS 系统听写），并在本地只读检测豆包当前绑定的快捷键，提供「一键对齐」按钮（未安装豆包时静默容错）。
- [`AudioPipe.swift`](Sources/CastRemote/AudioPipe.swift) 默认启用**独立麦自动切换模式**：闲时不占用 MacBook 内置麦或 AirPods；按下遥控器语音键时自动将系统默认输入切到 `vRemoteDr 2ch`，结束或退出时自动恢复原输入设备（若 AirPods 中途断开则自动回退到内置麦）。

## Vibe Coding 预设（默认开箱映射）

在「遥控器」页点击 **Vibe Coding 预设**，一键配齐躺平写代码键位：

| 遥控器按键 | 默认动作 | 说明 |
| --- | --- | --- |
| 语音键（麦克风） | 语音输入触发 | 独立麦自动切换，闲时不占本机麦 |
| 确认键（OK） | Return（回车发送） | 直接提交 Prompt / 确认 |
| 返回键 | Escape | 退出弹窗 / 取消 |
| 静音键 | Delete（退格删除） | 快速删字 |
| Home 键 | 切换应用（`⌘Tab`） | 弹出期间可直接用左右方向键选窗口 |
| 方向圆环 | 方向键（`↑ ↓ ← →`） | 选菜单、翻历史、移光标 |
| 侧面音量＋ / － | 向上 / 向下连续滚轮 | 适配 165ms 脉冲，支持一键反转方向 |
| YouTube / Netflix / 信源 | 一键切 App 1 / 2 / 3 | 默认 Chrome / 微信 / Obsidian，UI 内可随时换成 Cursor / VS Code / 终端或任意 `.app` |
| 电源键 | 锁屏（`⌃⌘Q`） | 带 `loginwindow` 所需硬件位，离开工位一键锁屏 |

内置 5 套语音工具预设：**豆包输入法**、**macOS 系统听写**、**Typeless**、**Superwhisper**、**自定义**（任意修饰键或录制组合键）。同时兼容 **X6-Remote**（`1D5A:C081`）。

## 3 步极速上手

### 第 1 步：构建安装 App 与虚拟音频驱动

环境要求：macOS 12.0+（已在 Apple Silicon macOS 26.2 实机验证），已安装 Xcode Command Line Tools（`xcode-select --install`）。

```bash
git clone https://github.com/cassieliang6709/cast-remote.git
cd cast-remote

# 编译 Release 版本并生成可分发的 dist/CastRemote-1.0.0.dmg
./Scripts/build-dmg.sh

# 或直接安装到 ~/Applications/CastRemote.app
./Scripts/install-app.sh
```

若使用遥控器麦克风语音输入，需要按需在本地生成 `vRemoteDriver.driver`（遵循 BlackHole GPL v3 协议，本仓库不直接分发二进制驱动）：

```bash
brew install blackhole-2ch
./Driver/build-driver.sh
sudo ./Driver/install-driver.sh
```

### 第 2 步：授予 4 项 macOS 系统权限

启动 `CastRemote.app`，在 **系统设置 → 隐私与安全性** 中勾选：
1. **蓝牙**（连接遥控器语音与自动重连）
2. **辅助功能**（合成语音触发键、滚轮与切换应用）
3. **输入监控**（读取原生 HID 报文与拦截冲突搜索键）
4. **麦克风**（仅切到「双麦混音」模式时需要）

### 第 3 步：仅针对 macOS 26.2 的 `FW 26.7` 按键无响应，一键安装纯内存描述文件

在 CastRemote 的 **语音与系统 → 26.7 短报告兼容** 点击 **安装描述文件**，App 会打开内置的 [`Profiles/CastRemote-Bluetooth-Logging.mobileconfig`](Profiles/CastRemote-Bluetooth-Logging.mobileconfig) 并直达 **系统设置 → 设备管理** 完成确认。安装后状态灯变为绿色「已解锁（纯内存）」。

## 本地测试与构建命令

```bash
# 离线单元测试（ATVV 解码、BTLEServer 乱序缓冲、0x01 电源键、左右 Option 硬件位、
# 165ms 脉冲滚轮状态机、Vibe Coding 预设、豆包解析容错、音频回退）
./Scripts/run-self-tests.sh

# 语音会话状态机自测（Debug 构建）
swift build --disable-sandbox
.build/debug/CastRemote --voice-session-self-test

# 打包签名 Release App 并生成 DMG（产物在 dist/）
./Scripts/build-dmg.sh
```

本地打包使用稳定的 ad-hoc 签名要求 `identifier "site.liangyue.cast-remote"`，重新构建安装后无需反复重新勾选辅助功能和输入监控权限。

## 适用边界与隐私说明

- **仅支持 macOS**：基于 AppKit、CoreBluetooth、CoreAudio 与 CoreGraphics 构建。
- **零遥测、纯本地**：不发起任何网络请求、不含任何统计或更新检查，所有配置保存在 `~/Library/Application Support/CastRemote/config.json`。
- **描述文件影响面**：内置 `.mobileconfig` 仅针对 `com.apple.bluetooth` 在内存中开启实时日志，不写磁盘，不需要时可在系统设置里一键移除。

## 开源协议与致谢

- **CastRemote 应用源码**：遵循 [MIT License](LICENSE)。
- **上游与灵感致谢**：基于 [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter)（MIT）演进，并感谢 [fanxeon/mi-ao](https://github.com/fanxeon/mi-ao)（MIT）、[b0o/ATVVoice](https://github.com/b0o/ATVVoice)（MIT）与 Google Voice over BLE v1.0 规范；macOS 26.2 纯内存蓝牙日志兜底思路受社区 **kkMic** 讨论启发。完整声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- **虚拟音频驱动协议边界**：`vRemoteDriver.driver` 由用户在本地通过 [`Driver/build-driver.sh`](Driver/build-driver.sh) 基于 [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 0.4.1 生成，继续遵循 **GNU GPL v3**；本仓库不包含任何已编译的驱动二进制文件。
