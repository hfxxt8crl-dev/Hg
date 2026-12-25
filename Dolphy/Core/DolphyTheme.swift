import SwiftUI

enum DolphyTheme {
    static let accent = Color(red: 0.36, green: 0.78, blue: 0.98)
    static let accentSecondary = Color(red: 0.55, green: 0.42, blue: 0.98)
    static let danger = Color(red: 0.98, green: 0.35, blue: 0.42)
    static let success = Color(red: 0.30, green: 0.85, blue: 0.55)

    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [
            Color(red: 0.06, green: 0.07, blue: 0.11),
            Color(red: 0.10, green: 0.11, blue: 0.18),
            Color(red: 0.05, green: 0.06, blue: 0.09)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func card() -> some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
    }
}

struct DolphyCard<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DolphyTheme.accent)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Spacer()
            }
            content
        }
        .padding(16)
        .background(DolphyTheme.card())
    }
}

struct DolphyPrimaryButton: View {
    let title: String
    let systemImage: String
    var tint: Color = DolphyTheme.accent
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                Text(title).font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.18))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.5), lineWidth: 1))
            )
            .foregroundStyle(tint)
        }
        .buttonStyle(.plain)
    }
}

struct StatusPill: View {
    let text: String
    let active: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(active ? DolphyTheme.success : Color.gray.opacity(0.6))
                .frame(width: 7, height: 7)
            Text(text).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.75))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.07)))
    }
}
