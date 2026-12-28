import AVFoundation
import Foundation

func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else {
        FileHandle.standardError.write(Data("FAIL: \(message)\n".utf8))
        exit(1)
    }
}

do {
    let protocolHandler = ATVVProtocol()
    try protocolHandler.acceptCapabilities(
        ATVVCapabilities(
            version: .v10,
            codecs: ATVVCodec.adpcm16k.rawValue,
            interactionModel: 0,
            frameSize: 120
        )
    )

    let packet = Data([0x12, 0x34, 0xAB, 0xCD, 0x56, 0x78])
    protocolHandler.beginAudioStream(codec: .adpcm16k)
    let first = protocolHandler.decodeAudio(packet)
    require(first != nil, "first stream did not decode")

    _ = protocolHandler.decodeAudio(Data(repeating: 0x77, count: 24))
    protocolHandler.endAudioStream()
    protocolHandler.beginAudioStream(codec: .adpcm16k)
    let second = protocolHandler.decodeAudio(packet)

    require(second != nil, "second stream did not decode")
    require(first?.samples == second?.samples, "ADPCM state was not reset")
    require(first?.sequence == 0, "first stream sequence did not start at zero")
    require(second?.sequence == 0, "second stream sequence did not restart")

    // AUDIO_SYNC is allowed on either side of AUDIO_START. Verify that START
    // no longer erases a sync received during MIC_OPEN.
    protocolHandler.prepareForAudioStream()
    protocolHandler.applyAudioSync(
        codec: .adpcm16k,
        sequence: 42,
        predictor: 1_234,
        stepIndex: 20
    )
    protocolHandler.beginAudioStream(codec: .adpcm16k)
    let synced = protocolHandler.decodeAudio(Data([0x12, 0x34]))
    require(synced?.sequence == 42, "AUDIO_START erased AUDIO_SYNC sequence")
    require(
        synced?.samples.first != first?.samples.first,
        "AUDIO_START erased AUDIO_SYNC decoder state"
    )

    // A sync applied during one active stream must not become the initializer
    // for the next stream.
    protocolHandler.applyAudioSync(
        codec: .adpcm16k,
        sequence: 70,
        predictor: -2_000,
        stepIndex: 30
    )
    _ = protocolHandler.decodeAudio(Data([0x77, 0x77]))
    protocolHandler.endAudioStream()
    protocolHandler.beginAudioStream(codec: .adpcm16k)
    let afterActiveSync = protocolHandler.decodeAudio(packet)
    require(
        afterActiveSync?.samples == first?.samples,
        "active-stream AUDIO_SYNC leaked into the next stream"
    )
    require(
        afterActiveSync?.sequence == 0,
        "new unsynchronized stream sequence did not reset"
    )

    print("PASS: repeated AUDIO_START resets unsynchronized streams")
    print("PASS: AUDIO_START preserves a fresh AUDIO_SYNC")
    print("PASS: active-stream AUDIO_SYNC does not leak into next stream")
} catch {
    FileHandle.standardError.write(Data("FAIL: \(error)\n".utf8))
    exit(1)
}

do {
    let targetUUID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    let otherUUID = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!

    func makeNDJSON(timestamp: String, message: String) -> String {
        let escaped = message
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "{\"subsystem\":\"com.apple.bluetooth\",\"timestamp\":\"\(timestamp)\",\"eventMessage\":\"\(escaped)\"}"
    }

    // 1. Parse all 7 mapped Chromecast buttons (1-byte & 2-byte, including 0x01 Power).
    let attributor = BTLEServerReportAttributor()
    let expectedButtons: [(hex: String, len: Int, byte: UInt8)] = [
        ("01", 1, 0x01),   // Power (must NOT be stripped as report ID prefix)
        ("0100", 2, 0x01), // Power 2-byte form
        ("07", 1, 0x07),   // OK
        ("08", 1, 0x08),   // Mute
        ("0A", 1, 0x0A),   // Home
        ("0E", 1, 0x0E),   // YouTube
        ("0F", 1, 0x0F),   // Netflix
        ("11", 1, 0x11),   // Input
    ]

    for (idx, item) in expectedButtons.enumerated() {
        let sec = String(format: "%02d", 10 + idx)
        let indLine = makeNDJSON(
            timestamp: "2026-01-01 00:00:\(sec).100000+0000",
            message: "Dispatching GATT indication for device \"\(targetUUID.uuidString)\" to session \"com.apple.BTLEServer-central-000-1\""
        )
        let repLine = makeNDJSON(
            timestamp: "2026-01-01 00:00:\(sec).102000+0000",
            message: "Updated input report for ID #1: {length = \(item.len), bytes = 0x\(item.hex)}"
        )
        guard let parsedInd = BTLEServerLogParser.parse(ndjsonLine: indLine),
              let parsedRep = BTLEServerLogParser.parse(ndjsonLine: repLine)
        else {
            require(false, "failed to parse NDJSON for hex \(item.hex)")
            fatalError()
        }
        require(attributor.accept(parsedInd, targetPeripheral: targetUUID) == nil, "indication should buffer")
        let event = attributor.accept(parsedRep, targetPeripheral: targetUUID)
        guard case let .report(report) = event else {
            require(false, "expected attributed report for \(item.hex)")
            fatalError()
        }
        require(report.reportID == 1, "reportID mismatch")
        require(report.payload.first == item.byte, "payload byte mismatch for \(item.hex)")

        // Release with -1ms timestamp jitter (observed on macOS 26.2).
        let relInd = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
            timestamp: "2026-01-01 00:00:\(sec).250000+0000",
            message: "Dispatching GATT indication for device \"\(targetUUID.uuidString)\" to session \"com.apple.BTLEServer-central-000-1\""
        ))!
        let relRep = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
            timestamp: "2026-01-01 00:00:\(sec).249000+0000",
            message: "Updated input report for ID #1: {length = 1, bytes = 0x00}"
        ))!
        _ = attributor.accept(relInd, targetPeripheral: targetUUID)
        let relEvent = attributor.accept(relRep, targetPeripheral: targetUUID)
        guard case let .report(releaseReport) = relEvent else {
            require(false, "expected release report with -1ms jitter")
            fatalError()
        }
        require(releaseReport.payload == Data([0x00]), "release payload mismatch")
    }

    // 2. Ignore reports belonging to another peripheral.
    let otherInd = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:00:30.000000+0000",
        message: "Dispatching GATT indication for device \"\(otherUUID.uuidString)\" to session \"com.apple.BTLEServer-central-000-1\""
    ))!
    let otherRep = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:00:30.002000+0000",
        message: "Updated input report for ID #1: {length = 1, bytes = 0x07}"
    ))!
    _ = attributor.accept(otherInd, targetPeripheral: targetUUID)
    require(
        attributor.accept(otherRep, targetPeripheral: targetUUID) == nil,
        "other peripheral report must be ignored"
    )

    // 3. Detect <private> redaction for target peripheral.
    let privInd = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:00:31.000000+0000",
        message: "Dispatching GATT indication for device \"\(targetUUID.uuidString)\" to session \"com.apple.BTLEServer-central-000-1\""
    ))!
    let privRep = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:00:31.001000+0000",
        message: "Updated input report for ID #1: <private>"
    ))!
    _ = attributor.accept(privInd, targetPeripheral: targetUUID)
    require(
        attributor.accept(privRep, targetPeripheral: targetUUID) == .redacted(reportID: 1),
        "expected redacted observation"
    )

    // 4. Out-of-order delivery: BTLEServer report arrives one line BEFORE bluetoothd indication.
    let oooRep = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:01:10.346000+0000",
        message: "Updated input report for ID #1: {length = 2, bytes = 0x0a00}"
    ))!
    let oooInd = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:01:10.345000+0000",
        message: "Dispatching GATT indication for device \"\(targetUUID.uuidString)\" to session \"com.apple.BTLEServer-central-000-1\""
    ))!
    require(attributor.accept(oooRep, targetPeripheral: targetUUID) == nil, "out-of-order report should wait for indication")
    guard case let .report(matchedOOO) = attributor.accept(oooInd, targetPeripheral: targetUUID) else {
        require(false, "expected out-of-order report to emit when indication arrives")
        fatalError()
    }
    require(matchedOOO.payload == Data([0x0A, 0x00]), "out-of-order payload mismatch")

    // Out-of-order release (0x0000 arriving before bluetoothd indication).
    let oooRelRep = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:01:10.520000+0000",
        message: "Updated input report for ID #1: {length = 2, bytes = 0x0000}"
    ))!
    let oooRelInd = BTLEServerLogParser.parse(ndjsonLine: makeNDJSON(
        timestamp: "2026-01-01 00:01:10.520000+0000",
        message: "Dispatching GATT indication for device \"\(targetUUID.uuidString)\" to session \"com.apple.BTLEServer-central-000-1\""
    ))!
    require(attributor.accept(oooRelRep, targetPeripheral: targetUUID) == nil, "out-of-order release should wait")
    guard case let .report(matchedOOORel) = attributor.accept(oooRelInd, targetPeripheral: targetUUID) else {
        require(false, "expected out-of-order release to emit")
        fatalError()
    }
    require(matchedOOORel.payload == Data([0x00, 0x00]), "out-of-order release payload mismatch")

    // 5. Bluetooth logging profile plist detection
    require(
        BluetoothLoggingProfileStatus.isProfileEnabled(in: [
            "DEFAULT-OPTIONS": [
                "Enable-Private-Data": true,
                "Level": ["Enable": "Debug"],
            ],
        ]),
        "valid com.apple.bluetooth plist should report enabled"
    )
    require(
        !BluetoothLoggingProfileStatus.isProfileEnabled(in: [
            "DEFAULT-OPTIONS": [
                "Enable-Private-Data": false,
                "Level": ["Enable": "Debug"],
            ],
        ]),
        "disabled Enable-Private-Data must report not enabled"
    )
    require(
        !BluetoothLoggingProfileStatus.isProfileEnabled(in: nil),
        "nil plist must report not enabled"
    )
    require(
        BluetoothLoggingProfileStatus.detect(
            nativeHIDConnected: true,
            redactedObserved: true,
            unredactedObserved: false,
            plistPath: "/nonexistent/bluetooth.plist"
        ) == .nativeHID,
        "native HID takes precedence over redacted status"
    )
    require(
        BluetoothLoggingProfileStatus.detect(
            nativeHIDConnected: false,
            redactedObserved: true,
            unredactedObserved: false,
            plistPath: "/nonexistent/bluetooth.plist"
        ) == .redacted,
        "redacted observation without native HID must report .redacted"
    )

    print("PASS: BTLEServerLogParser, attributor (7 keys, 0x01 Power, -1ms jitter, out-of-order, UUID filter, <private>) & profile detection")
}

// MARK: - InputTriggerKey left/right hardware device flags (IOLLEvent.h)
do {
    // Option both sides
    require(
        InputTriggerKey.option.keyCode(side: .right) == 0x3D,
        "right Option keyCode must be 0x3D (61)"
    )
    require(
        InputTriggerKey.option.hardwareDeviceFlag(side: .right).rawValue == 0x40,
        "right Option hardwareDeviceFlag must be NX_DEVICERALTKEYMASK (0x40)"
    )
    require(
        InputTriggerKey.option.syntheticFlags(side: .right).rawValue == 0x80040,
        "right Option syntheticFlags must equal 0x80040 (524352)"
    )
    require(
        InputTriggerKey.option.syntheticFlags(side: .right).rawValue == 524_352,
        "right Option syntheticFlags decimal value must equal 524352"
    )

    require(
        InputTriggerKey.option.keyCode(side: .left) == 0x3A,
        "left Option keyCode must be 0x3A (58)"
    )
    require(
        InputTriggerKey.option.hardwareDeviceFlag(side: .left).rawValue == 0x20,
        "left Option hardwareDeviceFlag must be NX_DEVICELALTKEYMASK (0x20)"
    )
    require(
        InputTriggerKey.option.syntheticFlags(side: .left).rawValue == 0x80020,
        "left Option syntheticFlags must equal 0x80020 (524320)"
    )
    require(
        InputTriggerKey.option.syntheticFlags(side: .left).rawValue == 524_320,
        "left Option syntheticFlags decimal value must equal 524320"
    )

    // Command both sides
    require(
        InputTriggerKey.command.keyCode(side: .left) == 0x37
            && InputTriggerKey.command.syntheticFlags(side: .left).rawValue == (0x100000 | 0x08),
        "left Command must use 0x37 and NX_DEVICELCMDKEYMASK (0x08)"
    )
    require(
        InputTriggerKey.command.keyCode(side: .right) == 0x36
            && InputTriggerKey.command.syntheticFlags(side: .right).rawValue == (0x100000 | 0x10),
        "right Command must use 0x36 and NX_DEVICERCMDKEYMASK (0x10)"
    )

    // Control both sides
    require(
        InputTriggerKey.control.keyCode(side: .left) == 0x3B
            && InputTriggerKey.control.syntheticFlags(side: .left).rawValue == (0x40000 | 0x01),
        "left Control must use 0x3B and NX_DEVICELCTLKEYMASK (0x01)"
    )
    require(
        InputTriggerKey.control.keyCode(side: .right) == 0x3E
            && InputTriggerKey.control.syntheticFlags(side: .right).rawValue == (0x40000 | 0x2000),
        "right Control must use 0x3E and NX_DEVICERCTLKEYMASK (0x2000)"
    )

    // Shift both sides
    require(
        InputTriggerKey.shift.keyCode(side: .left) == 0x38
            && InputTriggerKey.shift.syntheticFlags(side: .left).rawValue == (0x20000 | 0x02),
        "left Shift must use 0x38 and NX_DEVICELSHIFTKEYMASK (0x02)"
    )
    require(
        InputTriggerKey.shift.keyCode(side: .right) == 0x3C
            && InputTriggerKey.shift.syntheticFlags(side: .right).rawValue == (0x20000 | 0x04),
        "right Shift must use 0x3C and NX_DEVICERSHIFTKEYMASK (0x04)"
    )

    // Function key
    require(
        InputTriggerKey.function.keyCode(side: .left) == 0x3F
            && InputTriggerKey.function.keyCode(side: .right) == 0x3F
            && InputTriggerKey.function.hardwareDeviceFlag(side: .left).rawValue == 0
            && InputTriggerKey.function.hardwareDeviceFlag(side: .right).rawValue == 0,
        "function key must use 0x3F without side modifier bits"
    )
    print("PASS: InputTriggerKey left/right hardware device flags match IOLLEvent.h")
}

// MARK: - RemoteMappingTarget lockScreen & openApp1/2/3 & scrollUp/scrollDown
do {
    guard let lock = RemoteMappingTarget.lockScreen.keyboard else {
        require(false, "lockScreen must expose a keyboard shortcut")
        fatalError()
    }
    require(lock.keyCode == 0x0C, "lockScreen keyCode must be Q (0x0C)")
    let expectedLockFlags: UInt64 = 0x40000 | 0x100000 | 0x09 // Ctrl + Cmd + Left-Ctrl(0x01) + Left-Cmd(0x08)
    require(
        lock.flags.rawValue == expectedLockFlags,
        "lockScreen flags must equal 0x\(String(expectedLockFlags, radix: 16)), got 0x\(String(lock.flags.rawValue, radix: 16))"
    )
    print("PASS: RemoteMappingTarget.lockScreen flags match 0x40000 | 0x100000 | 0x09")

    let encoder = JSONEncoder()
    let decoder = JSONDecoder()
    for target in [
        RemoteMappingTarget.openApp1,
        RemoteMappingTarget.openApp2,
        RemoteMappingTarget.openApp3,
        RemoteMappingTarget.scrollUp,
        RemoteMappingTarget.scrollDown,
    ] {
        let data = try encoder.encode(target)
        let decoded = try decoder.decode(RemoteMappingTarget.self, from: data)
        require(decoded == target, "Codable round-trip failed for \(target.rawValue)")
        require(
            RemoteMappingTarget(rawValue: target.rawValue) == target,
            "rawValue round-trip failed for \(target.rawValue)"
        )
        require(RemoteMappingTarget.allCases.contains(target), "\(target.rawValue) missing from allCases")
        require(!target.title.isEmpty, "\(target.rawValue) title must not be empty")
    }
    require(RemoteMappingTarget.scrollUp.rawValue == "scrollUp", "scrollUp rawValue mismatch")
    require(RemoteMappingTarget.scrollDown.rawValue == "scrollDown", "scrollDown rawValue mismatch")
    print("PASS: openApp1/2/3 & scrollUp/scrollDown Codable round-trips")

    // Verify CastRemoteConfig defaultTemplate round-trip & default-config.json cleanliness.
    let templateData = try encoder.encode(CastRemoteConfig.defaultTemplate)
    let templateDecoded = try decoder.decode(CastRemoteConfig.self, from: templateData)
    require(
        templateDecoded == CastRemoteConfig.defaultTemplate,
        "CastRemoteConfig.defaultTemplate Codable round-trip mismatch"
    )
    let defaultConfigURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Config/default-config.json")
    if FileManager.default.fileExists(atPath: defaultConfigURL.path) {
        let fileData = try Data(contentsOf: defaultConfigURL)
        let fileConfig = try decoder.decode(CastRemoteConfig.self, from: fileData)
        require(
            fileConfig.chromecastPeripheralUUID == nil,
            "Config/default-config.json must not hardcode a personal chromecastPeripheralUUID"
        )
        require(
            fileConfig == CastRemoteConfig.defaultTemplate,
            "Config/default-config.json diverged from CastRemoteConfig.defaultTemplate"
        )
    }
    // Verify legacy JSON without optional newer fields decodes cleanly.
    let legacyJSON = """
    {
      "version": 1,
      "separateRemoteMicMode": true,
      "inputTriggerKey": "option",
      "optionSide": "right",
      "uiTheme": "apple",
      "chromecastPeripheralUUID": null,
      "quickApps": [
        { "id": "openApp1", "name": "Chrome", "bundleID": "com.google.Chrome" }
      ],
      "mappings": {
        "chromecast": { "07": "returnKey" }
      }
    }
    """
    let legacyDecoded = try decoder.decode(CastRemoteConfig.self, from: Data(legacyJSON.utf8))
    require(legacyDecoded.invertScrollDirection == false, "legacy JSON should default invertScrollDirection to false")
    require(legacyDecoded.voiceToolPreset == VoiceToolPreset.doubao.rawValue, "legacy JSON should default voiceToolPreset to doubao")
    require(legacyDecoded.customVoiceShortcut == nil, "legacy JSON should default customVoiceShortcut to nil")

    // Verify Vibe Coding preset mappings.
    let vibe = CastRemoteConfig.vibeCodingPreset
    let vibeCast = vibe.mappings["chromecast"] ?? [:]
    require(vibe.separateRemoteMicMode == true, "Vibe Coding preset must enable separate remote mic mode")
    require(vibeCast["07"] == "returnKey", "Vibe Coding OK must be returnKey")
    require(vibeCast["08"] == "deleteBackward", "Vibe Coding Mute must be deleteBackward")
    require(vibeCast["0A"] == "appSwitcher", "Vibe Coding Home must be appSwitcher")
    require(vibeCast["0C"] == "scrollUp" && vibeCast["0D"] == "scrollDown", "Vibe Coding Volume must map to scrollUp/scrollDown")
    require(vibeCast["01"] == "lockScreen", "Vibe Coding Power must be lockScreen")
    require(vibeCast["0E"] == "openApp1" && vibeCast["0F"] == "openApp2" && vibeCast["11"] == "openApp3", "Vibe Coding app buttons must map to openApp1/2/3")

    // Verify VoiceToolPreset defaults.
    require(VoiceToolPreset.doubao.defaultTriggerKey == .option && VoiceToolPreset.doubao.defaultModifierSide == .right, "Doubao preset must default to Right Option")
    require(VoiceToolPreset.appleDictation.defaultTriggerKey == .function && VoiceToolPreset.appleDictation.usesDoubleTap, "Apple Dictation preset must default to Fn double-tap")
    require(VoiceToolPreset.typeless.defaultTriggerKey == .function, "Typeless preset must default to Fn")
    require(VoiceToolPreset.superwhisper.defaultCustomShortcut?.label == "⌥Space", "Superwhisper preset must default to Option+Space")

    // Verify DoubaoShortcutStatus parsing & fallback safety.
    let rightOptDict: NSDictionary = [
        "asrLongPressShortcutKeyCode": NSNumber(value: 0x3D),
        "asrLongPressShortcutKeyDisplay": "RightOption",
    ]
    let archivedRightOpt = try NSKeyedArchiver.archivedData(
        withRootObject: rightOptDict,
        requiringSecureCoding: false
    )
    var wrappedBlob = Data([0x00, 0x11, 0x22, 0x33])
    wrappedBlob.append(archivedRightOpt)
    wrappedBlob.append(Data([0x99, 0x88]))
    guard let parsedDoubao = DoubaoShortcutStatus.parseArchiveData(wrappedBlob) else {
        require(false, "DoubaoShortcutStatus must parse archived Right Option plist")
        fatalError()
    }
    require(parsedDoubao.keyCode == 0x3D, "parsed Doubao keyCode must be 0x3D")
    require(parsedDoubao.mappedTrigger()?.key == .option && parsedDoubao.mappedTrigger()?.side == .right, "Doubao 0x3D must map to Right Option")
    require(parsedDoubao.matches(triggerKey: .option, optionSide: .right), "Doubao 0x3D must match Right Option")
    require(!parsedDoubao.matches(triggerKey: .option, optionSide: .left), "Doubao 0x3D must not match Left Option")
    require(DoubaoShortcutStatus.parseArchiveData(Data("corrupt garbage".utf8)) == nil, "corrupt Doubao data must return nil safely")
    require(DoubaoShortcutStatus.readCurrent(from: URL(fileURLWithPath: "/nonexistent/doubao.bin")) == nil, "missing Doubao file must return nil safely")
    print("PASS: CastRemoteConfig, Vibe Coding preset, VoiceToolPreset, and Doubao parser fallback")

    // Verify ContinuousScrollSession immediate emission + quick release does not overshoot.
    var emitted: [Int32] = []
    let queue = DispatchQueue(label: "test.continuous.scroll")
    let session = ContinuousScrollSession(
        initialStepPixels: 48,
        repeatDelay: 0.08,
        repeatInterval: 0.02,
        repeatStepPixels: 20,
        maxHoldDuration: 0.20,
        queue: queue,
        isInverted: { false },
        emitter: { delta in emitted.append(delta) }
    )

    session.begin(.up)
    queue.sync {}
    require(session.isScrolling && session.activeDirection == .up, "session should be scrolling up")
    require(emitted == [48], "initial scrollUp step must fire immediately with +48, got \(emitted)")

    session.end(.up)
    queue.sync {}
    require(!session.isScrolling, "session should stop on release")
    Thread.sleep(forTimeInterval: 0.12)
    queue.sync {}
    require(emitted == [48], "quick release must not emit repeat ticks, got \(emitted)")

    // Verify continuous hold emits repeat ticks and stops cleanly on opposite direction + stale release.
    emitted.removeAll()
    session.begin(.down)
    Thread.sleep(forTimeInterval: 0.14)
    queue.sync {}
    let downCount = emitted.count
    require(downCount >= 2, "holding scrollDown should emit repeat ticks, got \(emitted)")
    require(emitted.first == -48, "initial scrollDown step must be -48, got \(emitted)")
    require(emitted.dropFirst().allSatisfy { $0 == -20 }, "repeat scrollDown steps must be -20, got \(emitted)")

    emitted.removeAll()
    session.begin(.up)
    session.end(.down) // stale release for previous direction must NOT stop .up
    queue.sync {}
    require(session.activeDirection == .up, "stale end(.down) must not cancel active .up")
    require(emitted.first == 48, "switching to .up must emit +48 immediately")

    // Verify safety timeout automatically stops runaway scroll when release packet is lost.
    Thread.sleep(forTimeInterval: 0.28)
    queue.sync {}
    require(!session.isScrolling, "safety timeout must stop runaway scroll")
    let countAfterTimeout = emitted.count
    Thread.sleep(forTimeInterval: 0.08)
    queue.sync {}
    require(emitted.count == countAfterTimeout, "no ticks may emit after safety timeout")

    // Verify explicit cancel() stops immediately.
    emitted.removeAll()
    session.begin(.down)
    session.cancel()
    queue.sync {}
    require(!session.isScrolling && emitted == [-48], "cancel must stop scrolling without extra ticks")

    // Verify FW 26.7 165ms pulsed volume rocker defaults and inverted direction toggle.
    require(ContinuousScrollSession.initialStepPixels == 120, "default initialStepPixels must be 120 for FW 26.7")
    require(ContinuousScrollSession.repeatDelay == 0.09, "default repeatDelay must be 0.09s for 165ms pulse")
    require(ContinuousScrollSession.repeatInterval == 0.025, "default repeatInterval must be 0.025s")
    require(ContinuousScrollSession.repeatStepPixels == 32, "default repeatStepPixels must be 32")

    var pulsedEmitted: [Int32] = []
    let pulsedSession = ContinuousScrollSession(
        queue: queue,
        isInverted: { false },
        emitter: { delta in pulsedEmitted.append(delta) }
    )
    pulsedSession.begin(.up)
    Thread.sleep(forTimeInterval: 0.16)
    pulsedSession.end(.up)
    queue.sync {}
    require(
        pulsedEmitted.count >= 2 && pulsedEmitted.first == 120 && pulsedEmitted.dropFirst().allSatisfy { $0 == 32 },
        "165ms Chromecast volume pulse must emit initial 120px plus 32px repeat ticks, got \(pulsedEmitted)"
    )

    var invertedEmitted: [Int32] = []
    let invertedSession = ContinuousScrollSession(
        queue: queue,
        isInverted: { true },
        emitter: { delta in invertedEmitted.append(delta) }
    )
    invertedSession.begin(.up)
    invertedSession.end(.up)
    queue.sync {}
    require(invertedEmitted == [-120], "inverted scrollUp must emit -120, got \(invertedEmitted)")

    print("PASS: ContinuousScrollSession start/repeat/switch/timeout/cancel/165ms-pulse/invert")
} catch {
    FileHandle.standardError.write(Data("FAIL: \(error)\n".utf8))
    exit(1)
}

// MARK: - AudioPipe.resolveFallbackRestoreTarget
do {
    let airPods = "AirPods-UID-123"
    let builtIn = "BuiltInMicrophoneDevice"
    let virtual = "vRemoteDr2ch_UID"

    // 1. Saved AirPods still available -> restores AirPods
    let r1 = AudioPipe.resolveFallbackRestoreTarget(
        savedUID: airPods,
        availableUIDs: [airPods, builtIn, virtual],
        builtInUID: builtIn,
        virtualDriverUID: virtual
    )
    require(r1 == airPods, "expected AirPods restore when available, got \(String(describing: r1))")

    // 2. AirPods disconnected mid-session -> falls back to built-in MacBook mic
    let r2 = AudioPipe.resolveFallbackRestoreTarget(
        savedUID: airPods,
        availableUIDs: [builtIn, virtual],
        builtInUID: builtIn,
        virtualDriverUID: virtual
    )
    require(r2 == builtIn, "expected built-in fallback when AirPods disconnected, got \(String(describing: r2))")

    // 3. Saved UID was virtual driver -> falls back to built-in mic
    let r3 = AudioPipe.resolveFallbackRestoreTarget(
        savedUID: virtual,
        availableUIDs: [builtIn, virtual],
        builtInUID: builtIn,
        virtualDriverUID: virtual
    )
    require(r3 == builtIn, "expected built-in fallback when saved UID was virtual driver, got \(String(describing: r3))")

    // 4. Nothing available -> returns nil
    let r4 = AudioPipe.resolveFallbackRestoreTarget(
        savedUID: airPods,
        availableUIDs: [virtual],
        builtInUID: builtIn,
        virtualDriverUID: virtual
    )
    require(r4 == nil, "expected nil when neither saved nor built-in mic is available, got \(String(describing: r4))")

    print("PASS: AudioPipe.resolveFallbackRestoreTarget covers AirPods, disconnect fallback, virtual guard, and nil")
}

// MARK: - MicrophonePermission
do {
    final class FakeAuthorizer: MicrophoneAuthorizing {
        var authorizationStatus: AVAuthorizationStatus
        var requests: [(Bool) -> Void] = []

        init(_ status: AVAuthorizationStatus) { authorizationStatus = status }

        func requestAccess(completion: @escaping (Bool) -> Void) {
            requests.append(completion)
        }
    }

    let determined: [(AVAuthorizationStatus, MicrophoneAccess)] = [
        (.authorized, .granted), (.denied, .denied), (.restricted, .denied),
    ]
    for (status, expected) in determined {
        let authorizer = FakeAuthorizer(status)
        var received: [MicrophoneAccess] = []
        MicrophonePermission(authorizer: authorizer).requestIfNeeded { received.append($0) }
        require(received == [expected], "status \(status.rawValue) must report \(expected)")
        require(authorizer.requests.isEmpty, "status \(status.rawValue) must not prompt")
    }

    let authorizer = FakeAuthorizer(.notDetermined)
    let permission = MicrophonePermission(authorizer: authorizer)
    var answers: [MicrophoneAccess] = []
    permission.requestIfNeeded { answers.append($0) }
    permission.requestIfNeeded { answers.append($0) }
    require(authorizer.requests.count == 1, "simultaneous callers must share one prompt")
    require(answers.isEmpty, "callers must wait for the user's answer")
    authorizer.requests[0](false)
    RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    require(answers == [.denied, .denied], "every caller must receive the answer, got \(answers)")
    print("PASS: MicrophonePermission status mapping, single prompt, and shared answer")
}
