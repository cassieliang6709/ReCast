// CastRemote for macOS.
//
// 1. Supported remote voice key → matching Option (or configured modifier) toggle semantics
// 2. Remote ATVV audio (separate mic auto-switching or optional dual mix) → vRemoteDr 2ch → Doubao
// 3. A physical Mac trigger key controls the same remote microphone session
//
// macOS-only. Requires:
//   * Chromecast Remote or X6-Remote paired in System Settings → Bluetooth
//   * Accessibility & Input Monitoring permissions (System Settings → Privacy & Security)
//   * vRemoteDriver.driver installed and visible as vRemoteDr 2ch in
//     System Settings → Sound → Input/Output
//   * Doubao IME configured for matching trigger key (default: Right Option)
//
// Quit:  menu bar icon → 退出 CastRemote, or Ctrl+C

import AppKit
import CoreGraphics
import Darwin
import Foundation
import UniformTypeIdentifiers

// MARK: - Menu bar UI

final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var headerLabel: NSMenuItem!

    private var x6HIDConnected = false
    private var x6BLEConnected = false
    private var x6RemoteStreaming = false
    private var chromecastHIDConnected = false
    private var chromecastBLEConnected = false
    private var chromecastRemoteStreaming = false
    private var remoteStreaming = false

    private var lastVoiceRemote: VoiceRemoteID?

    private let x6 = X6HIDBridge()
    private let chromecastHID = ChromecastRemoteHIDBridge()
    private let x6SearchSuppressor = X6SearchSuppressor()
    private let doubaoAudioState = DoubaoAudioStateMonitor()
    private lazy var x6Session = X6SessionCoordinator(
        doubaoState: doubaoAudioState,
        separateRemoteMicMode: AppStorage.separateRemoteMicMode
    )
    private let debugWindow = DebugWindowController()
    private let x6BLE = BLEBridge(
        nameHint: "X6-Remote",
        savedUUIDFilename: "x6-uuid.txt",
        recordingPrefix: "x6-voice",
        logTag: "X6-BLE",
        resetSessionOnConnect: true
    )
    private let chromecastBLE = BLEBridge(
        nameHint: "Chromecast Remote",
        savedUUIDFilename: "chromecast-remote-uuid.txt",
        recordingPrefix: "chromecast-remote-voice",
        logTag: "CAST-BLE",
        resetSessionOnConnect: true
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppStorage.prepare()
        CastRemoteConfigStore.shared.migrateLegacyVRemoterIfNeeded()
        CastRemoteConfigStore.shared.load()
        if UserDefaults.standard.object(forKey: "remoteMappingEnabled.chromecast") == nil {
            RemoteMappingStore.shared.setEnabled(true, for: .chromecast)
        }

        // Keep one continuous diagnostic history; Log.swift rotates at 5 MB.
        Log.setEnabled(true)
        let appVersion = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "development"
        print("[APP] ===== CastRemote \(appVersion) started =====")

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let statusImage = LogoAsset.image.copy() as? NSImage
        statusImage?.size = NSSize(width: 18, height: 18)
        statusItem.button?.image = statusImage
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.title = ""
        NSApp.applicationIconImage = LogoAsset.image

        let menu = NSMenu()
        menu.delegate = self

        let header = NSMenuItem(
            title: L10n.text("状态 · 启动中", "Status · Starting"),
            action: nil,
            keyEquivalent: ""
        )
        header.isEnabled = false
        menu.addItem(header)
        headerLabel = header

        menu.addItem(.separator())

        let open = NSMenuItem(
            title: L10n.text("打开 CastRemote", "Open CastRemote"),
            action: #selector(openDebugWindow),
            keyEquivalent: ""
        )
        open.target = self
        menu.addItem(open)

        let exportItem = NSMenuItem(
            title: L10n.text("导出配置…", "Export Config…"),
            action: #selector(exportConfigAction),
            keyEquivalent: ""
        )
        exportItem.target = self
        menu.addItem(exportItem)

        let importItem = NSMenuItem(
            title: L10n.text("导入配置…", "Import Config…"),
            action: #selector(importConfigAction),
            keyEquivalent: ""
        )
        importItem.target = self
        menu.addItem(importItem)

        menu.addItem(.separator())

        let restart = NSMenuItem(
            title: L10n.text("重新启动", "Restart"),
            action: #selector(restartApp),
            keyEquivalent: ""
        )
        restart.target = self
        menu.addItem(restart)

        let quit = NSMenuItem(
            title: L10n.text("退出 CastRemote", "Quit CastRemote"),
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        wireDebugWindow()

        // Ensure default input device is restored if a previous run exited
        // while switched to vRemoteDr 2ch, before starting the voice coordinator.
        AudioPipe.shared.recoverDefaultInputIfStranded()
        AudioPipe.shared.onMacLevel = { [weak self] db in
            self?.debugWindow.updateMacLevel(db)
        }
        AudioPipe.shared.onRouteChanged = { [weak self] _ in
            self?.updateStatus()
        }

        // X6 HID observation and ATVV audio are independent connections.
        x6.onConnectionChanged = { [weak self] connected in
            self?.x6HIDConnected = connected
            self?.updateStatus()
        }
        x6.onShortPress = { [weak self] in
            self?.x6Session.remoteHIDShortPress()
        }
        x6.onLongPressEnded = { [weak self] in
            self?.x6Session.remoteHIDLongPressEnded()
        }
        x6.onNativeSearchEdge = { [weak self] in
            self?.x6SearchSuppressor.arm()
        }
        x6SearchSuppressor.onTriggerDownObserved = { [weak self] synthetic in
            self?.x6Session.triggerDownObserved(isSynthetic: synthetic)
        }
        x6SearchSuppressor.onTriggerUpObserved = { [weak self] synthetic in
            self?.x6Session.triggerUpObserved(isSynthetic: synthetic)
        }
        x6BLE.onConnectionChanged = { [weak self] connected in
            self?.x6BLEConnected = connected
            if !connected {
                self?.x6RemoteStreaming = false
                self?.x6Session.remoteDisconnected(.x6)
            }
            self?.refreshCombinedStreaming()
            self?.updateStatus()
        }
        x6BLE.onStreamingChanged = { [weak self] streaming, _ in
            self?.x6RemoteStreaming = streaming
            self?.refreshCombinedStreaming()
            self?.updateStatus()
        }
        x6BLE.onAudioStarted = { [weak self] reason, _ in
            self?.lastVoiceRemote = .x6
            self?.x6Session.remoteAudioStarted(
                remote: .x6,
                reason: reason
            )
        }
        x6BLE.onAudioStopped = { [weak self] reason in
            self?.x6Session.remoteAudioStopped(remote: .x6, reason: reason)
        }
        x6BLE.onMicrophoneOpenFailed = { [weak self] code in
            self?.x6Session.remoteMicrophoneOpenFailed(
                remote: .x6,
                code: code
            )
        }
        x6BLE.onLevel = { [weak self] db, _ in
            guard AudioPipe.shared.isRemoteInputEnabled else { return }
            self?.debugWindow.updateRemoteLevel(db)
        }

        chromecastHID.onConnectionChanged = { [weak self] connected in
            self?.chromecastHIDConnected = connected
            self?.debugWindow.updateBluetoothLogStatus(nativeHIDConnected: connected)
            self?.updateStatus()
        }
        chromecastHID.onBTLEServerLogRedactedChanged = { [weak self] redacted in
            self?.debugWindow.updateBluetoothLogStatus(redactedObserved: redacted)
        }
        chromecastHID.onBTLEServerReportObserved = { [weak self] in
            self?.debugWindow.updateBluetoothLogStatus(
                redactedObserved: false,
                unredactedObserved: true
            )
        }
        chromecastBLE.onPeripheralUUIDChanged = { [weak self] uuid in
            self?.chromecastHID.updateKnownPeripheralUUID(uuid)
        }
        chromecastBLE.onConnectionChanged = { [weak self] connected in
            self?.chromecastBLEConnected = connected
            if !connected {
                self?.chromecastRemoteStreaming = false
                self?.x6Session.remoteDisconnected(.chromecast)
                self?.chromecastHID.releasePressedButtons()
            }
            self?.refreshCombinedStreaming()
            self?.updateStatus()
        }
        chromecastBLE.onStreamingChanged = { [weak self] streaming, _ in
            self?.chromecastRemoteStreaming = streaming
            self?.refreshCombinedStreaming()
            self?.updateStatus()
        }
        chromecastBLE.onAudioStarted = { [weak self] reason, _ in
            self?.lastVoiceRemote = .chromecast
            self?.x6Session.remoteAudioStarted(
                remote: .chromecast,
                reason: reason,
                supportsPhysicalHoldGesture: true
            )
        }
        chromecastBLE.onAudioStopped = { [weak self] reason in
            self?.x6Session.remoteAudioStopped(
                remote: .chromecast,
                reason: reason
            )
        }
        chromecastBLE.onMicrophoneOpenFailed = { [weak self] code in
            self?.x6Session.remoteMicrophoneOpenFailed(
                remote: .chromecast,
                code: code
            )
        }
        chromecastBLE.onLevel = { [weak self] db, _ in
            guard AudioPipe.shared.isRemoteInputEnabled else { return }
            self?.debugWindow.updateRemoteLevel(db)
        }

        x6Session.preferredRemoteProvider = { [weak self] in
            self?.preferredVoiceRemote()
        }
        x6Session.onMicrophoneCloseRequested = { [weak self] in
            self?.closeAllRemoteMicrophones()
        }
        x6Session.onMicrophoneOpenRequested = {
            [weak self] remote, bypassDebounce in
            guard AudioPipe.shared.isRemoteInputEnabled else {
                print("[AUDIO] 遥控器未勾选，跳过主动开麦")
                return .unavailable
            }
            return self?.openRemoteMicrophone(
                remote,
                bypassDebounce: bypassDebounce
            ) ?? .unavailable
        }
        x6Session.onStateChanged = { [weak self] status in
            self?.headerLabel.title = L10n.text("状态 · \(status)", "Status · \(status)")
            self?.updateStatus()
        }

        x6.setRemappingEnabled(RemoteMappingStore.shared.isEnabled(.x6))
        chromecastHID.setRemappingEnabled(RemoteMappingStore.shared.isEnabled(.chromecast))

        x6Session.start()
        x6SearchSuppressor.start()
        x6.start()
        x6BLE.start()
        chromecastHID.start()
        chromecastBLE.start()

        DispatchQueue.main.async { [weak self] in
            self?.debugWindow.show()
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateStatus()
    }

    private func updateStatus() {
        let anyHID = x6HIDConnected || chromecastHIDConnected
        let anyBLE = x6BLEConnected || chromecastBLEConnected
        let doubaoSnapshot = doubaoAudioState.snapshotNow()
        let doubaoUsesVRemote = doubaoSnapshot.inputDeviceNames.contains("vRemoteDr 2ch")
        let statusText: String
        if doubaoSnapshot.isRecording && !doubaoUsesVRemote
            && (!AppStorage.separateRemoteMicMode || remoteStreaming)
        {
            statusText = L10n.text("豆包输入设备错误", "Incorrect Doubao input")
        } else if remoteStreaming {
            statusText = L10n.text("遥控器录音中", "Remote recording")
        } else if anyHID && anyBLE {
            statusText = L10n.text("已就绪", "Ready")
        } else if anyHID || anyBLE {
            statusText = L10n.text("正在连接语音服务", "Connecting voice service")
        } else {
            statusText = L10n.text("等待遥控器", "Waiting for remote")
        }
        statusItem.button?.toolTip = "CastRemote · \(statusText)"
        headerLabel.title = L10n.text("状态 · \(statusText)", "Status · \(statusText)")
        debugWindow.update(
            status: statusText,
            hidConnected: anyHID,
            bleConnected: anyBLE,
            remoteStreaming: remoteStreaming,
            macInputEnabled: AudioPipe.shared.isMacInputEnabled,
            remoteInputEnabled: AudioPipe.shared.isRemoteInputEnabled,
            doubaoIsRecording: doubaoSnapshot.isRecording,
            doubaoInput: doubaoSnapshot.deviceSummary,
            driverAvailable: AudioPipe.shared.isOutputDeviceAvailable,
            x6Connected: x6HIDConnected || x6BLEConnected,
            chromecastConnected: chromecastHIDConnected || chromecastBLEConnected,
            macLevelDB: nil,
            remoteLevelDB: nil
        )
    }

    private func wireDebugWindow() {
        debugWindow.onStopMicrophone = { [weak self] in
            self?.stopMicrophoneNow()
        }
        debugWindow.onRestartApp = { [weak self] in
            self?.restartAppNow()
        }
        debugWindow.onMacInputEnabledChanged = { [weak self] enabled in
            let audio = AudioPipe.shared
            audio.setInputEnabled(
                mac: enabled,
                remote: audio.isRemoteInputEnabled
            )
            self?.updateStatus()
        }
        debugWindow.onRemoteInputEnabledChanged = { [weak self] enabled in
            let audio = AudioPipe.shared
            audio.setInputEnabled(
                mac: audio.isMacInputEnabled,
                remote: enabled
            )
            if !enabled {
                self?.x6BLE.closeMicrophone(force: true)
                self?.chromecastBLE.closeMicrophone(force: true)
                self?.debugWindow.updateRemoteLevel(-120)
            } else if self?.doubaoAudioState.snapshotNow().isRecording == true {
                self?.openPreferredRemoteMicrophone()
            }
            self?.updateStatus()
        }
        debugWindow.onInputTriggerChanged = { [weak self] in
            self?.x6SearchSuppressor.triggerConfigurationDidChange()
            CastRemoteConfigStore.shared.save()
        }
        debugWindow.onSeparateMicModeChanged = { [weak self] enabled in
            AppStorage.separateRemoteMicMode = enabled
            AudioPipe.shared.setSeparateRemoteMicMode(enabled)
            self?.x6Session.separateRemoteMicMode = enabled
            CastRemoteConfigStore.shared.save()
            self?.updateStatus()
        }
        debugWindow.onRemoteMappingEnabledChanged = { [weak self] remote, enabled in
            switch remote {
            case .x6:
                self?.x6.setRemappingEnabled(enabled)
            case .chromecast:
                self?.chromecastHID.setRemappingEnabled(enabled)
            }
            CastRemoteConfigStore.shared.save()
        }
        debugWindow.onExportConfig = { [weak self] in
            self?.exportConfig()
        }
        debugWindow.onImportConfig = { [weak self] in
            self?.importConfig()
        }
    }

    @objc private func openDebugWindow() {
        debugWindow.show()
    }

    @objc private func exportConfigAction() {
        exportConfig()
    }

    @objc private func importConfigAction() {
        importConfig()
    }

    private func exportConfig() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.title = L10n.text("导出 CastRemote 配置", "Export CastRemote Config")
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "CastRemote-config.json"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CastRemoteConfigStore.shared.export(to: url)
        } catch {
            showErrorAlert(
                title: L10n.text("导出配置失败", "Failed to Export Config"),
                message: error.localizedDescription
            )
        }
    }

    private func importConfig() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = L10n.text("导入 CastRemote 配置", "Import CastRemote Config")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CastRemoteConfigStore.shared.importConfig(from: url)
            x6SearchSuppressor.triggerConfigurationDidChange()
            AudioPipe.shared.setSeparateRemoteMicMode(AppStorage.separateRemoteMicMode)
            AudioPipe.shared.setInputEnabled(
                mac: AppStorage.macInputEnabled,
                remote: AppStorage.remoteInputEnabled
            )
            x6Session.separateRemoteMicMode = AppStorage.separateRemoteMicMode
            x6.setRemappingEnabled(RemoteMappingStore.shared.isEnabled(.x6))
            chromecastHID.setRemappingEnabled(RemoteMappingStore.shared.isEnabled(.chromecast))
            debugWindow.refreshConfigState()
            updateStatus()
        } catch {
            showErrorAlert(
                title: L10n.text("导入配置失败", "Failed to Import Config"),
                message: error.localizedDescription
            )
        }
    }

    private func showErrorAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L10n.text("好", "OK"))
        alert.runModal()
    }

    private func stopMicrophoneNow() {
        x6Session.forceClose()
        x6BLE.closeMicrophone(force: true)
        chromecastBLE.closeMicrophone(force: true)
        AudioPipe.shared.setRemoteActive(false)
        updateStatus()
    }

    @objc private func restartApp() {
        restartAppNow()
    }

    private func restartAppNow() {
        stopMicrophoneNow()
        let bundleURL = Bundle.main.bundleURL
        let launcher = Process()
        launcher.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        launcher.arguments = ["-n", bundleURL.path]
        do {
            try launcher.run()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                NSApp.terminate(nil)
            }
        } catch {
            print("[APP] 重启失败: \(error.localizedDescription)")
        }
    }

    private func refreshCombinedStreaming() {
        remoteStreaming = x6RemoteStreaming || chromecastRemoteStreaming
    }

    private func preferredVoiceRemote() -> VoiceRemoteID? {
        if let lastVoiceRemote {
            switch lastVoiceRemote {
            case .x6 where x6BLEConnected:
                return .x6
            case .chromecast where chromecastBLEConnected:
                return .chromecast
            default:
                break
            }
        }
        if x6BLEConnected { return .x6 }
        if chromecastBLEConnected { return .chromecast }
        return nil
    }

    private func openRemoteMicrophone(
        _ remote: VoiceRemoteID,
        bypassDebounce: Bool
    ) -> RemoteMicrophoneOpenResult {
        switch remote {
        case .x6:
            guard x6BLEConnected else { return .unavailable }
            return x6BLE.openMicrophone(bypassDebounce: bypassDebounce)
        case .chromecast:
            guard chromecastBLEConnected else { return .unavailable }
            return chromecastBLE.openMicrophone(
                bypassDebounce: bypassDebounce
            )
        }
    }

    private func openPreferredRemoteMicrophone() {
        guard let remote = preferredVoiceRemote() else { return }
        _ = openRemoteMicrophone(remote, bypassDebounce: false)
    }

    private func closeAllRemoteMicrophones() {
        x6BLE.closeMicrophone(force: true)
        chromecastBLE.closeMicrophone(force: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        x6.stop()
        chromecastHID.stop()
        x6SearchSuppressor.stop()
        x6Session.stop()
        x6BLE.stop()
        chromecastBLE.stop()
        AudioPipe.shared.stop()
        ContinuousScrollSession.shared.cancel()
        AppSwitcherSession.shared.cancel()
    }
}

// MARK: - Entry

#if DEBUG
if CommandLine.arguments.contains("--voice-session-self-test") {
    exit(VoiceSessionSelfTest.run() ? EXIT_SUCCESS : EXIT_FAILURE)
}
#endif

let app = NSApplication.shared
let delegate = AppController()
app.delegate = delegate

// Convert SIGTERM (including `kill`/`pkill`) into a normal AppKit
// termination so modifier keys and the CoreAudio IOProc are always released.
signal(SIGTERM, SIG_IGN)
let terminationSignal = DispatchSource.makeSignalSource(
    signal: SIGTERM,
    queue: .main
)
terminationSignal.setEventHandler {
    NSApp.terminate(nil)
}
terminationSignal.resume()

app.run()
