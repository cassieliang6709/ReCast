# Third-Party Notices

`CastRemote` is a standalone, telemetry-free macOS app adapted under the MIT License from:

- [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter) — MIT License, Copyright (c) 2026 Sima Qingfeng. Provided the initial macOS ATVV + CoreAudio bridge foundation.
- [fanxeon/mi-ao](https://github.com/fanxeon/mi-ao) — MIT License, Copyright (c) 2026 FanXeon@Poemcoder with Codex.
- [b0o/ATVVoice](https://github.com/b0o/ATVVoice) — MIT License, Copyright (c) 2026 Maddison Cohodas.
- [Google Voice over BLE specification v1.0](https://wangefan.github.io/linux_kernel_driver/resources/Google_Voice_over_BLE_spec_v1.0.pdf).

### Technical Acknowledgements

- The memory-only `com.apple.bluetooth` logging profile approach for recovering shortened BLE HID reports on macOS 26.2 (`FW 26.7-GLOBAL` Chromecast remotes) was inspired by community diagnostic discussions around **kkMic** and Apple's `os_log` subsystem configuration profile mechanism.

### Virtual Audio Driver License Boundary (GNU GPL v3)

`vRemoteDriver.driver` (installed separately by the user into `/Library/Audio/Plug-Ins/HAL/`, **not** distributed as a binary inside this repository) is generated locally from the installed [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 2ch (0.5.0 or 0.6.0 through 0.7.1) via `Driver/build-driver.sh` and remains licensed under **GNU GPL v3**. If you ever redistribute a built driver bundle, you must preserve BlackHole's original GNU GPL v3 license and source/modification notices.
