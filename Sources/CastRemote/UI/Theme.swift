import AppKit
import SwiftUI

struct CastPalette: Equatable {
    let theme: UIAppearanceTheme
    let bg: Color
    let surface: Color
    let surfaceAlt: Color
    let hairline: Color
    let text: Color
    let muted: Color
    let accent: Color
    let accentForeground: Color
    let ok: Color
    let okBg: Color
    let warn: Color
    let warnBg: Color
    let err: Color
    let errBg: Color
    let remoteTop: Color
    let remoteBottom: Color
    let remoteKeySurface: Color
    let remoteSelectedWash: Color

    static func forTheme(_ theme: UIAppearanceTheme) -> CastPalette {
        switch theme {
        case .apple:
            return CastPalette(
                theme: .apple,
                bg: Color(hex: 0xF5F5F7),
                surface: Color(hex: 0xFFFFFF),
                surfaceAlt: Color(hex: 0xEFEFF1),
                hairline: Color.black.opacity(0.075),
                text: Color(hex: 0x1D1D1F),
                muted: Color(hex: 0x6E6E73),
                accent: Color(hex: 0x1D1D1F),
                accentForeground: Color(hex: 0xFFFFFF),
                ok: Color(hex: 0x2E8B57),
                okBg: Color(hex: 0xEBF5EF),
                warn: Color(hex: 0xB4690E),
                warnBg: Color(hex: 0xFEF5E7),
                err: Color(hex: 0xC0392B),
                errBg: Color(hex: 0xFBECEB),
                remoteTop: Color(hex: 0xFFFFFF),
                remoteBottom: Color(hex: 0xF0F0F3),
                remoteKeySurface: Color(hex: 0xF4F4F6),
                remoteSelectedWash: Color(hex: 0x1D1D1F).opacity(0.09)
            )
        case .paper:
            return CastPalette(
                theme: .paper,
                bg: Color(hex: 0xF6F3ED),
                surface: Color(hex: 0xFFFDF9),
                surfaceAlt: Color(hex: 0xEDE8DF),
                hairline: Color(red: 45.0 / 255.0, green: 38.0 / 255.0, blue: 28.0 / 255.0).opacity(0.09),
                text: Color(hex: 0x24211C),
                muted: Color(hex: 0x70675A),
                accent: Color(hex: 0x4C5F43),
                accentForeground: Color(hex: 0xFFFDF9),
                ok: Color(hex: 0x4C6E46),
                okBg: Color(hex: 0xEDF2EB),
                warn: Color(hex: 0xA05C1C),
                warnBg: Color(hex: 0xF7EDDC),
                err: Color(hex: 0xA93226),
                errBg: Color(hex: 0xF9EBE9),
                remoteTop: Color(hex: 0xFFFDF9),
                remoteBottom: Color(hex: 0xEFE9DE),
                remoteKeySurface: Color(hex: 0xF4EFE6),
                remoteSelectedWash: Color(hex: 0x4C5F43).opacity(0.12)
            )
        }
    }

    var nsBackgroundColor: NSColor {
        switch theme {
        case .apple:
            return NSColor(red: 0xF5 / 255.0, green: 0xF5 / 255.0, blue: 0xF7 / 255.0, alpha: 1)
        case .paper:
            return NSColor(red: 0xF6 / 255.0, green: 0xF3 / 255.0, blue: 0xED / 255.0, alpha: 1)
        }
    }
}

private struct CastPaletteKey: EnvironmentKey {
    static let defaultValue: CastPalette = .forTheme(.apple)
}

extension EnvironmentValues {
    var castPalette: CastPalette {
        get { self[CastPaletteKey.self] }
        set { self[CastPaletteKey.self] = newValue }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

extension UIAppearanceTheme {
    var displayTitle: String {
        switch self {
        case .apple: L10n.text("极简浅色", "Light")
        case .paper: L10n.text("暖纸极简", "Paper")
        }
    }
}

struct CastCard<Content: View>: View {
    @Environment(\.castPalette) private var palette
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.hairline, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 2)
    }
}

struct CastSectionHeader: View {
    @Environment(\.castPalette) private var palette
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(palette.muted)
            .padding(.horizontal, 4)
            .padding(.bottom, 6)
    }
}

struct CastRowDivider: View {
    @Environment(\.castPalette) private var palette
    var leadingInset: CGFloat = 14

    var body: some View {
        Rectangle()
            .fill(palette.hairline)
            .frame(height: 1)
            .padding(.leading, leadingInset)
    }
}

struct CastSegmentedControl<T: Hashable>: View {
    @Environment(\.castPalette) private var palette
    let items: [(value: T, title: String)]
    @Binding var selection: T
    var fontSize: CGFloat = 12
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 5

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.value) { item in
                let isSelected = selection == item.value
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selection = item.value
                    }
                } label: {
                    Text(item.title)
                        .font(.system(size: fontSize, weight: isSelected ? .semibold : .regular))
                        .foregroundColor(isSelected ? palette.text : palette.muted)
                        .padding(.horizontal, horizontalPadding)
                        .padding(.vertical, verticalPadding)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSelected ? palette.surface : Color.clear)
                                .shadow(
                                    color: isSelected ? Color.black.opacity(0.07) : Color.clear,
                                    radius: 2,
                                    x: 0,
                                    y: 1
                                )
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(palette.surfaceAlt)
        )
    }
}

enum CastButtonVariant {
    case secondary
    case primary
    case subtle
    case danger
}

struct CastButtonStyle: ButtonStyle {
    @Environment(\.castPalette) private var palette
    var variant: CastButtonVariant = .secondary
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let fg: Color
        let bg: Color
        let border: Color

        switch variant {
        case .primary:
            fg = palette.accentForeground
            bg = palette.accent.opacity(configuration.isPressed ? 0.85 : 1.0)
            border = Color.clear
        case .secondary:
            fg = palette.text
            bg = configuration.isPressed ? palette.surfaceAlt : palette.surface
            border = palette.hairline
        case .subtle:
            fg = palette.muted
            bg = configuration.isPressed ? palette.surfaceAlt : Color.clear
            border = Color.clear
        case .danger:
            fg = palette.err
            bg = palette.errBg.opacity(configuration.isPressed ? 0.8 : 1.0)
            border = palette.err.opacity(0.18)
        }

        return configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .medium))
            .foregroundColor(fg)
            .padding(.horizontal, compact ? 10 : 13)
            .padding(.vertical, compact ? 4.5 : 6)
            .background(
                RoundedRectangle(cornerRadius: compact ? 7 : 8, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 7 : 8, style: .continuous)
                    .strokeBorder(border, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct CastStatusDot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

enum LogoAsset {
    static let image: NSImage = {
        let candidates: [URL?] = [
            Bundle.main.url(forResource: "vRemoterLogo", withExtension: "png"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Design/vRemoter-Logo-v1/vRemoter-app-icon-v9.png"),
        ]
        for candidate in candidates.compactMap({ $0 }) {
            if let image = NSImage(contentsOf: candidate) { return image }
        }
        return NSImage(
            systemSymbolName: "av.remote.fill",
            accessibilityDescription: "CastRemote"
        ) ?? NSImage(size: NSSize(width: 64, height: 64))
    }()
}
