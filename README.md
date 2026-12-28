# CastRemote

私有、零遥测（无统计上报、无更新检查、无打赏/内购模块）的 macOS 蓝牙语音遥控器工具，支持 **Chromecast Voice Remote**（Google TV 遥控器）与 **X6-Remote**，采用极简浅色界面。

## 核心能力

- **独立麦克风自动切换**：平时不占 MacBook 内置麦克风或 AirPods；按下遥控器语音键时自动将系统默认输入切到 `vRemoteDr 2ch`，结束或退出时自动恢复（若原设备已断开则自动回退到内置麦）。启动时也会检查并修复上次异常退出滞留的默认输入设备。
- **原生应用快捷启动**：内置 `openApp1` / `openApp2` / `openApp3` 映射目标，替代外部 `remote-app-hotkeys` 工具。
- **侧键平滑连续滚动**：音量上下键可映射为 `scrollUp` / `scrollDown`，短按单步、长按平滑连续滚动，松手/切向/超时/断连时自动停止。
- **可配置触发键与左右侧区分**：默认右 Option (`0x3D` / `0x80040`)，同时支持左 Option (`0x3A` / `0x80020`) 及 Command / Control / Shift 的左右侧硬件位。
- **配置导出与导入**：菜单栏或设置页一键导出/导入 `CastRemote-config.json`，方便在多台 Mac 之间迁移按键与偏好；首次启动时自动从旧版 `vRemoter` 偏好迁移（若存在）。

## 新 MacBook Pro 5 分钟初始化

```bash
git clone <your-private-repo-url> ~/02_Projects/cast-remote
cd ~/02_Projects/cast-remote
./Scripts/setup-mac.sh
```

脚本会依次完成：

1. 检查 macOS 版本与架构，并检查 `/Library/Audio/Plug-Ins/HAL/vRemoteDriver.driver`（若缺失会提示用 `Driver/` 生成并安装）。
2. 运行自检 `./Scripts/run-self-tests.sh`、打包 `./Scripts/package-app.sh` 并安装到 `~/Applications/CastRemote.app`。
3. 在 `~/Library/Application Support/CastRemote/config.json` 不存在时写入 `Config/default-config.json`（永不覆盖已有配置）。
4. 打印权限与豆包输入法检查清单。

### 驱动（首次需要）

若本机未安装 `vRemoteDriver.driver`：

```bash
brew install blackhole-2ch
./Driver/build-driver.sh
sudo ./Driver/install-driver.sh
```

> 豆包输入法会过滤 `virtual` 传输类型的音频设备，`Driver/build-driver.sh` 会基于本机已安装的 `BlackHole2ch.driver` 生成独立的 `vRemoteDriver.driver`（将 Device 传输类型标记为 `usb `，不改动原 BlackHole）。

### 首次运行权限与设置

- **系统设置 → 隐私与安全性** 勾选 4 项权限：`麦克风`、`辅助功能`、`输入监控`、`蓝牙`。
- **豆包输入法**：麦克风设为「自动检测」，语音触发键设为「右 Option」。
- **macOS 26.2 短报告兼容**（如 Chromecast 按键无响应）：双击安装 `Profiles/CastRemote-Bluetooth-Logging.mobileconfig`（仅开启 `com.apple.bluetooth` 内存级 Debug 日志，零落盘）。

## 常用命令

```bash
./Scripts/run-self-tests.sh   # 编译并运行离线自检
./Scripts/package-app.sh      # Release 构建并签名 dist/build/CastRemote.app
./Scripts/install-app.sh      # 安装到 ~/Applications/CastRemote.app
open ~/Applications/CastRemote.app
```

应用使用稳定的 ad-hoc 签名要求 `identifier "site.liangyue.cast-remote"`，重新打包安装不会让已授予的辅助功能/输入监控权限失效。

## 许可与致谢

- 应用本体基于 **MIT License**（见 [LICENSE](LICENSE)），致谢 [VincentKingHsu/vRemoter](https://github.com/VincentKingHsu/vRemoter)、[fanxeon/mi-ao](https://github.com/fanxeon/mi-ao)、[b0o/ATVVoice](https://github.com/b0o/ATVVoice) 与 Google Voice over BLE 规范 v1.0。详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- `vRemoteDriver.driver`（独立安装于 `/Library/Audio/Plug-Ins/HAL/`，不随本仓库分发二进制）基于 [ExistentialAudio/BlackHole](https://github.com/ExistentialAudio/BlackHole) 0.4.1 修改生成，继续遵循 **GNU GPL v3**。
