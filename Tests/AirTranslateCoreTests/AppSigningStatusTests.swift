import Foundation
import Testing
@testable import AirTranslate

@Suite("App signing status and permission continuity")
struct AppSigningStatusTests {
    @Test
    func missingBundleReportsUnknownStatus() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("AirTranslate-Missing-\(UUID().uuidString).app")
        let status = AppSigningStatus.inspect(bundleURL: missing)
        #expect(status.kind == .unknown)
        #expect(!status.preservesPermissionsAcrossUpdates)
    }

    @Test
    func adHocSignedBundleDoesNotPreservePermissions() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("AirTranslate-AdHoc-\(UUID().uuidString).app", isDirectory: true)
        let macOS = tmp.appendingPathComponent("Contents/MacOS", isDirectory: true)
        try FileManager.default.createDirectory(at: macOS, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let plist: [String: Any] = [
            "CFBundleExecutable": "Dummy",
            "CFBundleIdentifier": "dev.appcaster.AirTranslate.test",
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": "1.0.0",
            "CFBundleVersion": "1",
        ]
        let plistData = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try plistData.write(to: tmp.appendingPathComponent("Contents/Info.plist"))

        let binary = macOS.appendingPathComponent("Dummy")
        try "#!/bin/sh\nexit 0\n".write(to: binary, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)

        let sign = Process()
        sign.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
        sign.arguments = ["--force", "--sign", "-", tmp.path]
        try sign.run()
        sign.waitUntilExit()
        #expect(sign.terminationStatus == 0)

        let status = AppSigningStatus.inspect(bundleURL: tmp)
        #expect(status.kind == .adHoc)
        #expect(!status.preservesPermissionsAcrossUpdates)
    }

    @Test
    func pathClassificationHelpersDetectVolumesAndApplications() {
        let volumeStatus = AppSigningStatus(
            kind: .adHoc,
            bundleURL: URL(fileURLWithPath: "/Volumes/AirTranslate 1.31.0/AirTranslate.app")
        )
        #expect(volumeStatus.isRunningFromMountedVolume)
        #expect(!volumeStatus.isInApplicationsFolder)

        let appsStatus = AppSigningStatus(
            kind: .certificateSigned(authority: "Test Cert"),
            bundleURL: URL(fileURLWithPath: "/Applications/AirTranslate.app")
        )
        #expect(!appsStatus.isRunningFromMountedVolume)
        #expect(appsStatus.isInApplicationsFolder)
        #expect(appsStatus.preservesPermissionsAcrossUpdates)
        #expect(appsStatus.authorityName == "Test Cert")
    }

    @Test
    func currentStatusIsCachedAndDeterministic() {
        let first = AppSigningStatus.current()
        let second = AppSigningStatus.current()
        #expect(first == second)
    }
}
