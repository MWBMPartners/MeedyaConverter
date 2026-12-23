// ============================================================================
// MeedyaConverter — AutoTagAppWiringTests (Issue #508, commit 8/10)
// Copyright © 2026 MWBM Partners Ltd. All rights reserved.
// ============================================================================
//
// #508's earlier commits (3-7) built a whole auto-tagging engine that NOTHING
// in the running app ever reached: `EncodingEngine.autoTagSettings` defaults
// to `nil`, and until this commit `AppViewModel.init()` never passed one in.
// That is exactly the "promise vs delivery" defect this codebase's own notes
// call out repeatedly (`.claude/HANDOFF.md`: "two correct pieces with
// nothing connecting them") — a feature that compiles, is unit-tested in
// isolation, and does nothing for a real user. This file is the delivery
// check for #508 commit 8's own promise: that the APP's real engine — the
// one `AppViewModel()` actually builds and runs jobs through — was given a
// settings source, and the RIGHT one.
//
// Deliberately does not re-test `AutoTagSettingsSource` itself (that is
// `AutoTagSettingsTests`, in `ConverterEngineTests`) or `AutoTagWording`
// (`AutoTagWordingTests`, alongside it) — only the ONE wiring fact neither of
// those can see: that `AppViewModel`'s engine has a source at all, and that
// it reads the same `UserDefaults.standard` the Settings toggle (#508 commit
// 9, `@AppStorage(AutoTagSettingsStore.Keys.enabled)`) will write to.
//
// EXTENDED FOR #508 COMMIT 9. Commit 8 proved the engine had a source that
// read the right STORE. It could not yet prove that store answering `true`
// actually changed anything, because nothing wrote to that key before this
// commit added the Settings switch. The two "link" tests below close that:
// they flip `AutoTagSettingsStore.Keys.enabled` in `UserDefaults.standard`
// itself — the one place `@AppStorage` in `AutoTagSettingsSection.swift`
// writes to — and check `currentRequest()` follows it. That means writing to
// `.standard` from a test, which the other auto-tag test files avoid (they
// use a throwaway suite of their own); it is unavoidable here because
// `AppViewModel.init` hard-codes `suiteName: nil` (deliberately — see
// `AppViewModel.swift`'s own comment on that call), so there is no way to
// hand it an isolated suite instead. Each of those two tests saves whatever
// `.standard` already held for the key and restores it with a `defer`.
//
// WHAT THIS FILE TOUCHES OUTSIDE ITSELF (corrected after the Fable review of
// #508, finding 9; an earlier version of this header said it touched "the
// developer's real defaults", which was wrong):
//   * `UserDefaults.standard` — in a test process this is the TEST RUNNER'S
//     own settings domain, not MeedyaConverter's. `AppViewModel.init` reads
//     several keys there, and the two "link" tests write and then restore
//     `autotag.enabled` there. The app's real settings are never read or
//     changed.
//   * `ScriptingBridge.shared` — a process-wide object. Every
//     `AppViewModel` built here points its `engine`, `queue` and
//     `profileStore` at that view model's own engine, and leaves them
//     pointing there after the test. Harmless while nothing in the test
//     process sends AppleScript, but it is shared state: another test in
//     the same process that read `ScriptingBridge.shared.engine` would see
//     whichever view model was built last.
//   * NOT the TMDB key in the login Keychain. Every `AppViewModel` here is
//     given a fake key source (`fakeTMDBKey`), so the one test that makes
//     the engine build a real request (`currentRequest()`, which reads the
//     key) never reaches the Keychain. It used to, through the app's real
//     `APIKeyManager().key(for: .tmdb)`; on a Mac with a saved key, a
//     Keychain permission prompt for the test runner could stall a run with
//     nobody there to answer it.
//   * `AppViewModel.init` also runs `AppStartupMigrations` with a real
//     `APIKeyManager`. That reads or writes the Keychain only when the test
//     runner's defaults hold a legacy media-server key (`mediaServerAPIKey`),
//     which no test in this repository writes there. Not changed here.
//
// A separate group below tests `AutoTagSettingsSection`'s status-line
// functions directly. Each opens its own throwaway suite, named by a path
// inside its own temporary folder (`makeIsolatedDefaults()`), so those tests
// never touch `.standard` and leave nothing in `~/Library/Preferences`
// (finding 8: a plainly named suite left a small file there on every run).
//
// NO `override func setUp()`/`tearDown()` IN THIS FILE, DELIBERATELY. This
// class is `@MainActor` (required so its test methods can construct
// `AppViewModel()` directly), but `XCTestCase.setUp()`/`tearDown()` are
// themselves `nonisolated` in the XCTest overlay, so an `override` of either
// is *also* forced `nonisolated` regardless of the subclass's own
// `@MainActor` — and a `nonisolated` override cannot touch `@MainActor`-
// isolated stored properties without a strict-concurrency warning on every
// line that does. (Verified: an earlier draft of this file used
// `override func setUp()/tearDown()` with instance `var`s for exactly this
// purpose, and `swiftc -typecheck` flagged eleven such warnings.) Every
// other `@MainActor` file in this test target (`SettingsUndoManagerTests`,
// `SmartCropStagingTests`) already avoids `setUp`/`tearDown` for the same
// reason; this file follows that same, already-established shape rather
// than reintroducing the problem.
// ============================================================================

import XCTest
@testable import MeedyaConverterCore
import ConverterEngine

/// The fake TMDB key source every `AppViewModel` in this file is given, so
/// no test here ever reads the real login Keychain (see the header).
/// File-level, not a test-case property, so the `@Sendable` closure captures
/// nothing from the test case.
private let fakeTMDBKey: @Sendable () -> String? = { "fake-tmdb-key-for-AutoTagAppWiringTests" }

/// A throwaway settings suite named by an absolute PATH (no `.plist`) inside
/// a temporary folder's `Preferences` subfolder, the same pattern as
/// `Tests/ConverterEngineTests/AutoTagTestDefaults.swift` (which this test
/// target cannot import, being a different module). Its file lives in that
/// folder, so `cleanUp` removes it and nothing is left in
/// `~/Library/Preferences`. Returns `nil` only if the suite cannot be opened.
private func makeIsolatedDefaults() -> (defaults: UserDefaults, cleanUp: () -> Void)? {
    let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("autotag-app-wiring-\(UUID().uuidString)")
    let preferences = folder.appendingPathComponent("Preferences")
    guard (try? FileManager.default.createDirectory(at: preferences, withIntermediateDirectories: true)) != nil else {
        return nil
    }
    let suiteName = preferences
        .appendingPathComponent("MeedyaConverter.Tests.AutoTagAppWiring.\(UUID().uuidString)")
        .path
    guard let defaults = UserDefaults(suiteName: suiteName) else { return nil }
    return (defaults, {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: folder)
    })
}

@MainActor
final class AutoTagAppWiringTests: XCTestCase {

    /// `AppViewModel()` must be cheap and side-effect-free enough to
    /// construct directly in a test — every other `MeedyaConverterCoreTests`
    /// file already relies on this (`SettingsUndoManagerTests`,
    /// `SmartCropStagingTests`), so this is not a new assumption; recorded
    /// here anyway because it is the precondition every assertion below
    /// depends on.
    func test_appViewModelEngine_hasAnAutoTagSettingsSource() {
        let viewModel = AppViewModel(tmdbKeyProvider: fakeTMDBKey)

        // Before this commit, `EncodingEngine(ffmpegPath:ffprobePath:)` was
        // called with NO `autoTagSettings` argument, so this was always
        // `nil` — meaning `AutoTagRunner.run` could never be reached from a
        // real app encode no matter what a user did in Settings. This is
        // the one assertion that proves that gap is closed.
        XCTAssertNotNil(
            viewModel.engine.autoTagSettings,
            "AppViewModel's engine must be given an AutoTagSettingsSource (#508 commit 8) " +
            "— without one, EncodingEngine.encode(job:onProgress:) never calls AutoTagRunner " +
            "at all, whatever the Settings toggle says."
        )
    }

    /// The app's real Settings tab writes `AutoTagSettingsStore.Keys.enabled`
    /// via `@AppStorage`, which implicitly reads/writes `UserDefaults
    /// .standard`. If `AppViewModel.init()` built its `AutoTagSettingsSource`
    /// with any OTHER suite — a leftover test suite name, a typo, a `nil`
    /// vs. a named suite mix-up — the toggle would flip a value this engine
    /// never reads, and auto-tagging would silently stay off forever no
    /// matter what the user does. That is the exact shape of bug `#507`
    /// exists for on the MeedyaDB side; this is #508's version of the same
    /// check. `AutoTagSettingsSource.readsStandardDefaults`'s own doc
    /// comment names this test file directly as its reason for existing.
    func test_appViewModelEngine_autoTagSettingsReadsStandardDefaults() {
        let viewModel = AppViewModel(tmdbKeyProvider: fakeTMDBKey)

        guard let autoTagSettings = viewModel.engine.autoTagSettings else {
            XCTFail("Expected the engine to have an AutoTagSettingsSource at all (see the other test in this file).")
            return
        }

        XCTAssertTrue(
            autoTagSettings.readsStandardDefaults,
            "AppViewModel must construct its AutoTagSettingsSource with suiteName: nil, " +
            "so it reads UserDefaults.standard — the same store @AppStorage " +
            "(AutoTagSettingsStore.Keys.enabled) implicitly reads and writes."
        )
    }

    // MARK: - #508 commit 9: the Settings switch actually reaches the engine
    //
    // The two tests above (commit 8) prove the engine's `AutoTagSettingsSource`
    // reads `UserDefaults.standard`. They cannot prove that store answering
    // `true` changes anything, because until THIS commit nothing ever wrote
    // `AutoTagSettingsStore.Keys.enabled` there. These two close that gap by
    // writing to `.standard` directly — the exact key
    // `AutoTagSettingsSection`'s `@AppStorage` writes to — and reading back
    // through the same `currentRequest()` a real job calls. Each saves
    // whatever was there before and restores it with `defer`, so this file
    // never leaves the test runner's defaults changed (in a test process,
    // `.standard` is the runner's own domain, not the app's; see the
    // header). `currentRequest()` reads the TMDB key when the switch is on,
    // which is why these view models are given `fakeTMDBKey`.

    /// Turning the switch on must make a real job's request non-nil. If this
    /// failed, the Settings toggle added in this commit would visibly flip
    /// but do nothing — the "promise vs delivery" gap this whole test file's
    /// header calls out, one commit later.
    func test_turningOnTheSettingsSwitch_makesTheEngineRequestNonNil() {
        let key = AutoTagSettingsStore.Keys.enabled
        let previousValue = UserDefaults.standard.object(forKey: key)
        defer {
            if let previousValue {
                UserDefaults.standard.set(previousValue, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }

        UserDefaults.standard.set(true, forKey: key)

        let viewModel = AppViewModel(tmdbKeyProvider: fakeTMDBKey)

        XCTAssertNotNil(
            viewModel.engine.autoTagSettings?.currentRequest(),
            "With AutoTagSettingsStore.Keys.enabled = true in UserDefaults.standard " +
            "(what AutoTagSettingsSection's @AppStorage writes to), the engine's own " +
            "settings source must build a real AutoTagRequest."
        )
    }

    /// Removing the key (never written, or explicitly cleared) must make
    /// `currentRequest()` nil again — the off-by-default guarantee
    /// `AutoTagSettingsStore.swift`'s own header describes, exercised here
    /// through the same door a real job uses.
    func test_removingTheSettingsSwitch_makesTheEngineRequestNil() {
        let key = AutoTagSettingsStore.Keys.enabled
        let previousValue = UserDefaults.standard.object(forKey: key)
        defer {
            if let previousValue {
                UserDefaults.standard.set(previousValue, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }

        UserDefaults.standard.removeObject(forKey: key)

        let viewModel = AppViewModel(tmdbKeyProvider: fakeTMDBKey)

        XCTAssertNil(
            viewModel.engine.autoTagSettings?.currentRequest(),
            "With no value for AutoTagSettingsStore.Keys.enabled, UserDefaults" +
            ".bool(forKey:) reads false, and currentRequest() must return nil."
        )
    }

    // MARK: - #508 commit 9: the status line is AutoTagGate's own wording
    //
    // `AutoTagSettingsSection`'s status line is built by two small `static`
    // functions (`readiness(in:hasTMDBKey:)`, `statusText(for:)`) precisely
    // so they can be called here without a SwiftUI view-inspection library,
    // which this codebase does not have. Every test below opens its own
    // throwaway suite (`makeIsolatedDefaults()`) and removes it with
    // `defer` — never `.standard`, and nothing left in
    // `~/Library/Preferences`.

    /// Off by default (nothing written): the text must be exactly
    /// `AutoTagGate.offReason` — the same constant a real run's skip
    /// decision would report, not a hand-typed copy of that sentence that
    /// could silently drift from it.
    func test_statusText_offByDefault_matchesAutoTagGate() {
        guard let isolated = makeIsolatedDefaults() else {
            return XCTFail("could not open a throwaway settings suite")
        }
        defer { isolated.cleanUp() }
        let defaults = isolated.defaults

        let readiness = AutoTagSettingsSection.readiness(in: defaults, hasTMDBKey: false)
        XCTAssertEqual(AutoTagSettingsSection.statusText(for: readiness), AutoTagGate.offReason)
    }

    /// On, but no TMDB key saved: `AutoTagGate.limitedNoTMDBKeyReason`.
    func test_statusText_onWithNoTMDBKey_matchesAutoTagGate() {
        guard let isolated = makeIsolatedDefaults() else {
            return XCTFail("could not open a throwaway settings suite")
        }
        defer { isolated.cleanUp() }
        let defaults = isolated.defaults

        defaults.set(true, forKey: AutoTagSettingsStore.Keys.enabled)
        let readiness = AutoTagSettingsSection.readiness(in: defaults, hasTMDBKey: false)
        XCTAssertEqual(AutoTagSettingsSection.statusText(for: readiness), AutoTagGate.limitedNoTMDBKeyReason)
    }

    /// On, with a TMDB key saved: `AutoTagGate.readyReason`.
    func test_statusText_onWithTMDBKey_matchesAutoTagGate() {
        guard let isolated = makeIsolatedDefaults() else {
            return XCTFail("could not open a throwaway settings suite")
        }
        defer { isolated.cleanUp() }
        let defaults = isolated.defaults

        defaults.set(true, forKey: AutoTagSettingsStore.Keys.enabled)
        let readiness = AutoTagSettingsSection.readiness(in: defaults, hasTMDBKey: true)
        XCTAssertEqual(AutoTagSettingsSection.statusText(for: readiness), AutoTagGate.readyReason)
    }

    /// Belt and braces, over all four (enabled × hasTMDBKey) combinations:
    /// `AutoTagSettingsSection.readiness(in:hasTMDBKey:)` is not a
    /// re-implementation of the gate's logic, it IS `AutoTagGate.readiness`
    /// — proven by comparing against a direct call with the identical
    /// inputs. `AutoTagReadiness` is `Equatable`, so the whole case
    /// (including the wrapped `AutoTagConfig`/reason) is compared, not just
    /// the text.
    func test_sectionReadiness_isLiterallyAutoTagGatesOwnReadiness() {
        guard let isolated = makeIsolatedDefaults() else {
            return XCTFail("could not open a throwaway settings suite")
        }
        defer { isolated.cleanUp() }
        let defaults = isolated.defaults

        for enabled in [false, true] {
            for hasTMDBKey in [false, true] {
                defaults.set(enabled, forKey: AutoTagSettingsStore.Keys.enabled)

                let viaSection = AutoTagSettingsSection.readiness(in: defaults, hasTMDBKey: hasTMDBKey)
                let viaGate = AutoTagGate.readiness(in: defaults, hasTMDBKey: hasTMDBKey)

                XCTAssertEqual(
                    viaSection, viaGate,
                    "enabled=\(enabled) hasTMDBKey=\(hasTMDBKey): AutoTagSettingsSection.readiness " +
                    "must equal AutoTagGate.readiness for the same inputs."
                )
            }
        }
    }
}
