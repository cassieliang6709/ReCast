# CastRemote

[English](README.md) · [简体中文](README.zh-CN.md)

Turn a **$3 / ¥15 Chromecast Voice Remote (G9N9N)** into a macOS couch-mode controller for voice coding, scrolling, and one-tap app switching — **including the `A0 / FW 26.7-GLOBAL` revision that macOS 26.2 drops before `IOHIDFamily`, rescued for $0 with zero telemetry and zero paid drivers.**

<!--
Demo GIF slot (10s handheld clip recommended):
1. 0–3s: Press Chromecast Voice button -> speak a prompt into Cursor/Terminal -> auto-switches mic and releases back to MacBook mic
2. 3–6s: Hold side Volume +/- rocker -> smooth continuous scrolling through long code/docs
3. 6–10s: Tap YouTube/Netflix/Input -> instant switch between Chrome, WeChat, and Obsidian
Save the clip as Resources/demo.gif and embed it above the table.
-->

## Why CastRemote

| Capability | Stock macOS 26.2 + G9N9N `FW 26.7` | Generic Remappers / Paid Tools | CastRemote (MIT, Local-Only) |
| --- | --- | --- | --- |
| `FW 26.7-GLOBAL` 1-byte HID reports | Dropped before `IOHID` | Usually dead on macOS 26.2 | Rescued via memory-only `BTLEServer` stream |
| BLE wake / sleep auto-reconnect | Requires manual re-pair | Inconsistent | Persistent CoreBluetooth pending connect |
| Side Volume rocker continuous scroll | Volume steps only | Stutters on 165ms pulse | Tuned 120px + 90ms / 32px continuous scroll |
| MacBook / AirPods mic when idle | N/A | Often hijacked continuously | Auto-switches on voice press, restores on release |
| Voice tool compatibility | N/A | Single IME | Doubao (auto-align), Apple Dictation, Typeless, Superwhisper, Custom |
| 1-tap app launcher | Requires extra daemon | Extra script / Karabiner | Built-in `NSWorkspace` launcher (pick any `.app`) |
| Telemetry / network calls | N/A | Varies | Zero network calls, zero analytics |

## How We Rescued `A0 / FW 26.7-GLOBAL` for $0

Most macOS users who buy a cheap second-hand Chromecast Voice Remote (`VID 0x18D1`, `PID 0x9450`) hit a wall with the `A0 / FW 26.7-GLOBAL` hardware/firmware revision on macOS 26.2: voice audio works over BLE ATVV, while buttons appear completely dead. CastRemote solves four concrete low-level obstacles documented directly in source code.

```mermaid
flowchart LR
    Remote["Chromecast G9N9N (FW 26.7-GLOBAL)"] -->|ATVV BLE Audio| BLE["BLEBridge + ADPCMDecoder"]
    BLE -->|16kHz PCM| Pipe["AudioPipe (Separate Mic Auto-Switch)"]
    Pipe -->|vRemoteDr 2ch| Voice["Doubao / Dictation / Typeless / Superwhisper"]

    Remote -->|BLE GATT Report ID #1| Stack["bluetoothd + BTLEServer"]
    Stack -->|Native HID available| IOHID["ChromecastRemoteHIDBridge (IOHIDManager)"]
    Stack -->|macOS 26.2 drops short report| Log["ChromecastBTLEServerLogMonitor (Memory-Only NDJSON)"]
    Log -->|150ms Symmetric Out-of-Order Buffer| IOHID
    IOHID -->|CGEvent + Cursor Coords| Scroll["ContinuousScrollSession & Key Events"]
    IOHID -->|NSWorkspace| Apps["Built-in Quick App Launcher"]
```

### 1. Bypassing the macOS 26.2 Encryption & Short-Report Drop

On macOS 26.2, `bluetoothd` refuses to create a standard HID device for `FW 26.7` (`Not creating HID device as the link is not encrypted`), and `IOHIDFamily` discards shortened 1-byte Report ID #1 button packets before user-space `IOHIDManager` can receive them.

- **Memory-only Bluetooth logging profile**: CastRemote bundles a 59-line configuration profile ([`Profiles/CastRemote-Bluetooth-Logging.mobileconfig`](Profiles/CastRemote-Bluetooth-Logging.mobileconfig)) that enables `Debug` and `Enable-Private-Data` exclusively for `com.apple.bluetooth`, with **zero disk persistence** (no `Persist` key) and one-click removal in System Settings.
- **0–1ms `BTLEServer` recovery with symmetric 150ms out-of-order buffering**: [`ChromecastBTLEServerLogMonitor.swift`](Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift) streams `/usr/bin/log stream --level debug --style ndjson` with a narrow predicate, strictly attributes packets to the saved Chromecast peripheral UUID, and buffers both `bluetoothd` GATT dispatch lines and `BTLEServer` report lines symmetrically within a 150ms window so out-of-order log lines or `-1ms` timestamp jitter never drop presses or leave keys stuck down.
- **Automatic yield to native HID**: Whenever macOS attaches a native `IOHIDDevice`, `ChromecastRemoteHIDBridge` stops the log monitor immediately so buttons never double-fire. The Voice & System panel also inspects `/Library/Preferences/Logging/Subsystems/com.apple.bluetooth.plist` and live `<private>` signals to show an accurate compatibility indicator.

### 2. Fixing the Swallowed `0x01` Power Button Byte

Native `IOHID` reports often prepend the Report ID (`0x01`) ahead of the payload, so naive parsers strip a leading `0x01`. `BTLEServer`, however, logs the Report ID separately (`Updated input report for ID #1`) and emits payload-only bytes (`0x01` or `0x0100` for Power). Stripping a leading `0x01` silently deleted Power button events. [`ChromecastRemoteHIDBridge.swift`](Sources/CastRemote/ChromecastRemoteHIDBridge.swift) keeps `BTLEServer` payloads intact while preserving Report ID stripping exclusively on the native `IOHID` callback path.

### 3. Tuning Smooth Continuous Scroll for `FW 26.7`'s 165ms Volume Pulse

Live packet timestamps on `FW 26.7` showed that holding the side Volume + / - rocker does not emit one continuous hold packet: firmware fires repeating **165ms DOWN / 135ms UP** pulses every 300ms. Standard `180ms` repeat delays never fired inside a 165ms pulse.

[`ContinuousScrollSession`](Sources/CastRemote/RemoteMappingSupport.swift) is tuned specifically for this pulse cadence:
- **120 px** immediate first step on press (clear feedback on single taps)
- **90 ms** repeat delay (triggers repeat ticks reliably inside every 165ms pulse)
- **32 px / 25 ms** continuous scroll cadence (~40 Hz)
- Explicit cursor binding (`event.location = cursorLocation`) so scroll events land under the active pointer, optional one-click scroll inversion, and a 10-second safety timeout plus disconnect cancellation to prevent runaway scrolling.

### 4. Exact Left / Right Option Hardware Flags & Separate Mic Auto-Switching

macOS input methods such as Doubao IME inspect device-dependent modifier bits from `IOKit/hidsystem/IOLLEvent.h` (`0x80020` / `NX_DEVICELALTKEYMASK` for Left Option `0x3A`, vs `0x80040` / `NX_DEVICERALTKEYMASK` for Right Option `0x3D`). Generic `.maskAlternate` events fail to trigger side-specific bindings.

- [`InputTrigger.swift`](Sources/CastRemote/InputTrigger.swift) synthesizes exact left/right hardware flags for Option, Command, Control, and Shift, supports custom key-combo triggers (such as `⌥Space` for Superwhisper) and double-tap Fn (Apple Dictation), and includes a read-only Doubao IME shortcut detector with one-click alignment.
- [`AudioPipe.swift`](Sources/CastRemote/AudioPipe.swift) defaults to **Separate Remote Mic Mode**: your MacBook built-in microphone or AirPods stay untouched while idle; pressing the remote's voice button temporarily switches macOS default input to `vRemoteDr 2ch`, streams ATVV ADPCM audio, and restores the previous microphone on release (or falls back to the built-in mic if AirPods disconnected mid-session).

## Vibe Coding Preset (Default Layout)

One click on **Vibe Coding** in the Remote tab configures Chromecast G9N9N for hands-free coding:

| Remote Button | Default Action | Notes |
| --- | --- | --- |
| Voice (Mic) | Voice Input Trigger | Auto-switches mic in Remote-Only mode |
| Select (OK) | Return (Enter) | Send prompt / confirm |
| Back | Escape | Dismiss dialogs / cancel |
| Mute | Delete (Backspace) | Delete last token / line |
| Home | App Switcher (`⌘Tab`) | Use Left/Right arrows while switcher is open |
| D-Pad Ring | Arrow Keys (`↑ ↓ ← →`) | Navigate lists, history, or code |
| Side Volume + / - | Continuous Scroll Up / Down | 165ms-pulse tuned; supports one-click invert |
| YouTube / Netflix / Input | Quick Launch App 1 / 2 / 3 | Defaults: Chrome / WeChat / Obsidian; pick any `.app` in UI |
| Power | Lock Screen (`⌃⌘Q`) | Hardware side-flags included for `loginwindow` |

Supported voice tool presets: **Doubao IME**, **Apple Dictation**, **Typeless**, **Superwhisper**, and **Custom** (any modifier or recorded combo shortcut). Also supports **X6-Remote** (`1D5A:C081`).

## 3-Step Quick Start

### Step 1: Build or Install the App & Virtual Audio Driver

Requirements: macOS 12.0+ (verified on Apple Silicon macOS 26.2) and Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/cassieliang6709/cast-remote.git
cd cast-remote

# Build the standalone .app and .dmg into dist/
./Scripts/build-dmg.sh

# Or build and install directly to ~/Applications/CastRemote.app
./Scripts/install-app.sh
```

If you need the virtual microphone (`vRemoteDr 2ch`) for voice input, build it locally from BlackHole 2ch (never bundled in this repo to respect BlackHole's GPL v3 license):

```bash
brew install blackhole-2ch
./Driver/build-driver.sh
sudo ./Driver/install-driver.sh
```

### Step 2: Grant macOS Permissions

Launch `CastRemote.app` and enable 4 items in **System Settings → Privacy & Security**:
1. **Bluetooth** (ATVV voice connection & auto-reconnect)
2. **Accessibility** (synthetic trigger keys, scroll events, app switcher)
3. **Input Monitoring** (native HID observation & key suppression)
4. **Microphone** (only needed if you switch from Remote-Only to Dual Mix mode)

### Step 3: Unlock `FW 26.7` Short Reports (Only if Buttons Do Not Respond on macOS 26.2)

Open **Voice & System → FW 26.7 Profile** inside CastRemote and click **Install Profile**. It opens the bundled 59-line memory-only profile ([`Profiles/CastRemote-Bluetooth-Logging.mobileconfig`](Profiles/CastRemote-Bluetooth-Logging.mobileconfig)) and takes you straight to **System Settings → Device Management** to confirm installation. Once installed, the status lamp turns green (`Unlocked`).

## Development & Verification

```bash
# Run offline unit tests (ATVV decoder, BTLEServer out-of-order parser,
# hardware Option flags, 165ms scroll state machine, presets, AudioPipe fallback)
./Scripts/run-self-tests.sh

# Run voice session state-machine self-test (Debug build)
swift build --disable-sandbox
.build/debug/CastRemote --voice-session-self-test

# Build signed ad-hoc Release app and distributable DMG (output in dist/)
./Scripts/build-dmg.sh
```

CastRemote signs local builds with a stable ad-hoc designated requirement (`identifier "site.liangyue.cast-remote"`), so macOS Accessibility and Input Monitoring permissions persist across rebuilds.

## Limitations & Privacy

- **macOS only**: Built on AppKit, CoreBluetooth, CoreAudio, and CoreGraphics.
- **No telemetry**: CastRemote makes zero network requests, collects no analytics, and stores all settings locally in `~/Library/Application Support/CastRemote/config.json`.
- **FW 26.7 profile scope**: The optional `.mobileconfig` enables `Debug` and `Enable-Private-Data` exclusively for `com.apple.bluetooth` in memory (zero disk logging) and can be deleted anytime in System Settings → Device Management.

## License & Acknowledgements

- **CastRemote app source**: [MIT License](LICENSE).
- **Upstream & inspirations**: Adapted from [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter) (MIT), [fanxeon/mi-ao](https://github.com/fanxeon/mi-ao) (MIT), [b0o/ATVVoice](https://github.com/b0o/ATVVoice) (MIT), and the Google Voice over BLE v1.0 specification. The memory-only `com.apple.bluetooth` profile approach was inspired by community diagnostic work around **kkMic**. See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- **Virtual audio driver boundary**: `vRemoteDriver.driver` is generated locally on your machine from [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 0.4.1 via [`Driver/build-driver.sh`](Driver/build-driver.sh) and remains **GNU GPL v3**. No driver binaries are committed or distributed in this repository.
