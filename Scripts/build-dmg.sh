#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
SCRIPT_DIR="${SCRIPT_DIR:h}"
PLIST="$SCRIPT_DIR/Packaging/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
STAGING="$SCRIPT_DIR/dist/dmg-root"
FINAL_DMG="$SCRIPT_DIR/dist/CastRemote-$VERSION.dmg"

"$SCRIPT_DIR/Scripts/package-app.sh"

rm -rf "$STAGING" "$FINAL_DMG"
mkdir -p "$STAGING"
ditto "$SCRIPT_DIR/dist/build/CastRemote.app" "$STAGING/CastRemote.app"
ln -s /Applications "$STAGING/Applications"

hdiutil create \
  -volname "CastRemote $VERSION" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$FINAL_DMG"

rm -rf "$STAGING"
print "Built DMG: $FINAL_DMG"
