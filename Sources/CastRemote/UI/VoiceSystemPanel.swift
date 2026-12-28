import SwiftUI

struct VoiceSystemPanel: View {
    @Environment(\.castPalette) private var palette
    @ObservedObject var viewModel: ConsoleViewModel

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
        }
    }

    // MARK: - Voice Input Card

    private var voiceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(L10n.text("语音输入", "Voice Input"))
            CastCard {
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

                // Trigger key + Left/Right Option
                settingsRow(title: L10n.text("触发键", "Trigger Key")) {
                    HStack(spacing: 8) {
                        if viewModel.inputTriggerKey == .option {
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
                            HStack(spacing: 5) {
                                Text(viewModel.inputTriggerKey.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(palette.text)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundColor(palette.muted)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(palette.surfaceAlt)
                            )
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                }

                // Live Doubao alignment badge (hidden silently if absent)
                if let doubao = viewModel.doubaoShortcut {
                    let matched = doubao.matches(
                        triggerKey: viewModel.inputTriggerKey,
                        optionSide: viewModel.optionSide
                    )
                    CastRowDivider()
                    settingsRow(title: L10n.text("豆包对齐", "Doubao Sync")) {
                        HStack(spacing: 6) {
                            CastStatusDot(color: matched ? palette.ok : palette.warn, size: 6)
                            Text(
                                matched
                                    ? L10n.text("与豆包一致", "Matched")
                                    : L10n.text("豆包当前：", "Doubao: ") + doubao.friendlyLabel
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
