import SwiftUI

struct UnlockView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var logStore = AppLog.shared

    var body: some View {
        List {
            backendSection
            statusSection
            actionSection
            logSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle(language.text("unlock.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(language.text("common.close")) { dismiss() }
            }
        }
    }

    private var backendSection: some View {
        Section {
            CompatLabeledContent(language.text("unlock.backend")) {
                Text(SandboxAccess.backend.displayName)
                    .font(.footnote.monospaced())
            }
            CompatLabeledContent(language.text("unlock.os")) {
                Text("iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))")
                    .font(.footnote.monospaced())
            }
        } header: {
            Label(language.text("unlock.title"), systemImage: "lock.open")
        } footer: {
            Text(language.text("unlock.footer"))
        }
    }

    private var statusSection: some View {
        Section(language.text("unlock.status")) {
            switch appState.exploitStatus {
            case .notStarted:
                Text(language.text("status.not_attempted"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case .success(let method):
                let limited = method.contains("(limited)")
                CompatLabeledContent(language.text("unlock.result")) {
                    Label(method, systemImage: limited
                          ? "exclamationmark.triangle.fill"
                          : "checkmark.seal.fill")
                        .font(.footnote)
                        .foregroundStyle(limited ? .orange : .green)
                }
                if limited {
                    Text(language.text("unlock.limited_detail"))
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if let duration = KernelExploit.lastDuration {
                    CompatLabeledContent(language.text("unlock.duration")) {
                        Text(String(format: "%.1fs", duration))
                            .font(.footnote.monospaced())
                    }
                }
            case .failed(let method, let code):
                CompatLabeledContent(language.text("unlock.result")) {
                    Label("\(method) (\(code))", systemImage: "xmark.octagon.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if let duration = KernelExploit.lastDuration {
                    CompatLabeledContent(language.text("unlock.duration")) {
                        Text(String(format: "%.1fs", duration))
                            .font(.footnote.monospaced())
                    }
                }
                Text(language.text("unlock.retry_hint"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case .unsupported(let message):
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var actionSection: some View {
        Section {
            Button {
                appState.runKernelExploitIfNeeded()
            } label: {
                HStack {
                    if appState.kernelExploitRunning {
                        ProgressView()
                            .padding(.trailing, 4)
                    }
                    Text(appState.kernelExploitRunning
                         ? language.text("unlock.running")
                         : language.text(appState.exploitStatus.isFailed
                                         ? "unlock.retry"
                                         : "unlock.run"))
                }
            }
            .disabled(appState.kernelExploitRunning)
        } footer: {
            Text(language.text("unlock.warning"))
        }
    }

    private var logSection: some View {
        Section(language.text("unlock.log")) {
            if logStore.entries.isEmpty {
                Text(language.text("unlock.log_empty"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(logStore.entries.suffix(60).reversed().enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
        }
    }
}
