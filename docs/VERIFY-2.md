# VERIFY-2: independent verification of FIX-7 to FIX-11, LAB-5 and GUI-7 (2026-12-07)

This is a findings report only. No product code, test, catalog entry, entry state, version or tag was changed, and nothing was fixed.
Every "Done", "closed", "proven" and score written by FIX-7 to FIX-11, LAB-5 and GUI-7 was treated as a claim to test. The builders'
private ledgers were not read. Lab changes were made only for the three live cycles of Part C. Each change was first written down with
its exact restore command, then restored and checked. The real-name ledger is kept outside the repository.

Generic names (`docs/NAMING.md`):
- `web01` is the computer the tool runs on, as in VERIFY-1.
- `root-ca01` (Example-Root-CA) and `sub-ca01` (Example-Sub-CA) make up the legacy hierarchy.
- `sub-ca02` is Example-Sub-CA2.
- `sub-ca03` is Example-Sub-CA3, in `branch.example.test`.
- `cepces01` serves the enrolment web services through `enroll.corp.example.test`.
- `ndes01` is the NDES server.
- `CORP\std-user` is the normal account of the scheduled task.

Commit under test: **`957d109`**. GUI-7's frame set was rendered from `6c2ebda`. Only `docs/` changed between the two, so the frames
show the code under test.

## Verdict

**Not ready for a test release.** Two High findings block it. Both are small:

- **V2-01. The D28 boundary has a one-click hole.** When a results file is opened from disk, "Open report" stays enabled, both on the
  button and as the palette's "Open the HTML report". It opens the `report.html` beside the file, and that report prints the full
  text of every fix script the earlier run offered. This happens with the app's own earlier save, with an edited file, and with a
  foreign file. It was proven live in the real window.
- **V2-02. W-19 is not closed.** Discovery map nodes read `System.String[]` in place of the part of the address that tells them
  apart. It shows in live runs and in loaded runs, for both accounts.

Everything else that FIX-7 to FIX-11 and LAB-5 mark closed holds, with the exceptions listed under Part B:
- The D28 gate inside the window held on every in-window path: 9 file states, plus a live control.
- D34 held for steps (b) and (c), and for its control, for both accounts.
- D23 cause gating held on every offer seen.
- All three live cycles passed: RP-28, RP-35 and RP-42.
- The full suite was green: 4,070 run, 0 failed.

Once V2-01 and V2-02 are fixed and re-proven, the build is ready for a test release. The Medium items below can ship as known issues.

## Findings

Severity follows the session prompt. "Reachable" means a user of the product can meet the finding in normal use.

| # | Severity | Reachable | Finding | Evidence |
|---|---|---|---|---|
| V2-01 | **High** | Yes, both accounts, one click | **D28: "Open report" hands out fix-script text from a file opened from disk.** `BtnOpenReport` (`src/Gui/GuiApp.ps1` near 2671), `Update-MspkiGuiReportButton` (near 1460) and the palette action `report` (near 2278) open `Data.ReportPath`, the `report.html` beside the opened results file. None of them asks whether the run on show is live. The engine's HTML report prints each offered script in full (`<pre class="fxs">`). Removal scripts are never printed. The window then hands script text to the user from the app's own earlier save, from another account's or another computer's folder, or from any `report.html` placed beside a results file. `Fix7.LiveOnly` does not see this: its own-file case has no report beside it. | **Live, real window, off-screen.** A private test run through the suite harness: 1 test, passed, 2 min 17 s, leftover check clean. It made a live run, then opened 3 file kinds (own, edited, foreign) in 3 ways each (Open results, History, background open). In all 9 states every in-window script path was off: no sheet, no card, no palette entry, no file saved, and the read-only bar on show. In all 9 states "Open report" was **enabled**, and the report it opens held **2 full script blocks** (RP-42). The GUI-7 frames of both accounts show the same: the button is enabled beside the read-only bar. |
| V2-02 | **High** | Yes, every run with two same-kind addresses on one host | **W-19 is not closed in the window: "System.String[]" on Discovery map nodes.** `Get-MspkiGuiMapDistinctPart` returns `, $c`. Its caller (`src/Gui/GuiMap.ps1` near 440) wraps that return in `@()`, so `$part.Count` is 1 and `$part[0]` is a string array. The label becomes "CDP over LDAP · System.String[]". `Gui7.Defects` tests only the function on its own, never its caller. | Frames `30-map` of `user-light-fhd` and `admin-light-fhd` (loaded runs). Frames `03c-live-probing` and `03e-live-motion` show it on the live map ("CEP over HTTPS · <host> · System.String[]"). Reproduced in a plain shell: count 1, element 0 = `System.String[]`. |
| V2-03 | Medium | Yes, administrators in Windows high contrast | **The "Administrator" badge in the title bar is unreadable in high contrast.** A DataTrigger in `MainWindow.xaml` near 884 sets a fixed background `#3A2D57`. The word keeps `{DynamicResource B.OnHeader}`, which in high contrast is the system text colour (black). Measured contrast: 1.63:1. GUI-7's claim that "665 colours are all system colours" covers only the new screens; this badge is older. | Frames `90`, `92`, `93` and `94` of the `admin-*` sets (a crop is kept privately). |
| V2-04 | Medium | Yes, any user who lists an address | **The watch-list changes the PKI health score and the exit code.** Watch findings have category `Identity`, which counts in the score's Publication area (`src/Gui/GuiMission.ps1` 5-14). "Score over time" groups runs by account and rights only (V1-05), not by watch-list. A watched Warning also raises the exit code to 3. So listing a third-party web site can make the PKI look less healthy, and the trend then compares runs that differ only in the watch-list. | Computed with the product's own score function on a real administrator results file: one watched Warning moves Publication from 81 to 73 and the overall score from 86 to 85. The live D34 run that listed an address on port 8443 (timeout) ended with exit 3 from that Warning. |
| V2-05 | Medium | Yes, administrators and normal users | **RP-42's offer is inconsistent across findings that rest on the same fact.** `src/Analyzers/CertPublishers.ps1` 81-94 reads one fact: the CA's computer account is not a direct member of the other domain's Cert Publishers. A CA whose templates store nothing in AD gets Information / Confirmed, the cause is stamped, and RP-42 is offered. A CA that does publish such templates (`sub-ca01`, the case that matters and the Overview's "Plan a fix" item) gets Warning / **Inferred**: no cause is stamped and no script is offered. The "Inferred" is about the impact, not about the membership read. Not a safety issue: the gate errs on the side of offering nothing. | Baseline runs of both accounts: two such findings are Information / Confirmed with RP-42 offered; the `sub-ca01` finding is Warning / Inferred with no offer. The same holds in FIX-11's final runs. |
| V2-06 | Medium | Yes, for the Offerable RP-21 and RP-22 | **D32 is not met by RP-21 and RP-22, and FIX-8 says otherwise.** Both take a full IIS configuration backup (`pki-mime-*`, `pki-escaping-*`, printed, and the script stops if the backup fails). Neither writes the D32 folder, and neither has `-BackupPath`. `docs/FIX-8.md` line 86 says they "take no backup", and its DM-2 says D32 covers "all 42 entries with a backup". | The catalog read as data: no D32 block, no `-BackupPath`, an IIS backup present in both. Read-only on `web01`: 8 of these backups from earlier cycles are still in `inetsrv\backup`. |
| V2-07 | Low | Lab only | **IIS configuration backups left by FIX-8's cycles undo V1-14's clean-up.** `root-ca01` holds 4 from 2026-12-06 (`OcspPoolFix-*`, `WebEnrollSsl-*`) and `cepces01` holds 4 (`EnrollWebPoolFix-*`, `EnrollWebEpaFix-*`). `web01` holds 13 older ones from BUILD-2, FIX-4 and NIGHT-1, outside V1-14's scope. The D32 folders are empty on every host. | Read-only listings on each host. This session's own backups were removed after each restore check. |
| V2-08 | Low | Yes | **D34 checks only the first listed address per host.** In `src/Analyzers/Ndes.ps1` near 886, a host already checked is skipped. A wrong first entry (a bad port) hides a right second entry, so the result depends on list order. | Live, administrator: with `ndes01:8443` listed before the correct address, the correct one was ignored and the host stayed probable. With the correct address alone, the host was "Confirmed through an address you listed". |
| V2-09 | Low | Yes, at 125 % and 150 % and at the minimum size | **Map overlays.** At 125 % the minimap is on show and covers the label of the Active Directory node at the right edge (W-22 rule: "less than a tenth of the view"). At 150 % and at the minimum size, the top node of the map's right column is half under the filter bar. | Frames `admin-light-s125/30-map`, `*-s150/30-map` and `*-min/30-map`. |
| V2-10 | Low | Yes, rare (a CA service in a pending state) | **The settle wait (D37) covers starts only, not restarts.** RP-07, RP-08, RP-26 and RP-36 restart CertSvc with `Restart-Service`, with no pending-state check and no time limit. RP-07 and RP-26 then check only that the service is Running after 5 s, without asking the CA. FIX-10's race scan listed starts only. | The catalog scan; the script texts. |
| V2-11 | Low (known, ROADMAP F11-2) | Yes | **20 of the 24 Offerable entries end "not fixed" with `throw`.** The user sees a red PowerShell error record instead of a plain "Result:" line. D38's convention is applied to five entries only. | The catalog scan. |
| V2-12 | Low (defence in depth; confidence medium) | Needs a local user to act first | **D32 uses an existing backup folder as it is.** Any local user can create `%ProgramData%\MSPKI-HealthCheck\Backups` before an administrator's first fix. If they do, they own the parent folder. They can then rename or replace the protected folder a script makes, and so change what an undo reads. In the lab the parent has the protected list (Administrators and SYSTEM), because a script made it first. | The D32 block's text; the ACLs read on `web01` and `cepces01`. |
| V2-13 | Low | Yes | **RP-03: three values are left to fill and nothing is filled from the finding (W-12, G7-1).** Could a copied script mislead or harm? Placeholders do not parse, so an unfilled script fails before any change. The script only adds; it refuses a name that exists. Typing the full name as Alias creates `<alias>.<zone>.<zone>` and still says "Result: fixed". That is **misleading but not harmful**: one stray CNAME is added, and its own undo removes it. | The script text. Recommendation: fill Alias and ZoneName from the finding, and refuse an Alias that already ends with the zone. |
| V2-14 | Low (an earlier build's behaviour) | Yes | **The OCSP response-cache note moves the exit code of a healthy PKI.** Ten minutes after a Windows Online Responder made its cached answer, the cache check adds Information / `STALE_DATA` (`EndpointHealth.ps1` near 778). Any non-OK Information gives exit 2 (`ExitCode.ps1` 127). A PKI with no other issue therefore moves between exit 0 and exit 2 from one run to the next. | Every restore-check run of this session differed from the baseline by this one line only ("produced 12 / 19 / 25 minutes before"). |
| V2-15 | Low | Yes | **G7-2, "Issued certificates" with no rows at 1920 x 1080.** A tester **would notice** it, but as a designed empty state, not a fault. A centred icon, three lines and "Open run options" sit in a large panel. The more noticeable thing is that the details pane beside it repeats the same title and says more. | Frames `issued-notrequested-*-fhd`. Owner to judge (keep, or drop the repeated title in the pane). |
| V2-16 | Info | Remoting only | **RP-28 shows a raw exception when run over remoting.** The pool account check printed "account not checked (Exception calling "FindOne" ... An operations error occurred.)", because a remoting session has no credentials to pass on to AD. The sheet says to run the script in an elevated window on the server, and the fix itself succeeded. | The live RP-28 cycle, Part C. |
| V2-17 | Info | No (frame tooling) | **Staging artefacts in the GUI-7 frame set, not in the window.** The administrator sets' welcome, running and error frames show "Standard user" and the demo identity. `fix-30` and `fix-34` show RP-04's thumbprint as unfilled, because the staged target is a bare thumbprint where FillFrom expects `Name (THUMB)`. The `60-no-ca` frame shows "No Enterprise CA" beside CA certificates and addresses. | The frames named. |
| V2-18 | Info | Yes | **D34 step (b) proves only the scheme and port that were listed,** but the host's "Referenced" origin then applies to every address of that host. This is as D34 is written. | `Ndes.ps1` 860-898. |

## Kind of session for each Blocker or High

| # | Session | Why |
|---|---|---|
| V2-01 | **Opus High** (GUI safety boundary) | Small code change: "Open report" off (button and palette) unless `Test-MspkiGuiLiveShown`, or a rebuilt `-SavedReport` copy with no script text. Needs a red-then-green window test that puts a `report.html` with script blocks beside own, edited and foreign files. Re-run `Fix7.LiveOnly`. |
| V2-02 | **Sonnet Medium** (mechanical) | One line in `GuiMap.ps1` (do not wrap the `, $c` return), plus a test that calls the caller and reads the node labels on a run with two same-kind addresses on one host. |

## Part A: the safety boundary

**D28** (the prompt's D27; the owner's live-run-only decision):
- **Code.** `Test-MspkiGuiLiveShown` compares `ReferenceEquals(Data, LiveData)`. `LiveData` is set only when a run of this window completes. The sheet, card, map, palette, pane and job paths all pass through it or carry `-SavedReport`.
- **Live (real window).** A live run offered RP-42 for the two Confirmed Cert Publishers findings: sheets of about 7,800 characters, two cards, two palette entries. Then the own, an edited and a foreign file were each opened by Open results, by History and by the background open. In all 9 states:
  - nothing was offered: no fix map, chip, Overview line or palette entry, no sheet, card or fix button;
  - Save, Copy script and Copy command wrote and copied nothing;
  - the read-only bar was on show.
- The edited file carried invented confirmed causes, a CA retirement among them; nothing was offered for them. The foreign file was the normal user's run with a confirmed listed address.
- **One path breaks it: V2-01.** The removal sheet was not reachable live (no removal entry is Offerable); `Fix7.LiveOnly` covers it with entries made Offerable in memory, and it holds.

**D34** (listed address):
- (c), host mismatch: listing the SCEP path on `enroll.corp.example.test` gave "not applicable", and nothing was sent for NDES. Both accounts.
- (b), no NDES answer: `ndes01:8443` timed out, so the host stayed probable. Both accounts.
- Control: the correct address alone gave "Confirmed through an address you listed". Both accounts.
- (a), name not resolved: cannot be made to fail without a DNS change, which is not allowed in this session. Judged from code and tests: the unresolved-host path sends nothing and says which step failed.
- **From a loaded file:** the foreign file in the D28 test was this confirmed run. Its card is shown as the run's record and nothing is offered.
- Gap: V2-08.

**D23** (confirmed cause only):
- `Get-MspkiFixScriptMatch` requires all of: state exactly Offerable; a finding that is not Pass or Not applicable; the entry's cause among the finding's `ConfirmedCauses`; and, for removal entries, a related CA.
- Every offer seen this session carried its confirmed cause. That covers 20 tool runs (12 administrator, 8 normal user) and the live window. Every finding without one (for example V2-05's Warning) was offered nothing.
- No path was found that offers a script whose cause the run did not confirm.

## Part B: what FIX-7 to FIX-11 and LAB-5 mark closed

| Item | Claimed | Verdict | Evidence |
|---|---|---|---|
| V1-01 / D28 (FIX-7) | Done | **Not closed**: V2-01 | Part A |
| V1-25 (FIX-7) | Done | Closed | Normal-user frames `45-pki-hierarchy`: "Healthy · needs rights"; suite |
| V1-05 (FIX-7) | Done | Closed for account and rights; the watch-list is not separated (V2-04) | GuiMission; Overview frames: score "or lower" with what was not read (D27 holds: user 89 "or lower", administrator 86 "or lower") |
| V1-18, V1-19, V1-20, V1-15, V1-22 (FIX-7) | Done | Closed | Code read; suite green; V1-22's RP-24 is reachable again through D31 |
| W-32, V1-11/13/16/21/23, V1-06/07, V1-30, V1-31 (FIX-7) | Done | Closed | Suite (the 50 ms tests passed this run) |
| V1-17 (FIX-7) | Checked | Closed | Every commit author and committer is ED with a noreply address |
| V1-14 (FIX-7) | Done | **Undone** by later cycles: V2-07 | Read-only host listings |
| D31 / RP-24 (FIX-8) | Done | Closed | IIS read only on hosts this run shows serving a PKI address; evidence only, no finding of its own, so no exit-code effect; "Could not check" when unreadable |
| V1-08 / D32 (FIX-8) | Done for all 42 | **Closed except RP-21 and RP-22**: V2-06 | Catalog scan. Live: RP-28, RP-35 and RP-42 each wrote and printed `RP-xx-<time>` with a protected Administrators and SYSTEM list |
| V1-09 (FIX-8) | Done | Closed | RP-35's risk guard let a plain web server template through (live) |
| V1-12 (FIX-8) | Done | Closed | The "Decide" parameter kind (RP-41 is Withdrawn) |
| V1-02 / V1-03 / V1-04 (FIX-8) | Rebuilt, states kept | Rebuilt as described (text read). Not cycled here: RP-29 needs SPN-side work and RP-33/37 need a ghost CA, neither allowed in this session | Catalog text |
| D33 states (FIX-8 to FIX-11) | As recorded | Holds | Catalog data compared commit by commit: after FIX-8 only RP-17 (LAB-5), RP-15 and RP-01/19/24/28 (FIX-11) changed, and GUI-7 changed no entry |
| L5-G3 / D34 in the engine (FIX-9) | Done | Closed, with V2-08 | Part A |
| F9-2, F10-2 / D37 (FIX-10, FIX-11) | Done | Closed for RP-01/19/24/28; restarts not covered (V2-10) | RP-28 live: the settle block runs before any change; exit 0 for fixed and for nothing to do |
| D38 exit codes (FIX-11) | RP-01/15/19/24/28 | Holds for those five; the rest is F11-2 (V2-11) | Catalog scan |
| LAB-5 watch-list | Done | Works; it moves the PKI score and the exit code (V2-04) | Live D34 runs; pure score computation |
| LAB-5 harness desktop size | Done | Holds | This session's suite on 3840 x 1080 |

**Regression hunt:**
- Account mixing: no mixing found, apart from the watch-list in the trend (V2-04).
- Exit-code rule: D19 and D27 hold. Normal-user runs end 3, not 5 or 6, while the CA-side settings stay unread. The CES pool fault ends 4 for both accounts.
- "Could not check" against real state: none wrong.
- D31 scope: held.
- New: V2-14 (time-moving exit code). It predates FIX-7 and is not a regression of these sessions.

## Part C: the catalog

**Offerable (24):** RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, 22, 24, 26, 28, 34, 35, 36, 42. Each was read as data.

| Check | Result |
|---|---|
| Cause gating | Every Offerable entry names one cause the engine stamps; the gate is D23 (Part A) |
| Backup location and access (D32) | 22 have the D32 block, with `-BackupPath`, the protected access list, the printed path, and a stop before any change when the backup fails. RP-21 and RP-22 do not (V2-06). The access list was seen live: Administrators and SYSTEM only, inheritance off |
| Settle wait where a script stops or starts something | Present in RP-01, 15, 19, 24 and 28. Absent for the CertSvc restarts in RP-07, 08, 26 and 36 (V2-10) |
| Exit codes (FIX-11's five) | Present and correct in RP-28 live (0 and 0) |
| Plain messages | One "Result:" line in every entry. 20 entries give it through `throw` (V2-11); RP-28 can print a raw exception over remoting (V2-16) |

**RP-03:** see V2-13. Not harmful, but misleading when the full name is typed. Keep Offerable, and fill Alias and ZoneName from the
finding (G7-1).

**Live cycles.** HEAD's last three hex digits are `f72` = 3954. 3954 mod 24 = 18 gives RP-26, RP-28 and RP-34. Two of those were skipped
because their fault or fix touches an item the prompt says never to change:
- RP-26 changes a CA-wide policy setting.
- RP-34 changes IIS authentication.

The walk went on in id order and also skipped RP-36, which changes a CA-wide policy flag.

| Entry | Fault (one component) | Detected (both accounts) | Top cause real? | Fix by the copied script | Restore |
|---|---|---|---|---|---|
| RP-28 | `WSEnrollmentServer` pool stopped on `cepces01` | 3 CES Fail `HTTP_500`, Confirmed, cause `ces-pool-stopped`, exit 4 | Yes ("pool stopped", observed) | Nothing to fill. Run on `cepces01`: exit 0, "fixed", pool Started. Both accounts clean, exit 3. Second run exit 0, "nothing to do" | Host state equal to before. The script's IIS backup, its D32 folder and the copied script removed. Administrator run equal to the baseline apart from V2-14 |
| RP-35 | `Example-TLSWebServer` taken off `Example-Sub-CA2`'s template list. `web01` holds a certificate of it, and no other CA publishes it | Warning `NOT_CONFIGURED`, Confirmed, cause `template-unpublished-in-use` | Yes ("removed from its CA's list") | One value to fill (CAName). Exit 0, "fixed". Both accounts clean. The printed Undo line was proven, then refix exit 0, then second run "nothing to do" | List set-equal to the backup. Two D32 folders removed. Baseline match apart from V2-14 |
| RP-42 | Already present in the baseline: `Example-Sub-CA2` is not in `branch.example.test`'s Cert Publishers | Information `CONFIG_MISMATCH`, Confirmed, cause stamped | Yes | Nothing to fill. Exit 0, "fixed". Both accounts Pass. Second run "nothing to do" | Member removed. List equal to the backup. D32 folder removed. Baseline match apart from V2-14 |

**Recommended states** (the owner decides; D33 applies to each):

| Entry | Now | Recommended | Why |
|---|---|---|---|
| RP-29 | Under revision | **Under revision** | Rebuilt (V1-04), but it has no independent live cycle; its cycle touches SPN and delegation settings |
| RP-33 | Withdrawn | **Withdrawn** | The engine never stamps `ces-host-retired`, so it could not be offered anyway |
| RP-37 | Withdrawn | **Under revision**, then Offerable after a ghost-CA cycle of the build that fixes V2-01 | Rebuilt (V1-02: it refuses while AIA, KRA, CDP or NTAuth objects remain). D28 now keeps removal scripts away from files opened from disk, apart from V2-01's path, and removal scripts are never printed in reports |
| RP-38, RP-39, RP-40 | Under revision | **Offerable after one ghost-CA cycle each**, on the build that fixes V2-01 | D28 closes V1-01's exposure in the window. Removal entries still need D25's positive proof and the typed confirmation, and are never one-click |
| RP-41 | Withdrawn | **Under revision**, then Offerable after a cycle | V1-12 is fixed (the "Decide" switch is shown and counted) |
| RP-21, RP-22 | Offerable | **Under revision** until they write the D32 folder, unless the owner rules that IIS's own backup store satisfies D32 for IIS-only changes | V2-06 |
| RP-28, RP-35, RP-42 | Offerable | **Offerable** | Passed live cycles in this session |

## Part D: the window

Read from `out\review-set\gui7-20261207-214331` (rendered from `6c2ebda`, the code under test). 138 frames were opened, within the limit
of 450. They cover every page and dialog of the `user` and `admin` sets in Light and Dark, the high-contrast frames 90 to 94 of both
accounts, all four `fix-*` sets, the five `issued-*` states, the `certs` screens, and the 125 % and 150 % sets. GUI-7 scored no line
itself ("Not scored here"), so each score below is set against FINISH-1's last scores and against what GUI-7 says it closed.

| # | Line | FINISH-1 | VERIFY-2 | Why, against GUI-7's claims |
|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | The read-only bar sits above every page without pushing the Overview's headline off the first screen. One filled action per sheet |
| A2 | Alignment and spacing | 8 | 8 | W-09, W-13 and W-20 are gone in the frames. The Overview action text still wraps around its pill at the minimum size |
| A3 | Typography | 7 | 7 | W-15 and W-16 hold (common names, break hints). Issued names still end in an ellipsis at the minimum size |
| A4 | Colour and contrast | 8 | **7** | V2-03: the Administrator badge is unreadable in high contrast, on every page. GUI-7's "system colours" claim is true for the new screens only |
| A5 | Information density | 7 | 7 | Eight Findings rows at the minimum size, with the one-line bar (GUI-7 section 3). The walkthrough at the minimum size is a wall of text |
| A6 | Control consistency | 8 | 8 | W-17 holds (lock = needs rights, a separate glyph for "not available here"). W-11 holds |
| A7 | Iconography | 8 | 8 | No new icon meaning |
| A8 | Empty, loading, error, partial states | 8 | 8 | The partial score says what was not read. G7-2 is a designed state (V2-15). The error page has its actions first (W-20) |
| A9 | Data readability | 8 | **6** | V2-02: the W-19 change, meant to tell nodes apart, prints a type name on the map's labels, live and loaded. At 150 % and at the minimum size the right column's top node is half under the filter bar |
| A10 | Polish | 7 | **6** | GUI-7 says every A10 item is closed. Seen: `System.String[]` (V2-02), the minimap over a label at 125 % (V2-09), the cut node (V2-09), the high-contrast badge (V2-03) |
| B1 | First-run clarity | 8 | 8 | Welcome is centred (W-21). The read-only bar says in one line why scripts are off |
| B2 | Findability | 8 | 8 | The palette reaches the watch-list, rights and thresholds |
| B3 | Task-completion speed | 8 | 8 | Unchanged (the harness's key counts) |
| B4 | Error recovery | 8 | 8 | A refused threshold is marked with its reason (`49f`) |
| B5 | Feedback and responsiveness | 7 | 7 | The Overview still holds the window for about 1.4 s once per run (unchanged) |
| C1 | Engagement | 7 | 7 | The watch-list and this computer's certificates invite a look. History's older "unknown" rows remain |
| C2 | Moments of insight | 8 | 8 | "Which right unlocks which check" (`49h`) answers a real question |
| C3 | Motion quality | 8 | 8 | No motion change. The live map frames are smooth |
| C4 | Would users show it to colleagues | 8 | **7** | A PKI admin would not put a map showing `System.String[]` on a shared screen without an apology |

**Defects a tester would notice at a glance:**
1. `System.String[]` on map node labels (V2-02).
2. The Administrator badge, black on dark purple, in high contrast (V2-03).
3. The minimap over the Active Directory node's label at 125 % (V2-09).
4. The map's top-right node cut under the filter bar at 150 % and at the minimum size (V2-09).
5. The large empty Issued page at 1920 x 1080, with the title repeated in the pane (V2-15).
6. The walkthrough as a wall of text at the minimum size.

The staging artefacts of V2-17 are in the frames only, not in the product.

## Part E: suite

One timed full suite through `tests\Invoke-MspkiTestSuite.ps1`, with git on the path in the same process, on a desktop of
3840 x 1080 at its start and while it ran:

**4,070 run, 4,066 passed, 0 failed, 4 skipped, 24 min 12 s. Leftover check: clean.**

No window test failed, so no rerun was needed.

## Lab state at the end

Every lab change of this session was restored and checked, and each fix script's own backups were removed by name:
- RP-42: the group's member list equals the backup.
- RP-35: the template list is set-equal to the backup.
- RP-28: the host's pools, site, IIS backups, D32 folder and `C:\LabBackup` equal the before-state.

Every final administrator run equals the start baseline apart from V2-14's time-moving line. Nothing that the prompt says never to
change was touched.
