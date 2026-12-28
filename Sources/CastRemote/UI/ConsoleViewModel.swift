import AppKit
import ApplicationServices
import AVFoundation
import CoreBluetooth
import CoreGraphics
import Foundation
import SwiftUI

enum MainTab: String, CaseIterable, Identifiable {
    case remote
    case voiceAndSystem

    var id: String { rawValue }

    var title: String {
        switch self {
        case .remote: L10n.text("遥控器", "Remote")
        case .voiceAndSystem: L10n.text("语音与系统", "Voice & System")
        }
    }
}

enum PermissionKind: String, Identifiable, CaseIterable {
    case doubaoInput
    case microphone
    case accessibility
    case inputMonitoring
    case bluetooth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .doubaoInput: L10n.text("豆包输入法设置", "Doubao Input Settings")
        case .microphone: L10n.text("麦克风权限", "Microphone")
        case .accessibility: L10n.text("辅助功能权限", "Accessibility")
        case .inputMonitoring: L10n.text("输入监控权限", "Input Monitoring")
        case .bluetooth: L10n.text("蓝牙权限", "Bluetooth")
        }
    }

    var symbol: String {
        switch self {
        case .doubaoInput: "mic.badge.plus"
        case .microphone: "mic.fill"
        case .accessibility: "hand.raised.fill"
        case .inputMonitoring: "keyboard"
        case .bluetooth: "antenna.radiowaves.left.and.right"
        }
    }

    var settingsURL: URL? {
        let anchor: String
        switch self {
        case .doubaoInput: return nil
        case .microphone: anchor = "Privacy_Microphone"
        case .accessibility: anchor = "Privacy_Accessibility"
        case .inputMonitoring: anchor = "Privacy_ListenEvent"
        case .bluetooth: anchor = "Privacy_Bluetooth"
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)")
    }

    var steps: [String] {
        switch self {
        case .doubaoInput:
            return [
                L10n.text("打开“豆包输入法设置 → 语音输入”。", "Open Doubao Input Settings → Voice Input."),
                L10n.text("将麦克风选择为 vRemoteDr 2ch。", "Select vRemoteDr 2ch as the microphone."),
                L10n.text("触发键与本页保持一致。", "Match the trigger key with this app."),
            ]
        case .microphone:
            return [
                L10n.text("打开系统设置 → 隐私与安全性 → 麦克风。", "Open System Settings → Privacy & Security → Microphone."),
                L10n.text("找到 CastRemote 并开启开关。", "Find CastRemote and turn it on."),
            ]
        case .accessibility:
            return [
                L10n.text("打开系统设置 → 隐私与安全性 → 辅助功能。", "Open System Settings → Privacy & Security → Accessibility."),
                L10n.text("找到 CastRemote 并开启开关。", "Find CastRemote and turn it on."),
            ]
        case .inputMonitoring:
            return [
                L10n.text("打开系统设置 → 隐私与安全性 → 输入监控。", "Open System Settings → Privacy & Security → Input Monitoring."),
                L10n.text("开启开关，按提示重新启动应用。", "Turn it on and relaunch if prompted."),
            ]
        case .bluetooth:
            return [
                L10n.text("打开系统设置 → 隐私与安全性 → 蓝牙。", "Open System Settings → Privacy & Security → Bluetooth."),
                L10n.text("开启 CastRemote 开关后等待重连。", "Turn on CastRemote and wait for reconnection."),
            ]
        }
    }

    var actionTitle: String {
        self == .doubaoInput
            ? L10n.text("打开豆包设置", "Open Doubao Settings")
            : L10n.text("打开系统设置", "Open System Settings")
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

    func matches(triggerKey: InputTriggerKey, optionSide: ModifierSide) -> Bool {
        guard triggerKey.keyCodes.contains(Int64(keyCode)) else { return false }
        if triggerKey == .option {
            switch optionSide {
            case .left: return keyCode == 0x3A
            case .right: return keyCode == 0x3D
            }
        }
        return true
    }

    /// Best-effort read-only reader for Doubao IME's MMKV config archive.
    /// Returns nil silently if Doubao is not installed or the archive layout differs.
    static func readCurrent() -> DoubaoShortcutStatus? {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DoubaoIme/.com.apple.xpc.activityd/com.apple.xpc.activity")

        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber,
              size.intValue > 64,
              size.intValue <= 10 * 1024 * 1024,
              let data = try? Data(contentsOf: url, options: .mappedIfSafe)
        else { return nil }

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

    private static func parseArchivedPlist(_ slice: Data) -> DoubaoShortcutStatus? {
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

final class ConsoleViewModel: ObservableObject {
    @Published var selectedTab: MainTab = .remote
    @Published var selectedRemote: SupportedRemoteID = .chromecast
    @Published var highlightedButtonID: String?

    @Published var status = "启动中"
    @Published var hidConnected = false
    @Published var bleConnected = false
    @Published var remoteStreaming = false
    @Published var macInputEnabled = true
    @Published var remoteInputEnabled = true
    @Published var doubaoIsRecording = false
    @Published var doubaoInput = "--"
    @Published var driverAvailable = false
    @Published var x6Connected = false
    @Published var chromecastConnected = false
    @Published var macLevelDB: Double = -120.0
    @Published var remoteLevelDB: Double = -120.0

    @Published var microphoneGranted = false
    @Published var accessibilityGranted = false
    @Published var inputMonitoringGranted = false
    @Published var bluetoothGranted = false
    @Published var launchAtLoginEnabled = LaunchAtLogin.isEnabled
    @Published var launchAtLoginError: String?

    @Published var inputTriggerKey: InputTriggerKey = AppStorage.inputTriggerKey
    @Published var optionSide: ModifierSide = AppStorage.optionSide
    @Published var separateRemoteMicMode: Bool = AppStorage.separateRemoteMicMode
    @Published var uiTheme: UIAppearanceTheme = AppStorage.uiTheme
    @Published var doubaoShortcut: DoubaoShortcutStatus?

    @Published var activePermissionSheet: PermissionKind?

    var onStopMicrophone: (() -> Void)?
    var onRestartApp: (() -> Void)?
    var onMacInputEnabledChanged: ((Bool) -> Void)?
    var onRemoteInputEnabledChanged: ((Bool) -> Void)?
    var onInputTriggerChanged: (() -> Void)?
    var onSeparateMicModeChanged: ((Bool) -> Void)?
    var onRemoteMappingEnabledChanged: ((SupportedRemoteID, Bool) -> Void)?
    var onExportConfig: (() -> Void)?
    var onImportConfig: (() -> Void)?
    var onThemeChanged: ((UIAppearanceTheme) -> Void)?

    var palette: CastPalette {
        .forTheme(uiTheme)
    }

    var allSystemReady: Bool {
        microphoneGranted && accessibilityGranted && inputMonitoringGranted && driverAvailable
    }

    var connectionLabel: String {
        if remoteStreaming {
            return L10n.text("录音中", "Recording")
        }
        if chromecastConnected && x6Connected {
            return L10n.text("双遥控", "2 Remotes")
        }
        if chromecastConnected {
            return "Chromecast"
        }
        if x6Connected {
            return "X6"
        }
        if bleConnected || hidConnected {
            return L10n.text("连接中", "Connecting")
        }
        return L10n.text("未连接", "Disconnected")
    }

    var connectionDotColor: Color {
        if remoteStreaming { return palette.err }
        if chromecastConnected || x6Connected { return palette.ok }
        if bleConnected || hidConnected { return palette.warn }
        return palette.muted.opacity(0.55)
    }

    var normalizedActiveLevel: CGFloat {
        let db = remoteStreaming ? remoteLevelDB : max(remoteLevelDB, macLevelDB)
        guard db > -60 else { return 0 }
        return CGFloat(min(max((db + 60.0) / 54.0, 0.0), 1.0))
    }

    func selectRemote(_ remote: SupportedRemoteID) {
        guard selectedRemote != remote else { return }
        selectedRemote = remote
        highlightedButtonID = nil
    }

    func setInputTriggerKey(_ key: InputTriggerKey) {
        guard inputTriggerKey != key else { return }
        inputTriggerKey = key
        AppStorage.inputTriggerKey = key
        onInputTriggerChanged?()
    }

    func setOptionSide(_ side: ModifierSide) {
        guard optionSide != side else { return }
        optionSide = side
        AppStorage.optionSide = side
        onInputTriggerChanged?()
    }

    func setSeparateMicMode(_ enabled: Bool) {
        guard separateRemoteMicMode != enabled else { return }
        separateRemoteMicMode = enabled
        AppStorage.separateRemoteMicMode = enabled
        onSeparateMicModeChanged?(enabled)
    }

    func setUITheme(_ theme: UIAppearanceTheme) {
        guard uiTheme != theme else { return }
        uiTheme = theme
        AppStorage.uiTheme = theme
        onThemeChanged?(theme)
    }

    func setRemoteMappingEnabled(_ enabled: Bool, for remote: SupportedRemoteID) {
        RemoteMappingStore.shared.setEnabled(enabled, for: remote)
        onRemoteMappingEnabledChanged?(remote, enabled)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            try LaunchAtLogin.setEnabled(enabled)
            launchAtLoginEnabled = LaunchAtLogin.isEnabled
        } catch {
            launchAtLoginEnabled = LaunchAtLogin.isEnabled
            launchAtLoginError = error.localizedDescription
        }
    }

    func refreshConfigState() {
        inputTriggerKey = AppStorage.inputTriggerKey
        optionSide = AppStorage.optionSide
        separateRemoteMicMode = AppStorage.separateRemoteMicMode
        uiTheme = AppStorage.uiTheme
        launchAtLoginEnabled = LaunchAtLogin.isEnabled
        onThemeChanged?(uiTheme)
        refreshDoubaoShortcut()
    }

    func refreshPermissions() {
        microphoneGranted = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        accessibilityGranted = AXIsProcessTrusted()
        inputMonitoringGranted = CGPreflightListenEventAccess()
        if #available(macOS 11.0, *) {
            bluetoothGranted = CBManager.authorization == .allowedAlways
        } else {
            bluetoothGranted = true
        }
        launchAtLoginEnabled = LaunchAtLogin.isEnabled
    }

    func refreshDoubaoShortcut() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let parsed = DoubaoShortcutStatus.readCurrent()
            DispatchQueue.main.async {
                self?.doubaoShortcut = parsed
            }
        }
    }

    func openSettings(for kind: PermissionKind) {
        if kind == .doubaoInput {
            openDoubaoSettings()
            activePermissionSheet = nil
            return
        }
        guard let url = kind.settingsURL else { return }
        NSWorkspace.shared.open(url)
        activePermissionSheet = nil
    }

    func openSoundInputSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.Sound-Settings.extension?input",
            "x-apple.systempreferences:com.apple.preference.sound?input",
        ]
        for value in candidates {
            if let url = URL(string: value), NSWorkspace.shared.open(url) { break }
        }
    }

    private func openDoubaoSettings() {
        let bundleIdentifier = "com.bytedance.inputmethod.doubaoime.settings"
        let candidates = [
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier),
            URL(fileURLWithPath: "/Library/Input Methods/DoubaoIme.app/Contents/DoubaoImeSettings.app"),
        ]
        for candidate in candidates.compactMap({ $0 })
            where FileManager.default.fileExists(atPath: candidate.path) {
            if NSWorkspace.shared.open(candidate) { return }
        }
    }
}
