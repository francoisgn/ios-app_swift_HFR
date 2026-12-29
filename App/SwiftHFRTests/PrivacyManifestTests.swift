// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing

/// LOT-160: the shipped bundle carries the privacy manifest and the Info.plist keys App Review checks.
struct PrivacyManifestTests {
    private func manifest() throws -> [String: Any] {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        return try #require(plist as? [String: Any])
    }

    @Test func manifestIsInTheBundleAndDeclaresNoTracking() throws {
        let manifest = try manifest()
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        #expect((manifest["NSPrivacyTrackingDomains"] as? [String])?.isEmpty == true)
    }

    @Test func requiredReasonAPIsMatchWhatTheCodeUses() throws {
        let entries = try #require(try manifest()["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        var reasons: [String: [String]] = [:]
        for entry in entries {
            let category = try #require(entry["NSPrivacyAccessedAPIType"] as? String)
            reasons[category] = entry["NSPrivacyAccessedAPITypeReasons"] as? [String]
        }
        // UserDefaults: HFRStorage settings store. File timestamps: HFRStorage cache eviction (app container).
        #expect(reasons == [
            "NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1"],
            "NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"]
        ])
    }

    /// #1119: `AQWriteLimit` read the system's uptime while the manifest declared no boot time category. The sources of the app and
    /// of HFRKit use no API of the categories the manifest leaves out (Apple, « Describing use of required reason API »).
    @Test func undeclaredRequiredReasonAPIsStayOutOfTheSources() throws {
        let undeclared = [
            "systemUptime", "mach_absolute_time", // system boot time
            "volumeAvailableCapacity", "volumeTotalCapacity", "systemFreeSize", "systemSize", "statfs", "statvfs",
            "getattrlist", // disk space ("getattrlist" is in "fgetattrlist" and "getattrlistat" too)
            "activeInputModes" // active keyboards
        ]
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var offenders: [String] = []
        var filesRead = 0
        for folder in ["App/SwiftHFR", "Packages/HFRKit/Sources"] {
            let files = try #require(FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil))
            for case let file as URL in files where file.pathExtension == "swift" {
                filesRead += 1
                let source = try String(contentsOf: file, encoding: .utf8)
                offenders += undeclared.filter(source.contains).map { "\(file.lastPathComponent): \($0)" }
            }
        }
        #expect(filesRead > 100, "the sources were not read")
        #expect(offenders.isEmpty, "declare the category in PrivacyInfo.xcprivacy or use another API: \(offenders)")
    }

    /// Operator decision 2026-12-22 (#1119): the Giphy search terms, declared as in App Store Connect › App Privacy
    /// (docs/app-store/README.md); re-check when an SDK, analytics or a server lands.
    @Test func manifestDeclaresOnlyTheGiphySearchTerms() throws {
        let entries = try #require(try manifest()["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        try #require(entries.count == 1)
        let entry = entries[0]
        #expect(entry["NSPrivacyCollectedDataType"] as? String == "NSPrivacyCollectedDataTypeSearchHistory")
        #expect(entry["NSPrivacyCollectedDataTypeLinked"] as? Bool == false)
        #expect(entry["NSPrivacyCollectedDataTypeTracking"] as? Bool == false)
        #expect(entry["NSPrivacyCollectedDataTypePurposes"] as? [String] == ["NSPrivacyCollectedDataTypePurposeAppFunctionality"])
    }

    @Test func infoPlistHasTheUsageStringsAndExportComplianceAnswer() throws {
        let info = try #require(Bundle.main.infoDictionary)
        for key in [
            "NSCameraUsageDescription", "NSPhotoLibraryUsageDescription", "NSPhotoLibraryAddUsageDescription",
            // LOT-173: the app lock asks for Face ID.
            "NSFaceIDUsageDescription"
        ] {
            let text = try #require(info[key] as? String, "missing \(key)")
            #expect(!text.isEmpty)
        }
        #expect(info["ITSAppUsesNonExemptEncryption"] as? Bool == false)
    }
}
