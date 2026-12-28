import SwiftUI

struct PermissionSheet: View {
    @Environment(\.castPalette) private var palette
    let kind: PermissionKind
    let onOpenSettings: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.surfaceAlt)
                        .frame(width: 40, height: 40)
                    Image(systemName: kind.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.text)
                }

                Text(kind.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(palette.text)

                Spacer()
            }

            CastCard {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(kind.steps.enumerated()), id: \.offset) { index, step in
                        if index > 0 {
                            CastRowDivider(leadingInset: 42)
                        }
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(palette.muted)
                                .frame(width: 18, height: 18)
                                .background(
                                    Circle().fill(palette.surfaceAlt)
                                )
                            Text(step)
                                .font(.system(size: 13))
                                .foregroundColor(palette.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                }
            }

            HStack {
                Button(L10n.text("关闭", "Close"), action: onClose)
                    .buttonStyle(CastButtonStyle(variant: .secondary))
                Spacer()
                Button(kind.actionTitle, action: onOpenSettings)
                    .buttonStyle(CastButtonStyle(variant: .primary))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(palette.bg)
        .preferredColorScheme(.light)
    }
}
