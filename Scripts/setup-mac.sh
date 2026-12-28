#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
REPO_ROOT="${SCRIPT_DIR:h}"
HAL_DIR="/Library/Audio/Plug-Ins/HAL"
VREMOTE_DRIVER="$HAL_DIR/vRemoteDriver.driver"
BLACKHOLE_DRIVER="$HAL_DIR/BlackHole2ch.driver"
CONFIG_SRC="$REPO_ROOT/Config/default-config.json"
CONFIG_DIR="$HOME/Library/Application Support/CastRemote"
CONFIG_DST="$CONFIG_DIR/config.json"
PROFILE_PATH="$REPO_ROOT/Profiles/CastRemote-Bluetooth-Logging.mobileconfig"

print "== CastRemote · 新 MacBook Pro 一键初始化 =="
MACOS_PRODUCT="$(sw_vers -productName)"
MACOS_VERSION="$(sw_vers -productVersion)"
MACOS_BUILD="$(sw_vers -buildVersion)"
ARCH="$(uname -m)"
print "系统: $MACOS_PRODUCT $MACOS_VERSION ($MACOS_BUILD) · $ARCH"

print ""
print "[1/4] 检查虚拟音频驱动 (vRemoteDriver.driver)"
if [[ -d "$VREMOTE_DRIVER" ]]; then
  print "  OK: 已安装 $VREMOTE_DRIVER"
else
  print "  MISSING: 未检测到 $VREMOTE_DRIVER"
  if [[ -d "$BLACKHOLE_DRIVER" ]]; then
    print "  检测到 BlackHole2ch.driver，可先运行以下命令生成并安装独立驱动："
    print "    cd \"$REPO_ROOT\" && ./Driver/build-driver.sh && sudo ./Driver/install-driver.sh"
  else
    print "  未检测到 BlackHole2ch.driver，请先安装 BlackHole 2ch，再运行："
    print "    brew install blackhole-2ch"
    print "    cd \"$REPO_ROOT\" && ./Driver/build-driver.sh && sudo ./Driver/install-driver.sh"
  fi
fi

print ""
print "[2/4] 运行自检、打包 Release 并安装 CastRemote.app"
cd "$REPO_ROOT"
"$REPO_ROOT/Scripts/run-self-tests.sh"
"$REPO_ROOT/Scripts/package-app.sh"
"$REPO_ROOT/Scripts/install-app.sh"

print ""
print "[3/4] 初始化默认配置"
mkdir -p "$CONFIG_DIR"
if [[ -f "$CONFIG_DST" ]]; then
  print "  保留现有配置（不覆盖）: $CONFIG_DST"
elif [[ -f "$CONFIG_SRC" ]]; then
  cp "$CONFIG_SRC" "$CONFIG_DST"
  print "  已写入默认配置: $CONFIG_DST"
else
  print "  未找到 $CONFIG_SRC，首次启动应用时会生成默认配置"
fi

print ""
print "[4/4] 首次运行手动检查清单"
print "  1. 授予 4 项 macOS 权限（系统设置 → 隐私与安全性）："
print "     - 麦克风 (Microphone)"
print "     - 辅助功能 (Accessibility)"
print "     - 输入监控 (Input Monitoring)"
print "     - 蓝牙 (Bluetooth)"
print "  2. 豆包输入法设置："
print "     - 麦克风选择「自动检测」（独立麦模式下平时不抢占 MacBook / AirPods 麦）"
print "     - 语音快捷键设为「右 Option」（⌥）"
print "  3. 若当前系统为 macOS 26.2 且 Chromecast 短报告按键无响应，请安装内存级蓝牙日志描述文件："
print "     open \"$PROFILE_PATH\""
print "     （系统设置 → 隐私与安全性 → 描述文件 / 设备管理 → 确认安装）"
print "  4. 启动应用："
print "     open \"$HOME/Applications/CastRemote.app\""
print ""
print "完成！"
