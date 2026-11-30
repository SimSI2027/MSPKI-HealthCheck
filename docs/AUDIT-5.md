# Audit 5: status check and full independent audit (2026-11-29)

Find and document only. No product code and no test was changed in this session. Audited commit: `73ceeca` (`main`, in step with
`origin/main`; 190 commits). Names in this file are the generic ones of `docs/NAMING.md`; the real-name accuracy table is kept outside
the repository.

## Fix log: session FIX-1 (2026-11-29)

"Fixed" always means **fixed, awaiting independent verification** (the author of a fix does not certify it). No lab server was changed.
Every fix has a test that failed on the old behaviour (`tests/Fix1.*.Tests.ps1`). The audit text below is unchanged.

| Finding | Status | Commit | Note |
|---|---|---|---|
| A5-02 (High) | Fixed, awaiting independent verification | `1a95f32` | Engine finding `PUBLICATION_OVERDUE`; Timeline, CA card, report and summary agree (one test per surface) |
| A5-04 | Fixed, awaiting independent verification | `6fff2eb` | Method outcome has the class of the finding; old results are shown by their finding |
| A5-05 | Fixed, awaiting independent verification | `a1133b6` | CA card state from the CA's own findings; a failing dependent service is named in the card's facts line. The line is text in an existing field: no layout change |
| A5-06 | Fixed, awaiting independent verification | `9298e0c` | report.html: "What this run checked" from the coverage model; three tiles instead of "Skipped / N/A" |
| A5-07 | Fixed, awaiting independent verification | `a84a343` | "n of m checks ran" from the coverage model in the score note and the History row |
| A5-08 | Fixed, awaiting independent verification | `a1133b6` | History shows "partial" where the Overview does; an unfinished run has no score and is not in the trend |
| A5-09 | Fixed, awaiting independent verification | `89b6879`, `19a90d2` | No cause of a refusal is "Most likely / Observed" on timing; the NTAuth cause no longer claims the CA's list when the CA was not read; the note no longer argues for a renewal |
| A5-12 | Fixed, awaiting independent verification | `9298e0c` | ESC10, 12, 14, 15 listed as not covered; ESC8 named in the Web Enrollment check |
| A5-20 (Low, an unsupported statement) | Fixed, awaiting independent verification | `7d1b012` | "installed but returns a server error" |
| F-09 (regressed in A3) | Fixed, awaiting independent verification | `6fff2eb` | Same change as A5-04 |
| A5-01 (High) | Open | | A new pre-release is a release task (out of scope of FIX-1); the published build predates these fixes |
| A5-03 (High) | Open, for the GUI session | | Rubric round; A5-04 and A5-05 of its list are fixed here, A5-13, A5-14, A5-31 are not |
| A5-10 | Open | | Owner decision (A5-WP5): may certificates in the local stores feed the publication check |
| A5-11 | Open | | Demo site media (public face, A5-WP7) |
| A5-13, A5-14 | Open, for the GUI session | | Window responsiveness and cut text: layout and threading |
| A5-15 | Open | | CI workflow for the suite (A5-WP6); not a product file |
| A5-18, A5-19 (Low, listed among the unsupported statements) | Open: they stand for now | | A5-18: the evidence line prints the CRL number as the hexadecimal digits the Windows tools show, without "0x"; correct in value, ambiguous in form. A5-19: two rows for one AD object read through two address forms; both rows are true readings. Both are Low and need a change of several messages and their tests (A5-WP3) |
| A5-16, A5-17, A5-21 to A5-31 (Low) | Open | | Out of scope of FIX-1 (Low) |

Statements the audit listed as not supported by evidence (B4): A5-02, -04, -05, -07, -08, -09, -20 corrected; A5-18 and A5-19 stand as
recorded above. New in FIX-1 and not in the audit: `SERVICE_STOPPED`, `CA_NO_ANSWER`, `NOT_TESTED` (status codes), the exit-code rules
(REQUIREMENTS §2) and the reverse-zone evidence.


## Fix log: session FIX-2 (2026-11-30)

"Fixed" means **fixed, awaiting independent verification**. Each fix has a test that failed on the old behaviour (`tests/Fix2.Audit5.Tests.ps1`;
A5-16 in `tests/Ndes.Tests.ps1`).

| Finding | Status | Note |
|---|---|---|
| A5-12 (ESC15 part) | Fixed, awaiting independent verification | ESC15 is evaluated with the templates (Inferred condition); ESC6, 7, 11, 16 are read from the CA hosts when the account may (FIX-2 B1, B2) |
| A5-16 | Fixed, awaiting independent verification | A failing NDES finding is High, a warning Medium (unless the scope cap makes it a review item) |
| A5-17 | Fixed in the engine, awaiting independent verification | "(CurrentReference)" and "found a problem: <CODE>" are gone from the stale-reference messages (the code moved to the evidence). "WebEnrollment", "FreshestCRL" and the switch name on screen are GUI labels: left for the GUI session |
| A5-18 | Fixed, awaiting independent verification | The engine writes "CRL number: 0x47 (hexadecimal, as the Windows tools show it)", as the window does |
| A5-25 | Fixed, awaiting independent verification | A redirect is followed only to the same port or to 80/443 (loopback test with two ports) |
| A5-27 | Fixed | `.gitignore` covers private folders, captures (`*.etl`, `*.pcapng`, ...), snapshots, key and backup files |
| A5-29 | Fixed | README states the CRL link rule and the redirect port rule; PROGRESS says "oldest entry first" |
| A5-19, A5-24, A5-26 | Open (design) | A5-19 needs a merge by AD object across messages; A5-24 (probing members of a group that may enroll on an RA template) and A5-26 (routing by wording) need a design decision |
| A5-21, A5-22, A5-23, A5-28, A5-30, A5-31 | Open, for the GUI session | Accessibility names in XAML, keyboard (Esc on Learn, number pad), live-path Explain test, GUI test strength, the green tick on a partial area, the map layout: GUI work, excluded from FIX-2 |
## Fix log: session GUI-1 (2026-11-30)

"Fixed" means **fixed, awaiting independent verification**. The rubric is NOT declared passed by the session that did the work: the
scores are in `docs/GUI-DESIGN.md` section 7, marked "awaiting independent discriminator". Tests: `tests/Gui1.Rubric.Tests.ps1`,
`tests/Gui1.PkiWindow.Tests.ps1`, `tests/Gui1.Headline.Tests.ps1`.

| Finding | Status | Note |
|---|---|---|
| A5-03 (rubric) | Worked on, awaiting independent discriminator | Every named defect was addressed (see A5-14); scores before and after are in GUI-DESIGN section 7. Not declared a pass |
| A5-13 | Fixed, awaiting independent verification | Open results, Ctrl+O and the History page read and parse the file in the background worker and build the pages one by one; asking takes under 50 ms of the window's thread (measured in the window test). The clipboard retry uses a timer, no sleep |
| A5-14 | Fixed, awaiting independent verification | The headline is one short line in title type; "As of" and the detail have their own lines; the area notes wrap; Findings status and category columns and the Timeline label column fit their words at 1920 x 1080; the Overview map card fades at the top instead of cutting labels; the earlier-run notice carries no file path |
| A5-17 (window labels) | Fixed, awaiting independent verification | Categories and kinds are shown in words ("Web enrollment", "Delta CRL over LDAP", "Web Enrollment on <host>"); the services text names the run option, not the switch |
| A5-21 | Fixed, awaiting independent verification | The read-only value boxes carry accessible names |
| A5-22 | Fixed, awaiting independent verification | Esc clears the Learn search and the new page's search boxes; the number pad digits work with Ctrl |
| A5-23 | Fixed, awaiting independent verification | Reproduced in a window test through the deferred path (54 of 90 texts explained), then fixed: Explain mode is refreshed after page-by-page builds, worker results and map draws |
| A5-28 | Partly | Real key events are raised on the focused element in the window test, and the tester harness drives the real window from outside for the new page; an absolute freeze budget through the message queue is still open (ROADMAP) |
| A5-30 | Fixed, awaiting independent verification | A tick only when every check of the area ran and none warned or failed; otherwise the warning mark |
| A5-31 | Partly | A column that holds services is captioned "Addresses the CAs publish, and services"; link routing and fit at 1920 are open (ROADMAP) |
## Verdict in one line

**Safe, honest in its findings, not yet consistent in what it shows.** No Blocker. Safety, credentials, bounded discovery and privacy
hold. 3 High, 12 Medium, 16 Low. The window **fails** the fixed rubric (7 of 19 categories below 8). The published pre-release is older
than the two fix batches.

## How this audit was done, and its limits

- **Session identity.** The session was started as the built-in domain Administrator (High integrity), not as the standard lab account
  the plan assumed. Elevated lab runs were ruled out by the session rules, so **no fresh live run was made**. Parts B4, B5 and B6 use the
  newest complete standard-user run instead: started 2026-11-29 22:51 UTC by `CORP\std-user` (`IsAdmin` false), normal settings, 89
  findings, exit 4. `git diff 6afd086..HEAD -- src` is empty, so that run is the product code of the audited commit.
- Lab contact made by this session: three anonymous GETs (no credentials, no proxy, no redirect) to the Web Enrollment path of the
  root CA host, to settle one ground-truth question (table in "Lab accuracy"). Nothing else.
- The full test suite ran once, in this (administrator) session. The tests are local (loopback servers, fixtures); one test reads the
  RootDSE of the domain controller.
- GUI judged only from 296 rendered frames (4 sets of 74: light and dark, 1920 x 1080 and minimum size) of the real lab results, kept
  under `out\audit-5\` (never committed). 19 frames were looked at one by one: all nine pages plus the welcome, error, Explain and
  mid-build states, each in at least one theme and one size; the Overview, Findings and Timeline in two or more. The other frames were
  not opened, so a defect that shows only in them is not in this report.

## Part A: status

### A1. Batch 1 and Batch 2, checked in code and in the lab run

| Item | Status | Proof |
|---|---|---|
| A-1 `PART_SelectedContentHost` | **Done** | `src/Gui/Theme.xaml:967`; `tests/TestRound0.Window.Tests.ps1:273-289` passes |
| B-3 NDES HTTP 500 as Fail, in "What to do next" | **Done** | `src/Analyzers/Ndes.ps1:232-237` (`SERVICE_FAILING`); topic `src/Knowledge/Diagnosis.Topics.Services.psd1:38`; lab run: Fail, action 1, "Act now". Severity is empty (A5-16) |
| B-4 issuing CA CRLs from AD | **Done** | `Get-MspkiAdCdpObject`, `src/Discovery/PkiContainers.ps1:104`; leads `src/Model/LeadRegistry.ps1:405-408`; lab run: base and delta CRL of the issuing CA checked. An overdue publication is still missed (A5-02) |
| Web Enrollment 403 wording | **Done** | `src/Analyzers/EndpointIdentity.ps1:117` ("installed ... but not usable"); lab run: Warning, Inferred. A raw code stays in the sentence (A5-17) |
| B-2 blank start | **Done** | `src/Gui/MainWindow.xaml:938` (`SelectedIndex="0"`); welcome frames |
| Explain mode on the Overview, keyboard | **Partly** | `Update-MspkiGuiExplain`, `src/Gui/GuiLearnPage.ps1:212`: terms are underlined on the Overview when a results file is opened (frame `15-explain`, light, 1920 x 1080). Round 0B reports nothing underlined after a **live** run; not re-testable here; no test covers that path (A5-23) |
| Low: 2 s freeze at the end of a run | **Done for live runs** | `Show-MspkiGuiResult -Defer`, `src/Gui/GuiApp.ps1:944-949`. Opening a file still builds every page in one go (A5-13) |
| Low: Esc on the score explanation | **Done** | `src/Gui/GuiApp.ps1:1918`; `src/Gui/MainWindow.xaml:1072` (`StaysOpen="True"`) |
| Low: raw .NET error text | **Done** | `Read-MspkiGuiResults`, `src/Gui/GuiModel.ps1:527-529` |
| Low: raw codes on screen | **Partly** | The CA refusal reads in words. Still on screen: "(RETRIEVAL_FAIL)", "(CurrentReference)", "WebEnrollment", "FreshestCRL", "-IncludeNdesAdminProbe", and "(the RPC server is unavailable)" for a refusal (A5-04, A5-17) |
| Low: memory per run | **Done (no change needed)** | Measured in rounds 0 and 0B as a sawtooth, not a leak; no code change |
| Low: map search for "ndes" | **Done** | NDES node on the map (frame `30-map`); search test `tests/TestRound0.Window.Tests.ps1:196-236` |
| Coverage model | **Done in the window and summary; not in report.html** | `Get-MspkiRunCoverage`, `src/Model/Coverage.ps1:73`; `results.json` `Coverage`. `report.html` shows none of it (A5-06) |
| Score and band honesty | **Partly** | `Get-MspkiGuiHealthScore`, `src/Gui/GuiMission.ps1:102-121, 154-167`: lab run shows "Needs attention", two areas "partial". History shows 100 for those areas and scores unfinished runs (A5-08) |
| Map candidates separated | **Done** | Frame `30-map`: "Candidates (not confirmed)", dashed; no "Web host" on the issuing CA host. The demo site's media still show the old map (A5-11) |
| Headline consistency | **Partly** | Headline, area bars and Timeline agree on what was read. CA cards and the coverage list do not (A5-04, A5-05); two counts disagree (A5-07) |
| "Observed in this run" honesty | **Partly** | NTAuth cause now rests on the CA versions (`src/Analyzers/HierarchyHealth.ps1`, evidence line "CA versions read from the certificates"). Two overstatements remain (A5-09) |
| Action verdicts | **Done** | `Get-MspkiGuiActionVerdict`, `src/Gui/GuiMission.ps1:261`; every action row and the summary carry a verdict and a reason |

### A2. Re-tests and release

- **Re-test 3a (automated) and 3b (personas): both ran**, as "test round 0B": commits `a8b35fd` (`docs/TEST-ROUND-0B-AUTOMATED.md`) and
  `73ceeca` (`docs/TEST-ROUND-0B-PERSONAS.md`). (Assumption: "3a/3b" means these two.)
- **Release v0.1.0-test1 is published** as a pre-release (GitHub Releases API: not a draft, published 2026-11-29 16:50 UTC, tag at
  `8a4c36e`), with `MSPKI-HealthCheck-v0.1.0-test1.zip` (611,883 bytes) and `SHA256SUMS`.
- **The published SHA256SUMS matches the published zip**: both downloaded, SHA-256 `2e00611f...1c3f` computed here equals the listed
  value. The zip's `BuildInfo` says commit `8a4c36e`.
- **The release is older than batches 1 and 2** (A5-01).

### A3. Earlier findings: closed, open or regressed

"Closed" = verified in this audit (code, the lab run or a frame). "Closed*" = fix log entry plus its regression test, which passed in
the A4 run; not re-checked by hand.

| Source | Closed | Closed* | Open, partly or regressed |
|---|---|---|---|
| AUDIT-4 | M-1 (preview label seen), M-2 (demo identity in welcome frames), M-3 (summary starts with the headline) | H-1, M-4, M-5, L-1 to L-8 | L-9: repository side closed*; the owner's repository settings cannot be read from here |
| AUDIT-4-VERIFY | | V-1, V-2, V-4, V-5, V-6 | V-3 open (Polish, accepted) |
| REVIEW-FINAL | F-10 (welcome and error frames), F-16, F-19, F-21 (target column, summary list and headline seen), F-43 (owner session recorded) | F-01 to F-08, F-11, F-12, F-17, F-18, F-20, F-22 to F-35, F-37 to F-40 | **F-09 partly regressed** (coverage reason for a refused CA read says "the RPC server is unavailable", A5-04); F-15 partly ("WebEnrollment" token in the object pane); F-13, F-14/D-46 open (a link crosses a node label, frame `30-map`); F-41, F-42 open; F-44 open (needs a human); F-45 open (three filter rows at minimum size); D-47 accepted |
| TEST-ROUND-0-AUTOMATED | A-1, B-2, B-3, B-4, B-5, B-6, B-7, B-11, B-15 | B-8, B-12, B-13, B-14, B-16, B-17, B-18 | **B-10 partly** (live run, A5-23); B-9 closed for live runs only (A5-13) |
| TEST-ROUND-0-PERSONAS | P3, P7, P9, G1, G2, M2, M6, S4, ranks 1 to 4 | G5, M7 | P4 partly (A5-09); G3, G4, M4 partly (A5-17); S3 open (RA template enrollers counted, not named); M5 partly (two pages from four runs on, not re-printed here); G6 left as is |
| TEST-ROUND-0B (both) | | | All open: N-1 (A5-02), N-2 and PR-2 (A5-08), PR-1 (A5-07), PR-4 (A5-19), PR-5 (A5-16), PR-6, PR-7 (A5-09), PR-8 (A5-31), PR-9, N-5 (A5-14); N-3, N-4, N-6 and PR-3 not re-tested |

### A4. Full Pester suite (run once)

| | |
|---|---|
| Result | **2062 run, 2062 passed, 0 failed, 0 skipped**, 73 files |
| Duration | 565 s (Pester 5.7.1, Windows PowerShell 5.1, one process) |
| Peak memory | 1,065 MB working set, 1,003 MB private |
| Slowest files | Hygiene 125 s, Release 64 s, DemoGenerator 56 s, GuiMemory 34 s |
| Notes | Ran with the private name list set, so the history scan (M14) ran and passed. No test process was left running. Run as an administrator (see limits) |

## Part B: audit

### B1. AV/EDR safety: holds

Searched `src\` and both entry scripts. None of: `Invoke-Expression`, `iex`, encoded commands, `-ExecutionPolicy`, hidden windows,
`Add-Type -TypeDefinition`/`-MemberDefinition`, `DllImport`, `BindingFlags`, reflection, download cmdlets, `Start-Process`, a `certutil`
call, an external module. `Add-Type -AssemblyName` only for the three WPF assemblies (`src/Gui/GuiApp.ps1:30-32`) and
`System.Web.Extensions` (`src/Model/JsonReader.ps1:42`). `FromBase64String` once, for data (`src/Model/BinaryData.ps1:33`). COM: only
`CertificateAuthority.Request` (`src/Discovery/CAProperty.ps1:71`) and `CertificateAuthority.View` (`src/Discovery/NdesEvidence.ps1:27`).
Script text given to a runspace is a literal in the same file (`src/Gui/GuiMapPage.ps1:33, 83`; `src/Probes/NetworkProbes.ps1:223`), never
decoded or downloaded. `src\` and `demo\` never name `tools\dev`. No function name of the offensive kind.

### B2. Read-only and credentials: holds

- Writes: engine files only through `Write-MspkiOutputFile` behind `Assert-MspkiOutputPath` (`src/Reporters/OutputFolder.ps1:62-96`);
  window state, map PNG, settings and summary behind `Test-MspkiGuiPathInside` (`src/Gui/GuiState.ps1:78, 115, 168`); snapshots refused
  outside `out\` (`Start-MspkiHealthCheckGui.ps1:106`). The clipboard is written on a user's click (`src/Gui/GuiApp.ps1:261`).
- No enroll, request, revoke, publish, restart or configure call. No key is created: downloaded data is loaded only as a certificate or
  PKCS #7, PFX is refused before any object exists (`src/Model/Certificate.ps1:28, 57-58, 88-96`). Certificate stores are opened
  `ReadOnly, OpenExistingOnly` (`src/Discovery/LocalEvidence.ps1:37`, `src/Model/Signature.ps1:156`, `src/Analyzers/HierarchyHealth.ps1:430`,
  `src/Discovery/IntuneConnector.ps1:134`).
- LDAP: `Test-MspkiLdapHostAllowed` (`src/Model/HostScope.ps1:72-122`): serverless, the selected DC, a live DC of the forest, or a forest
  host named by authoritative or verified evidence, as CLAUDE.md rule 4 says (this is wider than "DCs only"). Referrals are never chased
  (`src/Discovery/Ldap.ps1:56`).
- Links from downloads: a certificate is trusted only as a byte-identical copy of an AD/CA certificate (SHA-256 and DER compare) or
  when its signature verifies with an already trusted CA certificate (`src/Analyzers/EndpointHealth.ps1:191-227`); a key match alone is
  never enough. Links are added only after that (`:733-744`); CRL links only after the CRL signature verifies (`:756-770`).
- Web: anonymous GET, no credentials, no proxy unless asked, redirects by hand (`src/Probes/WebProbes.ps1:128-139`). A redirect is
  followed only to the same host or to a host trusted evidence named (`:265-275`); everything else is recorded. See A5-25.
- SCEP: only GetCACaps and GetCACert; the admin page only with the switch (`src/Probes/NdesProbe.ps1:9-18`, `src/Analyzers/Ndes.ps1:190-196`).
- No secret is read: gMSA password attributes are not requested (`src/Discovery/NdesTemplateAccess.ps1:10`).

### B3. Bounded discovery: holds, with two edges

Where every probe target comes from:

| Target | Source | Where |
|---|---|---|
| AIA, CDP, OCSP URLs | CA certificates in AD; CA properties; verified downloads | `src/Model/LeadRegistry.ps1:362, 373-375`; `src/Analyzers/EndpointHealth.ps1:741, 767` |
| CRL objects in AD | `CN=CDP` objects of CAs the forest knows | `src/Model/LeadRegistry.ps1:405-408` |
| CES | `msPKI-Enrollment-Servers` in AD | `src/Model/LeadRegistry.ps1:380` |
| CEP | local policy keys | `src/Analyzers/EnrollmentServices.ps1:77` |
| Standard CEP/CES, `/certsrv/`, `/ocsp/`, TLS 443 | Enterprise CA hosts only (proven PKI) | `src/Analyzers/EnrollmentServices.ps1:93`; `src/Analyzers/EndpointIdentity.ps1:342-345`; `src/Analyzers/HierarchyHealth.ps1:532` |
| NDES hosts | accounts with Enroll on the RA templates, read one by one by SID; their SPN or DNS host name | `src/Discovery/NdesTemplateAccess.ps1:198-236` |
| DNS lookups | hosts already in the graph; SAN names of certificates seen | `src/Probes/DnsIdentity.ps1`; `src/Analyzers/HierarchyHealth.ps1:391` |

No subnet scan, no port scan, no search over computers. Edges: A5-24 (group members as NDES candidates) and A5-25 (redirect to another
port).

### B4. Accuracy: see "Lab accuracy" below

8 of the 10 known lab issues fully detected, 2 partly; status codes and confidence right in all ten; 0 false positives; 1 missed issue
outside the list (overdue CRL publication); 10 statements the evidence does not support (findings A5-02, -04, -05, -07, -08, -09, -18,
-19, -20).

### B5. Honesty layer: the rules hold in the engine; the four outputs do not agree

| Rule | results.json | report.html | Executive summary | Window |
|---|---|---|---|---|
| Coverage-aware score | Coverage model present | **No score, no coverage** (A5-06) | Yes | Yes |
| No "Healthy" or 100 on partial coverage | n/a | n/a | Holds | Holds on the Overview; **History shows 100** (A5-08) |
| Headline not more reassuring than what was checked | n/a | Exit card only | Holds | Holds; CA cards contradict it (A5-05) |
| Status codes kept distinct | Yes | **"Skipped / N/A 8" merges refused, skipped and not applicable** (A5-06) | Yes | Yes, except the coverage list (A5-04) |
| "Most likely" only with observed evidence | Formally yes | same text | same text | same; two overstatements (A5-09) |
| Causes, confirm steps, fix as an owner action, sources | All 12 non-passing findings have them | Yes | Top 3 | Yes |

### B6. GUI: rubric FAIL (scores below); code checks

- Accessible names: 150 interactive elements in `MainWindow.xaml` (static scan); 17 read-only value boxes have none (A5-21).
- `PART_SelectedContentHost`: present. Keyboard: F6, Ctrl+K, Alt+Left (through `SystemKey`), Ctrl+1 to 9 and Esc are all in
  `Invoke-MspkiGuiShortcut` (`src/Gui/GuiApp.ps1:1890-1952`, wired at `:2195-2204`); gaps in A5-22.
- Reduced motion: `Test-MspkiGuiReducedMotion` (`src/Gui/GuiMapView.ps1:25-36`) is asked before every animation; no storyboard in XAML.
- High contrast: palette from `SystemColors` (`src/Gui/GuiTheme.ps1:100-136`). Not checked on a real high-contrast theme (F-44).
- UI thread: A5-13.

### B7. Tests: they prove behaviour

47 tests sampled across 12 files: 21 read in full (credential behaviour, the window tests of round 0, keyboard replay) and 26 at
their assertions (LDAP gate, diagnosis, docs, endpoint, view models, walkthrough, model, reporters, templates). None only checks that a
function exists; of the 61 weak-looking assertions in the suite (`-Not -BeNullOrEmpty`, `-BeOfType`, `-Not -Throw`), every one that was
opened sits beside a real one. The NDES, score, coverage and hygiene test files were not read line by line; they passed. The credential tests run real stages against a loopback server and a recorder
(`tests/Credential.Behaviour.Tests.ps1:48-95`). Skipped or pending: none in this run (conditional skips exist for "no git", "no node"
and "not domain joined"). Weak spots and gaps: A5-15, A5-23, A5-28. Untested safety behaviour found: none new; the redirect-port case
(A5-25) has no test.

### B8. Public-repo hygiene: clean

- History name check (M14) with the private list: **0 names** in commits, messages, paths and identities (the test passed in A4).
- Commit identity is `ED` with the noreply address. A local pre-commit and commit-msg name guard is installed.
- `.gitignore` covers `ref/`, `out/`, `*.log`, `site/data/`. It has no pattern for a private folder, captures or snapshots; they stay
  out only because they live outside the repository or under `out\` (A5-27).
- Tracked media: four files under `site/assets/media/`; the two images looked at show only the fictional demo world.
- Pages workflow: `contents: read` at the top, `pages: write` and `id-token: write` only on the deploy job, `persist-credentials: false`,
  no secrets. All five actions are pinned to full SHAs, and each SHA equals its tag today (checked with `git ls-remote`).

### B9. Docs, demo site and release notes

- README: one stale sentence (A5-29). Its claims about read-only, anonymous web checks and the limits match the code.
- Release notes: accurate for the build they describe, except that they list none of the round 0 defects of that build and say "full
  keyboard use" (A5-01).
- Demo site: data is rebuilt by the real engine on every push to `src/**`; the committed media are older than batch 2 (A5-11). The
  "simulated" label is on the preview image.

## Findings

Fix type: **GUI** (look or behaviour of the window), **design** (a decision is needed first), **mechanical** (clear change, no decision).

| ID | Sev. | Area | Evidence | Why it matters | Suggested fix | Fix type |
|---|---|---|---|---|---|---|
| A5-01 | High | Release | Release tag `8a4c36e`, HEAD `73ceeca`; zip `BuildInfo`; `docs/TEST-ROUND-0B-PERSONAS.md:196-198` | A tester who downloads today gets the blank start, "Healthy 92" with both CAs unread and NDES as Information. The notes list none of it | Rebuild and publish a new pre-release after the fix sessions; mark the old one superseded; add its known defects to the notes | mechanical |
| A5-02 | High | Accuracy, consistency | Timeline rule `src/Gui/GuiLifecycle.ps1:265`; CRL finding grades lifetime only (`src/Analyzers/EndpointHealth.ps1:567-568`, no next-publish in the evidence); publication check needs the CA read (`src/Analyzers/CrlPublication.ps1:81`); CA card "CRL healthy" `src/Gui/GuiView.ps1:532` | The issuing CA's delta CRL was about 32 h past its next-publish time. Timeline: "New CRL overdue". Findings: Pass. CA card: "CRL healthy". Report, summary, score and actions: silent. A CA that stopped publishing is the usual first sign of an outage | One rule in the engine (a finding when next-publish has passed and no newer CRL was seen), read by the Timeline, the card, the score and the reports | design, then mechanical |
| A5-03 | High | GUI | Rubric scores below | The fixed PASS gate is not met; an earlier self-scored PASS does not hold on real lab data | Fix A5-04, -05, -13, -14, -31, then a fresh independent round | GUI |
| A5-04 | Medium | Honesty | `src/Gui/GuiView.ps1:14, 606`; method outcome stays `Unreachable` while the finding becomes `PERMISSION_DENIED` (`src/Discovery/CAProperty.ps1:314`); frame `11-summary-bottom` | On one page the headline says the CA hosts "turned down this account" and the coverage list says "Unreachable ... (the RPC server is unavailable)" in red. That is the lab's best-known trap, shown both ways | Give the method outcome the same class as its finding; show "Refused" | mechanical |
| A5-05 | Medium | Honesty | `src/Gui/GuiView.ps1:480` (card state from every finding whose `RelatedCA` is the CA); frames `11-summary-bottom`, `70-objects` | The issuing CA's card says "Failing" although only NDES fails; beside it "CRL healthy". The Objects page calls the same CA "warning" | Card state from the CA's own findings; show a related service failure as its own line | GUI |
| A5-06 | Medium | Honesty | `src/Reporters/Export-MspkiHtml.ps1:251` ("Skipped / N/A"); report text has no "checks ran", "Coverage" or "Not covered" | The report opened by "Open report" never says that both CAs were unread, and counts a refused read with "not applicable" | Print the coverage model and "Not covered by this tool" in the report summary; split the tile | mechanical |
| A5-07 | Medium | Honesty | `src/Gui/GuiMission.ps1:183` (count of Skipped/Error findings) against `Coverage` (19 - 13 = 6); executive summary text | "13 of 19 checks ran" and "4 checks could not run" in the same box | Take every count from the coverage model | mechanical |
| A5-08 | Medium | Honesty | `src/Gui/GuiHistory.ps1:61-62` (raw area score, score of an unfinished run), `:280` (trend); frame `36-history` | History shows "Enrollment security 100 -> 100" where the Overview says "partial"; runs that did not finish score 100 and bend the trend | Carry `ScoreText` and coverage into History; no score for an unfinished run | mechanical |
| A5-09 | Medium | Honesty | `src/Knowledge/Diagnosis.Topics.Directory.psd1:95`; `src/Knowledge/Diagnosis.Topics.Pki.psd1:230`; `src/Analyzers/HierarchyHealth.ps1:267` | "Most likely / Observed in this run" on "the DCOM group lacks Authenticated Users" rests on timing, which fits the next cause just as well. The NTAuth cause says "the CA itself does not list that certificate" when the CA was not read, and the note still argues for a renewal | A signal marks a cause observed only when it separates it from the others; reword the two sentences | design |
| A5-10 | Medium | Accuracy | Lab run: LDAP-only warnings exist for the root CA only; lead sources `src/Model/LeadRegistry.ps1:362-375` | The issuing CA's own AIA/CDP design was not judged because the CA refused the account, yet certificates it issued are on this computer and carry those addresses | Decide whether end-entity certificates in the local stores (and those seen in TLS) may feed the publication check, as Inferred | design |
| A5-11 | Medium | Demo site | `site/assets/media/discovery-poster.jpg`, `discovery.gif`, `discovery.mp4`, `og-overview.png` (last changed in `96aea03`) | The first thing a visitor sees shows guessed CEP/CES addresses under "Addresses the CAs publish" and a "Web host" with no web server: what batch 2 removed from the product | Re-render the media from the current window | mechanical |
| A5-12 | Medium | Honesty | `src/Model/Coverage.ps1:165, 174-175` | "Not covered by this tool" names ESC6, 7, 11, 16 and ESC5. ESC10, 12, 14 and 15 are neither checked nor listed; ESC8 is checked under services but not named | List every pattern as checked, checked elsewhere or not covered | mechanical |
| A5-13 | Medium | GUI | `src/Gui/GuiModel.ps1:522-532` and `src/Gui/GuiApp.ps1:949` (file read, parse and all pages in one go); stage times 100 to 370 ms in `docs/TEST-ROUND-0-AUTOMATED.md:149`; `src/Gui/GuiApp.ps1:260-262` (up to 5 x 80 ms sleep) | Opening an earlier run stops the window for more than a second; the 50 ms rule is broken on the path testers use most after Run | Read and parse off the UI thread; use the deferred path for files too; retry the clipboard with a timer | GUI |
| A5-14 | Medium | GUI | Frames `10-summary`, `35-timeline-crls`, `20-findings` (1920 x 1080) and `10-summary` (minimum) | Key text is cut at full HD: all six area lines, Timeline labels ("New CRL overdue · next update in 5"), "Could not che", category names. At minimum size the headline is nine lines of heading type and pushes the actions off screen | Wrap or widen; a short headline with the detail one line below | GUI |
| A5-15 | Medium | Tests | `.github/workflows/pages.yml:67` | CI runs two test files. The other 71 run only on the developer's machine, so a regression like B-10 reaches `main` unseen | A workflow that runs the suite (without the Perf tag) on push | mechanical |
| A5-16 | Low | Findings | `src/Analyzers/Ndes.ps1:235`; frame `11-summary-bottom` (severity tiles "High 0") | The only failing finding has no severity; a sort or filter by severity drops it below Low items | Give `SERVICE_FAILING` a severity | mechanical |
| A5-17 | Low | Wording | `src/Analyzers/EndpointIdentity.ps1:117`; `src/Analyzers/StaleReferences.ps1:194, 195, 265`; frames `80-services`, `82-services-bottom`, `30-map` | Internal words on screen: "(RETRIEVAL_FAIL)", "(CurrentReference)", "WebEnrollment", "FreshestCRL", "-IncludeNdesAdminProbe" | Plain words; codes in the evidence | mechanical |
| A5-18 | Low | Consistency | `src/Analyzers/EndpointHealth.ps1:568` ("CRL number: 47") against `src/Gui/GuiEntity.ps1:201-202` ("0x47"); frame `35-timeline-crls` | The same number is written as hex with and without the prefix in one pane; "47" reads as decimal | One notation everywhere | mechanical |
| A5-19 | Low | Findings | Lab run: two CDP and two CRL findings for one AD object named by two URL forms | One CRL looks like two copies | Merge by the object read, not by URL text | mechanical |
| A5-20 | Low | Wording | `src/Analyzers/HierarchyHealth.ps1:349, 532` | "An OCSP responder answers" when it answered HTTP 500 | "is installed but returns a server error" | mechanical |
| A5-21 | Low | Accessibility | `src/Gui/MainWindow.xaml:63, 64, 85, 228, 305, 342, 381, 402` and nine more | 17 read-only value boxes in the details panes have no accessible name; a screen reader says "edit, read only" without the field | Bind `AutomationProperties.Name` to the field label | GUI |
| A5-22 | Low | Keyboard | `src/Gui/GuiApp.ps1:1920, 1935-1943` | Esc clears every search box except Learn; Ctrl+digit works on the top row only, not the number pad | Add the two cases | mechanical |
| A5-23 | Low | Tests | `tests/TestRound0.Window.Tests.ps1:238-257` | The Explain test covers an opened file; the reported failure is after a live run. Not reproduced here | A test through the live (deferred) path; then fix what it shows | mechanical |
| A5-24 | Low | Bounded discovery | `src/Discovery/NdesTemplateAccess.ps1:216-236` | Up to 25 member computers of a group that may enroll on an RA template get SCEP requests; they are named by evidence but not proven to be PKI hosts (rule 4) | Decide: probe only hosts with an HTTP SPN or a second sign, or record the rule as accepted | design |
| A5-25 | Low | Bounded discovery | `src/Probes/WebProbes.ps1:267-268` | A redirect to another port of the same host is followed; a web server could steer a GET to any port of itself. No test | Follow only to the same port or 80/443; add a test | design |
| A5-26 | Low | Robustness | `src/Model/Coverage.ps1:43, 123`; `src/Knowledge/Diagnosis.psd1:84-96` | Coverage and topic routing match on message wording; a reworded message silently changes what counts as checked | Match on source, role and status code | mechanical |
| A5-27 | Low | Hygiene | `.gitignore:1-16` | No pattern for a private folder, captures (`*.etl`, `*.pcapng`) or snapshot folders; one misplaced file would be staged | Add the patterns | mechanical |
| A5-28 | Low | Tests | `tests/TestRound0.Window.Tests.ps1:165`; `tests/GuiKeyboard.Tests.ps1:36` | The freeze test accepts anything under 75 % of the old time; the keyboard tests call the shortcut function, so a key eaten by a focused control is not seen | An absolute budget per stage; one test through real key events | mechanical |
| A5-29 | Low | Docs | `README.md:138-139`; `docs/PROGRESS.md:3` | README describes the older link-following rule (the code is stricter); PROGRESS says "newest entry first" and is not | Correct both | mechanical |
| A5-30 | Low | Honesty | `src/Gui/GuiMission.ps1:90-92`; frame `10-summary` | "Publication 90" has a green tick with one warning and a check that did not run | No green tick while an area is partial or has a warning | design |
| A5-31 | Low | GUI | Frame `30-map` | A dotted link runs through the issuing CA's label; the NDES node sits under "Addresses the CAs publish"; the candidates label is cut; the map fills half the page at 1920 | Route links around labels; a services column; fit to the page | GUI |

Counts: Blocker 0, High 3, Medium 12, Low 16.

## Rubric scores (GUI-DESIGN section 6, unchanged; judged from the frames only)

| # | Category | Score | Defects (page, theme, size) |
|---|---|---|---|
| A1 | Visual hierarchy | 7 | Overview, both themes, minimum: nine-line headline pushes "What to do next" below the fold |
| A2 | Alignment and spacing | 8 | Map page, 1920: content sits in the middle half with empty bands |
| A3 | Typography | **6** | Overview, 1920 and minimum: six area lines cut. Timeline, 1920: row labels cut. Findings, 1920: "Could not che", categories cut. Heading type used for a 55-word paragraph |
| A4 | Colour and contrast | 8 | Overview: green tick on a partial area with a warning |
| A5 | Information density | 7 | Findings, minimum: five rows under three filter rows. Timeline, minimum: one CRL row. PKI services, 1920: a third of the page says "Nothing selected" |
| A6 | Control consistency | 8 | PKI services: two status pills side by side ("Not usable", "Warning") |
| A7 | Iconography | 8 | Findings, minimum: confidence shown as a bare "?" or tick in a column without a header |
| A8 | Empty, loading, error, partial states | 9 | none seen |
| A9 | Data readability | 7 | Map: link through a label, cut label. Timeline: one CRL as two rows. Findings: cut targets |
| A10 | Polish | **6** | Clipped pill text, link over label, cut labels at full HD |
| B1 | First-run clarity | 9 | none seen |
| B2 | Findability | 8 | NDES under "Addresses the CAs publish" |
| B3 | Task-completion speed | 8 | Judged from stills only |
| B4 | Error recovery | 8 | Coverage list names a refusal "Unreachable" |
| B5 | Feedback and responsiveness | 7 | Open-results path blocks the window (code and round 0B timing) |
| C1 | Engagement | 8 | |
| C2 | Moments of insight | 8 | The Timeline shows the overdue CRL; the rest of the window denies it |
| C3 | Motion quality | 8 | Mid-build frames are composed |
| C4 | Would users show it to colleagues | 7 | "Failing" CA card, "CRL healthy" beside an overdue CRL, "Unreachable" beside "turned down": a PKI administrator would have to explain them |

**FAIL.** Below 8: A1, A3, A5, A9, A10, B5, C4. Lowest three: A3 (6), A10 (6), then A1/A5/A9/B5/C4 (7). Defects a Fortune 500
customer would notice: clipped status text at full HD, the contradicting CA card, the History "100".

## Lab accuracy (generic names)

Basis: the standard-user run described under limits. Hosts: `root-ca01` (Example-Root-CA), `sub-ca01` (Example-Sub-CA), `ndes01`,
`web01` (this computer).

| # | Known lab issue | Detected | Status code | Confidence | Causes and confirm steps | Note |
|---|---|---|---|---|---|---|
| 1 | AIA/CDP over LDAP only | **Partly**: root CA yes, issuing CA not judged | Warning, `CONFIG_RISK` | Confirmed, right | "Most common", no Observed mark: right. "Accept and document" | A5-10 |
| 2 | OCSP responder nothing names | Yes | Warning, `CONFIG_MISMATCH` | Inferred, right | Sensible, read-only | "answers" for HTTP 500 (A5-20) |
| 3 | Port 443 on the root CA host resets TLS | Yes | Warning, `TLS_HANDSHAKE_FAIL` | Confirmed, right | Sensible | |
| 4 | Older issuing CA generation in NTAuth, not in AIA | Yes | Warning, `CONFIG_MISMATCH` | Confirmed for the AD fact; lifecycle marked Inferred | Observed cause "reinstalled with the same name" matches the lab | Two unsupported sentences (A5-09) |
| 5 | Both issuing CA generations V0.0 | Yes | Information | Referenced | Used as the observed reason in 4 | |
| 6 | NDES answers HTTP 500 | Yes | Fail, `SERVICE_FAILING` | Inferred, right | "Most common" (not observed): right. "Act now" | No severity (A5-16) |
| 7 | Web Enrollment 403, broken HTTPS, sign-in over HTTP | Yes for the first two; the third is not there today | Warning, `HTTP_401_403` | Inferred, right | Sensible | Three anonymous GETs today all answered 403 with no `WWW-Authenticate`: no sign-in is offered over HTTP, as the tool says. Its statement rests on one request |
| 8 | DCOM access denied shown as "RPC server unavailable" | Yes | Skipped, `PERMISSION_DENIED` | Inferred, right | Read-only steps; "Observed" mark too strong (A5-09) | The coverage list shows it as "Unreachable" (A5-04) |
| 9 | No PTR records | Yes (five hosts) | Information, `NOT_CONFIGURED` | Confirmed | none needed | |
| 10 | SAN alias with no DNS record | Yes | Warning, `DNS_FAIL` | Confirmed, right | Sensible. "Plan a fix" | |

False positives: **none** (1 Fail, 7 Warnings, all true). Missed outside the list: the overdue delta CRL of the issuing CA (A5-02).
Never an Inferred result shown as Confirmed.

## What is good and must not be broken

1. The write guard: one function, one folder (`src/Reporters/OutputFolder.ps1:62-96`), and the same test in the window helpers.
2. The LDAP gate and "trusted before followed" (`src/Model/HostScope.ps1:72-122`; `src/Analyzers/EndpointHealth.ps1:191-227, 733-770`),
   with the end-to-end credential recorder tests.
3. The one HTTP request function with credentials, proxy and redirects switched off in one place (`src/Probes/WebProbes.ps1:128-139`).
4. The SCEP request table that cannot send anything else (`src/Probes/NdesProbe.ps1`).
5. `PERMISSION_DENIED` as Inferred with the reason said in the evidence ("rests on the timing alone").
6. "Most common" when nothing was observed, on NDES, LDAP-only and Web Enrollment.
7. The coverage model and "Not covered by this tool" in `results.json` and the summary.
8. Verdicts per action ("Act now", "Plan a fix", "Accept and document", "Ask the PKI owner").
9. The welcome and error states, and the walkthrough pane with read-only checks and an owner on every fix.
10. The name guard (hook plus history scan) and the SHA-pinned, least-privilege Pages workflow.
11. A suite that is green in one process in under ten minutes and under 1.1 GB.

## Not checked, and why

- A fresh live run, and an administrator run: the session identity (see limits).
- Explain mode after a live run, cancel timing, print page count, History with many runs: they need the live window.
- Real high contrast (F-44) and a screen reader: need a human.
- Whether findings marked Closed* still behave as fixed beyond their tests.
- The owner's repository settings (branch protection, Dependabot alerts).
