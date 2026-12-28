import CoreGraphics
import Foundation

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
    /// Lets the event tap distinguish vRemoter-generated events from physical
    /// keyboards, Bluetooth buttons, and external remappers.
    static let syntheticMarker: Int64 = 0x4D_49_52_42 // "MIRB"

    static func triggerDown(_ trigger: InputTriggerKey = AppStorage.inputTriggerKey) {
        post(trigger: trigger, keyDown: true)
    }

    static func triggerUp(_ trigger: InputTriggerKey = AppStorage.inputTriggerKey) {
        post(trigger: trigger, keyDown: false)
    }

    /// A deliberate short modifier click for Doubao's toggle mode.
    static func triggerTap(
        _ trigger: InputTriggerKey = AppStorage.inputTriggerKey,
        completion: (() -> Void)? = nil
    ) {
        triggerDown(trigger)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            triggerUp(trigger)
            completion?()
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
