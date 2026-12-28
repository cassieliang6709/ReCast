import SwiftUI

struct MicrophoneDeniedBanner: View {
    @Environment(\.castPalette) private var palette
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "mic.slash.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.warn)
            Text(L10n.text(
                "麦克风权限已关闭，语音输入可能没有声音。",
                "Microphone access is off. Voice input may be silent."
            ))
            .font(.system(size: 12.5))
            .foregroundColor(palette.text)
            Spacer(minLength: 12)
            Button(PermissionKind.microphone.actionTitle, action: onOpenSettings)
                .buttonStyle(CastButtonStyle(variant: .secondary, compact: true))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(palette.warnBg)
    }
}
