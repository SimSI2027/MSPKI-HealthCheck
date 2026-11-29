# Audit 4 verification: the fix pass re-checked

- **Date:** 2026-11-29
- **Commit verified:** `d5a5bc3` (HEAD of `main`). Fix commits `a8a67d5` to `d5a5bc3`, against the Fix log of `docs/AUDIT-4.md`.
- **No product code was changed.** Only this file is committed. `ref/` was not opened.
- **Method.** Code reading of every fix diff; each fix's own tests run against the code of the commit **before** the fix (a detached
  worktree at the parent commit with only `tests\` taken from the fix commit), then at HEAD; mutation checks for the two guards that cannot
  fail on old code; an end-to-end probe of the away-from-the-office path through the real engine and the window's helpers (in-memory
  `example.test` certificates, loopback listeners); a code check of TESTING, README and the snapshot path; one full suite run. Worktree,
  probes and their output stayed in the session scratch folder and are not committed. Nothing here names a lab host, domain, account or person.

## Verdict in one line

Every Fix log item is fixed as stated and its tests fail on the old behaviour, and H-1 holds end to end. Three of the four release
conditions are met. **F-43 (the owner's keyboard-focus session) is not recorded as done**, so the conditions are not all met yet. The check
found three new Lows (V-1 to V-3) and three small gaps in the fixes (V-4 to V-6). None of them blocks the test round.

## 1. Fix log items

"Pre-fix" means the fix commit's tests ran on the parent commit's code. A failure counts only when it comes from the old **behaviour** (a wrong
status, text or count). A failure because a new function is missing does not count; where that happened, a behaviour probe was added.

| ID | Code verified | Pre-fix (fix's tests on parent code) | HEAD | Behaviour, not a missing name? |
|---|---|---|---|---|
| H-1 | `src/Analyzers/LocalEvidence.ps1:368-420`: problems ranked from the chain (`SIGNATURE_INVALID` Fail/High; `CHAIN_UNTRUSTED_ROOT`, `CHAIN_INVALID`, `CHAIN_PARTIAL`, expiry Warning), `$verified` gates `Confirmed`, the summary counts `need attention` and `verified`; topic `LOCAL_CERT_CHAIN` mapped in `Diagnosis.psd1`; GuiEntity note reworded | 11 of 11 chain cases **fail**: "Expected 'Fail' but was 'Information'" (and the same for every Warning case); ExpiredLeaf fails on the old "Only an AD CS Enterprise CA writes" | 11/11 pass | Yes: the old code returns Information/OK/Confirmed |
| M-5 | No link from a failed signature (`:405-415`); hygiene `chain engine` pattern; network-API ban on the three local-evidence files | "never creates an issuedBy link" **fails** ("got 1"); loopback test **fails** (status `OK`, not `CHAIN_PARTIAL`). The two hygiene tests pass on old code, as they should: old `src` did not call the chain engine | pass | Yes. **Mutation:** one `X509Chain` call planted in `LocalEvidence.ps1` at HEAD fails both "uses no forbidden pattern" for that file and the M-5 file test |
| M-3 | `Get-MspkiGuiSummaryHeadline` (`src/Gui/GuiSummary.ps1:30-44`): strips the exact `As of <AsOf>:` first, otherwise up to the first colon not followed by a digit; the window passes `ShownAsOf`, which is the same string it put in the headline | 5 of 6 **fail** (every time shape with a colon); the "without As of" guard passes on old code too, as it should | 6/6 | Yes: the old regex left "00 UTC: ..." |
| M-4 | TESTING.md and README rewritten (section 3 below) | 6 of 7 **fail** on the old documents (no page table, "never run against a real AD CS", "Ctrl+1 to Ctrl+8", "no `Add-Type`,"); "nine pages" reads the XAML and passes on both | 7/7 | Yes |
| M-2 | `Get-MspkiGuiSessionIdentity` / `Format-MspkiGuiShownPath` (`src/Gui/GuiView.ps1:920-960`); `-SnapshotMode` is passed only inside `if ($Snapshot)` (`Start-MspkiHealthCheckGui.ps1:105-111`), so a normal window is unchanged; frames.csv `SessionNames` | The fix's test **fails only because** `Get-MspkiGuiSessionNameList` does not exist yet, so this does not count | pass | **Behaviour probe** (planted `USERDNSDOMAIN`, the window built as `-Snapshot` builds it, welcome note, Environment panel and error checks): parent `431be63` shows the planted domain **3 times**; HEAD **0**, with the demo identity. Gaps: V-4 |
| M-1 | `site/index.html` og/twitter tags; generator label; regenerated `og-overview.png` | **fails**: `og:title` has no "simulated" | pass | Yes |
| L-1 | `src/Discovery/LocalEvidence.ps1:115-123` (`EventID` element text, `TryParse`), per-record try/catch and `Unread` counts (`:153-195`), the finding text | 4 of 4 **fail** (cast error on `Qualifiers`, a lost read, no count) | pass | Yes |
| L-2 | `src/Analyzers/LocalEvidence.ps1:295-302` | **fails** ("Certificate []") | pass | Yes |
| L-3 | `src/Analyzers/LocalEvidence.ps1:19-24` | **fails** ("no Lifecycle event") | pass | Yes |
| L-6 | `src/Analyzers/EnrollmentServices.ps1:77` (`Local:CEP:HKCU` is `Unverified`; `Policy:CEP:HKCU` stays `Authoritative`, which is right: users cannot write `HKCU\Software\Policies`) | **fails** (`Authoritative`) | pass | Yes |
| L-7 | `PkiContainers.ps1:45-47` (`ReadIssue`), `Invoke-MspkiDiscovery.ps1:102,136`, analyzer `:339-344`, `Get-MspkiGuiAdNotReadText` | 2 of 2 **fail** (`AdReadIssue` is null; "could not be read") | pass | Yes. Gap: V-5 |
| L-4 | `Get-TestPerfBudget` / `Measure-TestMedian`, `Perf` tags, the AST scan | The fix's `TestQuality.Tests.ps1` on the **old** tests: both scans **fail** and name exactly the audit's 14 lines | 4/4 | Yes. Gap: V-6 |
| L-5 | Planted-media self-test (the scan itself was already right) | passes on old code, as it should | 6/6 | **Mutation:** with the media exclusion widened to the host and address patterns, 3 of 6 cases **fail** (host in `.png`, address in `.mp4`, host in `.gif`), as the Fix log says |
| L-8 | `docs/DATA-MODEL.md`, `site/assets/app.js` How page | 2 of 2 **fail** | pass | Yes |
| L-9 | `.github/dependabot.yml`, `docs/DEMO-SITE.md` section 9 | 2 of 2 **fail** | pass | Yes. The owner's repository settings are not verifiable from here and are not a release condition |
| F-43 prep | `docs/TESTING.md:196-227` | **fails** (no checklist) | pass | Yes. The session itself: section 4 |
| `d5a5bc3` | The 300-object timeline budget now through `Get-TestPerfBudget`, tagged `Perf` | n/a (test-only change) | pass | It fixed the one instance; the scan still misses others (V-6) |

**Nearby regressions looked for:** the snapshot switch cannot leak into a normal window (above); the HKCU change does not touch Group
Policy entries; a fresh run's headline (no "As of") is left whole by M-3; the expired-leaf case stays `Confirmed` (only the expiry is the
problem, and that is certain); exit codes still follow the precedence 4 > 6 > 5 > 3 (a forged certificate gives exit 4). Found: V-1 to V-6.

## 2. H-1 end to end, away from the office

**Set-up.** The real `Start-MspkiHealthCheck` (no `-SkipNetwork`, as a laptop at home would run it). Every directory read failed with
`0x8007203A` ("server is not operational"). Every DNS, TCP, TLS, HTTP and time-limited call was recorded and refused. `CurrentUser\My`
held the test certificates, `LocalMachine\Root` an `example.test` root, and `LocalMachine\CA` its issuing CA, an expired CA and a look-alike
pair. Each leaf carried an Enterprise template extension, and AIA, OCSP and CDP URLs that point at loopback HTTP and LDAP listeners. The
event logs and registry were this computer's own (read-only). Then the window's helpers ran on each `results.json` (headline, score, tiles,
actions, executive summary), and `report.html` and `findings.csv` were read. One run per case, then one with all five. The same probe ran
on the pre-fix commit `b1be39a` as a control.

| Case | Pre-fix (`b1be39a`) | HEAD: finding | HEAD: links from the certificate | HEAD: window |
|---|---|---|---|---|
| Valid (issued by the trusted chain) | Information / OK / Confirmed | Information / OK / **Confirmed**, "chains to a trusted root ... every signature verified" | leaf to CA to root, `SignatureVerified`, Confirmed | 0 need attention; no action |
| Forged (CA's name and key id, attacker key) | **Information / OK / Confirmed**, 0 need attention | **Fail / SIGNATURE_INVALID / High / Inferred**, "not what it claims to be" | **none** (pre-fix: a link to the real CA) | Banner "Action needed, 1 failing"; action 1 "A certificate on this computer does not chain to a trusted CA here" (Bad); executive summary lists it; topic `LOCAL_CERT_CHAIN` |
| Wrongly issued (signed by the root key, names the issuing CA) | **Information / OK / Confirmed** | **Fail / SIGNATURE_INVALID / High / Inferred** | none | as Forged |
| Look-alike (a second CA with the same name and its own untrusted root; the leaf really comes from it) | **Information / OK / Confirmed** | **Warning / CHAIN_UNTRUSTED_ROOT / Medium / Inferred** | to the look-alike CA (its signature really verifies), then its untrusted root | 1 need attention; Warn action. See V-2 |
| Expired issuer (leaf in date, CA certificate expired) | **Information / OK / Confirmed** | **Warning / CHAIN_INVALID / Medium / Inferred**, "a CA certificate in its chain has expired" | leaf to expired CA to root, both verified | 1 need attention. Wording: V-1 |
| All five together | 0 need attention, every row OK/Confirmed | "5 certificate(s) with an Enterprise template (4 need attention)"; 1 verified to a trusted root | as above | "Action needed, 2 failing"; `report.html` and `findings.csv` carry the same codes and confidences |

**Nothing is downloaded.** In all twelve runs: **0** requests to the loopback HTTP listener, **0** LDAP connections, **0** recorded network
calls that name any URL from a certificate. The only calls the run made were the expected directory attempts (RootDSE and the other AD
reads, all refused) and one DNS identity lookup of this computer's own name. None of the four new `CHAIN_*`/`SIGNATURE_INVALID` paths
calls anything. The hygiene ban (M-5) and its mutation check (section 1) keep it that way. (The probe's refused DNS lookup shows as one
`INTERNAL_ERROR` in each run. That comes from the probe's own mock throwing a plain string, not from the product.)

**Honest?** Yes for status, confidence, the summary counts, the graph and the window: nothing unverified is `Confirmed`, every broken chain
counts in "need attention", and no link comes from a failed signature. One sentence is wrong (V-1). The headline stays "Only this computer
was checked ..." even when a forged certificate is found. The banner, the first action and the executive summary carry the failure, so that
is acceptable, but the headline could say so (polish).

## 3. README, TESTING and the snapshot path

**TESTING.md** (window first, 15 steps, the owner's checklist): every control, label and key it names exists in `src/Gui/MainWindow.xaml` or
the window code. Checked one by one: the welcome buttons, "Known after a run", the Environment badge, the nine pages with Ctrl+1 to Ctrl+9,
F5 / Esc / Ctrl+O / Ctrl+K / F6 / Alt+Left / Ctrl+F, the Explain toggle (book glyph, top right) and the theme button in the title bar,
"Held down by", "Partial score", the six area names, "How is this scored?", "Replay discovery", "Executive summary", the Findings chips and
lists, "Group by category", "Export filtered view", "Remove every filter", map zoom keys and "Only problems", Tree, "Copies at each
address", "As of the run", Chain, "Only objects that need attention", "What changed", "New problems", "Resolved", "Compare", "Clear the
search", the four tour stops and "Close the tour", the palette commands (`tour`, `executive`, `services`, `export`, `theme`), "What to do
about it", "Observed in this run", "Most likely" / "Most common", and "Not scored: Active Directory was not read". Step 14's quoted finding
text ("chains to a trusted root ... every signature verified") is the engine's own (section 2).
Nits: step 14.3 says the headline mentions VPN (the headline says "Connect to the domain network and run again"; only the summary finding
says "or VPN").

**README.md**: the window section, page table, run options (`ChkSkipNetwork`, `ChkProxy`, `ChkNdesAdmin`), `-NoOpen`, the
`executive-summary.html` file name, the theme commands and the Add-Type wording match the code. Nit: "Status" says the tool "passed its
fourth audit". The audit's verdict was "yes, with conditions", and one condition is still open (section 4).

**Snapshot identity.** Proven: in snapshot mode the welcome note, the Environment panel and the error checks show `ALCYONE\ops-analyst` /
`alcyone-orbital.example`. The planted session domain appears 0 times at HEAD (3 before the fix). `Format-MspkiGuiShownPath` masks the
profile folder in the output path and status bar. The History page lists only the forest on show, and its forest list stays closed in
frames, so earlier real runs in `out\` do not appear. Limits: V-4 (two raw paths). A snapshot made from a *real* `results.json` shows that
run's names by design. The entry script keeps every snapshot under `out\` and says so, and the public media come only from demo results.
So the snapshot output **cannot carry this session's identity from the demo data, except through a path under the user profile (V-4)**,
and frames.csv would flag that case.

## 4. Release conditions (AUDIT-4 "Ready for human testing?")

| # | Condition | Met? | Evidence |
|---|---|---|---|
| 1 | H-1 fixed: grade the local chain, `Inferred` unless it verifies to a trusted root, links only from verified signatures, with tests | **Yes** | Section 1 (11 cases fail pre-fix, pass at HEAD) and section 2 (end to end through the engine, reports and window; nothing downloaded). V-1 is a wording Low, not a grading error |
| 2 | M-4 for TESTING.md at least: the steps match the current window and cover away from the office, Explain, Learn, the tour, the executive summary and a keyboard-only pass | **Yes** | Section 3; docs test fails on the old documents |
| 3 | M-3 fixed with a test | **Yes** | Section 1 |
| 4 | REVIEW-FINAL's gate: the owner's keyboard-focus session (F-43); F-44 may follow if the owner accepts it in writing | **No** | The checklist is ready (`docs/TESTING.md:196-227`), but **nothing records the session as done**: `docs/REVIEW-FINAL.md:379` still says "Owner", and no "F-43 done" with a date exists anywhere. There is **no written acceptance** for moving F-44 into the round (`docs/REVIEW-FINAL.md:380`) |

Also outstanding, though not a release condition: the Fix log asks for two clean full suite runs; this check made the first (1943/1943, see Runs), and one more is owed.
"Before any new public media or demo build: M-2 and M-1": both done (section 1); V-4 should go with them.

## 5. New findings of this check

| ID | Severity | Where | What | Fix |
|---|---|---|---|---|
| V-1 | Low | `src/Analyzers/LocalEvidence.ps1:390` (`$chainWords`) | A certificate whose chain ends at a trusted root with **every signature verified** but that is **not verified overall** because a CA certificate has expired, or the certificate is not yet valid, gets the sentence "It chains to a trusted root in this computer's stores, **but a signature could not be checked here**". That is false: every signature was checked, and the links say `SignatureVerified`. Shown end to end for the expired issuer, and by reading the code for not-yet-valid. Status and confidence are right. The H-1 test matches only "has expired" / "not valid before", so it missed this | Use "but a signature could not be checked here" only when a step is `Unchecked`; otherwise "every signature verified". Add an assertion to the ExpiredIssuer and NotYetValid cases |
| V-2 | Low | the graph and map, away from the office | A look-alike CA (same subject as the real issuing CA, other key) and its untrusted root appear as nodes with the **same display names** as the real CA and root ("Example Verify Issuing CA" → "Example Verify Root CA"). The leaf's link to the look-alike is correctly `Confirmed` (its signature verifies), and the finding says the root is not trusted, but the map cannot tell the two chains apart | Mark a CA certificate whose chain ends at an untrusted root on its node (for example "root not trusted here"), or show a short thumbprint when two CA nodes share a name |
| V-3 | Polish | `src/Gui/GuiMission.ps1:267` | Away from the office, the headline is the same whether or not a local certificate failed. The banner, the first action and the executive summary do carry it | Optional: "...; 1 certificate on this computer needs attention" |

## 6. Gaps in the fixes

| ID | Severity | Fix | Gap |
|---|---|---|---|
| V-4 | Low | M-2 | Two shown texts skip `Format-MspkiGuiShownPath`. The earlier-run note (`src/Gui/GuiApp.ps1:1053`, the full `results.json` path, visible in every frame of an opened run) and the History empty / unreadable texts (`src/Gui/GuiHistoryPage.ps1:98-99`, the raw output folder). A results file or output folder under the user profile would put the user name into frames. frames.csv `SessionNames` counts `USERNAME` and would flag it, and the public media crop excludes the note today, but the Fix log's "a path cannot carry the user name" is not yet true. The name list leaves out `COMPUTERNAME` (no window text shows it before a run today) |
| V-5 | Low | L-7 | The tiles, the no-CA card and the local findings tell "refused" from "unreachable", but three window texts still say "could not be read ... Connect to the domain network" when AD refused the read: the headline (`src/Gui/GuiMission.ps1:267`), the PKI services note (`src/Gui/GuiEntity.ps1:565`) and the map subtitle (`src/Gui/GuiMapView.ps1:625`) |
| V-6 | Low (tests) | L-4, `d5a5bc3` | The AST scan treats an assertion as timed only when the left-hand variable's name contains `Ms`, `Milliseconds`, `Seconds` or `Elapsed`. `d5a5bc3` renamed one variable (`$best` to `$bestMs`) instead of widening the scan, so **three bare wall-clock budgets remain, untagged:** `tests/GuiHistory.Tests.ps1:185` (`$best | Should -BeLessThan 3000`) and `tests/GuiMap.Tests.ps1:247-248` (minimum of stopwatch samples `-BeLessThan 300`). They can fail under load, as the Fix log's run 1 did | Detect a timed assertion from a stopwatch, `Measure-Command` or `ElapsedMilliseconds` in the same `It` block (not from the name), and fix the three |

## Runs

| Run | Result |
|---|---|
| Pre-fix runs of each fix's tests (worktree at the parent commit, tests from the fix commit) | H-1/M-5 13 failed; M-3 5; M-4 6; M-2 1 (missing function, replaced by a probe); M-1 1; Lows 9 of 9; L-4 2; L-8 2; L-9 2; F-43 1 |
| The same tests at HEAD | all pass (H-1/M-5 111, M-3 6, M-4 7, M-2 1, M-1 1, Lows 9, L-4 4, L-5/L-8 8, L-9 2, F-43 1) |
| Mutation checks | M-5: a planted `X509Chain` fails 2 tests. L-5: the widened media exclusion fails 3 of 6 |
| Behaviour probe M-2 | parent: planted domain shown 3 times; HEAD: 0, demo identity shown |
| End-to-end H-1 (scratch, 12 engine runs, pre-fix and HEAD) | Section 2; 0 HTTP requests, 0 LDAP connections |
| Full suite at `d5a5bc3` (Pester 5.7.1, Windows PowerShell 5.1, private-list history scan on) | **1943 run, 1943 passed, 0 failed, 0 skipped** (379 s; free memory about 2.4 GB of 6.6 GB). This is the first clean full run after the fix pass; the Fix log asks for two |

Release conditions met: no. Missing: F-43, the owner's keyboard-focus session, is not recorded as done (and F-44 has no written acceptance for the round); also outstanding but not a condition: the second clean full suite run (the first passed 1943/1943 here).

## Fix log (2026-11-29)

Each fix has a test that fails on the old behaviour (run against the code before the fix: `src` stashed, the new tests kept) and passes after.

| ID | Fix | Commit | Test (red on the old code, green after) |
|---|---|---|---|
| V-1 | `src/Analyzers/LocalEvidence.ps1`: "but a signature could not be checked here" only when a chain step really is `Unchecked`; a chain to a trusted root with every signature valid but an expired CA or a not-yet-valid certificate now says "every signature verified; only the dates are wrong". Status and confidence unchanged (`Inferred`) | `4e64825` | `tests/LocalEvidence.Tests.ps1` "V-1: ExpiredIssuer / NotYetValid ..." (old: "could not be checked" matched, 2 failures) |
| V-2 | Engine: a CA certificate in a chain that ends at an untrusted root gets `Trust` = "Untrusted look-alike" (another certificate with the same name chains to a trusted root here) or "Root not trusted here", a `TrustNote` and its thumbprint; the finding names the look-alike with its short thumbprint. Map (`GuiMap.ps1`, `GuiMapView.ps1`): its own node (never merged with the real CA's), "Untrusted look-alike" as the amber second line, a dashed ring, at least a Warn tone and badge, and the note in the tooltip. Details (`GuiEntity.ps1`, `MainWindow.xaml`): an amber pill and an amber block at the top, and the copied text. Snapshot `out\v2\frames\30h-map-fit-all.png` (a planted look-alike pair in the demo world; not committed) shows the two pairs apart | `4e64825` | `tests/LocalEvidence.Tests.ps1` "V-2: a look-alike CA and its untrusted root are told apart ..." (real and look-alike chains end to end: finding text, graph, 4 separate map nodes, pane; old: "untrusted look-alike" missing) |
| V-4 | `Get-MspkiGuiEarlierRunNote` and `Get-MspkiGuiHistoryEmptyText` (`GuiView.ps1`) put the results path and output folder through `Format-MspkiGuiShownPath`; the "results could not be shown" state text too (`GuiApp.ps1`) | `4e64825` | `tests/Audit4.Verify.Tests.ps1` "V-4": the texts in snapshot mode with a path under the profile, and a source check that no shown text formats `$g.OutputRoot` or `$data.ResultsPath` raw (old: 4 places flagged) |
| V-5 | One shared reason, `Get-MspkiGuiAdNotReadReason` (`GuiModel.ps1`): refused gives "Active Directory refused this account the read of the PKI configuration (permission denied)" and "Ask the directory owner ...". Used by the headline, the score's reason, the PKI services card and summary line, and the map subtitle (`Get-MspkiGuiMapSubtitle`) | `4e64825` | `tests/Audit4.Verify.Tests.ps1` "V-5": every text says "refused this account", none "domain network"; away from the office unchanged; a source check that no window file but the shared one writes "Connect to the domain network" (old: the headline text failed, and 3 places flagged) |
| V-6 | `tests/TestQuality.Tests.ps1`: a timed assertion is now found by **usage**: the value reads a clock (Stopwatch, Measure-Command, `.Elapsed`..., a date difference) or comes from a variable or property assigned from one (followed through assignments; properties the product fills from a stopwatch are learnt from `src`). The three bare budgets (`GuiHistory.Tests.ps1:185`, `GuiMap.Tests.ps1:247-248`) go through `Get-TestPerfBudget` and carry the `Perf` tag | `4e64825` | "V-6: the scan finds a budget by how the value was measured ..." (planted cases with neutral names, and counts left alone); on the old tests the scan names exactly the three lines. The new scan still finds every budget the old one did; it drops one false hit (`GuiMission.Tests.ps1:213`, an animation order, not a measured time) |
| V-3 | Not changed (Polish, optional). The banner, the first action and the executive summary carry a failing local certificate | | |

## Release conditions after the fixes (2026-11-29)

Condition 4 is now met: the owner's keyboard-focus session (F-43) is recorded as done on 2026-11-29 (light, all 15 steps OK; dark,
steps 1, 6 and 12 OK; `docs/REVIEW-FINAL.md` §12), and the owner accepted in writing that the real high-contrast check (F-44) is done
during test round 1 (it stays pending and is a task and an exit criterion in `docs/TEST-ROUND-1.md`). All four release conditions are met.
