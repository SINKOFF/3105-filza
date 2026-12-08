import Foundation

/// What a finished kernel-chain attempt actually proved.
enum KernelChainVerdict: Equatable {
    case full
    case limited
    case failed
}

enum KernelChainPolicy {
    static func verdict(
        major: Int,
        sandboxEscapeReturn: Int32,
        reachable: Bool
    ) -> KernelChainVerdict {
        if reachable { return .full }
        if major < 26 { return .limited }
        return .failed
    }
}

enum ExploitRetryPolicy {
    static func canStart(isRunning: Bool, isSuccess: Bool) -> Bool {
        !isRunning && !isSuccess
    }
}

enum ExploitSupportPolicy {
    static let verifiedIOS15_16Range = "15.0–16.x (TrollStore)"
    static let verifiedIOS17Range = "17.0–17.7.x"
    static let verifiedIOS18Range = "18.0–18.7.1"
    static let ios18KernelPatchedAt = "18.7.2"
    static let verifiedIOS26BadQueryRange = "26.0–26.6.1"
    static let verifiedIOS26WorseQueryRange = "26.7–26.7.2"
    static let verifiedIOS26Range = "26.0–26.7.2"
    static let verifiedIOS27Range = "27.0–27.2"
    static let verifiedIOS27BuildGatedRange = "27.3 beta 1"

    static let verifiedIOS27Builds: [String] = [
        "24C5037i"   // iOS 27.3 beta 1
    ]

    /// Direct container access applies to iOS 15–16 or any device running with
    /// TrollStore's `com.apple.private.security.no-sandbox` entitlement.
    static func supportsDirectAccess(major: Int, hasNoSandbox: Bool = false) -> Bool {
        if hasNoSandbox { return true }
        return major == 15 || major == 16
    }

    static func supportsKernelExploit(
        major: Int,
        minor: Int,
        patch: Int,
        isA10: Bool = false
    ) -> Bool {
        guard minor >= 0, patch >= 0 else { return false }

        if isA10 && major == 17 { return false }

        if major == 17 {
            return minor <= 7
        }

        if major == 18 {
            return minor < 7 || (minor == 7 && patch <= 1)
        }

        return false
    }

    static func supportsBadQuery(major: Int, minor: Int, patch: Int) -> Bool {
        guard major == 26, minor >= 0, patch >= 0 else { return false }
        return minor < 6 || (minor == 6 && patch <= 1)
    }

    static func supportsWorseQuery(major: Int, minor: Int, patch: Int, build: String = "") -> Bool {
        guard minor >= 0, patch >= 0 else { return false }
        if major == 26 {
            return minor == 7 && patch <= 2
        }
        if major == 27 {
            if minor <= 2 {
                return true
            }
            if minor == 3 {
                return patch == 0 && verifiedIOS27Builds.contains(build)
            }
        }
        return false
    }

    static func isIOS18KernelPatched(major: Int, minor: Int, patch: Int) -> Bool {
        guard major == 18 else { return false }
        if minor > 7 { return true }
        return minor == 7 && patch >= 2
    }

    static func requiresExplicitUnlock(isKernelBackend: Bool, hasAccess: Bool) -> Bool {
        isKernelBackend && !hasAccess
    }

    static func isSupported(
        major: Int,
        minor: Int,
        patch: Int,
        build: String,
        isA10: Bool = false,
        hasNoSandbox: Bool = false
    ) -> Bool {
        if supportsDirectAccess(major: major, hasNoSandbox: hasNoSandbox) {
            return true
        }
        if supportsKernelExploit(major: major, minor: minor, patch: patch, isA10: isA10) {
            return true
        }
        if supportsBadQuery(major: major, minor: minor, patch: patch) { return true }
        if supportsWorseQuery(major: major, minor: minor, patch: patch, build: build) { return true }
        return false
    }
}

enum RejectionReason {
    struct Reason: Equatable {
        let key: String
        let arguments: [String]
    }

    static func make(
        major: Int,
        minor: Int,
        patch: Int,
        build: String,
        osVersion: String,
        isA10: Bool = false,
        hasNoSandbox: Bool = false
    ) -> Reason? {
        let supported = ExploitSupportPolicy.isSupported(
            major: major,
            minor: minor,
            patch: patch,
            build: build,
            isA10: isA10,
            hasNoSandbox: hasNoSandbox
        )
        if supported { return nil }

        if isA10 && major == 17 {
            return Reason(key: "status.unsupported_a10_ios17", arguments: [])
        }

        if ExploitSupportPolicy.isIOS18KernelPatched(major: major, minor: minor, patch: patch) {
            return Reason(
                key: "status.unsupported_ios18_patched",
                arguments: [ExploitSupportPolicy.ios18KernelPatchedAt]
            )
        }

        if major == 27 && minor == 3 {
            return Reason(
                key: "status.unsupported_ios27_build",
                arguments: [ExploitSupportPolicy.verifiedIOS27Builds.joined(separator: ", ")]
            )
        }

        return Reason(key: "status.unsupported_reason", arguments: [osVersion])
    }
}
