#!/usr/bin/env bash
# ============================================================================
# MeedyaConverter — swift-dependency-snapshot.sh
# Copyright © 2026 MWBM Partners Ltd. All rights reserved.
#
# Turns one or more resolved Swift package lists (`Package.resolved`) into a
# GitHub "dependency snapshot", ready to POST to
#   /repos/{owner}/{repo}/dependency-graph/snapshots
#
# WHY THIS EXISTS
# ---------------
# GitHub's dependency graph — and therefore Dependabot SECURITY ALERTS and the
# Dependency Review check — only knows about packages it can see. For Swift it
# reads a committed `Package.resolved`, and this repo git-ignores that file.
# Even if it were committed, one file cannot describe this project: Package.swift
# chooses its packages by build flavour (DIRECT=1 adds Sparkle, APP_STORE=1 adds
# ffmpeg-kit), and a resolved file holds only the flavour it was made with.
# So the workflow resolves each flavour and this script merges them into one
# snapshot with one manifest per flavour.
#
# USAGE
#   SHA=<commit> REF=<refs/heads/x> RUN_ID=<n> \
#     scripts/swift-dependency-snapshot.sh Package.swift \
#       "Swift (Direct build)=resolved-direct.json" \
#       "Swift (App Store build)=resolved-appstore.json"
#
# Arguments: the manifest file, then one or more "label=resolved-file" pairs.
# Prints the snapshot JSON on stdout. Exits non-zero on bad input.
#
# Only pins that carry a release VERSION are reported. A pin that tracks a
# branch (e.g. MeedyaSuite-core on `main`) has no version, so there is nothing
# an advisory could be matched against.
# ============================================================================
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "usage: SHA=… REF=… RUN_ID=… $0 <Package.swift> <label=resolved-file>..." >&2
  exit 2
fi
: "${SHA:?SHA is required}"
: "${REF:?REF is required}"
: "${RUN_ID:?RUN_ID is required}"

MANIFEST_FILE="$1"; shift
[ -f "$MANIFEST_FILE" ] || { echo "error: manifest '$MANIFEST_FILE' not found" >&2; exit 2; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

i=0
for pair in "$@"; do
  label="${pair%%=*}"
  file="${pair#*=}"
  [ -n "$label" ] && [ "$label" != "$pair" ] || { echo "error: '$pair' is not label=file" >&2; exit 2; }
  [ -f "$file" ] || { echo "error: resolved file '$file' not found" >&2; exit 2; }

  # Package.resolved comes in three layouts: v1 nests under `.object.pins` and
  # uses `repositoryURL`; v2 and v3 use top-level `.pins` and `location`.
  jq -n \
    --arg label "$label" \
    --rawfile manifest "$MANIFEST_FILE" \
    --slurpfile resolved "$file" '
    def normalise($u):
      $u | sub("^[a-zA-Z+]+://"; "") | sub("^git@"; "") | sub(":"; "/")
         | sub("\\.git$"; "") | sub("/+$"; "");
    ($resolved[0] | (.pins // .object.pins // [])) as $pins
    | ($manifest | ascii_downcase) as $m
    | {
        ($label): {
          name: $label,
          file: { source_location: "Package.swift" },
          resolved: (
            [ $pins[]
              | (normalise(.location // .repositoryURL // "")) as $path
              | (.state.version // empty) as $ver
              | select($path != "")
              | {
                  key: ("pkg:swift/" + $path + "@" + $ver),
                  value: {
                    package_url: ("pkg:swift/" + $path + "@" + $ver),
                    relationship: (if ($m | contains($path | ascii_downcase)) then "direct" else "indirect" end),
                    scope: "runtime"
                  }
                }
            ] | from_entries
          )
        }
      }' > "$TMP/manifest-$i.json"
  i=$((i + 1))
done

jq -n \
  --arg sha "$SHA" \
  --arg ref "$REF" \
  --arg run_id "$RUN_ID" \
  --arg scanned "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --slurpfile parts <(jq -s 'add' "$TMP"/manifest-*.json) '
  {
    version: 0,
    sha: $sha,
    ref: $ref,
    job: { correlator: "swift-dependency-submission", id: $run_id },
    detector: {
      name: "MeedyaConverter swift-dependency-snapshot",
      version: "1.0.0",
      url: "https://github.com/MWBMPartners/MeedyaConverter"
    },
    scanned: $scanned,
    manifests: $parts[0]
  }'
