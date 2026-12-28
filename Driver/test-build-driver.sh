#!/bin/zsh
# Builds from each given BlackHole2ch.driver and checks the result in-process.
# Installs nothing and leaves Driver/build alone.
#
# Usage: ./Driver/test-build-driver.sh <BlackHole2ch.driver>...
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

if (( $# == 0 )); then
  print -u2 "Usage: $0 <BlackHole2ch.driver>..."
  exit 2
fi

EXPECTED_IDENTITY="box.name=vRemoteDr Box
box.transport=virt
device.name=vRemoteDr 2ch
device.uid=vRemoteDr2ch_UID
device.model=vRemoteDr2ch_ModelUID
device.transport=usb "

fail() {
  print -u2 "FAIL: $1"
  exit 1
}

# The build script writes next to itself, so a private copy isolates each build.
build_in() {
  mkdir -p "$1"
  cp "$SCRIPT_DIR/build-driver.sh" "$1/"
  "$1/build-driver.sh" "$2" >"$1/log" 2>&1
}

clang -arch arm64 -arch x86_64 -Wall -Wno-unused-parameter \
  -framework CoreAudio -framework CoreFoundation \
  "$SCRIPT_DIR/driver-probe.c" -o "$WORK_DIR/driver-probe"

ARCHS=(arm64 x86_64)
for arch in $ARCHS; do
  if ! arch "-$arch" /usr/bin/true 2>/dev/null; then
    print "SKIP: this Mac cannot run $arch"
    ARCHS=(${ARCHS:#$arch})
  fi
done

for source in "$@"; do
  version="$(plutil -extract CFBundleShortVersionString raw "$source/Contents/Info.plist")"
  dir="$WORK_DIR/$version"
  build_in "$dir" "$source" || { cat "$dir/log" >&2; fail "$version did not build"; }
  for arch in $ARCHS; do
    identity="$(arch "-$arch" "$WORK_DIR/driver-probe" "$dir/build/vRemoteDriver.driver")" \
      || fail "$version $arch did not load"
    [[ "$(grep -v '^box.firmware=' <<<"$identity")" == "$EXPECTED_IDENTITY" ]] \
      || fail "$version $arch has the wrong identity:"$'\n'"$identity"
    print "PASS: BlackHole $version $arch"
  done
done

# An unverified release and an unknown binary layout must both stop with guidance.
expect_rejected() {
  local dir="$WORK_DIR/$1"
  if build_in "$dir" "$2"; then fail "$1 was accepted"; fi
  grep -q "BlackHole2ch.v0.5.0.pkg" "$dir/log" || fail "$1 error has no guidance"
  [[ ! -e "$dir/build" ]] || fail "$1 left a build behind"
  print "PASS: $1 is rejected with guidance"
}

ditto "$1" "$WORK_DIR/new.driver"
plutil -replace CFBundleShortVersionString -string 99.0.0 "$WORK_DIR/new.driver/Contents/Info.plist"
expect_rejected "unverified-version" "$WORK_DIR/new.driver"

ditto "$1" "$WORK_DIR/changed.driver"
perl -0777 -pi -e 's/BlackHole Box/BlackHole_Box/' "$WORK_DIR/changed.driver/Contents/MacOS/BlackHole"
expect_rejected "changed-layout" "$WORK_DIR/changed.driver"
