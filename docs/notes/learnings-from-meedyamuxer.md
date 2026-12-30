# Learnings from MeedyaMuxer for MeedyaConverter

Written 26 December 2026, updated 30 December 2026. MeedyaMuxer (our proof-of-concept app, public since late December 2026) is where new MeedyaSuite ideas are tried first, and what it learns is passed on (its decision D-306). "D-" numbers below are MeedyaMuxer decision numbers. Full list: https://github.com/MeedyaSuite/MeedyaMuxer/blob/wip/docs/notes/learnings-for-the-meedyasuite.md

**Not verified.** Everything below passes MeedyaMuxer's automated tests, mostly on made-up files. Nobody has yet tried the new screens by hand, HDR10+ or Dolby Vision on real films, the media-server apps (Plex, Jellyfin, Synology) with its output, or a real disc saved end to end. Treat it as a strong starting point, not proof.

## What to reuse
- **The loss list:** list every detail a new file cannot hold, with its value and effect, and have the person agree to exactly that list (D-102, D-113).
- **Fingerprint check for copied tracks:** after a copy without re-encoding, compare a SHA-256 checksum of every packet with the original (D-044, D-093).
- **Option order** (D-518) and one window that asks all of a join's questions together (D-522).
- **Library file names:** see "File names and picture safety" below (D-616).
- **Original subtitle files beside the video:** `<video name>.<language>.<ending>`, such as `Film.en.sup`; a second of one language is `Film.en.2.sup` (D-554 to D-557).
- **HDR:** MeedyaMuxer adds Dolby Vision 8.1 from HDR10+ or HDR10 without touching the picture, and Dolby Vision 8.4 from HLG (D-361 to D-363, D-549, D-552).

## What passes to MeedyaConverter
HLG to Dolby Vision 8.1 and Dolby Vision profile 5 need a new picture, so they belong here (D-550, D-551). The engine already has HLG-to-Dolby-Vision code: compare the two before adding more. Profile 5 also needs libplacebo in FFmpeg.

## Watch
MeedyaConverter has its own disc, HDR and lookup code. Choose one version of each rather than keeping two, and build shared parts once in MeedyaSuite-core (D-307). These lessons fit the preservation plan in #551. Hidden lead-in frames (#560): MP4 and MOV chapters must begin at 0, and a late first chapter moves to 0 (D-090, D-558).

## New since 26 December 2026

From internal test builds; not tried on real players yet.

- **An index at the front of an MP4 is not enough.** Subtitles, captions and chapters stored in one block at the end make a player jump there for nearly every line. Store every track in playing order (on a simulated 100 Mbit/s link, a 100-second clip went from 168 requests and 5.5 s to 1 request and 1.7 s) (D-594, MeedyaMuxer issue 747).
- **Offer a repair for existing files:** check many, say which need it, rewrite only the layout, compare every packet, then swap (D-596, D-600, MeedyaMuxer issue 749).
- **Re-ordering traps:** take a sound sample's size from the sound description; do not drop large blocks of data nothing points to; treat uncompressed sound in chunks; leave trimmed uncompressed sound in its old order and say so (D-597, D-601, D-602, D-604, D-605, D-608).
- **Apple's AAC encoder can leave speakers silent and still report success** (quad, 4.0, 6.0, hexagonal, 6.1, octagonal). Use FFmpeg's own encoder there, and choose after any mix-down (D-593, D-595, D-599, MeedyaMuxer issue 748).
- **Test each speaker, not only the result code:** encode a tone in each channel, decode it and measure it.
- **Large uncompressed sound can be stored as ALAC (MP4, MOV) or FLAC (MKV)** with the same samples; keep it uncompressed when the speaker label would be wrong, a trim is stored in the file, or floating-point sound goes over full scale (D-603, D-611 to D-613).
- **MKV cannot say where the speakers of uncompressed sound are.** Carry the stated layout beside the file and put it back after every temporary copy (D-582 to D-592).
- **Never offer a choice that always fails;** test every offered choice against the real job (D-587, D-588).
- **Trimmed sound may still be in an MP4 or MOV file,** only hidden. Tell the person before they share it (D-614, MeedyaMuxer issue 756).
- **Find every reason a job would be refused at the start, in one list,** using the job's own code (D-566).
- **Test the contract between the app and its worker program** by feeding the worker's real lines to the app's reader (D-570).
- **A log people can use:** version and settings at the top, each line once, the result at the end, the failure reason also in the status line (D-560, D-561, D-575).
- **When clips are matched, carry the dialogue level of the longest one** (D-567).
- **A repository that becomes public needs its protections checked:** private vulnerability reporting, secret scanning, push protection and branch rules may not switch themselves on.
- **A local code scan can pass having read almost nothing.** Count the files. CodeQL's Swift reader is Intel-only on macOS 27.

## File names and picture safety (30 December 2026)

Newer than our latest internal build; not tried on real players.

- **Sidecar names follow each player's documents (D-616).** Films `<name>-poster.jpg`, episodes `<name>-thumb.jpg` (Kodi, Jellyfin, Emby), and the same picture as `<name>.jpg` (Plex, Infuse); `<name>-fanart`, `<name>-clearlogo`, `<name>.nfo`. This replaces the plain names we passed on before. Emby documents backgrounds only under plain names. Researched, not yet tried in the players.
- **Without a fresh lookup, never replace, rename or bin an existing picture; only add missing ones** (D-621).
- **Sing-along files are saved as `<name>.<language>[.N].singalong.` then `ass`, `vtt`, `ttml` or `json`, with notes as `…singalong-notes.md`,** because Kodi and Infuse read a `.txt` as a subtitle (D-617).

## Ways of working that paid off
- One file per decision, searched before asking the owner anything (D-215).
- A strong model plans and reviews; a cheaper model builds.
- Hand over internal test builds first and run the long full checks afterwards (never for a published build).
- Compile with the real build options; a plain type check misses some errors.
- Build numbers only go up and never reset for a new version (D-225); update checkers depend on it.
- One order for every option: the choice for this file, then app Settings, then the built-in default (D-518). A privacy permission is the exception: Settings is a limit one file cannot override (D-548).
- Publish in one safe step: keep old files aside until everything has worked, then move them to the Trash last (D-395, D-399).
- Replace a file only when it is provably ours: a manifest naming this video, or a folder with no manifest and no other video. A similar file name proves nothing. If in doubt keep both and say so (D-555, D-556).
- Refuse early: find name clashes and lack of space before the long copy starts (D-142).
- One grouped pull request for dependency updates per target (D-406).
- Tag blocked work `blocked: no decoder or encoder` or `blocked: licence or patent` (D-308).

## Mistakes to avoid
- Checking a large MP4 searched the whole index again for every chunk; an 11 GB file took over 90 minutes. Walk the index once and keep a speed test with a file that has very many chunks.
- Never take "finished without error" as proof. FFmpeg once reported success for Eclipsa Audio with the sound in the wrong order, and kept a lone late chapter's own length. Read the file back and compare with the plan (D-558).
- A file rule that works with one title in a folder can destroy files when several titles share it. Test every file rule both ways (D-376, D-553, D-555).
- A subtitle file was trashed because a later run did not make it, and it was the only copy. Trash a file only after its replacement is published (D-556).
- Re-runs added another numbered copy of the same subtitle, and a hidden working folder was counted as another title. Compare contents before numbering; skip hidden folders (D-557).
- A new module left out of the app's copy list stopped the worker starting. Test by loading the program from a folder made only from that list.
- Running Python inside a signed app left a cache folder and broke the signature. Use `python3 -B` there and check the signature last.
- Helpers compiled on first use fail on a Mac without developer tools. Build and sign every helper into the app.
- Remembering every option froze old Settings values into new batches. Remember only what the person changed.
- Test builds quietly took an old FFmpeg by default. Print which tool was used and fail if it lacks a needed part.
