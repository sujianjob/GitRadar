import Foundation
import XCTest
@testable import GitRadar

final class ExternalLauncherTests: XCTestCase {
    private var tempHome: URL!
    private var userAppsDir: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitRadarExternalLauncherTests-\(UUID().uuidString)", isDirectory: true)
        let apps = base.appendingPathComponent("Applications", isDirectory: true)
        try FileManager.default.createDirectory(at: apps, withIntermediateDirectories: true)
        tempHome = base
        userAppsDir = apps
    }

    override func tearDownWithError() throws {
        if let tempHome {
            try? FileManager.default.removeItem(at: tempHome)
        }
        try super.tearDownWithError()
    }

    private func createFakeAppBundle(named fileName: String, in directory: URL, displayName: String? = nil) throws -> URL {
        let appURL = directory.appendingPathComponent(fileName, isDirectory: true)
        try FileManager.default.createDirectory(at: appURL, withIntermediateDirectories: true)
        let contents = appURL.appendingPathComponent("Contents")
        let bin = contents.appendingPathComponent("MacOS")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let exe = bin.appendingPathComponent("Stub")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: exe)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
        let plist = ["CFBundleDisplayName": displayName ?? fileName,
                     "CFBundlePackageType": "APPL", "CFBundleExecutable": "Stub"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        return appURL
    }

    @MainActor
    func testExpandedCandidatePathsIncludesUserApplications() {
        let paths = ExternalLauncher.expandedCandidatePaths(
            for: ["/Applications/Ghostty.app", "/System/Applications/Utilities/Terminal.app"],
            homeDirectory: "/Users/tester"
        )
        XCTAssertEqual(paths, [
            "/Applications/Ghostty.app",
            "/Users/tester/Applications/Ghostty.app",
            "/System/Applications/Utilities/Terminal.app"
        ])
    }

    @MainActor
    func testDetectsNewTerminalsInUserApplications() throws {
        _ = try createFakeAppBundle(named: "Ghostty.app", in: userAppsDir)
        _ = try createFakeAppBundle(named: "kitty.app", in: userAppsDir)
        _ = try createFakeAppBundle(named: "Alacritty.app", in: userAppsDir)
        _ = try createFakeAppBundle(named: "WezTerm.app", in: userAppsDir)

        let otty = try createFakeAppBundle(named: "Otty.app", in: userAppsDir)
        let terminals = ExternalLauncher.installedApps(homeDirectory: tempHome.path, systemRoot: tempHome.appendingPathComponent("isolated").path).filter { $0.category == .terminal }
        XCTAssertEqual(terminals.first { $0.name == "Otty" }?.bundlePath, otty.path)
        XCTAssertTrue(terminals.allSatisfy { $0.bundlePath.hasPrefix(userAppsDir.path + "/") })
        let names = Set(terminals.map(\.name))

        XCTAssertTrue(names.contains("Ghostty"))
        XCTAssertTrue(names.contains("Kitty"))
        XCTAssertTrue(names.contains("Alacritty"))
        XCTAssertTrue(names.contains("WezTerm"))
    }

    @MainActor
    func testResolvePreferredAppSupportsCustomAppAndFallback() throws {
        let detectedURL = try createFakeAppBundle(named: "Zed.app", in: userAppsDir)
        let customURL = try createFakeAppBundle(named: "MyCustomIDE.app", in: userAppsDir, displayName: "My Custom IDE")

        let installed = [
            ExternalApp(name: "Zed", category: .editor, bundlePath: detectedURL.path, sfSymbol: "bolt.fill")
        ]

        // Default selection when preferredPath is nil
        let defaultResolved = ExternalLauncher.resolvePreferredApp(
            preferredPath: nil,
            installed: installed,
            category: .editor
        )
        XCTAssertEqual(defaultResolved?.bundlePath, detectedURL.path)

        // Custom .app bundle resolution
        let customResolved = ExternalLauncher.resolvePreferredApp(
            preferredPath: customURL.path,
            installed: installed,
            category: .editor
        )
        XCTAssertEqual(customResolved?.bundlePath, customURL.path)
        XCTAssertEqual(customResolved?.name, "My Custom IDE")

        // Fallback to first installed app when saved path is missing
        let missingPath = userAppsDir.appendingPathComponent("Deleted.app").path
        let fallbackResolved = ExternalLauncher.resolvePreferredApp(
            preferredPath: missingPath,
            installed: installed,
            category: .editor
        )
        XCTAssertEqual(fallbackResolved?.bundlePath, detectedURL.path)

        // Returns nil when no apps are installed and saved path is missing
        let emptyResolved = ExternalLauncher.resolvePreferredApp(
            preferredPath: missingPath,
            installed: [],
            category: .editor
        )
        XCTAssertNil(emptyResolved)
        try FileManager.default.removeItem(at: detectedURL)
        XCTAssertNil(ExternalLauncher.resolvePreferredApp(preferredPath: detectedURL.path, installed: installed, category: .editor))
    }

    @MainActor
    func testRejectInvalidApps() throws {
        let empty = userAppsDir.appendingPathComponent("Empty.app")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        let file = userAppsDir.appendingPathComponent("File.app")
        try Data().write(to: file)
        let broken = try createFakeAppBundle(named: "Broken.app", in: userAppsDir)
        try FileManager.default.removeItem(at: broken.appendingPathComponent("Contents/MacOS/Stub"))
        for url in [empty, file, broken] {
            XCTAssertNil(ExternalLauncher.customApp(at: url.path, category: .terminal))
        }
    }
}
