# FIX-12: VERIFY-2's blockers, removal scripts, RP-03, RP-21, RP-22, RP-38 to RP-40 (2026-12-08)

Session prompt: the owner's decisions D39 to D45 (recorded in `CLAUDE.md`) and nine work items, in order. Every lab change was written down
with its exact restore commands before it was made, then restored and checked. The record with real names stays private.
Generic lab names are used here (`docs/NAMING.md`).

## 1. The items

| # | Item | Change | Tests (red first) | Live proof |
|---|---|---|---|---|
| 1 | V2-01 and the removal-script rule (D39, D40) | A results file opened from disk: "Open report" (button and palette) builds a new read-only report from the loaded data. That report has no fix-script text and carries the read-only line. The app never opens a `report.html` found beside the file. No report, live or loaded, contains removal-script text; removal scripts appear only in the typed-confirmation sheet. | `Fix12.LoadedReport` (39; red: the report beside the file opened) | Real window, live admin run. The live report holds 2 repair scripts and no removal text. For 9 loaded states (own, foreign and edited files, each opened directly, from History and in the background), the button and the palette each produced a freshly built report with no script text. Harness: 11 of 11 passed, clean. |
| 2 | V2-02: map labels | The caller no longer wraps the one-array return in `@()`. | `Fix12.MapLabel` (3 red, then green), which tests the map model, not only the function | Map model of the final runs, both accounts: 44 nodes, 30 addresses, none shows a type name, no two address nodes have the same label. |
| 3 | V2-04 and the OCSP cache note (D41, D42) | Watch-list results keep their own status. They never change the PKI score or the exit code, in the engine or the window. The OCSP response-cache note is information only. | `Fix12.OwnStatus` (7 red, then 11 green) | Both accounts: watch-list and cache-note findings present, exit code unchanged by them. |
| 4 | D34 for every listed address (D43) | Every address listed for a host is checked. The host is confirmed when any one address passes steps (a) to (c). | `Fix9.ListedNdes` (3 more tests, red then green); `Ndes` 74 of 74 | Both accounts, with a wrong address listed first: the NDES host is Pass, Confirmed "through an address you listed", and names the right address. |
| 5 | V2-05: RP-42 | The membership read that confirms the cause for a CA without AD-publishing templates is the same read for a CA whose templates publish to AD in another domain. That Warning is now Confirmed and carries the cause. Its evidence says what the run cannot know: whether users or computers of that domain enrol on those templates. A CA in its own domain whose group membership could not be read stays Inferred. Offers were not widened on inference. | `Fix12.CertPublishers` (3 red, then green); `Build4.E4` updated | Final runs, both accounts: the sub CA's other-domain Warning is Confirmed with `ca-not-in-cert-publishers` (Inferred in VERIFY-2). |
| 6 | RP-21, RP-22: backups | Both now write to the D32 folder, Administrators and SYSTEM only. They save a copy of `applicationHost.config` and the section before the change. They no longer take an `appcmd add backup` in IIS's own store. RP-21's printed undo restores the content types served before. | `Fix12.IisBackups` (red, then green). It includes a regression test for a line join that broke the first live run before any change, exit 1. | One live cycle each on `web01`, both accounts: inject, detect with the cause confirmed, fix exit 0, second run "nothing to do", printed undo, fix again, verify. Restore check: the site's configuration identical to the copy taken before, no new IIS-store backup, D32 folders copied privately and removed. |
| 6 | Where the IIS backups came from | The leftovers on `root-ca01` (4) and `cepces01` (4) were made by catalog scripts RP-16, RP-19, RP-28 and RP-34. RP-32 also takes one. Each of these takes an IIS-store backup on top of its D32 folder. The `CFGHISTORY_*` entries are IIS's own configuration history: IIS makes them by itself and keeps 10. They were left as they are. | - | The 8 listed backups were copied privately, checked by SHA-256 and removed (owner authorisation, those 8 only). Only IIS's own history is left on those hosts. |
| 7 | RP-03 (V2-13, G7-1) | The alias is filled from the finding's address. A short or a full name is accepted and the zone is never doubled; the zone is the longest one that DNS server holds unless `-ZoneName` is given. "Fixed" is said only after the server's own answer resolves the name to the target with an address. Uses the D38 exit codes; the undo is printed. | `Fix12.Rp03` (10 red, then green; a stub DNS server in a child process) | Cycle on `dc01`, both accounts. The offer filled `-Alias`. Fix exit 0, second run exit 0 "nothing to do", undo removed the record. A full name given with `-ZoneName` created a single record, not a doubled one. Verify passed. Restore check: the record is as before (target, TTL, static); the CRL is served; the D32 folders were copied privately and removed. |
| 8 | RP-38, RP-39, RP-40 | Gate fix. The cycle showed that the gate matched removal entries by cause alone. The retired-CA removals share one cause, so each leftover finding, and the CA object's own finding, would have been offered every removal script. A Removal entry is now offered only on a finding that one of its `AppliesTo` rules fits. This narrows offers and never widens them. | `Finish1.Retirement` (red: RP-38, 39 and 40 all offered on the AIA leftover). The hand-made RP-04 findings in five test files now read as the analyzer writes them. | One ghost-CA cycle each on clearly named test objects of a CA that never existed, both accounts. Detect: AIA, CDP and KRA leftovers Confirmed with `ca-host-retired`, each offered only its own script. Refusals held: the live sub CA named by hand (exit 1); a valid CA certificate without the switch (exit 1). Fix exit 0, second run "nothing to do", verify 0 leftovers. The printed undo put back byte-equal values; detected and fixed again. Test objects removed; Public Key Services equal to the snapshot taken before (136 objects); NTAuth unchanged. |
| 9 | The two 50 ms window tests (G7-10: `Finish1.Addresses` and `Gui1.PkiWindow`) | `Finish1.Addresses`: each of ten actions is timed in pairs that change the state, with one warm-up pair and then five; the median per action is held to the rule. `Gui1.PkiWindow`, "puts a new run's hierarchy and matrix on screen": the first opening is the warm-up, then the file is opened five times more, each a fresh apply (checked), and the median is held to the rule. `Finish1.Retire`, the same kind of single-sample test, now also takes per CA the median of five after a warm-up. The budget stays 50 ms. | - (the old tests were flaky single samples, not faults that always fail) | The first full suite failed once on the `Gui1.PkiWindow` single sample (66 ms) before it was changed. After the change: `Gui1.PkiWindow` passed twice (37 of 37), the other two passed three times (47 of 47), and the final full suite passed (section 6). |

## 2. Decisions made in the session (WHEN UNSURE: change less)
- **DM-1 (item 5).** Not every case is confirmed. For a CA in its own domain whose group membership could not be read, the cause stays
  Inferred and nothing is offered.
- **DM-2 (item 6).** The prompt said to stop catalog scripts from making IIS-store backups. Its NEVER CHANGE list includes "any other
  catalog entry", and changing RP-16, RP-19, RP-28 and RP-34 would also put four Offerable entries Under revision (D33). These entries
  were therefore not changed. RP-21 and RP-22, which are named in the prompt, no longer make such backups. The rest is ROADMAP F12-1.
  The older `pki-*` backups on `web01` were not on the authorised list and stay (ROADMAP F12-2).
- **DM-3 (item 8).** The gate narrowing applies to Removal entries only, because their cause does not say which object they remove.
  Repair entries still match by cause, as before. RP-04 is still offered on the analyzer's real NTAuth leftover finding (unit-tested).
  The lab has no such fault now, so an independent check on a live run is ROADMAP F12-7.

## 3. Final runs compared with VERIFY-2's
Both accounts, exit 3 as in VERIFY-2. Admin: 211 findings, now 212. Standard user: 206, now 207. Each difference is explained:
- **One new finding:** the OCSP response-cache note (Information). It appears only when the responder's cached answer is more than 10 minutes old,
  so whether it shows depends on timing. Under D42 it never changes the exit code.
- **One changed finding:** the sub CA's Cert Publishers membership in another domain, Inferred to Confirmed with its cause (item 5).
- Nothing else differs.

## 4. Entry states after FIX-12 (pinned in `tests/Finish1.FixStates.Tests.ps1`)
| State | Count | Entries |
|---|---|---|
| Offerable | 27 | RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, 22, 24, 26, 28, 34, 35, 36, 38, 39, 40, 42 |
| Under revision | 16 | RP-02, 05, 06, 14, 15, 23, 25, 29, 30, 31, 32, 37, 41, 43, 44, 45 |
| Withdrawn | 1 | RP-33 |

Changes from VERIFY-2:
- Offerable: RP-03, RP-21 and RP-22 after passed live cycles; RP-38, RP-39 and RP-40 after their ghost-CA cycles, run after V2-01 closed.
- Under revision: RP-37 and RP-41.
- Unchanged: RP-29 (Under revision) and RP-33 (Withdrawn).
Fix coverage: 26 topics offerable, 96 guided steps only (`docs/FIX-MODE.md` section 11).

## 5. Left for later
ROADMAP "FIX-12 follow-ups":
- F12-1: drop the IIS-store backup from RP-16, 19, 28, 32 and 34.
- F12-2: the older backups on `web01`.
- F12-3 and F12-4: the items D45 puts after the release.
- F12-5: GUI-8.
- F12-6: separating runs by watch-list in the trend.
- F12-7: an independent check of DM-3.

## 6. Finish
- Full suite through the harness (desktop 3840 x 1080): 4,156 run, 4,152 passed, 0 failed, 4 skipped, 25 min 15 s; leftover check clean.
  The first full run of the session had one failure: the `Gui1.PkiWindow` single sample (item 9). It was fixed, then the suite was run again.
- Final runs of both accounts compared with VERIFY-2's (section 3). Leftover check `-CheckOnly`: clean.
