import SwiftUI

struct VoiceSystemPanel: View {
    @Environment(\.castPalette) private var palette
    @ObservedObject var viewModel: ConsoleViewModel
    @State private var capturingVoiceShortcut = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                voiceCard
                systemCard
                appearanceCard
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            viewModel.refreshPermissions()
            viewModel.refreshDoubaoShortcut()
            viewModel.refreshBluetoothProfileStatus()
        }
        .sheet(isPresented: $capturingVoiceShortcut) {
            KeyboardShortcutCaptureView(
                buttonTitle: L10n.text("自定义语音触发快捷键", "Custom Voice Trigger Shortcut"),
                onCancel: { capturingVoiceShortcut = false },
                onSave: { shortcut in
                    viewModel.setCustomVoiceShortcut(shortcut)
                    capturingVoiceShortcut = false
                }
            )
            .environment(\.castPalette, palette)
        }
    }

    // MARK: - Voice Input Card

    private var voiceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(L10n.text("语音输入", "Voice Input"))
            CastCard {
                // Voice tool preset
                settingsRow(title: L10n.text("语音工具预设", "Voice Tool")) {
                    Menu {
                        ForEach(VoiceToolPreset.allCases) { preset in
                            Button {
                                viewModel.selectVoiceToolPreset(preset)
                            } label: {
                                HStack {
                                    Text(preset.title)
                                    if preset == viewModel.voiceToolPreset {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Text(viewModel.voiceToolPreset.title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.text)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(palette.surfaceAlt)
                    )
                }

                CastRowDivider()

                // Mic mode
                settingsRow(title: L10n.text("麦克风模式", "Mic Mode")) {
                    CastSegmentedControl(
                        items: [
                            (value: true, title: L10n.text("独立麦", "Remote Only")),
                            (value: false, title: L10n.text("双麦混音", "Dual Mix")),
                        ],
                        selection: Binding(
                            get: { viewModel.separateRemoteMicMode },
                            set: { viewModel.setSeparateMicMode($0) }
                        ),
                        fontSize: 11.5,
                        horizontalPadding: 11,
                        verticalPadding: 4.5
                    )
                }

                CastRowDivider()

                // Trigger key + Left/Right Option or Custom combo shortcut
                settingsRow(title: L10n.text("触发键", "Trigger Key")) {
                    HStack(spacing: 8) {
                        if let custom = viewModel.customVoiceShortcut,
                           viewModel.voiceToolPreset == .superwhisper || viewModel.voiceToolPreset == .custom {
                            Text(custom.label)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(palette.text)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(palette.surfaceAlt)
                                )

                            Button(L10n.text("重录", "Record")) {
                                capturingVoiceShortcut = true
                            }
                            .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))

                            if viewModel.voiceToolPreset == .custom {
                                Button(L10n.text("改用修饰键", "Modifier")) {
                                    viewModel.setCustomVoiceShortcut(nil)
                                }
                                .buttonStyle(CastButtonStyle(variant: .subtle, compact: true))
                            }
                        } else {
                            if viewModel.inputTriggerKey != .function {
                                CastSegmentedControl(
                                    items: [
                                        (value: ModifierSide.left, title: L10n.text("左", "L")),
                                        (value: ModifierSide.right, title: L10n.text("右", "R")),
                                    ],
                                    selection: Binding(
                                        get: { viewModel.optionSide },
                                        set: { viewModel.setOptionSide($0) }
                                    ),
                                    fontSize: 11.5,
                                    horizontalPadding: 9,
                                    verticalPadding: 4.5
                                )
                            }

                            Menu {
                                ForEach(InputTriggerKey.allCases) { key in
                                    Button {
                                        viewModel.setInputTriggerKey(key)
                                    } label: {
                                        HStack {
                                            Text(key.title)
                                            if key == viewModel.inputTriggerKey {
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Text(viewModel.inputTriggerKey.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(palette.text)
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(palette.surfaceAlt)
                            )

                            if viewModel.voiceToolPreset == .custom {
                                Button(L10n.text("录组合键", "Combo")) {
                                    capturingVoiceShortcut = true
                                }
                                .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))
                            }
                        }
                    }
                }

                // Live Doubao alignment badge + one-click Align button (hidden silently if absent)
                if let doubao = viewModel.doubaoShortcut {
                    let matched = viewModel.customVoiceShortcut == nil
                        && doubao.matches(
                            triggerKey: viewModel.inputTriggerKey,
                            optionSide: viewModel.optionSide
                        )
                    CastRowDivider()
                    settingsRow(title: L10n.text("豆包对齐", "Doubao Sync")) {
                        HStack(spacing: 8) {
                            HStack(spacing: 6) {
                                CastStatusDot(color: matched ? palette.ok : palette.warn, size: 6)
                                Text(
                                    matched
                                        ? L10n.text("与豆包一致（\(doubao.friendlyLabel)）", "Matched (\(doubao.friendlyLabel))")
                                        : L10n.text("豆包当前：\(doubao.friendlyLabel)", "Doubao: \(doubao.friendlyLabel)")
                                )
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(matched ? palette.ok : palette.warn)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(matched ? palette.okBg : palette.warnBg)
                            )

                            if !matched, doubao.mappedTrigger() != nil {
                                Button(L10n.text("一键对齐", "Align")) {
                                    viewModel.alignWithDoubaoShortcut()
                                }
                                .buttonStyle(CastButtonStyle(variant: .primary, compact: true))
                            }
                        }
                    }
                }

                CastRowDivider()

                // Slim single level meter bar
                settingsRow(title: L10n.text("试音电平", "Input Level")) {
                    HStack(spacing: 10) {
                        SlimLevelBar(level: viewModel.normalizedActiveLevel, isRecording: viewModel.remoteStreaming)
                            .frame(width: 150, height: 6)

                        if viewModel.remoteStreaming {
                            Button(L10n.text("结束", "Stop")) {
                                viewModel.onStopMicrophone?()
                            }
                            .buttonStyle(CastButtonStyle(variant: .danger, compact: true))
                        }
                    }
                }
            }
        }
    }

    // MARK: - System Readiness Card

    private var systemCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(L10n.text("系统就绪", "System Readiness"))
            CastCard {
                if viewModel.allSystemReady {
                    settingsRow(title: L10n.text("权限与驱动", "Permissions & Driver")) {
                        HStack(spacing: 6) {
                            CastStatusDot(color: palette.ok, size: 7)
                            Text(L10n.text("全部就绪", "All Ready"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(palette.ok)
                        }
                    }
                } else {
                    missingItemsRows
                }

                CastRowDivider()

                // FW 26.7 Bluetooth short-report profile status & 1-click installer
                settingsRow(title: L10n.text("26.7 短报告兼容", "FW 26.7 Profile")) {
                    HStack(spacing: 8) {
                        HStack(spacing: 5) {
                            CastStatusDot(color: profileStatusColor, size: 6.5)
                            Text(profileStatusLabel)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(profileStatusColor)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(profileStatusBg)
                        )

                        if viewModel.bluetoothProfileStatus != .nativeHID {
                            Button(
                                viewModel.bluetoothProfileStatus == .unlocked
                                    ? L10n.text("重新安装", "Reinstall")
                                    : L10n.text("安装描述文件", "Install Profile")
                            ) {
                                viewModel.installBluetoothLoggingProfile()
                            }
                            .buttonStyle(
                                CastButtonStyle(
                                    variant: viewModel.bluetoothProfileStatus == .unlocked ? .subtle : .secondary,
                                    compact: true
                                )
                            )
                        }
                    }
                }

                CastRowDivider()

                VStack(alignment: .leading, spacing: 4) {
                    settingsRow(title: L10n.text("开机自动启动", "Launch at Login")) {
                        Toggle(
                            "",
                            isOn: Binding(
                                get: { viewModel.launchAtLoginEnabled },
                                set: { viewModel.setLaunchAtLogin($0) }
                            )
                        )
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }

                    if let error = viewModel.launchAtLoginError {
                        Text(error)
                            .font(.system(size: 11))
                            .foregroundColor(palette.err)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 8)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var missingItemsRows: some View {
        let missing = missingReadinessItems
        ForEach(Array(missing.enumerated()), id: \.element.id) { index, item in
            if index > 0 {
                CastRowDivider()
            }
            settingsRow(title: item.title) {
                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        CastStatusDot(color: palette.warn, size: 6)
                        Text(item.stateLabel)
                            .font(.system(size: 11.5))
                            .foregroundColor(palette.warn)
                    }

                    Button(item.actionLabel, action: item.action)
                        .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))
                }
            }
        }
    }

    private struct ReadinessItem: Identifiable {
        let id: String
        let title: String
        let stateLabel: String
        let actionLabel: String
        let action: () -> Void
    }

    private var missingReadinessItems: [ReadinessItem] {
        var items: [ReadinessItem] = []
        if !viewModel.microphoneGranted {
            items.append(.init(
                id: "mic",
                title: L10n.text("麦克风权限", "Microphone"),
                stateLabel: L10n.text("未授权", "Not granted"),
                actionLabel: L10n.text("去授权", "Grant"),
                action: { viewModel.activePermissionSheet = .microphone }
            ))
        }
        if !viewModel.accessibilityGranted {
            items.append(.init(
                id: "ax",
                title: L10n.text("辅助功能权限", "Accessibility"),
                stateLabel: L10n.text("未授权", "Not granted"),
                actionLabel: L10n.text("去授权", "Grant"),
                action: { viewModel.activePermissionSheet = .accessibility }
            ))
        }
        if !viewModel.inputMonitoringGranted {
            items.append(.init(
                id: "input",
                title: L10n.text("输入监控权限", "Input Monitoring"),
                stateLabel: L10n.text("未授权", "Not granted"),
                actionLabel: L10n.text("去授权", "Grant"),
                action: { viewModel.activePermissionSheet = .inputMonitoring }
            ))
        }
        if !viewModel.driverAvailable {
            items.append(.init(
                id: "driver",
                title: "vRemoteDr 2ch",
                stateLabel: L10n.text("未检测到", "Missing"),
                actionLabel: L10n.text("打开声音", "Open Sound"),
                action: { viewModel.openSoundInputSettings() }
            ))
        }
        return items
    }

    private var profileStatusColor: Color {
        switch viewModel.bluetoothProfileStatus {
        case .nativeHID, .unlocked: return palette.ok
        case .redacted: return palette.err
        case .notInstalled: return palette.warn
        }
    }

    private var profileStatusBg: Color {
        switch viewModel.bluetoothProfileStatus {
        case .nativeHID, .unlocked: return palette.okBg
        case .redacted: return palette.errBg
        case .notInstalled: return palette.warnBg
        }
    }

    private var profileStatusLabel: String {
        switch viewModel.bluetoothProfileStatus {
        case .nativeHID:
            return L10n.text("原生 HID 就绪", "Native HID")
        case .unlocked:
            return L10n.text("已解锁（纯内存）", "Unlocked")
        case .redacted:
            return L10n.text("被 <private> 遮蔽", "<private> Redacted")
        case .notInstalled:
            return L10n.text("未安装描述文件", "Not Installed")
        }
    }

    // MARK: - Appearance & Config Card

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(L10n.text("外观与配置", "Appearance & Config"))
            CastCard {
                settingsRow(title: L10n.text("配色主题", "Theme")) {
                    CastSegmentedControl(
                        items: [
                            (value: UIAppearanceTheme.apple, title: UIAppearanceTheme.apple.displayTitle),
                            (value: UIAppearanceTheme.paper, title: UIAppearanceTheme.paper.displayTitle),
                        ],
                        selection: Binding(
                            get: { viewModel.uiTheme },
                            set: { viewModel.setUITheme($0) }
                        ),
                        fontSize: 11.5,
                        horizontalPadding: 11,
                        verticalPadding: 4.5
                    )
                }

                CastRowDivider()

                settingsRow(title: L10n.text("配置文件", "Config File")) {
                    HStack(spacing: 8) {
                        Button(L10n.text("导出", "Export")) {
                            viewModel.onExportConfig?()
                        }
                        .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))

                        Button(L10n.text("导入", "Import")) {
                            viewModel.onImportConfig?()
                        }
                        .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))
                    }
                }
            }

            HStack {
                Spacer()
                Button(L10n.text("重置默认映射", "Reset Default Mappings")) {
                    RemoteMappingStore.shared.reset(.chromecast)
                    RemoteMappingStore.shared.reset(.x6)
                }
                .buttonStyle(CastButtonStyle(variant: .subtle, compact: true))
            }
            .padding(.top, 6)
        }
    }

    private func settingsRow<Control: View>(
        title: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(palette.text)
            Spacer()
            control()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

private struct SlimLevelBar: View {
    @Environment(\.castPalette) private var palette
    let level: CGFloat
    let isRecording: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fillWidth = max(0, min(width, width * level))
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(palette.surfaceAlt)
                Capsule(style: .continuous)
                    .fill(isRecording ? palette.ok : palette.accent.opacity(0.65))
                    .frame(width: fillWidth)
                    .animation(.linear(duration: 0.08), value: fillWidth)
            }
        }
    }
}
