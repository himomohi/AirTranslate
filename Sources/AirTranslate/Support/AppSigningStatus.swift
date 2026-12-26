import Foundation
import Security

struct AppSigningStatus: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case certificateSigned(authority: String?)
        case adHoc
        case unknown
    }

    let kind: Kind
    let bundleURL: URL

    var preservesPermissionsAcrossUpdates: Bool {
        if case .certificateSigned = kind { return true }
        return false
    }

    var isRunningFromMountedVolume: Bool {
        bundleURL.path.hasPrefix("/Volumes/")
    }

    var isInApplicationsFolder: Bool {
        let path = bundleURL.standardizedFileURL.path
        return path.hasPrefix("/Applications/") || path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path + "/")
    }

    var authorityName: String? {
        if case let .certificateSigned(authority) = kind { return authority }
        return nil
    }

    private static let cachedCurrent: AppSigningStatus = inspect(bundleURL: Bundle.main.bundleURL)

    static func current() -> AppSigningStatus {
        cachedCurrent
    }

    static func inspect(bundleURL: URL) -> AppSigningStatus {
        let normalizedURL = bundleURL.standardizedFileURL
        guard FileManager.default.fileExists(atPath: normalizedURL.path) else {
            return AppSigningStatus(kind: .unknown, bundleURL: normalizedURL)
        }

        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(normalizedURL as CFURL, [], &staticCode) == errSecSuccess,
              let staticCode else {
            return AppSigningStatus(kind: .unknown, bundleURL: normalizedURL)
        }

        var signingInfo: CFDictionary?
        guard SecCodeCopySigningInformation(
            staticCode,
            SecCSFlags(rawValue: kSecCSSigningInformation),
            &signingInfo
        ) == errSecSuccess,
        let info = signingInfo as? [String: Any] else {
            return AppSigningStatus(kind: .unknown, bundleURL: normalizedURL)
        }

        let rawFlags = (info[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
        let flags = SecCodeSignatureFlags(rawValue: rawFlags)
        if flags.contains(.adhoc) {
            return AppSigningStatus(kind: .adHoc, bundleURL: normalizedURL)
        }

        var requirement: SecRequirement?
        let hasDesignatedRequirement = SecCodeCopyDesignatedRequirement(staticCode, [], &requirement) == errSecSuccess && requirement != nil
        var requirementText: CFString?
        let drString: String?
        if let requirement, SecRequirementCopyString(requirement, [], &requirementText) == errSecSuccess {
            drString = requirementText as String?
        } else {
            drString = nil
        }

        let isCDHashOnly = drString.map { $0.contains("cdhash") && !$0.contains("certificate") } ?? false
        if !hasDesignatedRequirement || isCDHashOnly {
            return AppSigningStatus(kind: .adHoc, bundleURL: normalizedURL)
        }

        let certificates = info[kSecCodeInfoCertificates as String] as? [SecCertificate]
        let leafName = certificates?.first.flatMap { cert -> String? in
            var commonName: CFString?
            guard SecCertificateCopyCommonName(cert, &commonName) == errSecSuccess else { return nil }
            return commonName as String?
        }
        return AppSigningStatus(kind: .certificateSigned(authority: leafName), bundleURL: normalizedURL)
    }
}
