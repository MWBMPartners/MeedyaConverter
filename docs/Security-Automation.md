# Security and dependency automation

What automatically checks MeedyaConverter's code and dependencies, which branches it
covers, and the handful of **manual steps** that only the repository owner can do in
GitHub's settings.

> **Plain-English summary.** Three kinds of checking run on their own: *dependency
> updates* (Dependabot keeps our libraries and CI tools current), *code scanning*
> (CodeQL reads the code for security bugs) and *secret scanning* (GitHub blocks
> passwords and keys from being committed). All of it covers `alpha`, `beta` and
> `main`, and will cover `release-candidate` the moment that branch exists.

---

## 1. What is automated

| What | File | Branches | When |
| --- | --- | --- | --- |
| Dependency **version** updates (GitHub Actions + Swift packages), grouped, 7-day cooldown | `.github/dependabot.yml` | alpha, beta, main (release-candidate: template ready) | weekly, Mondays |
| Dependency **security** updates | GitHub (setting already on) | opens on `main` only | as vulnerabilities are published |
| Copy security fixes from `main` to the other branches | `dependabot-security-backport.yml` | alpha, beta, release-candidate | on every push to `main`; acts only when the merged PR is labelled `security` (or `backport`) |
| Every GitHub Action pinned to an exact commit, kept current by Dependabot | all workflows | — | permanent (see below) |
| Auto-merge of safe Swift updates once every check is green | `dependabot-auto-merge.yml` | alpha, beta, release-candidate, main | after CI finishes on a Dependabot PR |
| Code scanning of the app and CLI (Swift) | `codeql.yml` | pushes and PRs on main, beta, alpha, release-candidate; **weekly scan of every one that exists** | push, PR, weekly |
| Code scanning of the CI workflows themselves (`actions` language) | `codeql.yml` | same | same |
| Block PRs that add vulnerable or wrongly licensed dependencies | `dependency-review.yml` | PRs to main, beta, alpha, release-candidate | every PR |
| Tell GitHub which Swift packages we use (so alerts can fire) | `swift-dependency-submission.yml` | main, beta, alpha, release-candidate | on `Package.swift` changes + weekly |
| Supply-chain health score (OpenSSF Scorecard) | `scorecard.yml` | repository-wide (runs from main) | weekly + on branch-rule changes |
| Reject loosely pinned actions | `security-check.yml` | main, beta, alpha, release-candidate | push, PR |
| Check the workflow files themselves | `lint.yml` (actionlint) | every branch | whenever a workflow changes |
| Secret scanning + push protection | GitHub (settings already on) | all branches | every push |

**Nothing above takes effect until these files reach `main`.** GitHub reads
Dependabot's config, scheduled workflows, `workflow_run` and `pull_request_target`
workflows from the *default branch* only. They travel `wip/alpha-consolidation` →
`alpha` → `beta` → `main` with the rest of the work.

### Pinned actions

Every `uses:` line in every workflow names an exact **commit** (a 40-character code),
with the version it stands for in a comment, e.g.
`actions/checkout@3d3c42e5… # v7.0.1`. A version *tag* can be quietly moved to different
code by whoever controls the action; a commit cannot. Dependabot understands this form
and proposes new commits (and updates the comment) as ordinary PRs. This is the same
practice NetPLAYERapp and Go2My.Link use, and it closes the residual item in
`SECURITY.md` F-010.

One reference was worse than a tag: `actions/dependency-review-action@v5` named a
*branch*, which moves with every commit to it. It is now pinned to the exact `v5.0.1`.

### How Dependabot is arranged (same idea as MeedyaDL and iHymns)

* **Version updates** are repeated once per branch (as in MeedyaDL), so each branch gets
  its own weekly PR instead of waiting for a promotion. Minor and patch updates are
  *grouped* into one PR; **major updates arrive as separate PRs** and are never
  auto-merged.
* **Security updates** can only open on `main` (a GitHub limitation that iHymns,
  MeedyaDL and Go2My.Link all document). The backport workflow copies each merged fix
  onto the other branches. It follows Go2My.Link's version, which starts from a *push to
  `main`* rather than `pull_request_target`: GitHub can block that trigger by policy
  (the run then fails before any job starts), and a PR merged by Dependabot's automation
  gets a read-only token on that event, so the copy could not be pushed.
* **Auto-merge is deliberately narrower than MeedyaDL's.** It merges only Swift package
  updates that are grouped minor/patch (or a single update within the same stable
  major), and only after *every* check is green. It never merges major bumps, `0.x`
  versions or GitHub Actions bumps, because a compromised action runs with the signing
  and notarisation secrets, so a person looks at every one.
  **A decision for you:** `SECURITY.md` F-010 asks only that bumps arrive as
  *reviewable PRs* instead of silent re-tags. Auto-merging Swift minor/patch updates
  means nobody reads those diffs (they still wait a week and need every check green).
  If you would rather read them all, skip Step 3 (no `RELEASE_PAT` = no auto-merge).

---

## 2. Manual steps for the repository owner

Do these in order. Everything here is something this project's automation **cannot** do
for you (repository settings are read-only to it). Menu names occasionally change;
the idea of each step stays the same.

### Step 1 — Turn on private vulnerability reporting  *(2 minutes)*

Lets researchers report a vulnerability privately to you inside GitHub, instead of by
e-mail, and gives you a private place to fix it. It is currently **off**.

1. Open the repository on GitHub → **Settings**.
2. In the left menu, under **Security**, click **Advanced Security** (older name:
   *Code security and analysis*).
3. Find **Private vulnerability reporting** → click **Enable**.
4. Afterwards, tell me and I will add "or use GitHub's *Report a vulnerability* button"
   to `.github/SECURITY.md`.

### Step 2 — Let Actions open pull requests  *(1 minute)*

The security-backport workflow opens PRs. GitHub blocks that by default.

1. **Settings → Actions → General**.
2. Scroll to **Workflow permissions**.
3. Keep **Read repository contents and packages permissions** selected.
4. Tick **Allow GitHub Actions to create and approve pull requests** → **Save**.

### Step 3 — Create the `RELEASE_PAT` secret  *(10 minutes — optional but recommended)*

Needed for two things: Dependabot auto-merge, and CI running on backport PRs. Without
it, **everything else still works**: updates still arrive as PRs and you merge them by
hand.

Why a token is needed at all: a merge made by the built-in token does not start any
other workflow, so the pre-release builds and the security backport would silently not
run. A merge made with a personal token behaves like you pressing the button.

1. GitHub → your profile picture → **Settings → Developer settings → Personal access
   tokens → Fine-grained tokens → Generate new token**.
2. **Name:** `MeedyaConverter RELEASE_PAT`. **Expiration:** 90 days to 1 year (put the
   expiry date in your calendar — an expired token makes auto-merge stop quietly).
3. **Resource owner:** `MWBMPartners`. **Repository access → Only select repositories**
   → `MeedyaConverter`.
4. **Permissions → Repository permissions:**
   **Contents: Read and write**, **Pull requests: Read and write**,
   **Issues: Read and write**. (Metadata: Read-only is added for you.)
5. **Generate token** and copy it now — GitHub shows it only once. If the organisation
   requires approval, an owner approves it under the organisation's *Settings →
   Personal access tokens*.
6. In the repository: **Settings → Secrets and variables → Actions → New repository
   secret**. Name: `RELEASE_PAT`. Paste the token. **Add secret**.

> To switch auto-merge off at any time: delete the `RELEASE_PAT` secret (the workflow
> then only prints a warning) or delete `dependabot-auto-merge.yml`.

### Step 4 — Protect `alpha` and `beta` the way `main` is protected  *(5 minutes)*

Today only `main` requires a passing build (ruleset "Protect main branch"). `alpha`
and `beta` only forbid deletion, so a change can reach them without any check.

1. **Settings → Rules → Rulesets → New ruleset → New branch ruleset.**
2. **Name:** `Protect channel branches`. **Enforcement status:** *Active*.
3. **Target branches → Add target → Include by pattern**: add `alpha`, `beta` and
   `release-candidate` (the last is harmless until that branch exists).
4. Tick **Require status checks to pass** → **Add checks** → type and pick
   **Build & Test (macOS)** (the name `main` already uses).
5. Tick **Require code scanning results** → add tool **CodeQL**; set *Security alerts*
   to **High or higher** and *Alerts* to **Errors**. This stops a PR that introduces a
   serious CodeQL finding.
6. Tick **Block force pushes**. **Create.**

> Expect CodeQL on a PR to take around half an hour (the Swift build is slow); the PR
> waits for it. If that is too slow for `alpha`, skip step 5 for that branch only.

### Step 5 — Optional extra secret-scanning switches  *(2 minutes)*

Already on and free for this public repository: **secret scanning**, **push
protection** and **validity checks**. In the same **Settings → Advanced Security**
page, also enable these if they are offered to you:

* **Non-provider patterns** (finds generic passwords and private keys) — currently *off*.
* **Grouped security updates** (one PR for several security fixes).

### Step 6 — Leave "default setup" for code scanning OFF

On the same page, **Code scanning** must stay on the *Advanced* (workflow file)
setup. Our `codeql.yml` is the advanced setup. Switching on GitHub's "default setup"
makes the two collide and uploads fail. It reports *not configured* today, which is
correct.

### Step 7 — Check it is working  *(after the files reach `main`)*

| Where to look | You should see |
| --- | --- |
| **Insights → Dependency graph → Dependencies** | `sparkle-project/Sparkle`, `arthenica/ffmpeg-kit` and `apple/swift-argument-parser` listed (today it lists only GitHub Actions). If they are missing, run **Actions → Swift dependency submission → Run workflow**. |
| **Insights → Dependency graph → Dependabot** | Each entry (actions and swift, for alpha, beta, main) with a recent "last checked" time and **no error**. |
| **Security → Code scanning** | Analyses for **swift** and **actions**, filterable by branch (alpha, beta, main). |
| **Security → Dependabot** | Alerts, if any exist (there are none today). |
| **Pull requests** | A Monday batch of Dependabot PRs targeting alpha, beta and main. |
| **Actions → Scorecard → Run workflow** | A first score, with findings in **Security → Code scanning** (expect some noise — see the workflow header). |

### When the `release-candidate` branch is created

1. Create the branch from whichever branch it follows.
2. In `.github/dependabot.yml`, uncomment the template at the bottom (and copy it for
   `github-actions`). Do **not** do this before the branch exists: Dependabot then
   opens no update PRs at all.
3. Nothing else is needed: CodeQL, dependency review, CI, the pin check, the
   dependency submission and the security backport already include it and skip it
   gracefully until it exists.
4. Add it to the ruleset in Step 4 (already included if you used the pattern).

---

## 3. The one gap that needed a workaround

GitHub's dependency graph is what makes Dependabot **security alerts** fire. For Swift
it reads a committed `Package.resolved` — and this repository git-ignores that file, so
GitHub could see only the CI tools, **not Sparkle, ffmpeg-kit or swift-argument-parser**.
A vulnerability in any of them would have raised no alert.

Committing the file would not fully fix it, because `Package.swift` chooses its
packages by build flavour (`DIRECT=1` adds Sparkle, `APP_STORE=1` adds ffmpeg-kit) and
a resolved file holds one flavour. So `swift-dependency-submission.yml` resolves
**each flavour** and reports them to GitHub with
`scripts/swift-dependency-snapshot.sh`. That script is unit-tested by hand against
all three `Package.resolved` layouts; the workflow around it has **not yet run** — watch
its first run (see Step 7).

---

## 3a. If this repository ever becomes private

NetPLAYERapp and Go2My.Link are **private**, and that changes what is free. For a
private repository GitHub charges separately for its security scanners (a plan called
GitHub Advanced Security). Go2My.Link's settings show secret scanning, push protection
and code security all **off**; only Dependabot security updates are on. What those two
repositories run is their own tooling in CI — linters, PHPStan, `actionlint` — plus
Dependabot.

MeedyaConverter is **public**, so the scanners are free here and are all used. If it were
made private, this is what would happen:

| Keeps working for free | Stops working (needs the paid plan) |
| --- | --- |
| Dependabot version and security updates, and the backport and auto-merge workflows | CodeQL results (the `codeql.yml` upload fails) |
| `actionlint` (`lint.yml`), the pin-hygiene check, SwiftLint, build and tests | Dependency Review (`dependency-review.yml`) |
| Pinned actions | Secret scanning and push protection |
| | Scorecard's upload to the Security tab; the Swift dependency graph and alerts |

If that is ever planned, say so first: free replacements exist (for example Gitleaks
for secrets and OSV-Scanner for dependencies) but they report into the job log rather
than the Security tab, so they would be added at that point rather than in advance.

---

## 4. What this does *not* cover

* **Programs we bundle or call**, such as FFmpeg, cdrdao, MakeMKV, potrace and VTracer.
  GitHub cannot see these. Their versions and known issues need checking by hand.
* **Branch-pinned dependencies.** `MeedyaSuite-core` is pinned to a branch, not a
  release, so no advisory can match it.
* **The macOS build machine and Xcode.** GitHub's runner image updates itself.
* **Anything in a private repository.** Free GitHub security features apply to *public*
  repositories; this one is public.
* **Whether the code is actually safe.** These tools find known patterns and known
  vulnerable versions; they are a safety net, not a guarantee.

## 5. Day to day

* **A Dependabot PR arrives:** if it is a Swift minor/patch update and every check is
  green it merges itself (once `RELEASE_PAT` exists). Everything else — majors, actions,
  anything red — waits for you.
* **A security fix arrives on `main`:** merge it as usual. The backport workflow then
  opens a matching PR on `alpha`, `beta` and `release-candidate`. If it cannot apply
  cleanly it opens an issue instead — treat that as urgent.
* **A CodeQL or Scorecard alert appears:** open it from **Security → Code scanning**.
  Fix it, or dismiss it *with a reason*; a dismissal is recorded and reviewable.
