#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
SCRIPT_DIR="${SCRIPT_DIR:h}"
OUTPUT="$SCRIPT_DIR/.build/cast-remote-self-test"

mkdir -p "${OUTPUT:h}"
swiftc \
  "$SCRIPT_DIR/Sources/CastRemote/ATVV/BridgeError.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/ATVV/ADPCMDecoder.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/ATVV/ATVVProtocol.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/AppStorage.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/InputTrigger.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/Localization.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/CastRemoteConfig.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/RemoteMappingSupport.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/ChromecastBTLEServerLogMonitor.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/MicrophonePermission.swift" \
  "$SCRIPT_DIR/Sources/CastRemote/AudioPipe.swift" \
  "$SCRIPT_DIR/SelfTests/main.swift" \
  -o "$OUTPUT"
"$OUTPUT"
