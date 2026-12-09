import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var appState: AppState

    @State private var showDeleteKeyAlert: Bool = false
    @State private var showUnlockSheet: Bool = false
    @State private var resetCacheStatus: String?
    @State private var copiedDiagnostics: Bool = false

    var body: some View {
        CompatNavigationStack {
            Form {
                // ── App Branding ────────────────────────────────────────────
                Section {
                    HStack(spacing: 14) {
                        AppLogo()

                        VStack(alignment: .leading, spacing: 3) {
                            Text("3105")
                                .font(.headline)
                            Text("Version \(appVersion)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // ── License Info ─────────────────────────────────────────────
                Section("License") {
                    CompatLabeledContent("Status",
                        value: LicenseService.shared.isActivated ? "Active ✅" : "Inactive ❌"
                    )
                    if !LicenseService.shared.activeKey.isEmpty {
                        CompatLabeledContent("Key", value: LicenseService.shared.activeKey)
                        if !LicenseService.shared.expiryString.isEmpty {
                            CompatLabeledContent("Expires", value: LicenseService.shared.expiryString)
                        }
                        // ── Expiry countdown ────────────────────────────────
                        if let expDate = LicenseService.shared.expiryDate {
                            ExpiryCountdownRow(expiryDate: expDate)
                        }

                        // ── Delete Key Action ───────────────────────────────
                        Button(role: .destructive) {
                            showDeleteKeyAlert = true
                        } label: {
                            HStack {
                                Image(systemName: "trash.fill")
                                    .foregroundColor(.red)
                                Text("Delete Key")
                                    .compatFontWeight(.semibold)
                                    .foregroundColor(.red)
                                Spacer()
                            }
                        }
                    }
                }

                // ── Device ───────────────────────────────────────────────────
                Section("Device") {
                    CompatLabeledContent("Model", value: AppInfo.displayMachineName)
                    CompatLabeledContent("iOS Version", value: "\(AppInfo.osVersion) (\(AppInfo.osBuild))")
                    CompatLabeledContent(
                        language.text("settings.access_backend"),
                        value: SandboxAccess.backend.displayName
                    )
                    if SandboxAccess.needsWorseQuery {
                        CompatLabeledContent(
                            language.text("settings.app_group"),
                            value: SandboxAccess.appGroup ?? language.text("settings.app_group_missing")
                        )
                        Button {
                            resetAccessCache()
                        } label: {
                            Text(language.text("sandbox.diag.reset_access_cache"))
                        }
                        if let resetCacheStatus {
                            Text(resetCacheStatus)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        copyDiagnosticsReport()
                    } label: {
                        HStack {
                            Text("Copy Sandbox Diagnostics")
                            Spacer()
                            if copiedDiagnostics {
                                Text("Copied")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    if SandboxAccess.backend == .kernel {
                        Button {
                            showUnlockSheet = true
                        } label: {
                            HStack {
                                Text(language.text("unlock.title"))
                                Spacer()
                                Text(appState.exploitStatus.displayText(language: language))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // ── Supported Versions ───────────────────────────────────────
                Section {
                    HStack {
                        Text("Current Version")
                        Spacer()
                        Text(appState.isSupported ? "Supported" : "Not Supported")
                            .foregroundStyle(appState.isSupported ? Color.green : Color.red)
                    }
                    CompatLabeledContent("iOS 15–16", value: ExploitSupportPolicy.verifiedIOS15_16Range)
                    CompatLabeledContent("iOS 17", value: ExploitSupportPolicy.verifiedIOS17Range)
                    CompatLabeledContent("iOS 18", value: ExploitSupportPolicy.verifiedIOS18Range)
                    CompatLabeledContent("iOS 26 (bad_query)", value: ExploitSupportPolicy.verifiedIOS26BadQueryRange)
                    CompatLabeledContent("iOS 26.7 (worse_query)", value: ExploitSupportPolicy.verifiedIOS26WorseQueryRange)
                    CompatLabeledContent("iOS 27", value: ExploitSupportPolicy.verifiedIOS27Range)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(ExploitSupportPolicy.verifiedIOS27BuildGatedRange)
                            .font(.body)
                        ForEach(ExploitSupportPolicy.verifiedIOS27Builds, id: \.self) { build in
                            Text("Build \(build)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                } header: {
                    Text("Supported Versions")
                } footer: {
                    Text("Only listed versions are verified to work correctly.")
                }

                // ── Contact ──────────────────────────────────────────────────
                Section("Contact") {
                    creditsRow(
                        name: "Telegram",
                        role: "@Sinko_z1",
                        url: "https://t.me/Sinko_z1"
                    )
                }
            }
            .tint(AppTheme.accent)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .compatFontWeight(.semibold)
                }
            }
            .alert("Delete License Key", isPresented: $showDeleteKeyAlert) {
                Button("Delete & Log Out", role: .destructive) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    LicenseService.shared.deleteKey()
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Are you sure you want to delete your active license key and log out? You will need to enter your key again.")
            }
            .sheet(isPresented: $showUnlockSheet) {
                CompatNavigationStack {
                    UnlockView()
                        .environmentObject(appState)
                }
            }
        }
    }

    private func resetAccessCache() {
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = worse_query_reset_access_cache()
            SandboxAccess.invalidateProbeCache()
            let probeOK = SandboxAccess.probe()
            DispatchQueue.main.async {
                resetCacheStatus = ok && probeOK
                    ? language.text("sandbox.diag.reset_ok")
                    : language.text("sandbox.diag.reset_failed")
                appState.detectSupport()
            }
        }
    }

    private func copyDiagnosticsReport() {
        DispatchQueue.global(qos: .userInitiated).async {
            let probeOK = SandboxAccess.probe()
            let lsLayout = ContainerStore.launchServicesSnapshot()?.layoutLabel
            let report = SandboxDiagnostics.exportText(probeResult: probeOK, lsLayoutHit: lsLayout)
            DispatchQueue.main.async {
                UIPasteboard.general.string = report
                copiedDiagnostics = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    copiedDiagnostics = false
                }
            }
        }
    }

    // ── Helpers ──────────────────────────────────────────────────────────────
    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "AppReleaseDisplayVersion") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.0"
    }

    @ViewBuilder
    private func creditsRow(name: String, role: String, url: String) -> some View {
        if let destination = URL(string: url) {
            Link(destination: destination) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(role)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 28, height: 28)
                }
                .contentShape(Rectangle())
            }
        }
    }
}

// ── Live countdown row ────────────────────────────────────────────────────────
private struct ExpiryCountdownRow: View {
    let expiryDate: Date
    @State private var now: Date = Date()

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        CompatLabeledContent("Time Left", value: countdown)
            .onReceive(timer) { _ in now = Date() }
    }

    private var countdown: String {
        let diff = expiryDate.timeIntervalSince(now)
        if diff <= 0 { return "Expired" }
        let totalSeconds = Int(diff)
        let days    = totalSeconds / 86400
        let hours   = (totalSeconds % 86400) / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if days > 0 { return "\(days)d \(hours)h \(minutes)m \(seconds)s" }
        if hours > 0 { return "\(hours)h \(minutes)m \(seconds)s" }
        if minutes > 0 { return "\(minutes)m \(seconds)s" }
        return "\(seconds)s"
    }
}
