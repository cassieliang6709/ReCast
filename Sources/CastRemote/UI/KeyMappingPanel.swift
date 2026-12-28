import AppKit
import CoreGraphics
import SwiftUI

struct KeyMappingPanel: View {
    @Environment(\.castPalette) private var palette
    @ObservedObject var viewModel: ConsoleViewModel
    @ObservedObject private var mappingStore = RemoteMappingStore.shared

    @State private var capturingButton: RemoteButtonDefinition?
    @State private var dpadExpanded = false

    private var remote: SupportedRemoteID { viewModel.selectedRemote }
    private var isConnected: Bool {
        remote == .chromecast ? viewModel.chromecastConnected : viewModel.x6Connected
    }

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            RemoteSilhouetteColumn(viewModel: viewModel)

            VStack(spacing: 12) {
                deviceHeaderRow

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        switch remote {
                        case .chromecast:
                            chromecastGroups
                        case .x6:
                            x6Groups
                        }
                    }
                    .padding(.bottom, 16)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .sheet(item: $capturingButton) { button in
            KeyboardShortcutCaptureView(
                buttonTitle: button.title,
                onCancel: { capturingButton = nil },
                onSave: { shortcut in
                    mappingStore.setCustomShortcut(shortcut, for: button, remote: remote)
                    capturingButton = nil
                }
            )
            .environment(\.castPalette, palette)
        }
    }

    private var deviceHeaderRow: some View {
        HStack(spacing: 10) {
            CastStatusDot(
                color: isConnected ? palette.ok : palette.muted.opacity(0.45),
                size: 7
            )
            Text(remote == .chromecast ? "Chromecast (G9N9N)" : "X6 Remote")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(palette.text)

            Text(isConnected ? L10n.text("已连接", "Connected") : L10n.text("未连接", "Offline"))
                .font(.system(size: 11.5))
                .foregroundColor(palette.muted)

            Spacer()

            Toggle(
                L10n.text("启用", "On"),
                isOn: Binding(
                    get: { mappingStore.isEnabled(remote) },
                    set: { viewModel.setRemoteMappingEnabled($0, for: remote) }
                )
            )
            .toggleStyle(.switch)
            .controlSize(.mini)
            .font(.system(size: 11.5))
            .foregroundColor(palette.muted)

            if remote == .chromecast {
                Button(L10n.text("Vibe Coding 预设", "Vibe Coding")) {
                    viewModel.applyVibeCodingPreset()
                }
                .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))
            }

            Button(L10n.text("重置", "Reset")) {
                mappingStore.reset(remote)
            }
            .buttonStyle(CastButtonStyle(variant: .subtle, compact: true))
        }
        .padding(.horizontal, 2)
    }

    // MARK: - Chromecast Groups

    @ViewBuilder
    private var chromecastGroups: some View {
        mappingGroup(
            title: L10n.text("常用按键", "Common"),
            buttonIDs: ["07", "0B", "0A", "08", "01", "voice"]
        )

        mappingGroup(
            title: L10n.text("应用直达", "Apps & Input"),
            buttonIDs: ["0E", "0F", "11"]
        )

        VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(L10n.text("方向与滚轮", "Navigation & Volume"))
            CastCard {
                dpadSummaryRow(
                    ids: ["03", "04", "05", "06"],
                    title: L10n.text("圆环上下左右", "D-Pad Ring")
                )

                if dpadExpanded {
                    ForEach(["03", "04", "05", "06"], id: \.self) { id in
                        if let button = button(id) {
                            CastRowDivider(leadingInset: 36)
                            mappingRow(button, leadingInset: 26)
                        }
                    }
                }

                ForEach(["0C", "0D"], id: \.self) { id in
                    if let button = button(id) {
                        CastRowDivider()
                        mappingRow(button)
                    }
                }

                CastRowDivider()

                HStack(spacing: 10) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 12.5))
                        .foregroundColor(palette.muted)
                        .frame(width: 18)

                    Text(L10n.text("反转滚轮方向", "Invert Scroll Direction"))
                        .font(.system(size: 13))
                        .foregroundColor(palette.text)

                    Spacer()

                    Toggle(
                        "",
                        isOn: Binding(
                            get: { viewModel.invertScrollDirection },
                            set: { viewModel.setInvertScrollDirection($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
            }
        }
    }

    // MARK: - X6 Groups

    @ViewBuilder
    private var x6Groups: some View {
        mappingGroup(
            title: L10n.text("常用按键", "Common"),
            buttonIDs: ["k28", "c224", "cE2", "s01", "voice"]
        )

        VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(L10n.text("方向与翻页", "Navigation & Pages"))
            CastCard {
                dpadSummaryRow(
                    ids: ["k52", "k51", "k50", "k4F"],
                    title: L10n.text("方向键", "D-Pad")
                )

                if dpadExpanded {
                    ForEach(["k52", "k51", "k50", "k4F"], id: \.self) { id in
                        if let button = button(id) {
                            CastRowDivider(leadingInset: 36)
                            mappingRow(button, leadingInset: 26)
                        }
                    }
                }

                ForEach(["k4B", "k4E"], id: \.self) { id in
                    if let button = button(id) {
                        CastRowDivider()
                        mappingRow(button)
                    }
                }
            }
        }

        mappingGroup(
            title: L10n.text("功能与音量", "Volume & Extra"),
            buttonIDs: ["cE9", "cEA", "k2A", "k65", "c196", "mouseMode"]
        )
    }

    private func mappingGroup(title: String, buttonIDs: [String]) -> some View {
        let items = buttonIDs.compactMap { button($0) }
        return VStack(alignment: .leading, spacing: 0) {
            CastSectionHeader(title)
            CastCard {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    if idx > 0 {
                        CastRowDivider()
                    }
                    mappingRow(item)
                }
            }
        }
    }

    private func dpadSummaryRow(ids: [String], title: String) -> some View {
        let isHighlighted = ids.contains(viewModel.highlightedButtonID ?? "")
        let isDefaultAll = ids.allSatisfy { id in
            guard let btn = button(id) else { return true }
            return mappingStore.target(for: btn, remote: remote) == btn.defaultTarget
        }
        return HStack(spacing: 10) {
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                .font(.system(size: 12.5))
                .foregroundColor(isHighlighted ? palette.accent : palette.muted)
                .frame(width: 18)

            Text(title)
                .font(.system(size: 13, weight: isHighlighted ? .semibold : .regular))
                .foregroundColor(palette.text)

            Spacer()

            Text(isDefaultAll ? L10n.text("方向键 ↑↓←→", "Arrows ↑↓←→") : L10n.text("已自定义", "Custom"))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isDefaultAll ? palette.muted : palette.text)
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(palette.surfaceAlt)
                )

            Image(systemName: dpadExpanded ? "chevron.down" : "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(palette.muted)
                .frame(width: 12)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(isHighlighted ? palette.remoteSelectedWash : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.16)) {
                viewModel.highlightedButtonID = ids.first
                dpadExpanded.toggle()
            }
        }
    }

    private func mappingRow(_ button: RemoteButtonDefinition, leadingInset: CGFloat = 14) -> some View {
        let isHighlighted = viewModel.highlightedButtonID == button.id
        let enabled = mappingStore.isEnabled(remote)
        let currentTarget = mappingStore.target(for: button, remote: remote)
        let currentTitle = mappingStore.targetTitle(for: button, remote: remote)

        return HStack(spacing: 10) {
            Image(systemName: button.symbol)
                .font(.system(size: 12.5))
                .foregroundColor(isHighlighted ? palette.accent : palette.muted)
                .frame(width: 18)

            Text(button.title)
                .font(.system(size: 13, weight: isHighlighted ? .semibold : .regular))
                .foregroundColor(palette.text)

            Spacer()

            if button.voiceControlled {
                tagPill(L10n.text("豆包语音", "Doubao Voice"), tinted: true)
            } else if !button.remappable {
                tagPill(L10n.text("原生鼠标", "Native Mouse"), tinted: false)
            } else {
                HStack(spacing: 6) {
                    if currentTarget == .openApp1 || currentTarget == .openApp2 || currentTarget == .openApp3 {
                        Menu {
                            ForEach(CastRemoteConfigStore.popularQuickApps, id: \.bundleID) { preset in
                                Button {
                                    viewModel.updateQuickApp(
                                        slotID: currentTarget.rawValue,
                                        name: preset.name,
                                        bundleID: preset.bundleID
                                    )
                                } label: {
                                    Text(preset.name)
                                }
                            }
                            Divider()
                            Button(L10n.text("从“应用程序”选择…", "Choose .app…")) {
                                viewModel.chooseQuickAppFromPanel(slotID: currentTarget.rawValue)
                            }
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(palette.muted)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .help(L10n.text("更换一键打开的应用", "Change quick-launch app"))
                        .disabled(!enabled)
                    }

                    Menu {
                        ForEach(availableTargets) { option in
                            Button {
                                if option == .custom {
                                    capturingButton = button
                                } else {
                                    mappingStore.setTarget(option, for: button, remote: remote)
                                }
                            } label: {
                                HStack {
                                    Text(option.title)
                                    if option == currentTarget {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Text(currentTitle)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(
                                currentTarget == .disabled ? palette.muted : palette.text
                            )
                            .lineLimit(1)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(palette.surfaceAlt)
                    )
                    .disabled(!enabled)
                    .opacity(enabled ? 1 : 0.55)
                }
            }
        }
        .padding(.leading, leadingInset)
        .padding(.trailing, 14)
        .padding(.vertical, 9)
        .background(isHighlighted ? palette.remoteSelectedWash : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.14)) {
                viewModel.highlightedButtonID = button.id
            }
        }
    }

    private func tagPill(_ text: String, tinted: Bool) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundColor(tinted ? palette.ok : palette.muted)
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(tinted ? palette.okBg : palette.surfaceAlt)
            )
    }

    private var availableTargets: [RemoteMappingTarget] {
        RemoteMappingTarget.allCases.filter { $0 != .doubaoVoice }
    }

    private func button(_ id: String) -> RemoteButtonDefinition? {
        RemoteProfiles.buttons(for: remote).first { $0.id == id }
    }
}

// MARK: - Custom Shortcut Capture Sheet (Light)

struct KeyboardShortcutCaptureView: View {
    @Environment(\.castPalette) private var palette
    let buttonTitle: String
    let onCancel: () -> Void
    let onSave: (RemoteCustomShortcut) -> Void
    @State private var captured: RemoteCustomShortcut?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.text("录制按键", "Record Shortcut"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(palette.text)
                Text(buttonTitle)
                    .font(.system(size: 12.5))
                    .foregroundColor(palette.muted)
            }

            KeyboardEventCaptureView { shortcut in
                captured = shortcut
            }
            .frame(height: 78)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        captured == nil ? palette.hairline : palette.ok,
                        lineWidth: 1.5
                    )
            )
            .overlay(
                Text(captured?.label ?? L10n.text("按下任意键或组合键", "Press a key or combination"))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(captured == nil ? palette.muted : palette.text)
                    .allowsHitTesting(false)
            )

            HStack {
                Button(L10n.text("取消", "Cancel"), action: onCancel)
                    .buttonStyle(CastButtonStyle(variant: .secondary))
                Spacer()
                Button(L10n.text("保存", "Save")) {
                    if let captured { onSave(captured) }
                }
                .buttonStyle(CastButtonStyle(variant: .primary))
                .keyboardShortcut(.defaultAction)
                .disabled(captured == nil)
                .opacity(captured == nil ? 0.45 : 1)
            }
        }
        .padding(24)
        .frame(width: 380)
        .background(palette.bg)
        .preferredColorScheme(.light)
    }
}

private struct KeyboardEventCaptureView: NSViewRepresentable {
    let onCapture: (RemoteCustomShortcut) -> Void

    func makeNSView(context: Context) -> KeyboardCaptureNSView {
        let view = KeyboardCaptureNSView()
        view.onCapture = onCapture
        DispatchQueue.main.async {
            view.window?.makeFirstResponder(view)
        }
        return view
    }

    func updateNSView(_ nsView: KeyboardCaptureNSView, context: Context) {
        nsView.onCapture = onCapture
        DispatchQueue.main.async {
            nsView.window?.makeFirstResponder(nsView)
        }
    }
}

private final class KeyboardCaptureNSView: NSView {
    var onCapture: ((RemoteCustomShortcut) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
        }
    }

    override func keyDown(with event: NSEvent) {
        guard !event.isARepeat else { return }
        onCapture?(Self.shortcut(from: event))
    }

    private static func shortcut(from event: NSEvent) -> RemoteCustomShortcut {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var flags: CGEventFlags = []
        var prefix = ""
        if modifiers.contains(.control) {
            flags.insert(.maskControl)
            prefix += "⌃"
        }
        if modifiers.contains(.option) {
            flags.insert(.maskAlternate)
            prefix += "⌥"
        }
        if modifiers.contains(.shift) {
            flags.insert(.maskShift)
            prefix += "⇧"
        }
        if modifiers.contains(.command) {
            flags.insert(.maskCommand)
            prefix += "⌘"
        }

        let special: [UInt16: String] = [
            0x24: "Return", 0x30: "Tab", 0x31: "Space", 0x33: "Delete",
            0x35: "Esc", 0x73: "Home", 0x77: "End", 0x74: "Page Up",
            0x79: "Page Down", 0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑",
            0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4",
            0x60: "F5", 0x61: "F6", 0x62: "F7", 0x64: "F8",
            0x65: "F9", 0x6D: "F10", 0x67: "F11", 0x6F: "F12",
        ]
        let key = special[event.keyCode]
            ?? event.charactersIgnoringModifiers?.uppercased()
            ?? String(format: "Key 0x%02X", event.keyCode)
        return RemoteCustomShortcut(
            keyCode: event.keyCode,
            flags: flags.rawValue,
            label: prefix + key
        )
    }
}
