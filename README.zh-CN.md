<div align="center">

# ReCast

**把 ¥10–15 的 Chromecast 电视遥控器，变成 Mac 躺平写代码手柄。**

按住说话转文字、OK 回车发送、侧键连续滚长代码、一键切 App，在 macOS 上按键失灵的 `26.7` 固件也能免费救活。

[English](README.md) · [简体中文](README.zh-CN.md)

![macOS 12+](https://img.shields.io/badge/macOS-12%2B-1D1D1F?style=flat-square)
![MIT License](https://img.shields.io/badge/License-MIT-2E8B57?style=flat-square)
![Zero Telemetry](https://img.shields.io/badge/Telemetry-Zero-6E6E73?style=flat-square)

</div>

<p align="center">
  <img src="./Resources/readme-cover-zh.png" width="600" alt="ReCast 封面：白色 Chromecast 语音遥控器放在 Mac 桌面示意图旁，按住遥控器说的话出现在 Codex 里">
</p>

<p align="center">
  <img src="./Resources/remote-keymap-zh.svg" width="100%" alt="ReCast Vibe Coding 遥控器默认键位图：语音输入、回车发送、退格删除、切换应用、侧键连滚、一键切 Chrome 微信 Obsidian 与锁屏">
</p>

<!--
10 秒实拍 GIF 预留位：
1. 0–3s：按遥控器语音键口述写代码，展示自动切麦上屏、松手还回 MacBook 麦
2. 3–6s：按住侧面音量 +/- 键，长代码连续滚动
3. 6–10s：点按 YouTube / Netflix / 信源键，秒切 Chrome / 微信 / Obsidian
录制后保存为 Resources/demo.gif 并放在上方键位图之前。
-->

## 为什么值得装一个

1. 窝在椅子上就能语音写代码。按住麦克风键说话，按 OK 直接回车发给 AI，说错了按静音键删掉，看长代码按住侧面音量键连续滚动。
2. 平时不抢 AirPods 和 MacBook 麦克风。空闲时不碰系统音频输入，只在按住遥控器说话的几秒切过去，松手立刻切回。
3. 免费救活在 macOS 26.2 上按键失灵的 ¥10–15 `FW 26.7` 遥控器。不用买付费驱动，也不用降级系统，合盖休眠醒来自动重连。
4. 单个 App 开箱即用，不联网、无统计。在界面里就能把快捷键绑到任意 macOS 应用（Codex、VS Code、Terminal、Chrome、微信、Obsidian），不用另装热键脚本；内置豆包输入法、macOS 系统听写、Typeless、Superwhisper 预设，也支持自定义快捷键和 X6 遥控器。

## 3 步用起来

1. **下载并拖进应用程序。** 到 [GitHub Releases](https://github.com/cassieliang6709/ReCast/releases) 下载 `CastRemote-1.0.0.dmg`，把应用拖进「应用程序」打开。App 和安装包目前仍叫 CastRemote，是这个项目之前的名字。
2. **套用预设并授予权限。** 在「遥控器」页点 **Vibe Coding 预设**，按提示勾上蓝牙、辅助功能和输入监控权限，再选好你的语音工具。第一次打开时系统会询问麦克风权限，点 **允许**；如果点了不允许，在「遥控器」页顶部的提示条里点 **打开系统设置**，再打开 CastRemote 的开关。如果 `26.7` 固件在 macOS 26.2 上按键没反应，切到「语音与系统」点 **安装描述文件**，启用纯内存蓝牙日志即可恢复按键。
3. **拿起遥控器开说。** 按住语音键说话，按 OK 发送，按住侧面音量键滚一下页面试试。

> **第一次打开会被系统拦下：** v1.0.0 的 DMG 用的是临时自签名（ad-hoc），没有经过 Apple 公证。先双击打开一次，再到「系统设置 → 隐私与安全性」点 **仍要打开**，也可以按下面的开发者指南自己编译。

> 遥控器语音需要本机有一个虚拟麦克风（`vRemoteDr 2ch`）。DMG 里不包含它。如果之前没装过，先 clone 本仓库，再运行下面开发者指南里生成虚拟麦克风的 4 条命令，不需要编译 App。

> **兼容性：** v1.0.0 的 DMG 只支持 Apple Silicon（`arm64`），不能在 Intel Mac 上运行；在 Intel 上从源码编译未经验证。X6 遥控器走原生 HID，不需要安装蓝牙描述文件，但语音同样要用这个虚拟麦克风。Vibe Coding 预设只设置 Chromecast 的按键，X6 的按键要在「遥控器」页自己绑定。

<details>
<summary>从源码编译 / 本地构建虚拟麦克风驱动 / 运行自检（开发者指南）</summary>

环境要求：macOS 12.0+（已在 Apple Silicon macOS 26.2 实机验证）和 Xcode Command Line Tools（`xcode-select --install`）。

```bash
git clone https://github.com/cassieliang6709/ReCast.git
cd ReCast

# 编译签名版 App 并生成 dist/CastRemote-1.0.0.dmg
./Scripts/build-dmg.sh

# 或编译后直接安装到 ~/Applications/CastRemote.app
./Scripts/package-app.sh
./Scripts/install-app.sh
```

在本地基于 BlackHole 2ch 生成虚拟麦克风驱动（遵守 BlackHole GPL v3 协议，本仓库不直接分发二进制驱动）。以下命令在 clone 下来的 `ReCast` 目录里运行。生成脚本支持 BlackHole 2ch 0.5.0 和 0.6.0 到 0.7.1，包括 Homebrew 现在装的 0.7.1。已经装了其中一个版本的话，跳过前两条命令。遇到其他版本，脚本会停下来并告诉你该装哪个：

```bash
curl -fLO https://existential.audio/downloads/BlackHole2ch.v0.5.0.pkg
sudo installer -pkg BlackHole2ch.v0.5.0.pkg -target /
./Driver/build-driver.sh
sudo ./Driver/install-driver.sh
```

运行离线自检：

```bash
./Scripts/run-self-tests.sh
swift build --disable-sandbox
.build/debug/CastRemote --voice-session-self-test
```

</details>

## 怎么免费救活 ¥10–15 的 `FW 26.7` 遥控器

做 ReCast 的起因很简单：给 Codex 发两句话，也得从椅背上坐起来打字。我花十来块钱买了只二手 Chromecast 遥控器（`G9N9N`），到手正好是 `A0 / FW 26.7-GLOBAL` 批次。连上 macOS 26.2 后，麦克风能收音，但所有按键都没有反应。翻了实时蓝牙日志后，发现问题出在 4 个地方：

<p align="center">
  <img src="./Resources/readme-mechanism-zh.png" width="600" alt="两张原理图。上：macOS 26.2 丢弃遥控器的按键短包，ReCast 从纯内存蓝牙日志里捞回。下：音量键按下 165ms、松开 135ms 循环，90ms 起步能触发连滚，180ms 永远来不及">
</p>

1. **按键早就到了 Mac，只是系统给它打了码。** 这只遥控器的蓝牙链路没有加密，macOS 26.2 因此拒绝为它创建标准 HID 输入设备（系统日志原文是 `Not creating HID device as the link is not encrypted`），普通 App 收不到它发来的 1 字节按键包。往下一层看蓝牙实时日志，每次按键都送达了，只是默认被遮成了 `<private>`。一次抓取的 22 条按键报告里，有 20 条从 `bluetoothd` 到 `BTLEServer` 不超过 1 毫秒。ReCast 内置了一份 59 行的蓝牙日志描述文件，只在内存生效、不写硬盘，不用时可在系统设置里移除。揭开遮罩后，再用 150 毫秒窗口把偶尔倒序的两行日志配对，免费找回全部按键。原生 HID 通道一旦恢复，日志监听会自动退让，不会连按两次。
2. **长按音量键滚不动，因为遥控器每 0.3 秒松手一次。** 逐毫秒看时间戳才发现，长按 `26.7` 侧键时硬件并没有一直按住，而是循环发「按 165 毫秒 + 松 135 毫秒」的脉冲，常见 180 毫秒的连发延迟永远赶在触发前被打断。把首步滚动调到 120 像素、连滚起步压到 90 毫秒，再把滚轮坐标绑在当前鼠标位置，侧键就能连续滚长代码了。
3. **语音键唤不醒豆包，因为豆包区分左右 Option 键。** 发普通 Option 键时它没有反应，查苹果 IOKit 定义才确认，输入法会校验左手还是右手 Option 的硬件标记位。补全左右手硬件位后，还加了本地只读检测，点一下就能和当前热键保持一致。
4. **电源键失灵，因为它的键值刚好是 `0x01`。** 原生蓝牙 HID 回调开头经常带一个报告编号字节 `0x01`，常规解析会顺手切掉首字节。巧的是 `26.7` 电源键本身的数据也是 `0x01`，蓝牙日志里编号头和数据本来就是分开的，再切一次就把电源键误删了。把两条解析路径分开后，一键锁屏就恢复了。

<details>
<summary>底层架构图、字节对照与源码位置</summary>

```mermaid
flowchart LR
    Remote["Chromecast G9N9N (FW 26.7)"] -->|ATVV BLE 语音| BLE["BLEBridge + ADPCMDecoder"]
    BLE -->|16kHz PCM| Pipe["AudioPipe (独立麦自动切换)"]
    Pipe -->|vRemoteDr 2ch| Voice["豆包 / 系统听写 / Typeless / Superwhisper"]

    Remote -->|BLE GATT Report #1| Stack["bluetoothd + BTLEServer"]
    Stack -->|原生 HID 可用| IOHID["ChromecastRemoteHIDBridge"]
    Stack -->|macOS 26.2 丢弃短包| Log["ChromecastBTLEServerLogMonitor"]
    Log -->|150ms 双向对称缓冲| IOHID
    IOHID -->|CGEvent + 绑定鼠标坐标| Scroll["ContinuousScrollSession & 按键事件"]
    IOHID -->|NSWorkspace| Apps["内置一键打开 App"]
```

| 模块 | 关键参数与实现 | 源码位置 |
| --- | --- | --- |
| 纯内存蓝牙描述文件 | 59 行，仅 `com.apple.bluetooth`，开启 `Enable-Private-Data` 与 `Debug`，无 `Persist` 写盘 | [`Profiles/CastRemote-Bluetooth-Logging.mobileconfig`](Profiles/CastRemote-Bluetooth-Logging.mobileconfig) |
| 双向乱序日志归属 | 150ms 对称窗口关联 `bluetoothd` GATT 分发与 `BTLEServer` Report #1，按已保存 UUID 过滤 | [`Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift`](Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift) |
| 电源键 `0x01` 保护 | `BTLEServer` 路径保留原始 payload，仅原生 `IOHID` 回调去 Report ID 前缀 | [`Sources/CastRemote/ChromecastRemoteHIDBridge.swift`](Sources/CastRemote/ChromecastRemoteHIDBridge.swift) |
| 165ms 脉冲平滑连滚 | `120px` 首步、`90ms` 起步、`32px / 25ms`（约 40Hz）、`event.location = cursorLocation`、10 秒超时与一键反转 | [`Sources/CastRemote/RemoteMappingSupport.swift`](Sources/CastRemote/RemoteMappingSupport.swift) |
| 左右修饰键硬件位 | `IOLLEvent.h` 侧位掩码（左 ⌥ `0x3A / 0x80020`，右 ⌥ `0x3D / 0x80040`），5 套语音预设 + 豆包一键对齐 | [`Sources/CastRemote/InputTrigger.swift`](Sources/CastRemote/InputTrigger.swift) |
| 独立麦自动切换 | 仅按下语音键时切默认输入到 `vRemoteDr 2ch`，松手自动恢复（AirPods 断连自动回退内置麦） | [`Sources/CastRemote/AudioPipe.swift`](Sources/CastRemote/AudioPipe.swift) |
| 休眠自动重连 | 保持 CoreBluetooth pending connect 持久等待，同时并行扫描并在连上后停扫 | [`Sources/CastRemote/BLEBridge.swift`](Sources/CastRemote/BLEBridge.swift) |

</details>

## 永久免费开源与支持

源码与 macOS 安装包采用 **MIT 协议**，无订阅、无广告、不联网。

如果它救活了你抽屉里吃灰的遥控器，欢迎给仓库点个 **Star**；遇到其他固件、语音工具或系统问题，可以直接提 [Issue](https://github.com/cassieliang6709/ReCast/issues) 反馈，也可以微信扫码请我喝杯咖啡：

<p align="center">
  <img src="./Resources/wechat-reward.jpg" alt="微信赞赏码 · 请我喝杯咖啡" width="220" />
</p>

## 致谢与协议

- **ReCast 应用本体**：[MIT License](LICENSE)。
- **上游与社区致谢**：基于 [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter)（MIT）开发，感谢 [fanxeon/mi-ao](https://github.com/fanxeon/mi-ao)（MIT）、[b0o/ATVVoice](https://github.com/b0o/ATVVoice)（MIT）及 Google Voice over BLE v1.0 规范；macOS 26.2 纯内存蓝牙日志思路受社区 **kkMic** 讨论启发。详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- **虚拟音频驱动协议**：`vRemoteDriver.driver` 由用户通过 [`Driver/build-driver.sh`](Driver/build-driver.sh) 基于本机 [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 2ch 生成，仍采用 **GNU GPL v3**；本仓库不包含任何已编译驱动二进制文件。
