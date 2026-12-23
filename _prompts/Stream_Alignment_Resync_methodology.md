MEEDYACONVERTER — MULTI-SOURCE TIMELINE ALIGNMENT INTEGRATION
=============================================================

PROJECT
=======

Repository:
    MWBMPartners/MeedyaConverter

Canonical repository URL:
    https://github.com/MWBMPartners/MeedyaConverter

CURRENT AUTHORITATIVE WORKING BRANCH FOR THIS TASK:
    wip/alpha-consolidation


Required shared dependency:
    MWBMPartners/MeedyaSuite-core

Canonical Core repository URL:
    https://github.com/MWBMPartners/MeedyaSuite-core

Current Core working branch:
    feature/work-in-progress


=====================================================================
0. CRITICAL REPOSITORY / BRANCH REQUIREMENT
=====================================================================

IMPORTANT:

The GitHub default branch is currently:

    main

BUT `main` is significantly behind the project's current development state.

For this task, DO NOT use `main` as the basis for:

- architecture analysis
- implementation
- integration design
- code searches intended to determine current behaviour
- UI design assumptions
- backend assumptions
- new branches
- commits
- tests

The authoritative current MeedyaConverter development branch is:

    wip/alpha-consolidation


BEFORE doing substantive analysis or implementation:

1. Fetch/update repository references.

2. Confirm that this branch exists:

       wip/alpha-consolidation

3. Check out / use:

       wip/alpha-consolidation

4. Confirm current HEAD.

5. Perform architectural inspection against THIS branch.

6. Inspect repository-local development and branch instructions.

7. Treat functionality present on this branch as the current implementation,
   even when it does not yet exist on `main`.


DO NOT:

- silently work from `main`
- create this work from `main`
- reset the working branch to `main`
- rebase onto `main` merely because `main` is default
- merge `main` merely because it is default
- discard work already present on `wip/alpha-consolidation`

unless explicitly instructed.

If the branch cannot be found or checked out:

    STOP implementation and report the issue.

Do not fall back to `main`.


=====================================================================
1. CORE DEPENDENCY BRANCH REQUIREMENT
=====================================================================

The corresponding current MeedyaSuite-core work lives at:

Repository:
    https://github.com/MWBMPartners/MeedyaSuite-core

Working branch:
    feature/work-in-progress


Do NOT inspect only MeedyaSuite-core `main` and conclude that required APIs do
not exist.

When checking Core readiness:

1. fetch current Core references

2. inspect:
       feature/work-in-progress

3. locate the Core integration handoff

4. verify the exact compatible commit/tag/version

5. ensure that revision corresponds to the intended Core working/release
   lineage


=====================================================================
2. HARD PREREQUISITE — CORE READINESS
=====================================================================

Do NOT assume Core is ready simply because this prompt says it should be.

Before dependent implementation, confirm that the Core Integration Readiness
Gate has passed.

Required exact dependency identification:

    Core branch/source lineage:
        feature/work-in-progress

    Core version/tag/commit:
        <exact identifier>


Do NOT depend on:

    "latest Core"


=====================================================================
3. REQUIRED CORE CAPABILITIES
=====================================================================

Verify Core provides a stable contract for:


DOMAIN MODEL
------------

- rational/timebase representation
- timestamps/timelines
- AlignmentAnchor or equivalent
- AlignmentMapping or equivalent
- piecewise AlignmentSegment or equivalent
- offset
- rational scale
- confidence/residual information


MATHEMATICS
-----------

- identity
- offset
- affine:
      Tref = O + S×Tsource
- inverse mapping
- exact rational scale
- transform composition or equivalent


ANALYSIS CONTRACT
-----------------

- content anchors/evidence
- offset derivation
- drift derivation
- FPS/timebase hypotheses
- residual results
- confidence


KNOWN RATE SUPPORT
------------------

At minimum:

    24 -> 24000/1001
        1001/1000

    24000/1001 -> 24
        1000/1001


VFR SAFETY
----------

Nominal/min/max frame rate does not automatically become global scale.


PIECEWISE SUPPORT
-----------------

Multiple mapping segments can be represented.


SERIALISATION
-------------

A stable persistence/versioning contract exists.


=====================================================================
4. IF CORE IS NOT READY
=====================================================================

If the Core gate has not passed:

DO NOT:

- create a duplicate standalone timeline engine
- invent a future Core API
- duplicate AlignmentMapping
- duplicate rational time types
- duplicate drift fitters
- duplicate piecewise semantics


Instead:

1. document what Core is missing

2. limit work to safe planning/auditing

3. preserve existing Converter functionality

4. wait for Core readiness


=====================================================================
5. OPTIONAL PRE-GATE WORK
=====================================================================

Before Core is ready, it is acceptable to:

- inspect current Converter architecture on `wip/alpha-consolidation`
- document existing sync/offset behaviour
- inventory FFmpeg/MKVToolNix integrations
- identify persistence/UI integration points
- identify likely backend-capability changes
- identify tests
- plan legacy-data migration

Do not code against a guessed Core API.


=====================================================================
6. FEATURE GOAL
=====================================================================

Integrate the shared Core alignment engine and implement Converter-specific
support for:

- automatic content-derived offset
- linear drift
- FPS/timebase drift
- exact rational rate mapping
- VFR
- piecewise edit differences
- source-level corrections
- track-level overrides
- audio/video/subtitle/chapter retiming
- MKV
- MP4
- MOV
- WebM
- future containers


=====================================================================
7. PRESERVE EXISTING CONVERTER SYNC WORK
=====================================================================

DO NOT replace or regress existing:

- automatic offset detection
- stream-content analysis
- audio correlation
- frame/video matching
- subtitle matching
- anchor logic
- manual sync adjustments
- confidence/fallback rules


FPS/timebase analysis is an enhancement.

Existing content analysis should continue to determine:

    "Where do these sources correspond?"


Core analysis then helps determine:

    "How does that relationship change across time?"


=====================================================================
8. ARCHITECTURAL RESPONSIBILITY
=====================================================================

MeedyaSuite-core:

    WHAT is the timeline relationship?


MeedyaConverter:

    HOW should that relationship be realised for selected tracks/codecs and
    the chosen output format?


Architecture:

                           MeedyaSuite-core
                                  |
                           AlignmentMapping
                                  |
                         Tref = F(Tsource)
                                  |
                                  v
                           MeedyaConverter
                                  |
               +------------------+------------------+
               |                  |                  |
              MKV              MP4/MOV             WebM
               |                  |                  |
               v                  v                  v
           backend            backend            backend
                                  |
                                  v
                         output validation


=====================================================================
9. CANONICAL REFERENCE
=====================================================================

The retained primary video should normally define the canonical timeline.

Example:

    Source 1 video
    24000/1001 CFR

        ↓

    CANONICAL REFERENCE


Secondary-source tracks should normally be mapped to it.

Do not unnecessarily retime the chosen video master.


=====================================================================
10. OFFSET AND DRIFT ARE SEPARATE
=====================================================================

Expose separately:

OFFSET:
    -382 ms


SCALE:
    1001/1000


Final mapping:

    T_reference =
        -0.382 sec
        +
        (1001/1000 × T_source)


Never assume known FPS conversion means zero offset.


=====================================================================
11. CONTENT-BASED OFFSET REMAINS
=====================================================================

Continue using existing automatic content-based matching where reliable.

Examples:

AUDIO:
    waveform/fingerprint/correlation

VIDEO:
    frame/perceptual/scene matching

SUBTITLES:
    cue/dialogue matching


FPS metadata must not replace initial content correspondence.


=====================================================================
12. CONSUME CORE ALIGNMENT
=====================================================================

Pass to Core where appropriate:

- source timing metadata
- reference timing metadata
- detected anchors
- anchor confidence
- manual anchors
- source/track identity


Consume:

- AlignmentMapping
- mapping type
- offset
- exact rational scale
- confidence
- residuals
- anchors
- segments
- detected relationship
- warnings


Do not reverse-engineer a competing implementation locally.


=====================================================================
13. COMMON 24 / 23.976 CASE
=====================================================================

Reference:

    24000/1001


Secondary:

    24/1


Validated scale:

    1001/1000


If content analysis finds:

    offset ≈ -382 ms


then:

    T_reference =
        -0.382
        +
        (1001/1000 × T_source)


Retain exact rational representation as long as practical.


=====================================================================
14. VFR
=====================================================================

Never use VFR minimum/maximum FPS as global stretch factors.

Use Core's mapping based on actual timestamps/content evidence.


=====================================================================
15. SOURCE-LEVEL MAPPINGS
=====================================================================

One source relationship can apply to multiple tracks.

Example:

SOURCE 2 -> SOURCE 1

    offset:
        -382 ms

    scale:
        1001/1000


Default inheritance may include:

- audio
- subtitles
- chapters
- other timed tracks


=====================================================================
16. TRACK-LEVEL OVERRIDES
=====================================================================

Individual tracks may need additional correction.

Example:

Source mapping:

    -382 ms
    1001/1000


French audio:

    +80 ms encoder delay


Keep source and track adjustments conceptually separate.

Use Core transform composition where available.


=====================================================================
17. MAPPING TYPES
=====================================================================

Support consuming:

- identity
- offset
- affine
- piecewise
- future timestamp-map


Do not build the feature solely around 24/23.976.


=====================================================================
18. AUDIO — OFFSET
=====================================================================

For pure fixed offset:

prefer bitstream-preserving timing changes where technically safe.

Avoid unnecessary re-encoding.


=====================================================================
19. AUDIO — TIMESTAMPS VS ACTUAL TIME STRETCH
=====================================================================

Do NOT assume these are equivalent:

A.
presentation timestamp retiming

B.
changing decoded audio sample duration / tempo


Select based on:

- codec
- container
- player compatibility
- packet semantics
- required mapping
- preservation needs


=====================================================================
20. AUDIO — PITCH-PRESERVING TEMPO
=====================================================================

When actual audio duration must change:

    decode
        ↓
    pitch-preserving time stretch
        ↓
    encode


This should usually be the semantic default.


=====================================================================
21. AUDIO — VARISPEED
=====================================================================

Optionally allow:

    speed + pitch change


Do not make this default.

Explain consequences clearly.


=====================================================================
22. TIMELINE SCALE != PITCH
=====================================================================

A scale:

    1001/1000


does not inherently mean audio pitch should also change.

Pitch behaviour is a separate processing choice.


=====================================================================
23. ADVANCED AUDIO SAFETY
=====================================================================

Be cautious with:

- TrueHD
- Atmos
- E-AC-3 JOC
- DTS-HD MA
- DTS:X
- other lossless/object audio


Before re-encoding:

1. identify advanced features
2. determine preservation options
3. warn about feature loss
4. never silently remove Atmos/DTS:X
5. provide alternatives where appropriate


=====================================================================
24. VIDEO
=====================================================================

Distinguish:

- PTS retiming
- FPS metadata changes
- programme-speed changes
- cadence conversion
- frame drop/duplication
- interpolation
- transcoding


Changing a frame-rate metadata field is not automatically correct alignment.


=====================================================================
25. SUBTITLES
=====================================================================

Transform:

- cue start
- cue end


Support as appropriate:

- SRT
- ASS/SSA
- WebVTT
- TTML
- PGS
- VobSub


Avoid unnecessary conversion.

Preserve:

- BCP 47 language
- native/autonym track names
- forced/default state
- SDH/CC/accessibility metadata
- styling where supported


=====================================================================
26. CHAPTERS / TIMED METADATA
=====================================================================

Apply mapping to:

- chapters
- markers
- cue points
- other timed metadata


Untimed metadata remains unaffected.


=====================================================================
27. PIECEWISE MAPPING
=====================================================================

If Core returns multiple segments:

DO NOT flatten to one global stretch.


Example:

Segment 1:
    scale 1001/1000

Edit discontinuity:
    +2.4 sec

Segment 2:
    same scale
    different offset


If backend cannot directly represent this:

- build explicit safe processing plan
- split/process/rejoin where appropriate
- transcode only where necessary
- expose consequences


=====================================================================
28. CONTAINER-AGNOSTIC FEATURE
=====================================================================

The user-facing concept is:

    Source Alignment / Timeline Alignment


NOT:

    MKV Stretch


Support:

- MKV
- MP4
- MOV
- WebM
- future formats


=====================================================================
29. BACKEND CAPABILITY MODEL
=====================================================================

Use/extend a timing capability abstraction.

Conceptually:

BackendTimingCapabilities
{
    supportsOffsetWithoutReencode
    supportsRationalTimestampScaling
    supportsVFR
    supportsNegativeTimestamps
    supportsEditLists
    supportsSubtitleRetiming
    supportsChapterRetiming
    supportsStreamCopy
    supportsAudioTempoProcessing
    supportsAdvancedAudioPassthrough
    timestampPrecision
}


Do not scatter format checks through UI code.


=====================================================================
30. MKV / MATROSKA
=====================================================================

MKVToolNix may be used where appropriate.

Its delay/stretch mechanisms are execution tools.

Do NOT make MKVToolNix terminology the application's underlying model.


=====================================================================
31. MP4 / MOV / OTHER CONTAINERS
=====================================================================

Use appropriate implementation mechanisms such as:

- FFmpeg/libav*
- timestamps
- edit lists
- direct subtitle/chapter retiming
- transcoding when necessary


Do not assume Matroska behaviour carries over unchanged.


=====================================================================
32. UI
=====================================================================

Example:

REFERENCE
---------

Disc Source

Video:
    24000/1001 CFR


SECONDARY SOURCE
----------------

Web Source

Video:
    24/1


INITIAL ALIGNMENT
-----------------

Content-derived offset:

    -382 ms


TIMELINE DRIFT
--------------

Measured:

    1.00099996


Recognised exact relationship:

    1001/1000


Likely explanation:

    24 -> 24000/1001


Confidence:

    Very high


FINAL MAPPING
-------------

    T_reference =
        -0.382 sec +
        (1001/1000 × T_source)


=====================================================================
33. SHOW OFFSET AND DRIFT SEPARATELY
=====================================================================

Avoid a single opaque:

    Sync Correction


Expose:

- initial offset
- timeline scale
- mapping classification
- edit segments
- track override


=====================================================================
34. ANCHOR REVIEW
=====================================================================

Where practical show:

Anchor | Source | Reference | Residual | Method | Confidence


Allow:

- enable/disable
- manual adjustment
- adding anchors
- locking
- jumping to position


=====================================================================
35. DRIFT GRAPH
=====================================================================

Strongly consider:

X:
    programme time

Y:
    source-reference timing difference


Patterns:

flat:
    offset

straight slope:
    linear drift

1001/1000-like:
    likely 24/23.976 relationship

step:
    edit difference

multiple regions:
    piecewise

irregular:
    VFR/complex timing


=====================================================================
36. AUTOMATIC WORKFLOW
=====================================================================

1. Add sources.

2. Select canonical video.

3. Select desired tracks.

4. Run alignment analysis.

5. Existing Converter content analysis finds initial correspondence.

6. Core evaluates:
   - offset
   - drift
   - FPS/timebase relationship
   - rational hypotheses
   - residuals
   - confidence
   - discontinuities
   - segments

7. Converter displays result.

8. User reviews/overrides.

9. Converter creates execution plan.

10. Process.

11. Validate.


=====================================================================
37. PROJECT/JOB PERSISTENCE
=====================================================================

Persist:

- MeedyaConverter source branch/version where appropriate
- exact Core revision
- Core schema/analysis version
- AlignmentMapping
- anchors
- offset
- rational scale
- segments
- residuals
- confidence
- user overrides
- execution strategy


=====================================================================
38. CORE DEPENDENCY PROVENANCE
=====================================================================

Store enough information to reproduce analysis.

Example:

    coreRepository:
        https://github.com/MWBMPartners/MeedyaSuite-core

    coreSourceBranch:
        feature/work-in-progress

    coreVersion:
        ...

or:

    coreCommit:
        <exact SHA>


Do not silently reinterpret old jobs using materially different future logic.


=====================================================================
39. LEGACY PROJECT MIGRATION
=====================================================================

Existing simple delay values should map naturally to:

    S = 1

    O = existing delay


Do not make older projects unusable.


=====================================================================
40. USER OVERRIDES
=====================================================================

Allow:

- reference selection
- manual offset
- exact rational scale
- decimal scale
- manual anchors
- anchor disabling
- source inheritance override
- per-track correction
- segment creation/editing
- audio-processing method
- automatic/manual mode


=====================================================================
41. PRE-CONVERSION REPORT
=====================================================================

Where useful show:

- reference source
- secondary source
- content-derived offset
- scale
- exact rational relationship
- confidence
- residual statistics
- segments
- predicted uncorrected drift
- stream-copy availability
- re-encoding requirement
- pitch behaviour
- advanced metadata risks


=====================================================================
42. POST-CONVERSION VALIDATION
=====================================================================

Do not rely only on backend exit status.

Where practical verify:

- final timestamps
- track duration
- anchor alignment
- subtitle timing
- chapter timing
- unexpected gaps
- overlaps
- codec preservation
- language metadata
- advanced-audio preservation


=====================================================================
43. TEST MATRIX
=====================================================================

At minimum:

1. existing offset-only behaviour
2. 24 -> 24000/1001
3. 24 -> 24000/1001 + offset
4. reverse conversion
5. same FPS + measured drift
6. VFR where rational conversion is valid
7. VFR where rational conversion is invalid
8. generic affine mapping
9. track-specific delay
10. piecewise edit difference
11. text subtitles
12. bitmap subtitles
13. chapters
14. long-duration precision
15. MKV
16. MP4
17. MOV
18. WebM where supported
19. TrueHD/Atmos safety
20. DTS:X safety
21. negative timestamps
22. legacy migration
23. no-alignment regression
24. older/unsupported Core behaviour


=====================================================================
44. FALLBACK / OLDER CORE
=====================================================================

If required Core capability is unavailable:

- fail gracefully
- explain the missing capability
- preserve safe existing Converter functionality
- do NOT create a hidden duplicate Core alignment engine


=====================================================================
45. IMPLEMENTATION SEQUENCE
=====================================================================

BEFORE ANYTHING:

1. checkout/update:
       wip/alpha-consolidation

2. verify Converter HEAD

3. inspect CURRENT code on that branch

4. inspect Core:
       feature/work-in-progress

5. locate Core readiness handoff

6. record exact Core commit/tag/version


ONLY AFTER CORE GATE PASSES:

7. map existing Converter content analysis into Core inputs

8. consume Core AlignmentMapping

9. implement persistence/provenance

10. implement backend capability planning

11. implement offset execution

12. implement affine/rational execution

13. implement piecewise execution

14. implement audio processing strategies

15. implement subtitle/chapter handling

16. implement UI/review

17. implement validation

18. add tests


=====================================================================
46. BRANCH SAFETY DURING IMPLEMENTATION
=====================================================================

Throughout this task:

Authoritative MeedyaConverter branch:

    wip/alpha-consolidation


Authoritative current Core development branch:

    feature/work-in-progress


Do NOT substitute:

    main


merely because GitHub reports it as the default branch.

Before committing or creating PRs:

- verify current branch
- verify base branch
- follow repository-local branch/PR conventions
- ensure work does not accidentally target stale `main`
- do not merge/rebase from `main` without explicit justification/instruction


If project workflow requires creating a new child working branch, base it from:

    wip/alpha-consolidation

not stale `main`, unless repository instructions explicitly establish another
current integration branch.


=====================================================================
47. FINAL ARCHITECTURAL RULE
=====================================================================

MeedyaConverter must not own duplicate timeline intelligence.

MeedyaSuite-core:

    WHAT is the timing relationship?


MeedyaConverter:

    HOW do we safely realise it?


=====================================================================
48. ABSOLUTE REQUIREMENT
=====================================================================

FPS conversion is an enhancement to existing stream/content analysis.

It must NOT replace:

- automatic content-based offset detection
- audio/video/subtitle matching
- existing synchronization rules


The desired solution is:

    CONTENT-BASED OFFSET ANALYSIS
        +
    FPS/TIMEBASE HYPOTHESES
        +
    MULTI-ANCHOR DRIFT MEASUREMENT
        +
    EXACT RATIONAL MATHEMATICS
        +
    RESIDUAL VALIDATION
        +
    PIECEWISE EDIT HANDLING
        +
    SAFE CONTAINER/CODEC-SPECIFIC EXECUTION


All MeedyaConverter work for this task must be based on:

    wip/alpha-consolidation

and dependent Core inspection must use:

    feature/work-in-progress

NOT their currently lagging `main` branches.