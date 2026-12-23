// ============================================================================
// MeedyaConverter — AutoTagTestDefaults (Issue #508, Fable review finding 8)
// Tests/ConverterEngineTests/AutoTagTestDefaults.swift
// Copyright © 2026 MWBM Partners Ltd. All rights reserved.
// Proprietary and confidential. Unauthorized copying or distribution
// of this file, via any medium, is strictly prohibited.
// ============================================================================
//
// One test's throwaway `UserDefaults` suite that leaves NOTHING behind in the
// user's real `~/Library/Preferences` folder. Shared by `AutoTagSettingsTests`,
// `AutoTagRunnerTests` and `AutoTagEncodeDeliveryTests`.
//
// WHY THIS EXISTS. Those tests used to name their suites plainly
// ("AutoTagSettingsTests.<uuid>") and clean up with `removePersistentDomain`.
// A plainly named suite lives in `~/Library/Preferences`, and macOS's
// settings service writes an emptied copy of its file there after the suite
// is removed, sometimes a second or two later, even after the file was
// deleted. So every run left one small file per suite in a folder this
// project does not own. The delivery tests tried deleting the file straight
// away, which can lose that race. `SettingsTransferTestSupport.swift` (#506)
// records the same problem: its first local runs left 1,532 such files.
//
// WHAT THIS DOES INSTEAD, the same way `SettingsTransferFixture.makeDomain`
// does. The suite is named by an ABSOLUTE PATH inside this test's own
// temporary folder, in a `Preferences` subfolder that is created first. The
// settings file then lives at that path, not in `~/Library/Preferences`, and
// deleting the folder removes it.
//   * NO `.plist` at the end of the name. On the macOS 15 CI runner a suite
//     named by a path ending in `.plist` cannot be read back.
//   * Apple does not document path names for `UserDefaults(suiteName:)`. If
//     that ever stopped working, these tests would fail loudly (a value
//     written would not be read back), not pass quietly.
//   * The name contains "MeedyaConverter.Tests.AutoTag", so a file that
//     ever DID escape into `~/Library/Preferences` can be recognised as ours.
// ============================================================================

import Foundation

/// Thrown when a throwaway suite cannot be opened.
struct AutoTagTestDefaultsError: Error {
    let suiteName: String
}

/// One test's throwaway settings suite, stored inside its own temporary
/// folder. Call `remove()` when the test ends (from `tearDown` or a
/// `defer`).
final class AutoTagTestDefaults {

    /// This test's own temporary folder. `remove()` deletes it, and the
    /// suite's file with it.
    let folder: URL

    /// The suite's name: an absolute path, with no `.plist`, inside
    /// `folder/Preferences`. Pass it to anything that takes a suite name
    /// (for example `AutoTagSettingsSource(suiteName:)`).
    let suiteName: String

    /// The suite itself.
    let defaults: UserDefaults

    /// - Parameter label: A short word for the test file using it, so the
    ///   name says where it came from.
    init(label: String) throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("autotag-test-defaults-\(UUID().uuidString)")
        let preferences = folder.appendingPathComponent("Preferences")
        try FileManager.default.createDirectory(at: preferences, withIntermediateDirectories: true)
        suiteName = preferences
            .appendingPathComponent("MeedyaConverter.Tests.AutoTag.\(label).\(UUID().uuidString)")
            .path
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            throw AutoTagTestDefaultsError(suiteName: suiteName)
        }
        // Starts empty. A brand-new path cannot hold anything yet; this only
        // makes "empty" true by construction rather than by assumption.
        defaults.removePersistentDomain(forName: suiteName)
        self.defaults = defaults
    }

    /// Clears the suite and deletes this test's folder, which holds the
    /// suite's file. Best-effort: a folder that is already gone is not a
    /// reason to fail a test.
    func remove() {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: folder)
    }
}
