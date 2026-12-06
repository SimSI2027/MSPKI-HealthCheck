# FIX-7: the engine and safety findings of VERIFY-1 (2026-12-06)

Session FIX-7 worked through the engine, script, test and document findings of `docs/VERIFY-1.md` (the findings text there is not
changed). Owner decisions for this session: CLAUDE.md D28 (live run only), D29 (entry states after VERIFY-1), D30 (the Cloud PKI client
is never touched). Each product change got a test that failed on the old code first ("red"), then passed. Lab faults were injected one at a
time to prove a fix and restored straight away, each written down with its restore commands before it was made (private ledger).
Generic names only (`docs/NAMING.md`). Every item here waits for verification by a session that did not write it.

## Findings closed

| Finding | Change | Test (red on the old code) | Result |
|---|---|---|---|
| V1-01 (High; D28) | Fix scripts are offered only for causes confirmed by a check run live in this window. A results file opened from disk is a read-only report: every "Copy fix script" path is off, the removal sheet included, and one plain line says why, with "Run the check now". | `tests/Fix7.LiveOnly.Tests.ps1` (red 30 of 33) | Done `d036560`. The tester's file-mode check passes in the real window. |
| V1-25 | A normal user's healthy Enterprise CA no longer reads "Could not check": the CA-side checks that need rights are named as such. | red 4 of 6 | Done `b834abd`. Normal-user start run: the CA reads "Healthy, needs rights". |
| V1-05 | The score over time and the executive summary compare only runs of the same account and the same rights; a note names the account and how many runs were left out. | red 6 of 6 | Done `1f92c22` |
| V1-18 | A CA that is still starting is not reported as a permission problem: a fast failure is read again once the service state shows it starting. | red 3 of 5 | Done `002e90b`. Lab proof on sub-ca02: the first read failed after 19 ms while the service started; the second answered; no permission finding. |
| V1-19 | A CA that is down keeps no Pass for an HTTP address nobody fetched (AIA and CDP over HTTP become Information, not tested). | red 6 of 6 | Done `1c92920`. Lab proof on sub-ca02 (service stopped, then started again). |
| V1-20 | No "DNS answered" reason unless DNS answered. | red 5 of 6 | Done `903a5d4`. Lab proof: a name-resolution rule on the dev VM only (web01), removed after. |
| W-32 | Failing rows of older results files never show a blank severity. | red 5 of 6 | Done `14a0041` |
| V1-30 | The Overview step's "50 ms" claim was corrected: it is the stated exception of REQUIREMENTS 11.11, measured (lab median 49 to 51 ms, worst 57 to 69 ms) and held by the suite to 150 ms (was 600). | `tests/Finish1.StageTimes.Tests.ps1` | Done `ef2f1cf`. Open: one 66 ms sample of the Addresses step on the administrator's lab file. |
| V1-31 | The tester harness got a live-run step and a chooser step; the saved file is read from the status line. | `tests/Fix7.TesterHarness.Tests.ps1` (red 7 of 7) | Done `6147edc`. Real window: 14 pass, 0 fail. The chooser step itself is Info: no live finding in the lab has two scripts, and no fault was injected only to make one (fewer changes). |
| V1-17 | Git identity checked: author ED with the noreply address. Pushed history was not rewritten. | - | Done (checked) |
| V1-14 (owner authorisation) | The IIS configuration backups left by earlier sessions were removed from root-ca01 (19) and cepces01 (23), each copied first and compared by hash; IIS's own automatic history was left alone. | - | Done `c230735`. VERIFY-1 counted 20 on root-ca01; 19 were found (lab state differs, recorded). |
| V1-22 | "Web site stopped" is no longer stamped as a confirmed cause from a refused web port: a missing web server, a moved binding or a moved role look the same. The evidence says so; no fix script is offered. | `tests/Fix7.WebSiteFit.Tests.ps1` (red 3 of 4) | Done `fdb14b3`. RP-24 keeps its state but is not reachable until the site state can be read (an owner decision: it is a non-CA host, outside D11). |
| V1-15 | When a CA host does not accept RPC (TCP 135), the service state is read through its service manager (TCP 445). If the service runs, the finding says the path from this computer is blocked; the diagnosis ranks the firewall first. | `tests/Fix7.ServiceWhenBlocked.Tests.ps1` (red 5 of 6) | Done `50da7f0`. Lab proof on sub-ca02 with a block rule for the dev VM only (removed after): correct message, firewall first, 26 s. |
| V1-11, V1-13, V1-16, V1-21, V1-23 | Wording: NDES settings not read are named by their NDES host; a failed service read is said in plain words; a warning that already states a failure gets "Part of this already fails"; a CEP/CES path that answered 404 reads "answers, but the path does not exist"; the headline says "1 check was refused to this account". | `tests/Fix7.Wording.Tests.ps1` (red 7 of 9) | Done `ff84dd8` |
| V1-10 | FIX-MODE section 11 and 12.8 corrected (held and no-longer-confirmed rows; topics against entries); PROGRESS records FIX-6's full suite. | - | Done `ff84dd8` |
| V1-06, V1-07 | An Overview answer that came back after the map moved on is asked for again, so the show finishes; a direct show that supersedes a waiting one resets "Working out the results...". Two tests that only searched the source now test behaviour. | `tests/Fix7.OverviewDrop.Tests.ps1` (red 2 of 3) in the real window, off screen | Done `a721262` |

## Entry states (owner decision D29)

Catalog totals: 22 Offerable, 19 Under revision, 3 Withdrawn (was 16, 25, 3). Commit `cc1fbd7`.

| Entry | State | Why |
|---|---|---|
| RP-07, RP-09, RP-11, RP-22, RP-34 | Offerable | VERIFY-1 F3 left no condition; the engine confirms each cause. |
| RP-08 | Offerable | Its condition, a note on clients that are not Windows and request over RPC, was added to its Safety text (metadata; the script is unchanged). |
| RP-04 | Offerable (unchanged) | D28 is in and tested; VERIFY-1 raised nothing else against it. |
| RP-16, RP-35 | Under revision | V1-08 (backups under `%TEMP%`) and, for RP-35, the risk check of V1-09: script text. |
| RP-18 | Under revision | V1-09: the result line for a paused or start-pending service is script text. |
| RP-26, RP-36 | Under revision | Their condition is one live cycle of this build, not run in FIX-7 (fewer changes). |
| RP-38, RP-39, RP-40 | Under revision (unchanged) | D29. |
| RP-41 | Withdrawn (unchanged) | D29. |
| RP-29 | Under revision (unchanged) | D29. |
| RP-33, RP-37 | Withdrawn (unchanged) | D29. |
| RP-24 | Offerable (unchanged), not reachable | V1-22: its cause is no longer stamped. |

`src/Knowledge/FixCoverage.psd1` and FIX-MODE section 11 follow: `ESC6`, `ESC7`, `ESC11`, `ESC8` and `AD_CA_CERT_NOT_PUBLISHED` are
offerable rows again; `HTTP_NOT_FOUND` names RP-22 as well (topic counts 29, 88, 12, 38). The playbook's "Offered by the product" lines follow.

## Not done in FIX-7 (with reasons)
- V1-08 (backups under `%TEMP%` in 14 Offerable entries): script text. Changing it would put those entries back under revision; it needs
  its own session with lab proofs.
- V1-09 (RP-35 risk check, RP-31 filter escaping, RP-32 binding, RP-18 result line, RP-06 note), V1-12 (RP-41): script text of entries
  that stay under revision or withdrawn.
- V1-02 (RP-37), V1-03 (RP-33), V1-04 (RP-29): rebuilds of withdrawn or under-revision entries; their states are unchanged.

## Handed to GUI-7 (window layout, styling and review tooling; not touched)
V1-24, V1-26, V1-27, V1-28, V1-29, and W-01 to W-31 and W-33 of `docs/VERIFY-1.md` Part E.

## Start and final runs
Both accounts ran before and after (administrator and the normal user through the scheduled task): 216 and 211 findings, exit code 3,
before and after. Compared finding by finding: no status and no confirmed cause changed. The only differences are CRL ages (the time of
day) and the V1-21 wording on the CEP and CES addresses that answered 404. The other wording changes (V1-13, V1-15, V1-23) apply to
states the lab did not show at the time of the final runs.

## Full suite
One timed run through `tests\Invoke-MspkiTestSuite.ps1` with git on the path: 3,492 tests, 3,490 passed, 0 failed, 2 skipped, 21 min 23 s;
leftover check clean. (An earlier run without git on the path failed only the 9 release-zip tests, which need git.)
