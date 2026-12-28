import AppKit
import SwiftUI

final class DebugWindowController: NSObject, NSWindowDelegate {
    private let viewModel = ConsoleViewModel()
    private var window: NSWindow?
    private var hostingController: NSHostingController<MainRootView>?
    private var activationObserver: NSObjectProtocol?

    var onStopMicrophone: (() -> Void)? {
        didSet { viewModel.onStopMicrophone = onStopMicrophone }
    }
    var onRestartApp: (() -> Void)? {
        didSet { viewModel.onRestartApp = onRestartApp }
    }
    var onMacInputEnabledChanged: ((Bool) -> Void)? {
        didSet { viewModel.onMacInputEnabledChanged = onMacInputEnabledChanged }
    }
    var onRemoteInputEnabledChanged: ((Bool) -> Void)? {
        didSet { viewModel.onRemoteInputEnabledChanged = onRemoteInputEnabledChanged }
    }
    var onInputTriggerChanged: (() -> Void)? {
        didSet { viewModel.onInputTriggerChanged = onInputTriggerChanged }
    }
    var onSeparateMicModeChanged: ((Bool) -> Void)? {
        didSet { viewModel.onSeparateMicModeChanged = onSeparateMicModeChanged }
    }
    var onRemoteMappingEnabledChanged: ((SupportedRemoteID, Bool) -> Void)? {
        didSet { viewModel.onRemoteMappingEnabledChanged = onRemoteMappingEnabledChanged }
    }
    var onExportConfig: (() -> Void)? {
        didSet { viewModel.onExportConfig = onExportConfig }
    }
    var onImportConfig: (() -> Void)? {
        didSet { viewModel.onImportConfig = onImportConfig }
    }

    override init() {
        super.init()
        viewModel.onThemeChanged = { [weak self] theme in
            self?.applyWindowAppearance(theme)
        }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.viewModel.refreshPermissions()
            self?.viewModel.refreshDoubaoShortcut()
            self?.viewModel.refreshBluetoothProfileStatus()
        }
    }

    deinit {
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
        }
    }

    func show() {
        if window == nil {
            createWindow()
        }
        viewModel.refreshPermissions()
        viewModel.refreshConfigState()
        applyWindowAppearance(viewModel.uiTheme)

        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        viewModel.requestMicrophoneAccessIfNeeded()
    }

    func update(
        status: String,
        hidConnected: Bool,
        bleConnected: Bool,
        remoteStreaming: Bool,
        macInputEnabled: Bool,
        remoteInputEnabled: Bool,
        doubaoIsRecording: Bool,
        doubaoInput: String,
        driverAvailable: Bool,
        x6Connected: Bool,
        chromecastConnected: Bool,
        macLevelDB: Double? = nil,
        remoteLevelDB: Double? = nil
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.viewModel.status = status
            self.viewModel.hidConnected = hidConnected
            self.viewModel.bleConnected = bleConnected
            self.viewModel.remoteStreaming = remoteStreaming
            self.viewModel.macInputEnabled = macInputEnabled
            self.viewModel.remoteInputEnabled = remoteInputEnabled
            self.viewModel.doubaoIsRecording = doubaoIsRecording
            self.viewModel.doubaoInput = doubaoInput
            self.viewModel.driverAvailable = driverAvailable
            self.viewModel.x6Connected = x6Connected
            self.viewModel.chromecastConnected = chromecastConnected
            if let macLevelDB {
                self.viewModel.macLevelDB = macLevelDB
            }
            if let remoteLevelDB {
                self.viewModel.remoteLevelDB = remoteLevelDB
            }
        }
    }

    func updateMacLevel(_ db: Double) {
        DispatchQueue.main.async { [weak self] in
            self?.viewModel.macLevelDB = db
        }
    }

    func updateRemoteLevel(_ db: Double) {
        DispatchQueue.main.async { [weak self] in
            self?.viewModel.remoteLevelDB = db
        }
    }

    func updateBluetoothLogStatus(
        nativeHIDConnected: Bool? = nil,
        redactedObserved: Bool? = nil,
        unredactedObserved: Bool? = nil
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let nativeHIDConnected {
                self.viewModel.chromecastNativeHIDConnected = nativeHIDConnected
            }
            if let redactedObserved {
                self.viewModel.btleRedactedObserved = redactedObserved
            }
            if let unredactedObserved {
                self.viewModel.btleUnredactedObserved = unredactedObserved
            }
            self.viewModel.refreshBluetoothProfileStatus()
        }
    }

    func refreshConfigState() {
        DispatchQueue.main.async { [weak self] in
            self?.viewModel.refreshConfigState()
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    private func createWindow() {
        let rootView = MainRootView(viewModel: viewModel)
        let hosting = NSHostingController(rootView: rootView)
        hostingController = hosting

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 740, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.contentViewController = hosting
        win.title = "CastRemote"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.appearance = NSAppearance(named: .aqua)
        win.backgroundColor = viewModel.palette.nsBackgroundColor
        win.minSize = NSSize(width: 700, height: 520)
        win.setContentSize(NSSize(width: 740, height: 560))
        win.center()
        win.delegate = self

        window = win
    }

    private func applyWindowAppearance(_ theme: UIAppearanceTheme) {
        guard let window else { return }
        window.appearance = NSAppearance(named: .aqua)
        window.backgroundColor = CastPalette.forTheme(theme).nsBackgroundColor
    }
}

private struct MainRootView: View {
    @ObservedObject var viewModel: ConsoleViewModel

    private var palette: CastPalette { viewModel.palette }

    var body: some View {
        VStack(spacing: 0) {
            headerBar

            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)

            Group {
                switch viewModel.selectedTab {
                case .remote:
                    VStack(spacing: 0) {
                        // Voice & System already lists Microphone among missing items.
                        if viewModel.microphoneAccess == .denied {
                            MicrophoneDeniedBanner {
                                viewModel.openSettings(for: .microphone)
                            }
                        }
                        KeyMappingPanel(viewModel: viewModel)
                    }
                case .voiceAndSystem:
                    VoiceSystemPanel(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 700, minHeight: 520)
        .background(palette.bg)
        .environment(\.castPalette, palette)
        .preferredColorScheme(.light)
        .sheet(item: $viewModel.activePermissionSheet) { kind in
            PermissionSheet(
                kind: kind,
                onOpenSettings: { viewModel.openSettings(for: kind) },
                onClose: { viewModel.activePermissionSheet = nil }
            )
            .environment(\.castPalette, palette)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            // Space for macOS traffic lights under fullSizeContentView
            Spacer()
                .frame(width: 66)

            Text("CastRemote")
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundColor(palette.text)

            // Compact live connection pill
            HStack(spacing: 6) {
                CastStatusDot(color: viewModel.connectionDotColor, size: 6.5)
                Text(viewModel.connectionLabel)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(palette.text.opacity(0.85))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(palette.hairline, lineWidth: 1)
            )

            if viewModel.remoteStreaming {
                Button(L10n.text("结束录音", "Stop")) {
                    viewModel.onStopMicrophone?()
                }
                .buttonStyle(CastButtonStyle(variant: .danger, compact: true))
            }

            Spacer()

            CastSegmentedControl(
                items: [
                    (value: MainTab.remote, title: MainTab.remote.title),
                    (value: MainTab.voiceAndSystem, title: MainTab.voiceAndSystem.title),
                ],
                selection: $viewModel.selectedTab,
                fontSize: 12,
                horizontalPadding: 12,
                verticalPadding: 4.5
            )
        }
        .padding(.trailing, 18)
        .padding(.vertical, 12)
        .frame(height: 52)
        .background(palette.bg)
    }
}
