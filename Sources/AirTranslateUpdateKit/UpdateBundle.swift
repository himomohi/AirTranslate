import Foundation
import Security

package enum UpdateError: Error {
    case invalidBundle, invalidVersion, unavailable, invalidHandoff, replacementFailed, signingIdentityChanged
}

package struct UpdateBundle: Equatable, Codable, Sendable {
    package let identifier: String
    package let version: String
    let build: Int
    let codeHash: Data

    package static func versionParts(_ text: String) -> [Int]? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let values = parts.compactMap { part -> Int? in
            guard let value = Int(part), value >= 0, String(value) == part else { return nil }
            return value
        }
        return values.count == 3 ? values : nil
    }

    package func accepts(_ candidate: Self, release: String) -> Bool {
        guard candidate.identifier == identifier, candidate.version == release, candidate.build > build,
              let current = Self.versionParts(version), let next = Self.versionParts(release) else { return false }
        return current.lexicographicallyPrecedes(next)
    }

    // Bundle(url:)은 앱 교체 뒤에도 같은 경로의 이전 메타데이터를 캐시할 수 있다.
    package static func read(_ url: URL) throws -> Self {
        let fileManager = FileManager.default
        let helper = url.appending(path: "Contents/Helpers/AirTranslateUpdater")
        let binary = url.appending(path: "Contents/MacOS/AirTranslate")
        let plist = url.appending(path: "Contents/Info.plist")
        guard url.pathExtension == "app", url.resolvingSymlinksInPath().path == url.path,
              [binary, helper, plist].allSatisfy({ $0.resolvingSymlinksInPath().path == $0.path }),
              fileManager.isExecutableFile(atPath: binary.path), fileManager.isExecutableFile(atPath: helper.path),
              let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: plist), format: nil) as? [String: Any],
              info["CFBundleExecutable"] as? String == "AirTranslate",
              info["CFBundlePackageType"] as? String == "APPL",
              info["LSMultipleInstancesProhibited"] as? Bool == true,
              let identifier = info["CFBundleIdentifier"] as? String, !identifier.isEmpty,
              let version = info["CFBundleShortVersionString"] as? String, versionParts(version) != nil,
              let number = info["CFBundleVersion"] as? String, let build = Int(number), build > 0, String(build) == number,
              let minimum = info["LSMinimumSystemVersion"] as? String, supportsSystem(minimum) else {
            throw UpdateError.invalidBundle
        }

        var code: SecStaticCode?
        var details: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckNestedCode | kSecCSCheckAllArchitectures)
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, [], &details) == errSecSuccess,
              let hash = (details as? [String: Any])?[kSecCodeInfoUnique as String] as? Data, !hash.isEmpty else {
            throw UpdateError.invalidBundle
        }
        return Self(identifier: identifier, version: version, build: build, codeHash: hash)
    }

    static func supportsSystem(_ minimum: String) -> Bool {
        let parts = minimum.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count),
              let numbers = versionParts((parts.map(String.init) + Array(repeating: "0", count: 3 - parts.count)).joined(separator: ".")) else {
            return false
        }
        return ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: numbers[0], minorVersion: numbers[1], patchVersion: numbers[2])
        )
    }

    // 인증서로 서명한 설치본은 macOS가 기존 권한을 연결하는 지정 요구사항을 유지한다.
    // 임시 서명에는 빌드별 해시만 있으므로 기존 공개판의 첫 전환은 허용한다.
    static func checkSigningContinuity(from installed: URL, to candidate: URL) throws {
        var original: SecStaticCode?
        var replacement: SecStaticCode?
        var details: CFDictionary?
        guard SecStaticCodeCreateWithPath(installed as CFURL, [], &original) == errSecSuccess, let original,
              SecCodeCopySigningInformation(original, [], &details) == errSecSuccess,
              let flags = (details as? [String: Any])?[kSecCodeInfoFlags as String] as? NSNumber else {
            throw UpdateError.invalidBundle
        }
        if SecCodeSignatureFlags(rawValue: flags.uint32Value).contains(.adhoc) { return }

        var requirement: SecRequirement?
        guard SecCodeCopyDesignatedRequirement(original, [], &requirement) == errSecSuccess, let requirement,
              SecStaticCodeCreateWithPath(candidate as CFURL, [], &replacement) == errSecSuccess, let replacement else {
            throw UpdateError.invalidBundle
        }
        let result = SecStaticCodeCheckValidity(replacement, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), requirement)
        if result == errSecCSReqFailed { throw UpdateError.signingIdentityChanged }
        guard result == errSecSuccess else { throw UpdateError.invalidBundle }
    }
}
