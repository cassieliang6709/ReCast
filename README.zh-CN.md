<div align="center">

# ReCast

**把 ¥10–15 块钱的 Chromecast 电视遥控器，变成 Mac 躺平写代码手柄。**

按住说话出字、OK 回车发送、侧键丝滑滚代码、一键切 App —— 连全网劝退的 `26.7` 固件也能零花钱救活。

[English](README.md) · [简体中文](README.zh-CN.md)

![macOS 12+](https://img.shields.io/badge/macOS-12%2B-1D1D1F?style=flat-square)
![MIT License](https://img.shields.io/badge/License-MIT-2E8B57?style=flat-square)
![Zero Telemetry](https://img.shields.io/badge/Telemetry-Zero-6E6E73?style=flat-square)

</div>

<p align="center">
  <img src="./Resources/readme-cover-zh.png" width="480" alt="ReCast 封面：白色 Chromecast 语音遥控器放在 Mac 桌面示意图旁，按住遥控器说的话出现在 Codex 里">
</p>

<p align="center">
  <img src="./Resources/remote-keymap-zh.svg" width="100%" alt="ReCast Vibe Coding 遥控器默认键位图：语音输入、回车发送、退格删除、切换应用、侧键连滚、一键切 Chrome 微信 Obsidian 与锁屏">
</p>

<!--
10 秒实拍 GIF 预留位：
1. 0–3s：按遥控器语音键口述写代码，展示自动切麦上屏、松手还回 MacBook 麦
2. 3–6s：按住侧面音量 +/- 键，长代码顺滑连续滚动
3. 6–10s：点按 YouTube / Netflix / 信源键，秒切 Chrome / 微信 / Obsidian
录制后保存为 Resources/demo.gif 并放在上方键位图之前。
-->

## 为什么值得装一个

1. 窝在椅子上就能用语音写代码。按住麦克风键说话，点中间 OK 直接回车发给 AI，说错了按静音键删掉，看长代码按住侧面音量键顺滑滚动。
2. 平时绝不抢你的 AirPods 和 MacBook 麦克风。闲着的时候完全不碰系统音频输入，只有按遥控器说话的那几秒才切过去，松手立刻还回来。
3. 零花钱救活全网劝退的 ¥10–15 `26.7` 遥控器。不用买付费第三方驱动，也不用折腾系统降级，合盖休眠醒来还会自动重连。
4. 单个 App 开箱即用，零联网、零统计。Chrome、微信、Obsidian、Codex 在界面里直接选，不用另装任何热键脚本；豆包输入法、macOS 系统听写、Typeless、Superwhisper 都配好了预设，同时也兼容 X6 遥控器。

## 3 步用起来

1. **下载拖进应用程序。** 到 [GitHub Releases](https://github.com/cassieliang6709/ReCast/releases) 下载 `CastRemote-1.0.0.dmg`，把应用拖进「应用程序」打开。
2. **点一下预设并授予权限。** 在「遥控器」页点 **Vibe Coding 预设**，按提示勾上蓝牙、辅助功能和输入监控权限。如果你手里是 `26.7` 固件且按键没反应，切到「语音与系统」点一下 **安装描述文件** 即可打开纯内存蓝牙开关。
3. **拿起遥控器开说。** 按住语音键说句话，按 OK 发送，按住侧面音量键滚一下页面试试。

> **第一次打开会被系统拦下：** v1.0.0 的 DMG 用的是 ad-hoc 签名，没有经过 Apple 公证。先双击打开一次，再到「系统设置 → 隐私与安全性」点 **仍要打开** 即可，也可以按下面的开发者指南自己编译。

> 遥控器语音需要本机有一个虚拟麦克风（`vRemoteDr 2ch`）。如果之前没装过，展开下面用两行命令基于 BlackHole 2ch 本地生成即可。

<details>
<summary>从源码编译 / 本地构建虚拟麦克风驱动（开发者指南）</summary>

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

在本地基于 BlackHole 2ch 生成虚拟麦克风驱动（遵守 BlackHole GPL v3 协议，本仓库不直接分发二进制驱动）：

```bash
brew install blackhole-2ch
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

## 一只 ¥10–15 的「废品」遥控器，是怎么被零花钱救活的？

做 ReCast 的起因很小：给 Codex 发两句话的提示词，我也得从椅背上坐起来打字。于是我花十来块钱买了只二手 Chromecast 遥控器（`G9N9N`），结果到手正是按键没反应的那一批。

在二手平台花十几块钱买 Google TV 遥控器，大概率会撞上全网劝退的 `A0 / FW 26.7-GLOBAL` 批次。连上 macOS 26.2 后，语音麦能通，但所有按键一片死寂。我们顺着系统日志一路破案，挖出了 4 个有意思的小真相：

<p align="center">
  <img src="./Resources/readme-mechanism-zh.png" width="640" alt="两张原理图。上：macOS 26.2 丢弃遥控器的按键短包，ReCast 从纯内存蓝牙日志里捞回。下：音量键按下 165ms、松开 135ms 循环，90ms 起步能触发连滚，180ms 永远来不及">
</p>

1. **按键在 1 毫秒内已经到了，只是系统给它打了码。** macOS 26.2 和 `26.7` 固件卡在加密死锁里，又把遥控器发来的 1 字节短包直接扔掉，普通 App 什么都收不到。但往底层翻一层蓝牙实时日志，就会发现每次按键都在 0–1 毫秒内送达了，只是默认被遮成了 `<private>`。于是我们内置了一份 59 行、只针对蓝牙且绝不写硬盘的纯内存开关（不用时可随时移除），揭开遮罩后再用 150 毫秒窗口把偶尔倒序的两行日志配对，零花钱找回全部按键（一旦原生通道恢复，它会自动退让，不会连按两次）。
2. **长按音量键为什么滚不动？因为遥控器每 0.3 秒偷偷松手一次。** 逐毫秒抓时间戳才发现，长按 `26.7` 侧键时硬件根本没一直按住，而是循环发「按 165 毫秒 + 松 135 毫秒」的脉冲。常见 180 毫秒的连发延迟永远赶在触发前就被打断了。我们把首步滚动调到 120 像素、连滚起步压到 90 毫秒，并把滚轮坐标直接绑在当前鼠标位置，侧键立刻变成顺滑滚轮。
3. **语音键为什么唤不醒豆包？因为豆包会认左手还是右手。** 发送普通 Option 键时豆包毫无反应。翻苹果 IOKit 定义才确认，豆包严格校验按下的是左手 Option 还是右手 Option 的硬件标记位。补全左右手硬件位后，顺手做了本地只读检测，点一下按钮就能和豆包当前热键自动保持一致。
4. **电源键为什么神秘消失？因为它刚好撞上了编号 `0x01`。** 原生蓝牙数据包开头经常带一个编号字节 `0x01`，常规代码会顺手把首字节切掉。巧的是 `26.7` 电源键本身的数据刚好也是 `0x01`，在纯数据日志通道里直接被一刀切没了。把两条解析通道拆开后，一键锁屏马上回来。

<details>
<summary>查看底层技术细节、字节对照与架构图（给硬核开发者）</summary>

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

代码与安装包**永久基于 MIT 协议免费开源**，不收订阅费、不插广告、不连网。

如果它救活了你抽屉里吃灰的遥控器，欢迎点亮右上角 **Star**，遇到其他固件或系统问题直接提 [Issue](https://github.com/cassieliang6709/ReCast/issues) 反馈，也可以微信扫码请我喝杯咖啡：

<p align="center">
  <img src="./Resources/wechat-reward.jpg" alt="微信赞赏码 · 请我喝杯咖啡" width="220" />
</p>

## 致谢与协议

- **ReCast 应用本体**：[MIT License](LICENSE)。
- **上游与社区致谢**：基于 [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter)（MIT）演进，感谢 [fanxeon/mi-ao](https://github.com/fanxeon/mi-ao)（MIT）、[b0o/ATVVoice](https://github.com/b0o/ATVVoice)（MIT）及 Google Voice over BLE v1.0 规范；macOS 26.2 纯内存蓝牙日志思路受社区 **kkMic** 讨论启发。详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- **虚拟音频驱动边界**：`vRemoteDriver.driver` 由用户通过 [`Driver/build-driver.sh`](Driver/build-driver.sh) 基于本机 [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 0.4.1 生成，继续遵循 **GNU GPL v3**；本仓库不包含任何已编译驱动二进制文件。
