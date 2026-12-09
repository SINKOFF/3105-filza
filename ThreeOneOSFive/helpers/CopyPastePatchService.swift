import Foundation
import Darwin

enum CopyPastePatchService {
    private static var fileManager: FileManager { .default }

    private static var backupBaseURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("CopyPasteBackups", isDirectory: true)
        ensureDirectory(at: url.path)
        return url
    }

    private static func projectBackupURL(bundleID: String, projectName: String) -> URL {
        let safeName = projectName.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? projectName
        let url = backupBaseURL.appendingPathComponent(bundleID, isDirectory: true).appendingPathComponent(safeName, isDirectory: true)
        ensureDirectory(at: url.path)
        return url
    }

    private static func ensureDirectory(at path: String) {
        if !fileManager.fileExists(atPath: path) {
            try? fileManager.createDirectory(atPath: path, withIntermediateDirectories: true, attributes: nil)
        }
        chmod(path, 0o777)
    }

    private static func writeDirectly(data: Data, to path: String) throws {
        let parent = (path as NSString).deletingLastPathComponent
        ensureDirectory(at: parent)

        unlink(path)
        let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o666)
        if fd >= 0 {
            var writeErr: Int32 = 0
            data.withUnsafeBytes { ptr in
                guard let base = ptr.baseAddress else { return }
                var writtenTotal = 0
                while writtenTotal < data.count {
                    let w = write(fd, base.advanced(by: writtenTotal), data.count - writtenTotal)
                    if w <= 0 {
                        writeErr = errno
                        break
                    }
                    writtenTotal += w
                }
            }
            close(fd)
            chmod(path, 0o666)
            if writeErr != 0 {
                if writeErr == EPERM || writeErr == EACCES {
                    throw POSIXError(POSIXErrorCode(rawValue: writeErr) ?? .EPERM)
                }
                try data.write(to: URL(fileURLWithPath: path), options: [])
            }
        } else {
            let err = errno
            if err == EPERM || err == EACCES {
                throw POSIXError(POSIXErrorCode(rawValue: err) ?? .EPERM)
            }
            // Non-atomic fallback
            try data.write(to: URL(fileURLWithPath: path), options: [])
        }
    }

    private static func copyDirectly(from src: String, to dst: String) throws {
        let dstParent = (dst as NSString).deletingLastPathComponent
        ensureDirectory(at: dstParent)
        unlink(dst)
        if let data = try? Data(contentsOf: URL(fileURLWithPath: src)) {
            try writeDirectly(data: data, to: dst)
        } else {
            try fileManager.copyItem(atPath: src, toPath: dst)
        }
    }

    private struct DiagnosticFailure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private static func localizedSandboxMessage(for key: String) -> String {
        let translated = NSLocalizedString(key, comment: "")
        return translated == key ? key : translated
    }

    private static func diagnoseUnavailableTarget(bundleID: String) -> Error {
        let v = AppInfo.versionTuple
        let backend = SandboxAccess.backend
        let osInfo = "iOS \(AppInfo.osVersion) (\(AppInfo.osBuild)) · backend=\(backend.displayName)"

        let supported = ExploitSupportPolicy.isSupported(
            major: v.major,
            minor: v.minor,
            patch: v.patch,
            build: AppInfo.osBuild,
            isA10: DeviceCPU.isA10,
            hasNoSandbox: SandboxAccess.hasNoSandboxEntitlement
        )
        if !supported {
            if let reason = RejectionReason.make(
                major: v.major,
                minor: v.minor,
                patch: v.patch,
                build: AppInfo.osBuild,
                osVersion: "iOS \(AppInfo.osVersion) (\(AppInfo.osBuild))",
                isA10: DeviceCPU.isA10,
                hasNoSandbox: SandboxAccess.hasNoSandboxEntitlement
            ) {
                let template = localizedSandboxMessage(for: reason.key)
                let formatted = reason.arguments.isEmpty
                    ? template
                    : String(format: template, arguments: reason.arguments)
                return DiagnosticFailure(message: "\(formatted)\n[\(osInfo)]")
            }
            return DiagnosticFailure(message: "Unsupported \(osInfo).")
        }

        if backend == .worseQuery && !SandboxAccess.hasAppGroup {
            return DiagnosticFailure(
                message: "Missing App Group entitlement (com.apple.security.application-groups). worse_query cannot access \(bundleID) without an App Group. Re-sign with App Groups enabled (GBox / ESign explicit App ID, AltStore, SideStore, or Sideloadly).\n[\(osInfo)]"
            )
        }

        if backend == .kernel && !KernelExploit.hasKernelSandboxAccess() {
            return DiagnosticFailure(
                message: "Kernel exploit is not active yet. Open Home / Settings → Unlock and run the kernel exploit first.\n[\(osInfo)]"
            )
        }

        let probeOK = SandboxAccess.probe()
        let lastGrant = SandboxDiagnostics.lastGrant
        let lastGrantText: String
        if let lastGrant {
            if lastGrant.code >= 0 {
                lastGrantText = "grant=ok(\(lastGrant.code))"
            } else {
                let reason = localizedSandboxMessage(for: GrantRetry.failureKey(for: lastGrant.code))
                lastGrantText = "grant=\(lastGrant.code) (\(reason))"
            }
        } else {
            lastGrantText = "grant=none"
        }

        let appInfo = appInfoForBundleID(bundleID) as? [String: Any] ?? [:]
        let appInstalled = (appInfo["found"] as? Bool) == true
        let lsLayout = ContainerStore.launchServicesSnapshot()?.layoutLabel ?? "none"
        let appGroup = SandboxAccess.appGroup ?? (SandboxAccess.hasNoSandboxEntitlement ? "no-sandbox" : "none")

        if !probeOK {
            return DiagnosticFailure(
                message: "Sandbox escape probe failed for \(bundleID). \(lastGrantText). Try Settings → Reset Access Cache or re-sign with App Groups.\n[\(osInfo) · appGroup=\(appGroup)]"
            )
        }

        return DiagnosticFailure(
            message: "Container not found for \(bundleID) (installed=\(appInstalled ? "YES" : "NO"), lsLayout=\(lsLayout), \(lastGrantText)). If you use Free Fire MAX, switch to FF Max.\n[\(osInfo) · appGroup=\(appGroup)]"
        )
    }

    /// Applies a patch project using Filza-style direct copy/paste with a clean original backup,
    /// backed by a writable sandbox grant on iOS 26.0–27.3.
    static func apply(project: PatchProject, targetBundleID: String) throws -> PatchTransactionReceipt {
        guard let containerPath = ContainerStore.resolveAppContainerPath(bundleID: targetBundleID),
              ContainerStore.isApplicationContainerPath(containerPath) else {
            let diagnostic = diagnoseUnavailableTarget(bundleID: targetBundleID)
            log("copypaste: resolve failed for \(targetBundleID) — \(diagnostic.localizedDescription)")
            throw diagnostic
        }

        let containerURL = URL(fileURLWithPath: containerPath, isDirectory: true)
        let backupDir = projectBackupURL(bundleID: targetBundleID, projectName: project.name)

        log("copypaste: applying [\(project.name)] to container \(containerPath) (backend=\(SandboxAccess.backend.displayName))")

        do {
            try SandboxAccess.withGrant(directory: containerPath, writable: true) {
                for rule in project.rules {
                    let targetURL = containerURL.appendingPathComponent(rule.relativePath)
                    let targetPath = targetURL.path
                    let backupFile = backupDir.appendingPathComponent((rule.relativePath as NSString).lastPathComponent + ".clean")

                    // 1. Clean Backup of original file (only if original exists and hasn't been backed up yet)
                    if fileManager.fileExists(atPath: targetPath) {
                        if !fileManager.fileExists(atPath: backupFile.path) {
                            try? copyDirectly(from: targetPath, to: backupFile.path)
                            log("copypaste: backed up original -> \(backupFile.lastPathComponent)")
                        }
                    }

                    // 2. Paste & Replace modded data (Filza-style low-level write)
                    try writeDirectly(data: rule.replacementData, to: targetPath)
                    log("copypaste: pasted & replaced -> \(rule.relativePath)")
                }
            }
        } catch let grantError as GrantFailure {
            let reason = localizedSandboxMessage(for: grantError.errorDescription ?? "sandbox.error.unknown")
            let detailed = "\(reason)\n[\(grantError.diagnosticSummary)]"
            log("copypaste: grant failure — \(detailed)")
            throw DiagnosticFailure(message: detailed)
        }

        return PatchTransactionReceipt(
            id: UUID(),
            projectID: project.id,
            journalURL: backupDir
        )
    }

    /// Restores original clean files for a given patch.
    static func restore(project: PatchProject, targetBundleID: String) {
        guard let containerPath = ContainerStore.resolveAppContainerPath(bundleID: targetBundleID),
              ContainerStore.isApplicationContainerPath(containerPath) else {
            return
        }

        let containerURL = URL(fileURLWithPath: containerPath, isDirectory: true)
        let backupDir = projectBackupURL(bundleID: targetBundleID, projectName: project.name)

        do {
            try SandboxAccess.withGrant(directory: containerPath, writable: true) {
                for rule in project.rules {
                    let targetURL = containerURL.appendingPathComponent(rule.relativePath)
                    let targetPath = targetURL.path
                    let backupFile = backupDir.appendingPathComponent((rule.relativePath as NSString).lastPathComponent + ".clean")

                    if fileManager.fileExists(atPath: backupFile.path) {
                        try copyDirectly(from: backupFile.path, to: targetPath)
                        unlink(backupFile.path)
                        log("copypaste: restored clean original -> \(rule.relativePath)")
                    } else {
                        unlink(targetPath)
                        log("copypaste: removed modded file (no original) -> \(rule.relativePath)")
                    }
                }
            }
        } catch {
            log("copypaste: restore failed error=\(error)")
        }

        try? fileManager.removeItem(at: backupDir)
    }
}
