#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
SCRIPT_DIR="${SCRIPT_DIR:h}"
APP="$SCRIPT_DIR/dist/build/CastRemote.app"
CONTENTS="$APP/Contents"

cd "$SCRIPT_DIR"
# --disable-sandbox: avoids nested sandbox_apply failures in restricted macOS shells.
swift build -c release --disable-sandbox

rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS"
mkdir -p "$CONTENTS/Resources"
cp "$SCRIPT_DIR/.build/release/CastRemote" "$CONTENTS/MacOS/CastRemote"
cp "$SCRIPT_DIR/Packaging/Info.plist" "$CONTENTS/Info.plist"
for resource_bundle in "$SCRIPT_DIR/.build/release/"*.bundle(N); do
  [[ -d "$resource_bundle" ]] || continue
  ditto "$resource_bundle" "$CONTENTS/Resources/${resource_bundle:t}"
done
for localization in "$SCRIPT_DIR/Packaging"/*.lproj(N); do
  [[ -d "$localization" ]] || continue
  ditto "$localization" "$CONTENTS/Resources/${localization:t}"
done

LOGO_SOURCE="$SCRIPT_DIR/Design/vRemoter-Logo-v1/vRemoter-app-icon-v9.png"
if [[ -f "$LOGO_SOURCE" ]]; then
  cp "$LOGO_SOURCE" "$CONTENTS/Resources/vRemoterLogo.png"
  ICONSET="$SCRIPT_DIR/dist/CastRemote.iconset"
  rm -rf "$ICONSET"
  mkdir -p "$ICONSET"
  sips -z 16 16 "$LOGO_SOURCE" --out "$ICONSET/icon_16x16.png" >/dev/null
  sips -z 32 32 "$LOGO_SOURCE" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
  sips -z 32 32 "$LOGO_SOURCE" --out "$ICONSET/icon_32x32.png" >/dev/null
  sips -z 64 64 "$LOGO_SOURCE" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
  sips -z 128 128 "$LOGO_SOURCE" --out "$ICONSET/icon_128x128.png" >/dev/null
  sips -z 256 256 "$LOGO_SOURCE" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
  sips -z 256 256 "$LOGO_SOURCE" --out "$ICONSET/icon_256x256.png" >/dev/null
  sips -z 512 512 "$LOGO_SOURCE" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
  sips -z 512 512 "$LOGO_SOURCE" --out "$ICONSET/icon_512x512.png" >/dev/null
  cp "$LOGO_SOURCE" "$ICONSET/icon_512x512@2x.png"
  iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/CastRemote.icns"
  rm -rf "$ICONSET"
fi

if [[ -d "$SCRIPT_DIR/Resources/PermissionGuides" ]]; then
  ditto "$SCRIPT_DIR/Resources/PermissionGuides" \
    "$CONTENTS/Resources/PermissionGuides"
fi
if [[ -d "$SCRIPT_DIR/Resources/RemoteImages" ]]; then
  ditto "$SCRIPT_DIR/Resources/RemoteImages" \
    "$CONTENTS/Resources/RemoteImages"
fi
if [[ -f "$SCRIPT_DIR/Config/default-config.json" ]]; then
  cp "$SCRIPT_DIR/Config/default-config.json" \
    "$CONTENTS/Resources/default-config.json"
fi
if [[ -f "$SCRIPT_DIR/Profiles/CastRemote-Bluetooth-Logging.mobileconfig" ]]; then
  cp "$SCRIPT_DIR/Profiles/CastRemote-Bluetooth-Logging.mobileconfig" \
    "$CONTENTS/Resources/CastRemote-Bluetooth-Logging.mobileconfig"
fi

chmod 755 "$CONTENTS/MacOS/CastRemote"
chmod -R u+w "$APP"
xattr -cr "$APP"

# Stable designated requirement so macOS TCC permissions (Accessibility /
# Input Monitoring) survive ad-hoc rebuilds.
codesign \
  --force \
  --deep \
  --sign - \
  --timestamp=none \
  --requirements '=designated => identifier "site.liangyue.cast-remote"' \
  "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
print "Built: $APP"
