<div align="center">

# ReCast

**Turn a $1.50–$2 Chromecast TV remote into a couch-mode Mac coding controller.**

Hold to dictate, tap OK to send, hold the side volume keys to scroll long code, and switch apps in one tap — works for $0 even on `26.7` firmware remotes whose buttons stop responding on macOS.

[English](README.md) · [简体中文](README.zh-CN.md)

![macOS 12+](https://img.shields.io/badge/macOS-12%2B-1D1D1F?style=flat-square)
![MIT License](https://img.shields.io/badge/License-MIT-2E8B57?style=flat-square)
![Zero Telemetry](https://img.shields.io/badge/Telemetry-Zero-6E6E73?style=flat-square)

</div>

<p align="center">
  <img src="./Resources/readme-cover.png" width="100%" alt="ReCast cover: a white Chromecast voice remote next to an illustrated Mac desktop, where a prompt dictated through the remote appears in Codex">
</p>

<p align="center">
  <img src="./Resources/remote-keymap.svg" width="100%" alt="ReCast Vibe Coding keymap showing Chromecast Voice Remote buttons mapped to voice input, Enter, Backspace, App Switcher, smooth continuous scroll, quick app launchers, and Lock Screen">
</p>

<!--
10-second handheld demo GIF slot:
1. 0–3s: Press Voice button -> dictate a prompt into Codex/Terminal -> mic auto-switches and returns to MacBook mic
2. 3–6s: Hold side Volume +/- rocker -> smooth continuous scrolling through long code
3. 6–10s: Tap YouTube/Netflix/Input -> instant switch between Chrome, WeChat, and Obsidian
Save as Resources/demo.gif and place above the keymap image.
-->

## Why People Use ReCast

1. Lean back and code by voice. Hold the mic button to speak, tap OK to send, tap Mute to delete mistakes, and hold the side volume keys to scroll long files.
2. Your AirPods and MacBook mic stay untouched when idle. ReCast switches macOS input to the remote only while you speak, then restores your previous mic automatically.
3. Rescues the $1.50–$2 `FW 26.7` Chromecast remote that macOS 26.2 leaves unresponsive. No paid drivers or OS downgrade required, and it reconnects automatically after sleep.
4. One standalone app, no telemetry or network calls. Bind quick-launch keys to any macOS `.app` (Codex, VS Code, Terminal, Chrome, WeChat, Obsidian) directly in the UI without extra hotkey scripts. It ships with presets for Apple Dictation, Doubao IME, Typeless, Superwhisper, and custom shortcuts, and also works with X6-Remote.

## Get Started in 3 Steps

1. **Download and drag to Applications.** Download `CastRemote-1.0.0.dmg` from [GitHub Releases](https://github.com/cassieliang6709/ReCast/releases), drag the app into `/Applications`, and launch it. The app and installer still use the project's earlier name, CastRemote.
2. **Apply the preset and grant permissions.** Click **Vibe Coding** in the Remote tab, enable Bluetooth, Accessibility, and Input Monitoring in System Settings when prompted, and choose your voice tool. CastRemote asks for Microphone access the first time it opens; click **Allow**. If you declined, click **Open System Settings** in the banner on the Remote tab and turn CastRemote on. If your `26.7` remote buttons do not respond on macOS 26.2, open **Voice & System** and click **Install Profile** to enable memory-only Bluetooth logging.
3. **Pick up the remote and talk.** Hold the Voice button to dictate, tap OK to send, and hold the side volume keys to scroll.

> **First launch:** the v1.0.0 DMG is ad-hoc signed and not notarized by Apple, so macOS blocks it the first time. Try to open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**, or build it yourself with the developer guide below.

> Voice dictation routes remote audio through a local virtual mic (`vRemoteDr 2ch`). The DMG does not include it. If your Mac does not have it yet, clone this repo and run the four virtual mic commands in the guide below; you do not need to build the app.

> **Compatibility:** the v1.0.0 DMG is Apple Silicon only (`arm64`) and does not run on Intel Macs. Building from source on Intel is untested. X6-Remote works over native HID, so it needs no Bluetooth profile, but its voice input uses the same virtual mic. The Vibe Coding preset only sets Chromecast buttons, so map X6 buttons yourself in the Remote tab.

<details>
<summary>Build from source, set up the virtual mic, or run tests (Developers)</summary>

Requirements: macOS 12.0+ (verified on Apple Silicon macOS 26.2) and Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/cassieliang6709/ReCast.git
cd ReCast

# Build the signed app and distributable DMG into dist/
./Scripts/build-dmg.sh

# Or build the app and install it into ~/Applications/CastRemote.app
./Scripts/package-app.sh
./Scripts/install-app.sh
```

Generate the virtual microphone locally from BlackHole 2ch (kept out of this repo to respect BlackHole's GPL v3 license). Run these from the cloned `ReCast` folder. The build script supports BlackHole 2ch 0.5.0 and 0.6.0 through 0.7.1, including the 0.7.1 that Homebrew installs. If you already have one of these, skip the first two commands. On any other version it stops and tells you what to install.

```bash
curl -fLO https://existential.audio/downloads/BlackHole2ch.v0.5.0.pkg
sudo installer -pkg BlackHole2ch.v0.5.0.pkg -target /
./Driver/build-driver.sh
sudo ./Driver/install-driver.sh
```

Run offline verification:

```bash
./Scripts/run-self-tests.sh
swift build --disable-sandbox
.build/debug/CastRemote --voice-session-self-test
```

</details>

## How I Rescued the $1.50–$2 `FW 26.7` Remote for $0

I built ReCast because I kept leaning forward just to type two-sentence prompts into Codex. I bought a second-hand Chromecast with Google TV remote (`G9N9N`) for about $1.50 and landed on the `A0 / FW 26.7-GLOBAL` revision. On macOS 26.2, voice audio connects over Bluetooth, but none of the buttons respond. Reading the live Bluetooth logs showed four causes:

<p align="center">
  <img src="./Resources/readme-mechanism.png" width="100%" alt="Two diagrams. Left: macOS 26.2 drops the remote's 1-byte key report while ReCast recovers it from memory-only Bluetooth logs. Right: the volume key pulses 165ms down and 135ms up, so a 90ms repeat delay fires and a 180ms delay never does">
</p>

1. **The keys were already reaching the Mac — macOS just masked them.** The Bluetooth link to this remote is not encrypted, so macOS 26.2 refuses to create a standard HID input device (its log says `Not creating HID device as the link is not encrypted`), and apps never see the remote's 1-byte button packets. One layer lower, the Bluetooth logs showed every keypress arriving live, only redacted as `<private>`. In one capture, 20 of 22 reports went from `bluetoothd` to `BTLEServer` within 1ms. A 59-line memory-only Bluetooth profile (no disk logging, removable in System Settings) reveals those bytes in real time. A 150ms two-way buffer pairs out-of-order log lines so presses never drop or stick, and the log monitor steps aside automatically if native HID ever attaches.
2. **Holding the side volume key did not scroll because the remote releases every 0.3 seconds.** Millisecond timestamps showed `FW 26.7` does not hold the volume button down continuously — it fires repeating 165ms press / 135ms release pulses. Standard 180ms repeat delays never fired before the pulse ended. Tuning the first scroll step to 120 px, lowering repeat delay to 90ms, and pinning scroll events to the live cursor coordinates turned the side volume keys into a continuous code scroller.
3. **Voice dictation ignored synthetic Option presses because some apps check left vs right.** Doubao IME inspects the macOS hardware modifier flag that distinguishes Left Option from Right Option, so a generic Option event did nothing. Emitting the exact left/right hardware flags fixed it, and a read-only shortcut detector lets you match Doubao's current hotkey in one click.
4. **The Power button vanished because its key code happened to be `0x01`.** Standard HID callbacks prepend a report ID byte (`0x01`), so parsers routinely strip a leading `0x01`. Bluetooth logs already separate the report ID from the payload, so stripping `0x01` silently deleted the Power button. Splitting the two parsing paths brought one-tap Lock Screen back.

<details>
<summary>Under the hood: architecture diagram, byte specs, and source map</summary>

```mermaid
flowchart LR
    Remote["Chromecast G9N9N (FW 26.7)"] -->|ATVV BLE Audio| BLE["BLEBridge + ADPCMDecoder"]
    BLE -->|16kHz PCM| Pipe["AudioPipe (Separate Mic Auto-Switch)"]
    Pipe -->|vRemoteDr 2ch| Voice["Doubao / Dictation / Typeless / Superwhisper"]

    Remote -->|BLE GATT Report #1| Stack["bluetoothd + BTLEServer"]
    Stack -->|Native HID available| IOHID["ChromecastRemoteHIDBridge"]
    Stack -->|macOS 26.2 drops short report| Log["ChromecastBTLEServerLogMonitor"]
    Log -->|150ms Symmetric Buffer| IOHID
    IOHID -->|CGEvent + Cursor Coords| Scroll["ContinuousScrollSession & Keys"]
    IOHID -->|NSWorkspace| Apps["Built-in Quick App Launcher"]
```

| Subsystem | Key Detail | Source |
| --- | --- | --- |
| Memory-only Bluetooth profile | 59-line `com.apple.bluetooth` profile, `Enable-Private-Data=true`, `Level.Enable=Debug`, zero `Persist` | [`Profiles/CastRemote-Bluetooth-Logging.mobileconfig`](Profiles/CastRemote-Bluetooth-Logging.mobileconfig) |
| Out-of-order log attribution | 150ms symmetric window matching `bluetoothd` GATT dispatch and `BTLEServer` report #1 by saved peripheral UUID | [`Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift`](Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift) |
| Power button (`0x01`) preservation | Keeps raw payload on `BTLEServer` path; strips report ID only on native `IOHID` callback | [`Sources/CastRemote/ChromecastRemoteHIDBridge.swift`](Sources/CastRemote/ChromecastRemoteHIDBridge.swift) |
| 165ms pulse continuous scroll | `120px` initial step, `90ms` delay, `32px / 25ms` (~40Hz), `event.location = cursorLocation`, 10s safety timeout + invert toggle | [`Sources/CastRemote/RemoteMappingSupport.swift`](Sources/CastRemote/RemoteMappingSupport.swift) |
| Hardware left/right modifier bits | `IOLLEvent.h` side masks (`0x80020` Left Option `0x3A`, `0x80040` Right Option `0x3D`), 5 voice presets + Doubao auto-align | [`Sources/CastRemote/InputTrigger.swift`](Sources/CastRemote/InputTrigger.swift) |
| Separate remote mic switching | Switches macOS default input to `vRemoteDr 2ch` only during voice press; falls back to built-in mic if AirPods drop | [`Sources/CastRemote/AudioPipe.swift`](Sources/CastRemote/AudioPipe.swift) |
| Sleep auto-reconnect | Keeps CoreBluetooth pending connect alive alongside fallback scan; cancels scan on connect | [`Sources/CastRemote/BLEBridge.swift`](Sources/CastRemote/BLEBridge.swift) |

</details>

## Free Forever & Support

ReCast's source code and macOS releases are free under the **MIT License**, with no subscriptions, ads, or telemetry.

If ReCast got a $1.50–$2 remote out of your drawer and working again:

- **Star this repository** so others stuck on `FW 26.7` remotes can find it.
- **[Open an issue](https://github.com/cassieliang6709/ReCast/issues)** if you hit another firmware revision, voice app, or macOS quirk.

<details>
<summary>Buy Me a Coffee (WeChat Pay / 微信赞赏)</summary>

<p align="center">
  <img src="./Resources/wechat-reward.jpg" alt="WeChat Pay tip QR code for ReCast" width="200" />
</p>

</details>

## Acknowledgements & License

- **ReCast app**: [MIT License](LICENSE).
- **Upstream & community**: Adapted from [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter) (MIT), [fanxeon/mi-ao](https://github.com/fanxeon/mi-ao) (MIT), [b0o/ATVVoice](https://github.com/b0o/ATVVoice) (MIT), and the Google Voice over BLE v1.0 specification. The memory-only Bluetooth logging profile approach was inspired by community diagnostic work around **kkMic**. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- **Virtual audio driver license**: `vRemoteDriver.driver` is generated locally from your installed [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 2ch via [`Driver/build-driver.sh`](Driver/build-driver.sh) and remains **GNU GPL v3**; no compiled driver binaries are distributed in this repo.
