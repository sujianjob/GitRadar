import Foundation
import XCTest
@testable import GitRadar

final class SkillServiceTests: XCTestCase {
    private var tempWorkspace: URL!
    private var skillsRoot: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("GitRadarSkillServiceTests-\(UUID().uuidString)", isDirectory: true)
        let root = base.appendingPathComponent("skills", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        tempWorkspace = base
        skillsRoot = root
    }

    override func tearDownWithError() throws {
        if let tempWorkspace {
            try? FileManager.default.removeItem(at: tempWorkspace)
        }
        try super.tearDownWithError()
    }

    private func makeRemoteSkill(name: String, content: String = "# Test Skill\n") -> RemoteSkill {
        RemoteSkill(
            name: name,
            description: "Test description",
            repoSlug: "example/skills",
            subPath: "skills/test",
            defaultBranch: "HEAD",
            htmlURL: "https://github.com/example/skills",
            rawSkillURL: "https://raw.githubusercontent.com/example/skills/HEAD/SKILL.md",
            markdownContent: content
        )
    }

    func testInstallRemoteSkillRejectsTraversalAndInvalidNames() async throws {
        let invalidNames = [
            "..",
            ".",
            ".hidden",
            "a/b",
            "../escape",
            "a\\b",
            "",
            "   ",
            "bad\0name",
            "bad\nname"
        ]

        let parentSkillFile = tempWorkspace.appendingPathComponent("SKILL.md").path
        let rootSkillFile = skillsRoot.appendingPathComponent("SKILL.md").path

        for invalidName in invalidNames {
            let skill = makeRemoteSkill(name: invalidName)
            do {
                _ = try await SkillService.installRemoteSkill(skill, toRootDirectory: skillsRoot.path)
                XCTFail("Expected installRemoteSkill to throw for invalid name: \(invalidName.debugDescription)")
            } catch {
                // Expected validation failure
            }
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: parentSkillFile))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rootSkillFile))
        let entries = try FileManager.default.contentsOfDirectory(atPath: skillsRoot.path)
        XCTAssertTrue(entries.isEmpty)
    }

    func testCreateSkillFromTemplateRejectsTraversalAndInvalidNames() throws {
        let invalidNames = [
            "..",
            ".",
            ".hidden",
            "a/b",
            "../escape",
            "a\\b",
            "",
            "   ",
            "bad\0name",
            "bad\nname"
        ]

        let parentSkillFile = tempWorkspace.appendingPathComponent("SKILL.md").path
        let rootSkillFile = skillsRoot.appendingPathComponent("SKILL.md").path

        for invalidName in invalidNames {
            XCTAssertThrowsError(
                try SkillService.createSkillFromTemplate(
                    name: invalidName,
                    description: "Should fail",
                    targetRootDirectory: skillsRoot.path
                ),
                "Expected createSkillFromTemplate to throw for invalid name: \(invalidName.debugDescription)"
            )
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: parentSkillFile))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rootSkillFile))
        let entries = try FileManager.default.contentsOfDirectory(atPath: skillsRoot.path)
        XCTAssertTrue(entries.isEmpty)
    }

    func testInstallAndCreateAcceptValidNamesAndWriteInsideRoot() async throws {
        let remoteSkill = makeRemoteSkill(name: "frontend design", content: "---\nname: frontend-design\n---\n# Body\n")
        let installedDir = try await SkillService.installRemoteSkill(remoteSkill, toRootDirectory: skillsRoot.path)
        let installedURL = URL(fileURLWithPath: installedDir, isDirectory: true).resolvingSymlinksInPath().standardizedFileURL
        let canonicalRoot = skillsRoot.resolvingSymlinksInPath().standardizedFileURL

        XCTAssertEqual(installedURL.deletingLastPathComponent().path, canonicalRoot.path)
        XCTAssertEqual(installedURL.lastPathComponent, "frontend-design")
        XCTAssertTrue(FileManager.default.fileExists(atPath: installedURL.appendingPathComponent("SKILL.md").path))

        let createdDir = try SkillService.createSkillFromTemplate(
            name: "SwiftUI 规范",
            description: "代码审查",
            targetRootDirectory: skillsRoot.path
        )
        let createdURL = URL(fileURLWithPath: createdDir, isDirectory: true).resolvingSymlinksInPath().standardizedFileURL
        XCTAssertEqual(createdURL.deletingLastPathComponent().path, canonicalRoot.path)
        XCTAssertEqual(createdURL.lastPathComponent, "SwiftUI-规范")
        XCTAssertTrue(FileManager.default.fileExists(atPath: createdURL.appendingPathComponent("SKILL.md").path))
    }

    func testImportLocalSkillFolderRejectsHiddenFolderAndAcceptsValidFolder() throws {
        let hiddenSource = tempWorkspace.appendingPathComponent(".hidden", isDirectory: true)
        try FileManager.default.createDirectory(at: hiddenSource, withIntermediateDirectories: true)
        try "# Hidden\n".write(to: hiddenSource.appendingPathComponent("SKILL.md"), atomically: true, encoding: .utf8)

        XCTAssertThrowsError(
            try SkillService.importLocalSkillFolder(
                sourceFolderPath: hiddenSource.path,
                targetRootDirectory: skillsRoot.path
            )
        )

        let validSource = tempWorkspace.appendingPathComponent("code-review", isDirectory: true)
        try FileManager.default.createDirectory(at: validSource, withIntermediateDirectories: true)
        try "# Code Review\n".write(to: validSource.appendingPathComponent("SKILL.md"), atomically: true, encoding: .utf8)

        let importedDir = try SkillService.importLocalSkillFolder(
            sourceFolderPath: validSource.path,
            targetRootDirectory: skillsRoot.path
        )
        let importedURL = URL(fileURLWithPath: importedDir, isDirectory: true).resolvingSymlinksInPath().standardizedFileURL
        let canonicalRoot = skillsRoot.resolvingSymlinksInPath().standardizedFileURL
        XCTAssertEqual(importedURL.deletingLastPathComponent().path, canonicalRoot.path)
        XCTAssertEqual(importedURL.lastPathComponent, "code-review")
        XCTAssertTrue(FileManager.default.fileExists(atPath: importedURL.appendingPathComponent("SKILL.md").path))
    }

    func testSymlinkedSkillsRootPassesContainmentAndSymlinkTargetIsRejected() throws {
        let realRoot = tempWorkspace.appendingPathComponent("real-skills", isDirectory: true)
        let symlinkRoot = tempWorkspace.appendingPathComponent("linked-skills", isDirectory: true)
        try FileManager.default.createDirectory(at: realRoot, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: symlinkRoot, withDestinationURL: realRoot)

        let createdDir = try SkillService.createSkillFromTemplate(
            name: "symlink-root-skill",
            description: "Valid under symlinked root",
            targetRootDirectory: symlinkRoot.path
        )
        let createdURL = URL(fileURLWithPath: createdDir, isDirectory: true).resolvingSymlinksInPath().standardizedFileURL
        let canonicalRealRoot = realRoot.resolvingSymlinksInPath().standardizedFileURL
        XCTAssertEqual(createdURL.deletingLastPathComponent().path, canonicalRealRoot.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: createdURL.appendingPathComponent("SKILL.md").path))

        let outsideDir = tempWorkspace.appendingPathComponent("outside", isDirectory: true)
        try FileManager.default.createDirectory(at: outsideDir, withIntermediateDirectories: true)
        let escapingLink = realRoot.appendingPathComponent("escape-skill", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: escapingLink, withDestinationURL: outsideDir)

        XCTAssertThrowsError(
            try SkillService.createSkillFromTemplate(
                name: "escape-skill",
                description: "Should not follow symlink outside root",
                targetRootDirectory: symlinkRoot.path
            )
        )
        XCTAssertFalse(FileManager.default.fileExists(atPath: outsideDir.appendingPathComponent("SKILL.md").path))
    }
}
