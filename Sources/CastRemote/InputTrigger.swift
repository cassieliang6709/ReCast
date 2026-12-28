import CoreGraphics
import Foundation

enum VoiceToolPreset: String, CaseIterable, Identifiable, Codable {
    case doubao
    case appleDictation
    case typeless
    case superwhisper
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .doubao: L10n.text("豆包输入法", "Doubao IME")
        case .appleDictation: L10n.text("macOS 系统听写", "Apple Dictation")
        case .typeless: "Typeless"
        case .superwhisper: "Superwhisper"
        case .custom: L10n.text("自定义", "Custom")
        }
    }

    var defaultTriggerKey: InputTriggerKey {
        switch self {
        case .doubao: .option
        case .appleDictation: .function
        case .typeless: .function
        case .superwhisper: .option
        case .custom: .option
        }
    }

    var defaultModifierSide: ModifierSide {
        switch self {
        case .doubao: .right
        case .appleDictation, .typeless, .superwhisper, .custom: .right
        }
    }

    /// Default combo shortcut when the voice tool uses a key-chord rather than
    /// a bare modifier tap (for example Superwhisper's Option + Space).
    var defaultCustomShortcut: RemoteCustomShortcut? {
        switch self {
        case .superwhisper:
            return RemoteCustomShortcut(
                keyCode: 0x31, // Space
                flags: CGEventFlags.maskAlternate.rawValue,
                label: "⌥Space"
            )
        default:
            return nil
        }
    }

    /// Apple Dictation defaults to pressing Fn / Globe twice.
    var usesDoubleTap: Bool {
        self == .appleDictation
    }
}

struct DoubaoShortcutStatus: Equatable {
    let keyCode: Int
    let display: String

    var friendlyLabel: String {
        switch keyCode {
        case 0x3A: return L10n.text("左 ⌥", "Left ⌥")
        case 0x3D: return L10n.text("右 ⌥", "Right ⌥")
        case 0x37: return L10n.text("左 ⌘", "Left ⌘")
        case 0x36: return L10n.text("右 ⌘", "Right ⌘")
        case 0x3B: return L10n.text("左 ⌃", "Left ⌃")
        case 0x3E: return L10n.text("右 ⌃", "Right ⌃")
        case 0x38: return L10n.text("左 ⇧", "Left ⇧")
        case 0x3C: return L10n.text("右 ⇧", "Right ⇧")
        case 0x3F: return "Fn"
        default:
            let lower = display.lowercased()
            if lower.contains("rightoption") { return L10n.text("右 ⌥", "Right ⌥") }
            if lower.contains("leftoption") { return L10n.text("左 ⌥", "Left ⌥") }
            return display.isEmpty ? "Key \(keyCode)" : display
        }
    }

    func mappedTrigger() -> (key: InputTriggerKey, side: ModifierSide)? {
        switch keyCode {
        case 0x3A: return (.option, .left)
        case 0x3D: return (.option, .right)
        case 0x37: return (.command, .left)
        case 0x36: return (.command, .right)
        case 0x3B: return (.control, .left)
        case 0x3E: return (.control, .right)
        case 0x38: return (.shift, .left)
        case 0x3C: return (.shift, .right)
        case 0x3F: return (.function, .right)
        default:
            let lower = display.lowercased()
            if lower.contains("rightoption") { return (.option, .right) }
            if lower.contains("leftoption") { return (.option, .left) }
            return nil
        }
    }

    func matches(triggerKey: InputTriggerKey, optionSide: ModifierSide) -> Bool {
        guard let mapped = mappedTrigger() else {
            return triggerKey.keyCodes.contains(Int64(keyCode))
        }
        if mapped.key == .function {
            return triggerKey == .function
        }
        return mapped.key == triggerKey && mapped.side == optionSide
    }

    /// Best-effort read-only reader for Doubao IME's MMKV config archive.
    /// Returns nil silently if Doubao is not installed or the archive layout differs.
    static func readCurrent(from url: URL? = nil) -> DoubaoShortcutStatus? {
        let targetURL = url ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DoubaoIme/.com.apple.xpc.activityd/com.apple.xpc.activity")

        guard let attrs = try? FileManager.default.attributesOfItem(atPath: targetURL.path),
              let size = attrs[.size] as? NSNumber,
              size.intValue > 64,
              size.intValue <= 10 * 1024 * 1024,
              let data = try? Data(contentsOf: targetURL, options: .mappedIfSafe)
        else { return nil }

        return parseArchiveData(data)
    }

    static func parseArchiveData(_ data: Data) -> DoubaoShortcutStatus? {
        let marker = Data("bplist00".utf8)
        let trailerPrefix = Data([0, 0, 0, 0, 0, 0])
        var searchEnd = data.count

        while let startRange = data.range(of: marker, options: .backwards, in: 0..<searchEnd) {
            let start = startRange.lowerBound
            let maxEnd = min(data.count, start + 16_384)
            var scanFrom = start + 8

            while let trailerRange = data.range(of: trailerPrefix, in: scanFrom..<maxEnd) {
                let trailerStart = trailerRange.lowerBound
                let candidateEnd = trailerStart + 32
                if candidateEnd <= data.count {
                    let offsetSize = data[trailerStart + 6]
                    let refSize = data[trailerStart + 7]
                    if (offsetSize == 1 || offsetSize == 2 || offsetSize == 4),
                       (refSize == 1 || refSize == 2 || refSize == 4) {
                        let slice = data.subdata(in: start..<candidateEnd)
                        if let status = parseArchivedPlist(slice) {
                            return status
                        }
                    }
                }
                scanFrom = trailerRange.lowerBound + 1
            }

            if start == 0 { break }
            searchEnd = start
        }

        return nil
    }

    static func parseArchivedPlist(_ slice: Data) -> DoubaoShortcutStatus? {
        guard let raw = try? PropertyListSerialization.propertyList(
            from: slice,
            options: [],
            format: nil
        ) as? [String: Any],
              let objects = raw["$objects"] as? [Any],
              let top = raw["$top"] as? [String: Any],
              let rootUID = top["root"] else {
            return nil
        }

        guard let rootIndex = uidIndex(rootUID),
              rootIndex < objects.count,
              let rootDict = objects[rootIndex] as? [String: Any],
              let keyRefs = rootDict["NS.keys"] as? [Any],
              let valRefs = rootDict["NS.objects"] as? [Any],
              keyRefs.count == valRefs.count else {
            return nil
        }

        var dict: [String: Any] = [:]
        dict.reserveCapacity(keyRefs.count)
        for i in 0..<keyRefs.count {
            guard let kIdx = uidIndex(keyRefs[i]), kIdx < objects.count,
                  let key = objects[kIdx] as? String,
                  let vIdx = uidIndex(valRefs[i]), vIdx < objects.count else {
                continue
            }
            dict[key] = objects[vIdx]
        }

        let keyCode = (dict["asrLongPressShortcutKeyCode"] as? NSNumber)?.intValue
            ?? (dict["asrShortcutKeyCode"] as? NSNumber)?.intValue
        let display = (dict["asrLongPressShortcutKeyDisplay"] as? String)
            ?? (dict["asrShortcutKeyDisplay"] as? String)
            ?? ""

        guard let keyCode else { return nil }
        return DoubaoShortcutStatus(keyCode: keyCode, display: display)
    }

    private static func uidIndex(_ value: Any) -> Int? {
        // CFKeyedArchiverUID does not expose a public Swift type; parse its stable description.
        let desc = String(describing: value)
        guard let marker = desc.range(of: "value = ") else { return nil }
        let suffix = desc[marker.upperBound...]
        let digits = suffix.prefix { $0.isNumber }
        return Int(digits)
    }
}

enum InputTriggerKey: String, CaseIterable, Identifiable {
    case option
    case command
    case control
    case shift
    case function

    var id: String { rawValue }

    var title: String {
        switch self {
        case .option: "Option (⌥)"
        case .command: "Command (⌘)"
        case .control: "Control (⌃)"
        case .shift: "Shift (⇧)"
        case .function: "Fn / Globe"
        }
    }

    var keyCodes: Set<Int64> {
        switch self {
        case .option: [0x3A, 0x3D]
        case .command: [0x37, 0x36]
        case .control: [0x3B, 0x3E]
        case .shift: [0x38, 0x3C]
        case .function: [0x3F]
        }
    }

    func keyCode(side: ModifierSide) -> CGKeyCode {
        switch self {
        case .option: side == .left ? 0x3A : 0x3D
        case .command: side == .left ? 0x37 : 0x36
        case .control: side == .left ? 0x3B : 0x3E
        case .shift: side == .left ? 0x38 : 0x3C
        case .function: 0x3F
        }
    }

    var primaryKeyCode: CGKeyCode {
        keyCode(side: AppStorage.optionSide)
    }

    var flag: CGEventFlags {
        switch self {
        case .option: .maskAlternate
        case .command: .maskCommand
        case .control: .maskControl
        case .shift: .maskShift
        case .function: .maskSecondaryFn
        }
    }

    /// Device-dependent modifier side bit (IOKit IOLLEvent.h).
    /// Doubao IME distinguishes Left Option (0x80020) vs Right Option (0x80040)
    /// when different shortcuts are bound to tap vs long-press modes.
    func hardwareDeviceFlag(side: ModifierSide) -> CGEventFlags {
        switch self {
        case .option: CGEventFlags(rawValue: side == .left ? 0x20 : 0x40)      // NX_DEVICELALTKEYMASK / NX_DEVICERALTKEYMASK
        case .command: CGEventFlags(rawValue: side == .left ? 0x08 : 0x10)     // NX_DEVICELCMDKEYMASK / NX_DEVICERCMDKEYMASK
        case .control: CGEventFlags(rawValue: side == .left ? 0x01 : 0x2000)   // NX_DEVICELCTLKEYMASK / NX_DEVICERCTLKEYMASK
        case .shift: CGEventFlags(rawValue: side == .left ? 0x02 : 0x04)       // NX_DEVICELSHIFTKEYMASK / NX_DEVICERSHIFTKEYMASK
        case .function: []
        }
    }

    var hardwareDeviceFlag: CGEventFlags {
        hardwareDeviceFlag(side: AppStorage.optionSide)
    }

    func syntheticFlags(side: ModifierSide) -> CGEventFlags {
        CGEventFlags(rawValue: flag.rawValue | hardwareDeviceFlag(side: side).rawValue)
    }

    var syntheticFlags: CGEventFlags {
        syntheticFlags(side: AppStorage.optionSide)
    }
}

enum Key {
    /// Lets the event tap distinguish CastRemote-generated events from physical
    /// keyboards, Bluetooth buttons, and external remappers.
    static let syntheticMarker: Int64 = 0x4D_49_52_42 // "MIRB"

    static var activeCustomShortcut: RemoteCustomShortcut? {
        let preset = AppStorage.voiceToolPreset
        if preset == .custom || preset == .superwhisper {
            return AppStorage.customVoiceShortcut ?? preset.defaultCustomShortcut
        }
        return nil
    }

    static func triggerDown(_ trigger: InputTriggerKey = AppStorage.inputTriggerKey) {
        if let custom = activeCustomShortcut {
            custom.post(isDown: true)
            print("[KEY] synthetic custom voice shortcut DOWN label=\(custom.label)")
            return
        }
        post(trigger: trigger, keyDown: true)
    }

    static func triggerUp(_ trigger: InputTriggerKey = AppStorage.inputTriggerKey) {
        if let custom = activeCustomShortcut {
            custom.post(isDown: false)
            print("[KEY] synthetic custom voice shortcut UP label=\(custom.label)")
            return
        }
        post(trigger: trigger, keyDown: false)
    }

    /// Deliberate short trigger click for toggle-mode dictation tools.
    /// Sends a double-tap for Apple Dictation when Fn / Globe is selected.
    static func triggerTap(
        _ trigger: InputTriggerKey = AppStorage.inputTriggerKey,
        completion: (() -> Void)? = nil
    ) {
        let needsDoubleTap = activeCustomShortcut == nil
            && AppStorage.voiceToolPreset.usesDoubleTap
            && trigger == .function

        triggerDown(trigger)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            triggerUp(trigger)
            if needsDoubleTap {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    triggerDown(trigger)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                        triggerUp(trigger)
                        completion?()
                    }
                }
            } else {
                completion?()
            }
        }
    }

    private static func post(trigger: InputTriggerKey, keyDown: Bool) {
        let side = AppStorage.optionSide
        let flags = keyDown ? trigger.syntheticFlags(side: side) : []
        let source = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(
            keyboardEventSource: source,
            virtualKey: trigger.keyCode(side: side),
            keyDown: keyDown
        ) else { return }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: syntheticMarker)
        event.post(tap: .cghidEventTap)
        print(
            "[KEY] synthetic \(trigger.title) side=\(side.rawValue) " +
            (keyDown ? "DOWN" : "UP") +
            " flags=0x\(String(flags.rawValue, radix: 16))"
        )
    }
}
