# MeedyaConverter — Durable Memory (OpenAI / Codex)

> Durable, slow-changing facts. Live status lives in `.claude/HANDOFF.md`.
> Last updated: 2026-09-28.

## Identity

- **Product:** MeedyaConverter — professional, cross-platform media conversion
  toolkit; a modern HandBrake alternative. Proprietary, © MWBM Partners Ltd.
- **Primary platform:** macOS 15+ (Apple Silicon + Intel universal), Swift 6.3 /
  SwiftUI. Windows/Linux are planned (v2.0).
- **Part of the Meedya suite:** MeedyaConverter, MeedyaDL, MeedyaManager,
  MeedyaDB, and the optional Rust core MeedyaSuite-core.

## Architecture

- **ConverterEngine** — cross-platform Swift core library (all encoding,
  analysis, disc, metadata logic).
- **MediaLanguagePolicy** — Foundation-only Swift module (`Sources/MediaLanguagePolicy`)
  implementing the shared language policy MWBM-MEDIA-LANG 1.0.0
  (`docs/standards/media-language-bcp47-policy.md`, an exact copy of the master in
  MeedyaSuite-core, checked in CI). The engine reads and writes every track's
  language, roles and order through it (`TrackLanguage.swift`). Rule for every
  copy or conversion (rounds 2 to 6): never lose or change what the source had
  without saying so, and the notes must be true. ONE table says what
  each file type's writer stores for a language (`TrackLanguage
  .LanguageFieldStorage`: any text in Matroska/WebM/Ogg; three lower-case
  letters, the rest cut, in MP4; the old QuickTime list in MOV; exactly three
  characters in MPEG-TS; nothing in AVI and others). A value is kept as the
  source had it only where that table says it is stored exactly; else the
  language's own tag as text, the code with the region cut, or `und` — or, in
  MOV, NO language — each noted in the job's log (`EncodingEngine.jobNotices`
  → Activity Log / stderr; pipelines' `onNote`; the Shortcuts action's
  message). A write has three outcomes (`LanguageWrite.Action`): copy the
  source's value, write one, or CLEAR the field (`language=`) — giving ffmpeg
  nothing copies the source's value in, so "no language" is always a clear.
  MOV's QuickTime list is used as Apple's players read it — by the language
  NUMBER the file stores (`quickTimeNumbers`: the 104 numbers ffmpeg labels
  and the 15 it does not, checked with AVFoundation): writes `chi` only for
  `zh-Hant`, `aze` for
  `az-Cyrl`, `mon` for `mn-Mong`, never `sve`/`iri` (Serili's and Rigwe's
  codes to everyone but Apple) for a language from elsewhere — only a MOV's
  own `sve`/`iri` is kept (`languageFromQuickTimeNumber`). MOV SOURCES are
  read the same way (`QuickTimeTrackList`: the `ftyp` brands, the `mdhd`
  number and the `elng` full tag); a number is a Macintosh language ONLY in
  a QuickTime movie (`qt  ` brand, or no `ftyp`) — in any other MP4 it is
  read as Apple reads it there, as no language (`mp4Reading(ofNumber:)`).
  Matroska full tags (`LanguageBCP47`, which ffprobe ignores) are read by
  `MatroskaTrackList` (bounded: no copies, filler skipped, at most 1,024
  tracks). A full tag (Matroska or `elng`) is used only when it is a real
  language tag of at most 256 bytes; anything else is ignored — never cut,
  never "not known" over a valid old field — and noted
  (`ignoredFullLanguageTag`). An EMPTY `languageAsStored` means "ffmpeg
  copies nothing" (an old field saying only `und`, or a QuickTime number
  ffmpeg has no label for), so the tag is written. An unreadable MOV/MP4
  or Matroska track list is said in the notes (`languageFullTagUnknown`).
  Every stream flag (including cover art's `attached_pic`) is kept; automatic
  titles only for untitled tracks in Matroska/WebM with more than one track or
  with video. Cover art: kept in MP4 when JPEG, PNG or BMP, attached (a copy,
  own name and description) in Matroska on every encode path (`AttachedPictures
  .copyPictures`), left out with a note otherwise. Other attachments (fonts;
  BMP/WebP pictures ffmpeg reads as plain attachments) only into Matroska;
  anywhere else left out, with one note per job listing them. CI's build-and-test job
  installs ffmpeg and MKVToolNix and requires the real-tool tests
  (`MEEDYA_REQUIRE_MEDIA_TOOLS=1`, `Tests/ConverterEngineTests/MediaToolSupport.swift`).
- **meedya-convert** — command-line tool (Swift ArgumentParser) built on the
  engine. Subcommands: `encode`, `probe`, `profiles`, `batch`, `manifest`,
  `validate`, `serve`.
- **MeedyaConverter** — macOS SwiftUI app (MVVM, `@Observable @MainActor`).
- **Media engine:** FFmpeg subprocess (Direct build) or FFmpegKit (App Store).
- **APIs:** the CLI, plus an alpha HTTP server (`meedya-convert serve`). Both are
  documented as OpenAPI 3.1 in `docs/api/` with a self-hostable Swagger UI.

## Release / branch state

- **Working branch:** `wip/alpha-consolidation` — all work commits here; reaches
  `alpha` via one PR later (no PR stacking).
- `main` = trunk; `alpha`/`beta` = live pre-release channel branches (pushing to
  them mints a public pre-release — never delete them).
- Latest Direct release line: `v0.1.0-rc.3`; alpha channel `v0.1.0-alpha.3`.

## Subsystem status relevant to disc work (as of 2026-09)

- **Disc burning** (writing an existing image to physical media via
  cdrecord/growisofs/hdiutil) is **real and reachable**.
- **Audio CD imaging** is real: `DiscImagingController` drives `cdrdao` to make a
  verified BIN/CUE image, with a DRM detect-and-**refuse** gate (never decrypts).
- **Raw disc→image copying** args exist in `DiscImager` (dd / ddrescue / readom /
  hdiutil).
- **Disc ripping/authoring is orphaned** — `DVDReader`, `BlurayReader`,
  `DiscAuthor`, `DiscImager` and friends have no UI/CLI entry point. Umbrella
  issue: **#476**.
- **Content-based disc identification — slice 1 (#502).** New pure engine
  `Disc/DiscIdentification.swift` (`DiscSignals`, `DiscIdentifier`) ranks candidate
  identities against a disc's own content (running time, title, year). Offline,
  deterministic, no decryption. Later: provider adapters (#205), reader wiring
  (#476), UI. Keyless MusicBrainz Audio CD/TOC lookup landed (26fcb06). MeedyaDB
  publishing hook landed (3a0108a) — see below.
  MakeMKV backend (#503): slice 1 pure parser (8350640), slice 2 opt-in/terms gate
  (fb8adc8), slice 3 executor (d6c7f15), slice 4a identification bridge (253f21e)
  — all CI-green. **4b = GUI rip flow (owner chose it, 2026-09-20)**; design at
  `.claude/plans/makemkv-gui-rip-flow-plan.md` (includes a ranked compile-trap list).
  Remaining after 4b: (5) docs/licences.
- **Music discs are identifiable AND contributable (e017f89, CI run 325).** A CD's track
  layout is a near-fingerprint, so the MusicBrainz lookup is an EXACT hit — stronger than
  the video path's ranked guess. `MusicBrainzDiscID` computes the canonical Disc ID
  (`DiscTableOfContents.musicBrainzDiscId` had existed unfilled since day one), and
  `MeedyaDBSubmissionBuilder` turns either kind of disc (music or video) into
  `MeedyaDBPublisher` inputs — previously nothing built a submission at all.
- **The app layer IS unit-testable**: it is a library target `MeedyaConverterCore` with
  `Tests/MeedyaConverterCoreTests` (`@testable import`). Do not assume SwiftUI code here
  is untestable — view models can and should be covered.
- **#503 slice 4b SHIPPED (7ce4d04, run 329):** the MakeMKV rip screen (sidebar entry,
  gated, scan → pick titles → rip with progress). Ripped files are just saved — no
  auto-queue/auto-identify by owner decision. Remaining: slice 5 (docs/licences), and a
  pre-decrypted VIDEO_TS/BDMV folder source is not offered yet.
- **DUAL DISC IDs (b567642 + MeedyaDB 7569e99):** `compute(for:)` = music-only
  (MusicBrainz-compatible, used for lookups AND as MeedyaDB's key);
  `computeWholeDisc(for:)` = whole physical disc, sent as a `fulldisc-discid`
  identifier when it differs. Identical on an ordinary CD. `musicBrainzTOCString`
  changed in lockstep — Enhanced-CD lookups now ask about the music portion.
- **IDENTIFICATION NOW ACTUALLY RUNS for music discs (996cc19 + 1bee778).** New
  `MusicDiscIdentifier` chains an already-read TOC → disc IDs → MusicBrainz → MeedyaDB
  submission → publish, plus a CLI `meedya-convert disc identify` (`--device` reads a
  real disc via the cdrdao path `disc toc` already used; `--toc` reads a saved file;
  `--offline` contacts nothing). Reading the disc stays in `DiscImagingController`, so
  the chain is testable with no hardware.
  **The failure posture is the design, not an oversight:** a MusicBrainz outage keeps the
  locally computed IDs and STILL contributes (an unknown disc is the interesting one);
  MeedyaDB off/unconfigured is `.notAttempted`, NEVER `.failed` (that is everyone until
  the server is live); cancellation is never folded into `.failed`; a disc with no audio
  short-circuits before the network. `identify` throws only `CancellationError`.
  Contributing is opt-in per run (`--submit`); the API key is env-only (`MEEDYADB_API_KEY`)
  because argv is world-readable via `ps`.
- **VIDEO IDENTIFICATION IS NOW REACHABLE (`a9f7646`).** It had been "wired end to
  end" since `202ef0a` in the ENGINE only: `VideoDiscIdentifier` had NO production
  constructor (all eighteen were in tests) and `TMDBDiscCandidates.provider(service:)`
  appeared only in a doc comment. **This was the FOURTH instance of the same defect
  shape: two correct components, no connection, tests asserting the PROMISE not the
  DELIVERY.** Before believing a feature landed, grep for a production caller and
  check whether every hit is under `Tests/`. It now lives on the **MakeMKV Rip
  screen**, because a film disc's structure only exists after a MakeMKV scan and that
  screen already holds both the scan result and the consent gate; the Identify Disc
  screen (music, cdrdao, exact MusicBrainz hit) points at it so it is discoverable.
  New `MakeMKVIdentification.suggestedDiscType(from:)` is a SUGGESTION returning an
  Optional — the picker is pre-filled but always editable and stays empty when
  MakeMKV said nothing readable, because a wrong disc type reaches a shared database.
  **Its check order is load-bearing** ("UHD Blu-ray" contains "blu-ray", "HD DVD"
  contains "dvd"), pinned by tests — the same class of mistake as CI run 349.
  Identification starts no subprocess, so it is deliberately not re-gated.
  **Cross-review then found two MAJORs in the VIEW wiring (fixed `4689693`), both
  the same promise-vs-delivery shape:** (a) `scan()` did not guard on
  `isIdentifying`, so a scan started mid-identification let the OLD disc's result
  write itself back after the clear — the "covering" test only ran the SEQUENTIAL
  case; scanning and identifying now exclude each other, which works because an
  in-flight run always reaches its tail BEFORE a new scan begins, and `scan()`
  clears what it wrote (the guard, not the clearing, closes the race); (b) the
  contribution notice was refreshed only in `.onAppear`, and **Settings is a
  separate window on macOS so `.onAppear` never re-fires** — the screen said
  contributing was off while the run contributed. Watch the settings keys with
  `@AppStorage` + `.onChange`, as `DiscIdentifyView` already did. #507 filed for a
  MINOR: `.incomplete` MeedyaDB readiness is collapsed into a Bool, so a
  half-configured setup reports "wasn't requested" when it was.
- **"SAME AS NetPLAYERapp / Go2My.Link", 14 Dec:** both are PRIVATE, so GitHub's scanners are NOT free there
  (Go2My.Link: secret scanning/push protection/code security all OFF); their free checks are CI linters + a four-tier
  Dependabot. MeedyaConverter is PUBLIC (scanners free), so nothing was missing; two real lessons applied: backport
  now triggers on `push` to `main` (NOT `pull_request_target` — blocked by policy / read-only token seen in the
  siblings) and **every action is pinned to a commit SHA** (found `dependency-review-action@v5` was a moving branch).
  If MeedyaConverter ever goes private, CodeQL / dependency review / secret scanning / Scorecard upload stop working
  free — see `docs/Security-Automation.md` §3a.
- **SECURITY + DEPENDENCY AUTOMATION, 14 Dec (owner):** guide = `docs/Security-Automation.md`.
  Repo is public (free features). **There is no `release-candidate` BRANCH (RCs are tags) and
  Dependabot opens ZERO PRs if a `target-branch` doesn't exist — so RC is only a commented
  template.** **GitHub's dependency graph could not see any Swift package** (`Package.resolved`
  is git-ignored; and one file can't hold both flavours: `DIRECT=1` Sparkle vs `APP_STORE=1`
  ffmpeg-kit), so Dependabot alerts could never fire; fixed by `swift-dependency-submission.yml`
  + `scripts/swift-dependency-snapshot.sh` (resolves both flavours, posts to the Dependency
  Submission API). Dependabot = per-branch entries (MeedyaDL style) + backport workflow for
  security fixes, which GitHub only opens on `main` (iHymns style). Auto-merge: Swift minor/patch
  only, needs `RELEASE_PAT`. **Nothing has run on GitHub yet; nothing is live until it reaches
  `main`** (default-branch-only triggers). Repo-settings writes are blocked from cloud sessions →
  owner steps are in the guide.
- **BUNDLE IDs CHANGED, 24 Nov (owner):** Direct = `com.MeedyaSuite.MeedyaConverter`,
  App Store/TestFlight = `com.MeedyaSuite.MeedyaConverter.Lite` (were `Ltd.MWBMpartners.…`);
  app group likewise. Only the IDs themselves and names derived from them were changed.
  **The Keychain service names and preference keys that merely start with the old name were
  deliberately left alone: renaming them would make every saved API key, SMTP/licence/SFTP
  password look unsaved.** New ID = new app to macOS (prefs reset, permissions re-asked,
  Sparkle cannot update across it); the App Store side needs the owner in the Apple portal
  (new App ID, app record, provisioning profile + secret). MeedyaDB's ID is NOT done (other
  repo, W11). Full list in `.claude/HANDOFF.md` → "BUNDLE IDs CHANGED".
- **QUEUE JUMP, 5 Oct (owner):** three tasks run before everything else — Q1 review the
  instructions against three Anthropic posts (report only), Q2 a "does it look AI-made?"
  polish audit adapted to the native app (this repo has no website), Q3 a line-by-line
  DELETE/KEEP/REWRITE audit against Anthropic's live guidance (report only). Q1 and Q3
  are one research pass. Details in `.claude/HANDOFF.md` → "JUMPED THE QUEUE".
- **CI CANCELS ITSELF ON EVERY PUSH (W16).** `build.yml` has `cancel-in-progress: true`
  grouped by branch, so a follow-up push — even docs-only — kills the run in flight.
  On 2026-09-21 that cancelled runs 353, 355 and 358 (355's tests never finished).
  Wait for the run or batch pushes, and only count a COMPLETED green run as proof.
  GitHub's per-step status also lagged minutes behind reality that day — read the
  run's final conclusion instead.
- **QUEUED (#508): `AutoTagger` IS NEVER CALLED.** Every reference outside its own file
  is a test of a pure static helper; `buildMetadataArguments(result:config:)` has no
  caller anywhere. `FFmpegArgumentBuilder` has its OWN private metadata builder using
  the job's existing tags — nothing connects a LOOKUP to an encode. The fifth instance
  of the shape. **The check: `grep -rn 'TypeName' Sources/ Tests/` — if every hit
  outside the type's own file is under `Tests/`, it does not ship.**
- **QUEUED (#507): half-configured MeedyaDB reports "wasn't requested" when it was.**
- **QUEUED (#505, not scheduled): a persistent submission queue.** When MeedyaDB is
  down a contribution is currently LOST — recorded as `.failed` and shown, but never
  retried. #505 covers retaining it, surviving restarts, backing off, and
  exporting/importing the queue between installs. Care points: only MeedyaDB receives
  submissions today (MusicBrainz/TMDB are read-only, so a failed lookup is retried, not
  queued); queue transient failures only (401/400 never); **never queue while
  contributions are OFF**, and store the already-scrubbed payload so a later mode
  change cannot widen what is sent. The export half now HAS a host: **#506**, below.
- **QUEUED (#506, not scheduled): settings export/import between installs.** Raised by
  the owner as the necessary, implied feature behind #505; #505 depends on it and its
  queue becomes one CATEGORY in #506's envelope rather than a second file format.
  **The trap: the export must be an ALLOW-LIST, never a dump of `UserDefaults`.** Two
  credentials sit in plain defaults today, verified — `mediaServerAPIKey`
  (`MediaServerSettingsView.swift:42`) and `webhookCustomHeaders`
  (`WebhookSettingsView.swift:55`, free-form JSON people put `Authorization: Bearer` in).
  A deny-list would silently widen the moment someone adds another `…apiKey` key.
  Credentials never travel at all — import should instead name which services still need
  a key. Machine-specific settings must not travel either: tool paths break across an
  Intel/Apple-Silicon Homebrew prefix, and `accurateRip.driveOffset` is a physical
  property of ONE drive (copying it makes good rips fail verification). Copy the
  encoding-profile split that already works: engine owns format + validation, view owns
  the panels, CLI gets the same verbs.
- **#205: TMDB NOW EXECUTES (20d34be → 04f4605).** MusicBrainz already worked; the
  KEYED providers were the dead half. `TMDBLookupService` runs real searches and
  detail fetches through the `MetadataHTTPClient` seam; reachable from Settings →
  Metadata (key, Keychain) and the tag editor's Look Up sheet for video files.
  **Three traps, all now handled and all worth remembering:**
  (a) TMDB issues TWO credentials — a v3 key (query string) and a v4 JWT (Bearer
  header); both valid, so detect rather than reject. Because v3 rides in the URL,
  NO error may carry a URL — endpoint names only, plus `redacting(_:)`.
  (b) Search results carry NO running time; only `/movie/{id}` does, and running time
  is the strongest ranking signal — without it every candidate scores alike.
  (c) **ffprobe reports cover art as a VIDEO STREAM**, so `MediaFile.hasVideo` is true
  for an artwork-tagged MP3. Use `looksLikeVideoContent` for any "film or song?"
  decision; `hasVideo` sends music to the film database.
- **⚠️ REDACT BEFORE TRUNCATING, always.** A server error body was cut to 200
  characters and *then* searched for the API key. A proxy echoing the request URL
  sends a v3 key back as 32 plain hex characters, and a cut through the middle left a
  31-character fragment that `replacingOccurrences(of: wholeKey)` could never match —
  and 31 of 32 hex characters is the key. Redact the whole string, then cut. A test
  that only looks for the WHOLE secret cannot catch this: sweep substrings.
- **Motion JPEG is a real video codec**, not just cover art (old camcorder .avi/.mov).
  `EmbeddedArtwork` uses the codec to narrow and the FRAME RATE to decide, with a
  plausibility range of 1…1000 fps — ffprobe reports an attached picture as `90000/1`
  through `r_frame_rate`, which `FFmpegProbe` prefers, so "has a frame rate" is not
  enough.
- **A disc volume label is not a title.** `TMDBDiscCandidates.discNoiseTokens` may only
  hold words that can NEVER be a film title alone. "ray" (Ray, 2004), "side" (The Blind
  Side), "a"/"b" (Plan B) all had to come out; "blu ray" is matched as a PAIR instead.
  The last remaining token is never stripped ("1917", "300", "1984" are films). A
  trailing four-digit number may be part of the title ("Blade Runner 2049"), so an
  empty year-filtered search is retried WITHOUT the year — a year filter can only hide.
- **Only providers that RUN get a settings field.** TheTVDB, OMDb, Discogs, FanArt.tv,
  OpenSubtitles remain URL-builders with no caller and are named in the UI as
  not-yet-connected. Adding a key box for them would be the dead-control defect again.
- **`SuiteCoreMetadataAdapter` is never instantiated in `Sources`** — wiring providers
  into it changes nothing user-visible and breaks its pinned "everything else throws"
  test. Wire providers to real call sites instead.
- **VIDEO identification is wired too (202ef0a), and the app has an Identify Disc
  screen (8df1936) + a MeedyaDB settings tab (6f4ee66).** `MeedyaDBContributor`
  (`MeedyaDBAccess.swift`) is now the ONE home of the contribute failure posture,
  shared by music and video — two copies of those judgement calls would drift.
- **Video identification is a RANKED GUESS, never an exact hit** (music is exact, from
  the TOC). The summary deliberately says "Best guess: X (98% confident)".
  `VideoDiscIdentifier` takes candidates from the caller, or from an optional
  `candidateProvider` seam; `TMDBDiscCandidates.provider(service:)` builds a real one
  now that TMDB executes. **But nothing in production constructs it yet**, because
  `VideoDiscIdentifier` has no production caller at all — the Identify Disc screen and
  the CLI are both music-only. `candidates: []` therefore remains the live behaviour,
  and the disc is still contributed on its structural fingerprint alone.
  **The cheapest route to closing this: the MakeMKV Rip screen already scans a disc
  into `MakeMKVDiscInfo` — offer "Identify this disc" after a scan and feed it in.**
- **Unmounting a disc is NEVER automatic** (owner decision, 2026-09-21): `DiscBusyDetector`
  decides whether to offer the remedy, and the user presses the button.
  `buildMacOSUnmountArguments` is no longer unwired — its "needs hardware to map the
  device back" note does not apply in this direction, because the app already holds the
  device path and `diskNode(forRawDeviceNode:)` just undoes the known transform.
- **`isEnhancedCD` is decided STRUCTURALLY** (from `leadOutSource`), not by comparing two
  ID strings — a stored/stale tag would make an ordinary CD look Enhanced.
- **A `static` stored property on a `@MainActor` type is MainActor-isolated**, so it
  cannot serve as a default argument evaluated at a nonisolated call site. Inline the
  closure instead (`DiscIdentifyViewModel` does).
- **`MetadataResult` and `ScoredDiscMatch` are NOT `Equatable`** — anything carrying them
  cannot be either.
- ~~Nothing in the app constructs `MeedyaDBPublisherConfig`~~ — **DONE** (c89590a + 6f4ee66):
  `MeedyaDBConfigStore` / `MeedyaDBGate` + a settings tab. The key lives in the
  **Keychain** via `APIKeyProvider.meedyaDB`, never in `@AppStorage` (a plain-text plist);
  a test sweeps the whole defaults suite to prove it never lands there. The stored
  submission mode fails SAFE — anything but an exact `full` reads as `anonymous`.
- **`Task { [weak self] in await self?.f() }` infers `Task<()?, Never>`** and will not
  match `Task<Void, Never>`. Always `guard let self else { return }` first. CI caught
  this; the review did not.
- **A bare enum case does not match against an `Optional` in a `switch`** — `case .foo:`
  over a `T?` needs `case .foo?:` or an unwrap first. Same family as the `as?` trap below.
- **Cancel methods must ONLY cancel.** Clearing the busy flag / task handle / message in
  the canceller as well as in the task's own tail lets a stale task clobber whatever
  started next. Leaving the busy flag set until the task itself tidies up also closes the
  re-entry window for free (learned on the rip screen, run 331).
- **⚠️ THE RECURRING DEFECT IN THIS PROJECT IS A MISSING CONNECTION BETWEEN TWO CORRECT
  COMPONENTS — not a broken component.** Three times now, every unit passed its own tests
  while the wire between two of them was absent or wrong:
  1. the privacy `mode:` not passed from `identify()` into the publisher (would have
     leaked disc labels while every test stayed green);
  2. the identify SCREEN building its publisher once from the disabled default and never
     handing it the MeedyaDB config it had just read — so it promised a contribution on
     screen and sent nothing (`ba922a9`);
  3. the stored submission-mode setting having zero readers, so a privacy control in
     Settings did nothing at all.
  In each case the tests asserted the PROMISE (a flag, a layer's own behaviour) rather
  than the DELIVERY. **Assert on the bytes that reach the outermost seam**, from the
  entry point a user actually touches. A test fixture that wires ready settings to a
  disabled collaborator reproduces the bug instead of catching it — check the fixture
  mirrors production wiring, not just production types.
- **Derive a promise and its fulfilment from ONE value.** The screen's "will contribute"
  and the run's actual publisher now both come from `meedyaDBReadiness?.config`, so they
  cannot disagree. Two independent reads of "is it on?" is how (2) happened.
- **Never put backticks in `git commit -m "…"`** — the shell executes them and eats
  words. Use `git commit -F <file>` with a quoted heredoc.
- **MakeMKV (#503) is APPROVED as an *optional, opt-in* backend** (owner,
  2026-09-17, accepting the legal implications) — no longer "deferred". Slice 1
  landed CI-green (8350640, run 314): `MakeMKVBackend` is a **pure** arg-builder +
  robot-mode parser only. It does NOT locate, run, enable, or bundle makemkvcon
  and changes NO policy. Slice 2 landed CI-green (fb8adc8, run 317): the
  off-by-default opt-in + terms gate — `MakeMKVAccess.swift` (`MakeMKVConsent`,
  `MakeMKVConsentStore`, `MakeMKVGate.readiness`) + a `MakeMKVSettingsTab` (opt-in
  toggle, terms field, path, honest status). Remaining: executor (3), rip-flow +
  CLI wiring (4), docs/licences (5).
- **Metadata lookup is largely dead:** MusicBrainz lookup executes (#205 slice),
  but the keyed providers (TMDB, TheTVDB, Discogs, FanArt.tv, OpenSubtitles,
  OMDb) only build request URLs, and `AutoTagger` has no callers. Metadata
  **writing** is real (#467). Tracking: **#205**.
- **DRM posture:** the raw imaging path deliberately detects and **refuses**
  copy-protected discs; it never decrypts (#492) — `DiscProtectionDetector.policy`.
  This refuse-by-default line stays for every path EXCEPT the owner-approved,
  off-by-default, consent-gated MakeMKV opt-in path (#503), which delegates
  unlocking to the user-installed MakeMKV. Slice 1 (the pure backend) touches none
  of this; a test pins that the refuse-gate still refuses.

## Third-party disc libraries (invoked as subprocesses, not linked)

libdvdread/libdvdnav (GPL2), libbluray (LGPL 2.1), libcdio/cdparanoia (GPL),
Tesseract OCR (Apache 2.0), libmediainfo (BSD-2). GPL tools are run as
subprocesses to keep the proprietary app code licence-clean.

## Environment facts (do not re-learn the hard way)

- A Swift toolchain (6.4 as of 2026-09-25) is present: `swift build --target
  ConverterEngine` works and is the pre-commit gate. `swift test` and SwiftLint
  cannot run locally — **CI is the test gate**.
- The whole-package `swift build` does NOT reach compilation on the owner's Mac.
  Xcode 27 is installed but not selected and its licence is not accepted, so the
  build stops at `actool`; the native build system fails on SwiftUI macros. The
  old "filter out `#Preview` errors" gate is obsolete. App-layer code is
  compile-checked by CI. Never use sudo, xcodebuild or xcode-select for the
  owner; that is their decision (asked 2026-09-25).
- CI runs on every push to `wip/**` (#496).
- **Cloud sessions push to the working branch too.** On 2026-09-23 the owner's local
  checkout was 59 commits behind `origin/wip/alpha-consolidation` (all the 17–21 Sept
  disc work was done in cloud sessions). **`git fetch` and fast-forward before
  reading or writing anything.**
- **Codex is installed on the owner's Mac** (`/opt/homebrew/bin/codex`); cloud
  sessions do not have it. Codex has a usage limit — when hit, it says when it will
  accept work again (on 2026-09-23 that was 24 Sept 00:09).
- **CI runs `swift test --parallel`** → never share a mutable global across test
  methods (UserDefaults suite name, temp path, top-level type name): a sibling
  test's setUp/teardown can wipe your state mid-run. Use a **unique UUID
  UserDefaults suite per test instance**. Reviewers trace tests in isolation and
  miss these races; only CI catches them (learned on #503 run 316→317).
- **`swift build` (library/app) does NOT compile the test targets** — a test-only
  compile error (e.g. matching an enum case against an `Optional` from `as?` without
  unwrapping) passes the build step and only fails at `swift test`. Reviews miss these;
  CI is the definitive compile gate (learned on #503 run 319→320). Unwrap `as?` with
  `guard/if let` before a `case` pattern match.
- **#446** VideoUpload real YouTube/Vimeo upload — needs the user to register OAuth apps + supply credentials.
- (others appended as they arise)

## 🛡️ 30-DAY GITHUB SECURITY TRIAL — follow-up (2026-12-14)
- Fixed 2 expression-injection patterns in `dev-build.yml` (dispatch inputs now passed via `env:`).
- CodeQL `timeout-minutes` 120 → 60 (5 weekly runs hung to the cap Nov–Dec; healthy runs 16–27 min).
- `.github/SECURITY.md` now points to GitHub's "Report a vulnerability" button (private reporting is on).
- Cannot read code-scanning / secret-scanning alerts from here (token lacks scope / proxy block): owner to paste alerts from the Security tab. Trial not visible via API on Go2My.Link / NetPLAYERapp (private; CodeQL has no PHP support). Those repos are read-only for me (W11) unless owner authorises push access.
- Cannot read code-scanning / secret-scanning alerts from here (token lacks scope / proxy block): owner to paste alerts from the Security tab. Trial not visible via API on Go2My.Link / NetPLAYERapp (private; CodeQL has no PHP support). Those repos are read-only for me (W11) unless owner authorises push access.

## ✅ W17 added — one PR per target branch for dependency updates (2026-12-14)
Repo rule in `.claude/standing_tasks.md`; `dependabot.yml` groups now `*-all` + `*-security` (patterns `*`). Auto-merge for Swift effectively off (grouped PRs may hold majors). **Owner/device-level:** paste this W17 text into Mac `~/.claude/CLAUDE.md` (cloud device file is lost on reset; I can't write it persistently).
