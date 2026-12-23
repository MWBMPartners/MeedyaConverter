<!-- Copyright © 2026 MWBM Partners Ltd. All rights reserved. -->

# Fallback review (Fable) of #508: auto-tagging during an encode (2026-09-25)

## About this review

**Reviewer:** Claude Fable, a fresh read-only agent that built none of this code.

This is a **fallback review, not a Codex review**. On 25 Sept the owner decided
that Codex, whose allowance is about 78k tokens every 5 hours, reviews only the
security items (keys, privacy, exports, data loss). Everything else gets a
clearly labelled Fable review instead. #508 falls in that second group.

**What was reviewed:**
- `dfa426f..ca72a0c`: #508's 12 commits, about 7,000 lines in 24 files.
- `6301879`: the probe fix found through #508's CI.

**What happened next:**
- The orchestrator (Opus) checked every finding against the code. All 9 are
  real, and all are MINOR.
- The fixes are listed at the end of this file.

The reviewer's report follows, verbatim.

---

## Report (verbatim)

Read-only review. I read every diff in the range and the whole of the new files, plus the code they lean on (`DiscIdentifier.rank`, both tag mappings, `FilenameParser`, `TMDBLookupService`, `MusicBrainzLookupService`, the argument builder, `AppViewModel`'s queue and cancel paths, every `EncodingEngine(` construction site, `ScriptingBridge`, `EncodeMediaAction`, `APIServerView`) and all nine test files. I built and ran nothing, so anything about timing below is from reading, not measurement.

### What I checked and found sound (so the findings list is not the whole story)

- **Off by default, per-job read, key not fetched when off:** `AutoTagSettingsStore.isEnabled` reads a Bool that is absent on a fresh install; `currentRequest()` returns nil before the key closure is ever called; `encode` calls it once per job (`EncodingEngine.swift:1122`). Delivery test `test_theSettingIsReadPerJob…` proves the same engine flips per job.
- **Every construction site:** only `AppViewModel.init` passes a source. All six `meedya-convert` sites, `APIServer`'s default engine and `APIServerView`'s default engine build `EncodingEngine()` with no source. `EncodeMediaAction.engine` (Automator) is assigned nowhere in `Sources`, so that path is dead, not an unlisted tagging path. The captions' scope sentence is true.
- **The encode is never failed by a lookup:** `AutoTagRunner.run` throws only `CancellationError`; `lookUpFilm`/`lookUpMusic` catch everything else into a report; `autoTagLookupIfSwitchedOn` has a belt-and-braces catch-all; `AutoTagNFOWriter.write` never throws. The deadline is a real bound because both production clients honour task cancellation (`URLSession.data(for:)`, `Task.sleep` in the MusicBrainz throttle) and the race is a task group, so nothing outlives `run`.
- **Stop during lookup:** the counted registry is correct (begin/end under one lock; the flag is removed only with the last registration; `stopEncoding(jobID:)` never flags a job that is not in flight). `throwIfStopped` after the race makes Stop win a tie; step 6 re-checks before FFmpeg. `AppViewModel.runJob`'s `catch is CancellationError` sits before the generic catch and ends in the same state `cancelCurrentJob()` already wrote.
- **Matching:** `rank` reads only duration/title/year (the disc-type test pins it); scores are copied into `confidence` before `meetsThreshold`; the runner-up is the best *different* id; the margin check is `<= 0.05 + 1e-9`; music confidence is 0 unless `|len - dur| <= max(5, 3%)`, and candidates are re-sorted by that confidence before "best" is chosen. The merge keeps only rows `applying` appended, so aliases and case are handled by the same code the tag editor uses.
- **What reaches FFmpeg:** `-metadata` and `key=value` are separate argv entries built by `FFmpegArgumentBuilder.swift:1049`, emitted at line 471 before the output path at 490; FFmpeg splits on the first `=`, so `=`, newlines, quotes and non-ASCII in a value pass through untouched. `-map_metadata 0` is always emitted (`copySourceMetadata` has no setter anywhere, so it is always true).
- **Probe fix `6301879`:** no hang (every wait has `killDeadline`, a fixed instant; a deadline already past returns at once), no double-resume (semaphores, each signalled exactly once by a `defer`), no fragment (either both drainers hit EOF or `.timeout` is thrown). The controller handlers nil themselves only on the empty read, which on a pipe is EOF. The three other `readabilityHandler` users in `Sources` already nil themselves.
- **Swift 6:** `AutoTagSettingsSource`'s `@unchecked Sendable` hides nothing (all `let`, all Sendable). The engine's two new collections are only touched under `lock`. The continuation is a `let`.

### Findings (all MINOR; none blocks)

**1. MINOR — Pause during the lookup is silently ignored, and the UI says Paused while FFmpeg then runs.**
`EncodingEngine.swift:995-1016` (`pauseEncoding()` / `pauseEncoding(jobID:)`) only reach registered controllers; #508 added a stop registry but no pause equivalent. `AppViewModel.pauseCurrentJob` (`AppViewModel.swift:2462`) marks every `.encoding` job `.paused` regardless. Scenario: auto-tagging on, a slow network; the user presses Pause 2 s into a 30 s lookup. The status shows Paused, the lookup carries on, FFmpeg launches at full speed; Resume later finds the controller not paused (its guard fails) and only flips the status back. Nothing is corrupted, but a pause is lost for a window that was ~1 s (the probe) before #508 and is now up to 30 s. The engine's "Stopping" doc comment describes Stop only, so nothing warns about this.

**2. MINOR — `docs/Architecture.md` promises something the code does not do.**
New section "Auto-tagging during an encode", paragraph "Never fails the encode": "Only the user pressing Stop while a lookup is in flight throws — the same `CancellationError` a Stop pressed during FFmpeg itself would throw." The engine's own doc comment (`EncodingEngine.swift:359-363`), the new `runJob` comment (`AppViewModel.swift:2196-2205`) and the plan's follow-up list all say a Stop during FFmpeg surfaces as `EncodingEngineError.encodingFailed` and the job shows as Failed. I did not trace `runFFmpegPass` itself; three sources in this same change contradict the doc.

**3. MINOR — The Settings caption under-states what is sent for music.**
`AutoTagSettingsSection.swift:79-82`: "each file's title (and year, if known) is sent to them." For music the artist is also sent (`MusicBrainzLookupService.searchRecordings(title:artist:)`, called from `AutoTagRunner.swift:1062`); `docs/FAQ.md` and the in-app `faq.md` say so, the switch's own privacy caption does not. This is the line a person reads when deciding to turn it on.

**4. MINOR — A yearless, hyphenated film name is searched by the wrong fragment; the runner's "Kill Bill"/"Jay-Z" promise only holds for a fallback that never runs.**
`FilenameParser.parse` (`MetadataLookup.swift:662-677`) splits on any ASCII `-` and returns the *last* part as the title for any name with no year. `TMDBTagMapping.seedQuery` (`TMDBTagMapping.swift:114-133`) then uses that as the TMDB search term, so "Kill Bill - Volume 1.mkv" (no `title` tag) is searched as "Volume 1" and "Some Film - Director's Cut.mkv" as "Director's Cut". Usual result: `.noMatch`, no tags. Unlucky result: a same-length film whose title *is* that fragment scores 0.5 + 0.35 + 0 = 0.85 and is applied unattended. The doc comments at `AutoTagRunner.swift:456-459` and `501-502` describe protection that `musicArtistTitleFromFileName` provides, but that function is only consulted once the shared parser has already produced an artist, so for "Jay-Z - 99 Problems.flac" the artist sent is "Jay". Pre-existing parser behaviour; #508 is the first code to act on it without a human looking.

**5. MINOR — A junk `title` tag beats a good file name, and nothing falls back.**
`seedQuery` prefers the file's `title` tag. Ripper output very commonly carries a disc/track label there ("Title 1", "B1_t00", "INCEPTION_DISC1") while the file is named "Inception (2010).mkv". The search goes out as "Title 1", TMDB returns nothing or the wrong thing, and the file name is never tried; even when TMDB does return the right film, a non-matching title tag caps the score at 0.65 (the delivery tests' own "fixture trap", `AutoTagEncodeDeliveryTests.swift:31-37`). The plan chose this deliberately, but it means the most common rip shape silently never tags. Raised because the brief asks for what will go wrong in practice.

**6. MINOR — A digits-only `album_artist` tag is thrown away as if it came from the file name.**
`AutoTagRunner.musicQuery` (`AutoTagRunner.swift:477-481`) discards a digits-only artist unless an `artist` tag exists; but `MusicBrainzTagMapping.seedQuery` (`MusicBrainzTagMapping.swift:46-48`) also sources the artist from `album_artist`. File tagged `album_artist=311`, no `artist` tag, named "Track 4.flac": artist "311" is dropped, the fallback finds nothing, and the file is skipped as "no artist". The comment says "An `artist` TAG is always trusted"; an `album_artist` tag is not.

**7. MINOR — Two test-file headers now say the opposite of what is true (the repository's recurring false-comment defect).**
`AutoTagSettingsTests.swift:16-18`: "Nothing under test is called by the engine yet" — `EncodingEngine.encode` has called `currentRequest()` since commit 6. `AutoTagMergeTests.swift:8-9`: "the (not-yet-built) auto-tag runner will use" — built in commits 4-5. Both were left from the commit they were written in and never revised in the later commits or the docs pass.

**8. MINOR — Tests leave one plist per suite in the user's real `~/Library/Preferences`.**
`AutoTagSettingsTests.tearDown` (`:39-44`), the four suites in `AutoTagAppWiringTests` (`:198, 208, 219, 236`) and `AutoTagRunnerTests.swift:878` clean up with `removePersistentDomain` only. `AutoTagEncodeDeliveryTests.swift:432-449` records, from observation, that this leaves a ~42-byte plist per suite on disk and deletes the file explicitly. If that observation is right (I did not reproduce it), roughly 23 stray files land in the real Preferences folder on every run of these tests. `MakeMKVAccessTests` predates this and does the same; #508 adds most of the new volume.

**9. MINOR — `AutoTagAppWiringTests` reaches the real login Keychain and a process-wide singleton, and its header does not say so.**
`test_turningOnTheSettingsSwitch_makesTheEngineRequestNonNil` (`:133-154`) calls `currentRequest()`, whose key closure (`AppViewModel.swift:609-611`) runs `APIKeyManager().key(for: .tmdb)` → `SecItemCopyMatching` on the login keychain from the `xctest` process. On CI there is no item, so it is a quiet not-found; on a developer Mac that has saved a TMDB key from the app, a keychain ACL prompt for `xctest` is possible and would stall a headless run (inferred from macOS keychain behaviour, not tried). Every `AppViewModel()` in that file also reassigns `ScriptingBridge.shared.engine` (`AppViewModel.swift:626`). Separately, the header's claim that it touches "the developer's real defaults" is inaccurate but harmless: `.standard` in an `xctest` process is the test tool's domain, not the app's.

### Test timing, checked and not raised as findings

- `FFmpegProcessControllerPipeTests` asserts < 0.3 s of whole-process CPU in an idle second. Under `swift test --parallel` a leftover busy thread from an earlier test in the same worker would count; I found no remaining EOF-spinning reader in `Sources`, and a slower machine makes this test *less* likely to fail, not more. The header states the limitation honestly.
- Delivery stop tests assert Stop is honoured within 2 s against a 250 ms poll; the deadline/hang tests race a real sleep against a request that can only end by cancellation, so only one side can ever win. `test_runFFprobe_pipeHeldOpen…` leaves an orphaned `sleep 10` running for ~6.5 s after it ends; harmless.

### Numbered list, most severe first

1. MINOR — Pause during the lookup is ignored while the UI shows Paused (`EncodingEngine.swift:995-1016`, `AppViewModel.swift:2462`).
2. MINOR — `docs/Architecture.md` says a Stop during FFmpeg throws `CancellationError`; it surfaces as `encodingFailed`.
3. MINOR — Settings caption omits that the artist is sent for music (`AutoTagSettingsSection.swift:79-82`).
4. MINOR — Hyphenated, yearless film names are searched by the last hyphen part; the runner's parser-safety comments describe a fallback that never runs first (`MetadataLookup.swift:662-677`, `TMDBTagMapping.swift:114-133`, `AutoTagRunner.swift:456-459, 501-502`).
5. MINOR — A ripper's junk `title` tag is searched instead of a good file name with no fallback, so the most common rip shape never tags (`TMDBTagMapping.swift:118-121`).
6. MINOR — Digits-only `album_artist` tag is discarded as a file-name guess (`AutoTagRunner.swift:477-481`).
7. MINOR — Stale, now-false headers in `AutoTagSettingsTests.swift:16-18` and `AutoTagMergeTests.swift:8-9`.
8. MINOR — ~23 stray plists per run in `~/Library/Preferences` from suites cleaned with `removePersistentDomain` only (inferred from the delivery tests' own note).
9. MINOR — `AutoTagAppWiringTests` reads the real login Keychain and rebinds `ScriptingBridge.shared`; header does not say so (`AutoTagAppWiringTests.swift:133-154`).

TOTAL: 9 findings (0 BLOCKER, 0 MAJOR, 9 MINOR)

---

## Orchestrator's verdicts (Opus, checked against the code)

All 9 are REAL. The orchestrator checked the following directly:
- **1:** `pauseEncoding(jobID:)` reaches only a registered controller, and there
  is none during the lookup.
- **2:** the Architecture doc's sentence is as quoted. The engine's own comment
  and #522 say a Stop during FFmpeg shows as Failed.
- **3:** the caption says only "title (and year)".
- **6:** the digits-only rule checks only the `artist` tag.
- **7:** both headers are stale.
- **9:** `AppViewModel`'s `tmdbKeyProvider` is `APIKeyManager().key(for: .tmdb)`.

Findings 4, 5 and 8 were taken from the reviewer's traced line references. The
fixing builder is asked to confirm each before changing it.

Fixes: see the commit that references this file.
