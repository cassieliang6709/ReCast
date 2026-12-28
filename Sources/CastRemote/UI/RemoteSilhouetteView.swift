import SwiftUI

struct RemoteSilhouetteColumn: View {
    @Environment(\.castPalette) private var palette
    @ObservedObject var viewModel: ConsoleViewModel

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 6)

            Group {
                switch viewModel.selectedRemote {
                case .chromecast:
                    ChromecastSilhouette(
                        selectedButtonID: $viewModel.highlightedButtonID
                    )
                case .x6:
                    X6Silhouette(
                        selectedButtonID: $viewModel.highlightedButtonID
                    )
                }
            }
            .frame(height: 360)

            CastSegmentedControl(
                items: [
                    (value: SupportedRemoteID.chromecast, title: "Chromecast"),
                    (value: SupportedRemoteID.x6, title: "X6"),
                ],
                selection: Binding(
                    get: { viewModel.selectedRemote },
                    set: { viewModel.selectRemote($0) }
                ),
                fontSize: 11.5,
                horizontalPadding: 11,
                verticalPadding: 4.5
            )

            Spacer(minLength: 2)
        }
        .frame(width: 210)
    }
}

private struct ChromecastSilhouette: View {
    @Environment(\.castPalette) private var palette
    @Binding var selectedButtonID: String?
    @State private var hoveredID: String?

    private let bodyWidth: CGFloat = 112
    private let bodyHeight: CGFloat = 338

    var body: some View {
        ZStack {
            // Right-side volume rocker (0C / 0D)
            volumeRocker
                .offset(x: bodyWidth / 2 + 4, y: -38)

            // Main sculpted capsule body
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.remoteTop, palette.remoteBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: bodyWidth, height: bodyHeight)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(palette.hairline.opacity(1.35), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 16, x: 0, y: 8)
                .shadow(color: Color.black.opacity(0.03), radius: 2, x: 0, y: 1)

            VStack(spacing: 14) {
                dpadCluster
                    .padding(.top, 20)

                // Back (0B) & Voice (voice)
                HStack(spacing: 16) {
                    roundKey(id: "0B", systemImage: "chevron.backward", size: 30)
                    roundKey(id: "voice", systemImage: "mic.fill", size: 30, isVoice: true)
                }

                // Home (0A) & Mute (08)
                HStack(spacing: 16) {
                    roundKey(id: "0A", systemImage: "house", size: 30)
                    roundKey(id: "08", systemImage: "speaker.slash", size: 30)
                }

                // YouTube (0E) & Netflix (0F)
                HStack(spacing: 10) {
                    pillKey(id: "0E", label: "YT")
                    pillKey(id: "0F", label: "NF")
                }

                // Power (01) & Input (11)
                HStack(spacing: 16) {
                    roundKey(id: "01", systemImage: "power", size: 28)
                    roundKey(id: "11", systemImage: "rectangle.on.rectangle", size: 28)
                }

                Spacer(minLength: 0)

                // Subtle porcelain mic/LED dot
                Circle()
                    .fill(palette.muted.opacity(0.28))
                    .frame(width: 4, height: 4)
                    .padding(.bottom, 16)
            }
            .frame(width: bodyWidth, height: bodyHeight)
        }
        .accessibilityElement(children: .contain)
    }

    private var dpadCluster: some View {
        let isRingActive = ["03", "04", "05", "06"].contains(selectedButtonID ?? "")
            || ["03", "04", "05", "06"].contains(hoveredID ?? "")
        return ZStack {
            Circle()
                .fill(isRingActive ? palette.remoteSelectedWash : palette.remoteKeySurface)
                .frame(width: 78, height: 78)
                .overlay(
                    Circle()
                        .strokeBorder(
                            isRingActive ? palette.accent.opacity(0.55) : palette.hairline,
                            lineWidth: isRingActive ? 1.5 : 1
                        )
                )

            // Directional micro-indicators
            dpadSegment(id: "03", symbol: "chevron.up", x: 0, y: -27)
            dpadSegment(id: "04", symbol: "chevron.down", x: 0, y: 27)
            dpadSegment(id: "05", symbol: "chevron.left", x: -27, y: 0)
            dpadSegment(id: "06", symbol: "chevron.right", x: 27, y: 0)

            // Center OK (07)
            let okSelected = selectedButtonID == "07"
            let okHovered = hoveredID == "07"
            Button {
                select("07")
            } label: {
                Circle()
                    .fill(okSelected ? palette.accent : palette.surface)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                okSelected ? palette.accent : (okHovered ? palette.accent.opacity(0.45) : palette.hairline),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: Color.black.opacity(0.06), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                hoveredID = hovering ? "07" : (hoveredID == "07" ? nil : hoveredID)
            }
        }
    }

    private func dpadSegment(id: String, symbol: String, x: CGFloat, y: CGFloat) -> some View {
        let isSelected = selectedButtonID == id
        return Button {
            select(id)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundColor(isSelected ? palette.accent : palette.muted.opacity(0.7))
                .frame(width: 22, height: 22)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .offset(x: x, y: y)
        .onHover { hovering in
            hoveredID = hovering ? id : (hoveredID == id ? nil : hoveredID)
        }
    }

    private func roundKey(
        id: String,
        systemImage: String,
        size: CGFloat,
        isVoice: Bool = false
    ) -> some View {
        let isSelected = selectedButtonID == id
        let isHovered = hoveredID == id
        return Button {
            select(id)
        } label: {
            ZStack {
                Circle()
                    .fill(
                        isSelected
                            ? palette.accent
                            : (isVoice ? palette.text.opacity(0.08) : palette.remoteKeySurface)
                    )
                    .frame(width: size, height: size)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isSelected
                                    ? palette.accent
                                    : (isHovered ? palette.accent.opacity(0.45) : palette.hairline),
                                lineWidth: 1
                            )
                    )
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.36, weight: .medium))
                    .foregroundColor(isSelected ? palette.accentForeground : palette.text.opacity(0.82))
            }
            .scaleEffect(isHovered ? 1.05 : 1.0)
            .animation(.easeOut(duration: 0.12), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredID = hovering ? id : (hoveredID == id ? nil : hoveredID)
        }
    }

    private func pillKey(id: String, label: String) -> some View {
        let isSelected = selectedButtonID == id
        let isHovered = hoveredID == id
        return Button {
            select(id)
        } label: {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(isSelected ? palette.accentForeground : palette.text.opacity(0.8))
                .frame(width: 34, height: 21)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? palette.accent : palette.remoteKeySurface)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            isSelected
                                ? palette.accent
                                : (isHovered ? palette.accent.opacity(0.45) : palette.hairline),
                            lineWidth: 1
                        )
                )
                .scaleEffect(isHovered ? 1.04 : 1.0)
                .animation(.easeOut(duration: 0.12), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredID = hovering ? id : (hoveredID == id ? nil : hoveredID)
        }
    }

    private var volumeRocker: some View {
        VStack(spacing: 0) {
            Button {
                select("0C")
            } label: {
                Text("+")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(selectedButtonID == "0C" ? palette.accentForeground : palette.muted)
                    .frame(width: 14, height: 34)
                    .background(
                        selectedButtonID == "0C" ? palette.accent : Color.clear
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(palette.hairline)
                .frame(width: 14, height: 1)

            Button {
                select("0D")
            } label: {
                Text("−")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(selectedButtonID == "0D" ? palette.accentForeground : palette.muted)
                    .frame(width: 14, height: 34)
                    .background(
                        selectedButtonID == "0D" ? palette.accent : Color.clear
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(palette.remoteBottom)
        .clipShape(Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    (selectedButtonID == "0C" || selectedButtonID == "0D")
                        ? palette.accent.opacity(0.6)
                        : palette.hairline.opacity(1.3),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.06), radius: 4, x: 2, y: 2)
    }

    private func select(_ id: String) {
        withAnimation(.easeInOut(duration: 0.14)) {
            selectedButtonID = (selectedButtonID == id) ? nil : id
        }
    }
}

private struct X6Silhouette: View {
    @Environment(\.castPalette) private var palette
    @Binding var selectedButtonID: String?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.remoteTop, palette.remoteBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 106, height: 338)
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(palette.hairline.opacity(1.35), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 16, x: 0, y: 8)

            VStack(spacing: 12) {
                HStack(spacing: 18) {
                    miniKey(id: "s01", symbol: "power")
                    miniKey(id: "cE2", symbol: "speaker.slash")
                }
                .padding(.top, 18)

                // D-pad + OK
                ZStack {
                    Circle()
                        .fill(palette.remoteKeySurface)
                        .frame(width: 72, height: 72)
                        .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 1))
                    dpadButton(id: "k52", symbol: "chevron.up", x: 0, y: -25)
                    dpadButton(id: "k51", symbol: "chevron.down", x: 0, y: 25)
                    dpadButton(id: "k50", symbol: "chevron.left", x: -25, y: 0)
                    dpadButton(id: "k4F", symbol: "chevron.right", x: 25, y: 0)
                    Button { select("k28") } label: {
                        Circle()
                            .fill(selectedButtonID == "k28" ? palette.accent : palette.surface)
                            .frame(width: 28, height: 28)
                            .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 10) {
                    miniKey(id: "c224", symbol: "chevron.backward")
                    miniKey(id: "k65", symbol: "line.3.horizontal")
                    miniKey(id: "c196", symbol: "magnifyingglass")
                }

                // Voice center
                Button { select("voice") } label: {
                    ZStack {
                        Circle()
                            .fill(selectedButtonID == "voice" ? palette.accent : palette.text.opacity(0.08))
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 1))
                        Image(systemName: "mic.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(selectedButtonID == "voice" ? palette.accentForeground : palette.text)
                    }
                }
                .buttonStyle(.plain)

                HStack(spacing: 12) {
                    pillPair(topID: "cE9", top: "+", bottomID: "cEA", bottom: "−")
                    pillPair(topID: "k4B", top: "PG+", bottomID: "k4E", bottom: "PG−")
                }

                HStack(spacing: 14) {
                    miniKey(id: "k2A", symbol: "delete.left")
                    miniKey(id: "mouseMode", symbol: "cursorarrow.motionlines")
                }

                Spacer(minLength: 0)
            }
            .frame(width: 106, height: 338)
        }
    }

    private func miniKey(id: String, symbol: String) -> some View {
        let isSelected = selectedButtonID == id
        return Button { select(id) } label: {
            ZStack {
                Circle()
                    .fill(isSelected ? palette.accent : palette.remoteKeySurface)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().strokeBorder(palette.hairline, lineWidth: 1))
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(isSelected ? palette.accentForeground : palette.text.opacity(0.8))
            }
        }
        .buttonStyle(.plain)
    }

    private func dpadButton(id: String, symbol: String, x: CGFloat, y: CGFloat) -> some View {
        Button { select(id) } label: {
            Image(systemName: symbol)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(selectedButtonID == id ? palette.accent : palette.muted)
                .frame(width: 20, height: 20)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .offset(x: x, y: y)
    }

    private func pillPair(topID: String, top: String, bottomID: String, bottom: String) -> some View {
        VStack(spacing: 0) {
            Button { select(topID) } label: {
                Text(top)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(selectedButtonID == topID ? palette.accentForeground : palette.text.opacity(0.8))
                    .frame(width: 30, height: 26)
                    .background(selectedButtonID == topID ? palette.accent : Color.clear)
            }
            .buttonStyle(.plain)
            Rectangle().fill(palette.hairline).frame(width: 30, height: 1)
            Button { select(bottomID) } label: {
                Text(bottom)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(selectedButtonID == bottomID ? palette.accentForeground : palette.text.opacity(0.8))
                    .frame(width: 30, height: 26)
                    .background(selectedButtonID == bottomID ? palette.accent : Color.clear)
            }
            .buttonStyle(.plain)
        }
        .background(palette.remoteKeySurface)
        .clipShape(Capsule(style: .continuous))
        .overlay(Capsule(style: .continuous).strokeBorder(palette.hairline, lineWidth: 1))
    }

    private func select(_ id: String) {
        withAnimation(.easeInOut(duration: 0.14)) {
            selectedButtonID = (selectedButtonID == id) ? nil : id
        }
    }
}
