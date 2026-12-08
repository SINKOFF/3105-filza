import SwiftUI

struct UnlockBanner: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: appState.kernelExploitRunning ? "hourglass" : "lock.open")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 1) {
                Text(language.text("unlock.banner_title"))
                    .font(.footnote.weight(.semibold))
                Text(appState.kernelExploitRunning
                     ? language.text("unlock.running")
                     : language.text(appState.exploitStatus.isFailed
                                     ? "unlock.banner_detail_failed"
                                     : "unlock.banner_detail"))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 4)
            if !appState.kernelExploitRunning {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppTheme.accent)
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(language.text("unlock.banner_title"))
    }
}
