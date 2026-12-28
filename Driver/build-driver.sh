#!/bin/zsh
set -euo pipefail

# Pass another BlackHole2ch.driver path to build without installing it first.
SOURCE_DRIVER="${1:-/Library/Audio/Plug-Ins/HAL/BlackHole2ch.driver}"
SOURCE_PLIST="$SOURCE_DRIVER/Contents/Info.plist"
# Each binary contains the transport type "virt" twice: once for the Box and once
# for the audio Device. This maps every verified version to the match that is the
# Device, because 0.6.0 swapped the order. Check a new version with
# Driver/test-build-driver.sh before adding it.
typeset -A DEVICE_TRANSPORT_MATCH=(0.5.0 2 0.6.0 1 0.6.1 1 0.7.0 1 0.7.1 1)
FALLBACK_PKG_URL="https://existential.audio/downloads/BlackHole2ch.v0.5.0.pkg"
VREMOTE_FACTORY_UUID="B7C4C615-9E72-4C83-A329-71C4E50E4A91"
PLUGIN_TYPE_UUID="443ABAB8-E7B3-491A-B985-BEB9187030DB"
SCRIPT_DIR="${0:A:h}"
BUILD_DIR="$SCRIPT_DIR/build"
OUTPUT_DRIVER="$BUILD_DIR/vRemoteDriver.driver"
EXECUTABLE="$OUTPUT_DRIVER/Contents/MacOS/BlackHole"
PLIST="$OUTPUT_DRIVER/Contents/Info.plist"

fail_unsupported() {
  print -u2 "Cannot build from $SOURCE_DRIVER: $1"
  print -u2 "Supported BlackHole 2ch versions: ${(j:, :)${(ok)DEVICE_TRANSPORT_MATCH}}."
  print -u2 "Uninstall this version, then install the official 0.5.0 package and run this script again:"
  print -u2 "  $FALLBACK_PKG_URL"
  exit 1
}

if [[ ! -d "$SOURCE_DRIVER" ]]; then
  print -u2 "Missing source driver: $SOURCE_DRIVER"
  print -u2 "Install BlackHole 2ch first: brew install blackhole-2ch"
  print -u2 "or use the official package: $FALLBACK_PKG_URL"
  exit 1
fi

# 0.5.0 stores its version as "v0.5.0"; later releases drop the "v".
SOURCE_VERSION="$(plutil -extract CFBundleShortVersionString raw "$SOURCE_PLIST")"
SOURCE_VERSION="${SOURCE_VERSION#v}"
if (( ! ${+DEVICE_TRANSPORT_MATCH[$SOURCE_VERSION]} )); then
  fail_unsupported "BlackHole $SOURCE_VERSION has not been verified."
fi

# Every BlackHole release ships a different factory UUID.
SOURCE_FACTORY_UUID="$(plutil -extract "CFPlugInTypes.$PLUGIN_TYPE_UUID.0" raw "$SOURCE_PLIST")" \
  || fail_unsupported "Info.plist has no audio plug-in factory."

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
ditto "$SOURCE_DRIVER" "$OUTPUT_DRIVER"
rm -rf "$OUTPUT_DRIVER/Contents/_CodeSignature"

# Keep every binary replacement exactly the same byte length. This lets the
# proof of concept reuse the installed universal BlackHole binary without Xcode.
# Exact match counts (one per architecture slice) stop a silent partial patch.
DEVICE_MATCH="${DEVICE_TRANSPORT_MATCH[$SOURCE_VERSION]}" perl -0777 -pi -e '
  sub expect {
    my ($count, $expected, $label) = @_;
    $count == $expected or die "Expected $expected x $label, found " . ($count || 0) . "\n";
  }
  my $x86TransportSeen = 0;
  my $armTransportSeen = 0;
  # The bundle ID also appears in the code signature, so its count can vary.
  s/audio\.existential\.BlackHole2ch/audio.local.vRemoteDriver2chXX/g >= 2
    or die "Bundle ID not found in both slices\n";
  expect(s/BlackHole%ich_UID/vRemoteDr%ich_UID/g, 2, "device UID");
  expect(s/BlackHole%ich_2_UID/vRemoteDr%ich_2_UID/g, 2, "mirror device UID");
  expect(s/BlackHole%ich_ModelUID/vRemoteDr%ich_ModelUID/g, 2, "model UID");
  expect(s/BlackHole Box/vRemoteDr Box/g, 2, "box name");
  expect(s/BlackHole %ich/vRemoteDr %ich/g, 4, "device name");
  s/triv/(++$x86TransportSeen == $ENV{DEVICE_MATCH}) ? " bsu" : "triv"/ge;
  s/(\x88\x4e\x8e\x52\x28\xcd\xae\x72)/
    (++$armTransportSeen == $ENV{DEVICE_MATCH})
      ? "\x08\x44\x8c\x52\x68\xae\xae\x72"
      : $1
  /gex;
  expect($x86TransportSeen, 2, "Intel transport type");
  expect($armTransportSeen, 2, "Apple Silicon transport type");
' "$EXECUTABLE" || { rm -rf "$BUILD_DIR"; fail_unsupported "its binary layout is different."; }

/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier audio.local.vRemoteDriver2chXX" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleName vRemote Driver" "$PLIST"
/usr/libexec/PlistBuddy -c "Delete :CFPlugInFactories:$SOURCE_FACTORY_UUID" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :CFPlugInFactories:$VREMOTE_FACTORY_UUID string BlackHole_Create" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFPlugInTypes:$PLUGIN_TYPE_UUID:0 $VREMOTE_FACTORY_UUID" "$PLIST"

codesign --force --deep --sign - --timestamp=none "$OUTPUT_DRIVER"

print "Built: $OUTPUT_DRIVER (from BlackHole $SOURCE_VERSION)"
print "Bundle ID: $(defaults read "$PLIST" CFBundleIdentifier)"
print "Architectures: $(lipo -archs "$EXECUTABLE")"
codesign --verify --deep --strict --verbose=2 "$OUTPUT_DRIVER"
