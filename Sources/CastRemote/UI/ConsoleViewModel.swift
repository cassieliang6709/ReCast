import AppKit
import ApplicationServices
import CoreBluetooth
import CoreGraphics
import Foundation
import SwiftUI
import UniformTypeIdentifiers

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

    @Published private(set) var microphoneAccess: MicrophoneAccess = .notDetermined
    @Published var accessibilityGranted = false
    @Published var inputMonitoringGranted = false
    @Published var bluetoothGranted = false
    @Published var launchAtLoginEnabled = LaunchAtLogin.isEnabled
    @Published var launchAtLoginError: String?

    @Published var inputTriggerKey: InputTriggerKey = AppStorage.inputTriggerKey
    @Published var optionSide: ModifierSide = AppStorage.optionSide
    @Published var separateRemoteMicMode: Bool = AppStorage.separateRemoteMicMode
    @Published var invertScrollDirection: Bool = AppStorage.invertScrollDirection
    @Published var voiceToolPreset: VoiceToolPreset = AppStorage.voiceToolPreset
    @Published var customVoiceShortcut: RemoteCustomShortcut? = AppStorage.customVoiceShortcut
    @Published var uiTheme: UIAppearanceTheme = AppStorage.uiTheme
    @Published var doubaoShortcut: DoubaoShortcutStatus?
    @Published var bluetoothProfileStatus: BluetoothLoggingProfileStatus = .notInstalled
    @Published var btleRedactedObserved = false
    @Published var btleUnredactedObserved = false
    @Published var chromecastNativeHIDConnected = false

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

    private let microphonePermission: MicrophonePermission

    init(microphonePermission: MicrophonePermission = .shared) {
        self.microphonePermission = microphonePermission
    }

    var microphoneGranted: Bool { microphoneAccess == .granted }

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

    func setInvertScrollDirection(_ enabled: Bool) {
        guard invertScrollDirection != enabled else { return }
        invertScrollDirection = enabled
        AppStorage.invertScrollDirection = enabled
        CastRemoteConfigStore.shared.save()
    }

    func selectVoiceToolPreset(_ preset: VoiceToolPreset) {
        voiceToolPreset = preset
        AppStorage.voiceToolPreset = preset
        if preset != .custom {
            inputTriggerKey = preset.defaultTriggerKey
            optionSide = preset.defaultModifierSide
            AppStorage.inputTriggerKey = preset.defaultTriggerKey
            AppStorage.optionSide = preset.defaultModifierSide
            customVoiceShortcut = preset.defaultCustomShortcut
            AppStorage.customVoiceShortcut = preset.defaultCustomShortcut
        }
        onInputTriggerChanged?()
    }

    func setCustomVoiceShortcut(_ shortcut: RemoteCustomShortcut?) {
        customVoiceShortcut = shortcut
        AppStorage.customVoiceShortcut = shortcut
        if shortcut != nil && voiceToolPreset != .superwhisper {
            voiceToolPreset = .custom
            AppStorage.voiceToolPreset = .custom
        }
        onInputTriggerChanged?()
    }

    func alignWithDoubaoShortcut() {
        guard let mapped = doubaoShortcut?.mappedTrigger() else { return }
        voiceToolPreset = .doubao
        AppStorage.voiceToolPreset = .doubao
        customVoiceShortcut = nil
        AppStorage.customVoiceShortcut = nil
        inputTriggerKey = mapped.key
        optionSide = mapped.side
        AppStorage.inputTriggerKey = mapped.key
        AppStorage.optionSide = mapped.side
        onInputTriggerChanged?()
    }

    func applyVibeCodingPreset() {
        RemoteMappingStore.shared.applyVibeCodingPreset()
        setSeparateMicMode(true)
        onRemoteMappingEnabledChanged?(.chromecast, true)
        CastRemoteConfigStore.shared.save()
    }

    func updateQuickApp(slotID: String, name: String, bundleID: String) {
        CastRemoteConfigStore.shared.updateQuickApp(
            slotID: slotID,
            name: name,
            bundleID: bundleID
        )
    }

    func chooseQuickAppFromPanel(slotID: String) {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = L10n.text("选择要一键打开的应用", "Choose an Application")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        guard panel.runModal() == .OK, let appURL = panel.url else { return }
        guard let bundle = Bundle(url: appURL),
              let bundleID = bundle.bundleIdentifier,
              !bundleID.isEmpty
        else { return }
        let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? appURL.deletingPathExtension().lastPathComponent
        updateQuickApp(slotID: slotID, name: displayName, bundleID: bundleID)
    }

    func refreshBluetoothProfileStatus() {
        let nativeHID = chromecastNativeHIDConnected
        let redacted = btleRedactedObserved
        let unredacted = btleUnredactedObserved
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let detected = BluetoothLoggingProfileStatus.detect(
                nativeHIDConnected: nativeHID,
                redactedObserved: redacted,
                unredactedObserved: unredacted
            )
            DispatchQueue.main.async {
                self?.bluetoothProfileStatus = detected
            }
        }
    }

    func installBluetoothLoggingProfile() {
        if let profileURL = BluetoothLoggingProfileStatus.bundledProfileURL() {
            NSWorkspace.shared.open(profileURL)
        }
        let settingsCandidates = [
            "x-apple.systempreferences:com.apple.Profiles-Settings.extension",
            "x-apple.systempreferences:com.apple.preferences.configurationprofiles",
        ]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            for raw in settingsCandidates {
                if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                    break
                }
            }
        }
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
        invertScrollDirection = AppStorage.invertScrollDirection
        voiceToolPreset = AppStorage.voiceToolPreset
        customVoiceShortcut = AppStorage.customVoiceShortcut
        uiTheme = AppStorage.uiTheme
        launchAtLoginEnabled = LaunchAtLogin.isEnabled
        onThemeChanged?(uiTheme)
        refreshDoubaoShortcut()
        refreshBluetoothProfileStatus()
    }

    func refreshPermissions() {
        microphoneAccess = microphonePermission.access
        accessibilityGranted = AXIsProcessTrusted()
        inputMonitoringGranted = CGPreflightListenEventAccess()
        if #available(macOS 11.0, *) {
            bluetoothGranted = CBManager.authorization == .allowedAlways
        } else {
            bluetoothGranted = true
        }
        launchAtLoginEnabled = LaunchAtLogin.isEnabled
    }

    func requestMicrophoneAccessIfNeeded() {
        microphonePermission.requestIfNeeded { [weak self] access in
            self?.microphoneAccess = access
        }
    }

    /// macOS never prompts again after a refusal, so then guide to System Settings.
    func resolveMicrophoneAccess() {
        guard microphonePermission.access == .denied else {
            requestMicrophoneAccessIfNeeded()
            return
        }
        activePermissionSheet = .microphone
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
