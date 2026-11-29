# Test round 0B: automated re-test on the real lab (2026-11-29)

A repeat of [test round 0](TEST-ROUND-0-AUTOMATED.md) after the batch 1 and batch 2 fixes, using the same harness (`tools\dev\tester\`),
the same lab, the same account (a **standard domain user, not elevated**) and the same sessions: main pass in light theme (steps 0 to 7,
10, 12, 1.5), restart (3.5, 13.3, 13.4), follow Windows (8, 9, 11, high contrast, 13.1, 13.2), dark repeat (1, 3, 5, 1.5, plus 8), the
simulated step 14, and robustness (R1, R2, R3). Accuracy was checked against the private lab facts and read-only observations made
today. Build under test: `main` at 6afd086 (after batch 2). The lab was only observed. **No product code was changed in this round.**

This page is sanitised: roles only, no host, domain, CA or account names. The evidence pack (screenshots, OCR text, step log, checks,
timings and the accuracy table with real names) is private and stays outside git.

## Harness changes needed for this round (tools\dev only)

Several round 0 work-arounds broke because the product now does what round 0 asked for. Each failed check below was looked at in its
screenshot before it was called a harness problem, and the step was run again after the fix.

- **Focus inside pages** (A-1 fixed): UI Automation now reports the focused control instead of the bare window, so the harness no longer
  recognised "inside a page" and skipped the Space probe (3.4, 3.5), row copy (4.2) and the context menu. New `Test-TesterInPage`.
- **Page text below the fold**: the long NDES walkthrough (3.2, 3.3), the map card (1.4) and the service cards (7.3) are now read from the
  UI Automation tree as well as by OCR.
- **Changed wording the harness keyed on**: the Web Enrollment finding now says "installed on ... but not usable" (7.2 searched for the
  wrong word); confidence **Unknown** and step 14's "not scored" now match TESTING.md (B-12); the wrong-file message is a notice, not a
  message box (13.4).
- **History compare** (8.4) presses the oldest run's Compare button, which is now in the UI Automation tree.

## Results per step

**Summary:** 15 of 17 rows pass, step 14 only in simulation (round 0: 12 of 15 steps, and the start failed). "Start the window" now
passes. Step 10 is still only partly passing, but for a new reason: Explain mode underlines nothing on the **Overview** again (regression
of B-10). Step 15, and step 14 on a real network, still need a human. Of the 18 round 0 defects, **16 are fixed, 1 no longer reproduces
and 1 has regressed** (R-B10). There are 6 new observations: 1 Medium, 3 Low, 1 Polish and 1 for information. Accuracy: 8 of 8 warnings
and failures are true, 0 false positives, 0 wrong severity, and 1 new missed fact.

| Step | Round 0 | Round 0B | What was seen |
|---|---|---|---|
| Start the window | Fail | **Pass** | Overview selected, welcome card with both buttons, environment panel, "Standard user" badge (B-2 fixed). |
| 1. First run | Pass (3 notes) | **Pass** | Cancel on after 0.36-0.45 s; live map, progress line, status bar (10-11 step texts, 6-7 with an address); Run log fills during the run; window moved and switched pages. Finished in 27.1-28.7 s, 89 findings, **0 INTERNAL_ERROR**, exit code 4 (a failure exists). Headline names NDES first and both CAs as refused, "with their CRLs and CA certificates checked where they publish them"; score **86, Needs attention**, "13 of 19 checks ran", **Partial score**; six area bars (two say "partial"); "What to do next" with five actions and "All 7 actions"; the map card with Replay discovery. Score note closes with Esc (B-7). Slowest window answer 4-17 ms in light, 613 ms once in dark, at the finish (round 0: 2.0-2.5 s, B-9). |
| 2. Tour | Pass | **Pass** | Offered after the first run in a new output folder; four stops; Back, Enter and Esc work. It is not offered again in a later window (by design). |
| 3. What to do about a problem | Pass | **Pass** | The first action (NDES failing) opened straight from the palette by its title (B-16 fixed). Walkthrough has all six parts; **Most likely** with **Observed in this run**. Copy put the read-only check text from the screen on the clipboard; no process started. Tick saved in `gui-state.json`, still ticked after restart + Ctrl+O. 82 "how to confirm" steps, none asks for a change. |
| 4. Findings | Pass (1 note) | **Pass** | Search "crl": 89 to 16 findings, Esc gives 89; Ctrl+C copies two rows; Shift+F10 menu has four copy commands (now found by name); Export writes the CSV in the run folder with a notice. Confidence Confirmed, Referenced, Inferred and Unknown, as TESTING.md now says (B-12). Chips, lists, sort: **Needs a human** (mouse). |
| 5. Discovery map | Pass | **Pass** (light, dark) | Zoom in, out and fit; Only problems and Esc; search "ndes" gives "2 match the search" with the red NDES / SCEP node and its host (P9, B-3); node details; Replay; PNG export with a notice. Constructed CEP/CES guesses are one dashed "Candidates (not confirmed)" group. Tree, wheel and drag: **Needs a human**. |
| 6. Timeline | Pass (1 open) | **Pass** (1 open, 1 new) | Opens on what runs out first; CA certificate end dates match the lab; **the issuing CA's base and delta CRLs from AD are on the Timeline** (B-4 fixed); footer "4 CRLs · 2 CAs" (B-15 fixed); "As of the run" shows the run time (OCR read "As run", the screenshot is right); chain view works. Alt+Left: still **Needs a human**. New: the issuing CA's delta CRL is marked "New CRL overdue" here but Pass everywhere else (N-1). |
| 7. Objects and PKI services | Pass | **Pass** | 99 objects; a host search narrows to 14; the root CA host shows what it is, DNS, TLS, web server and an amber "Missing in 1 expected place". All six service cards; NDES **Failing**, Web Enrollment **not usable** (B-3, B-6 fixed). Related-object path and Back: **Needs a human**. |
| 8. History and compare | Pass | **Pass** (2 notes) | A second run finishes; runs listed newest first with scores; "What changed"; Compare on an older run changes the comparison; no file in an earlier run folder changed. Notes N-2 and N-7. |
| 9. Executive summary | Pass | **Pass** (1 note) | Written to the run folder and opened in the browser (the harness closed only that tab). It starts with the title, then the whole headline, the score with "Needs attention", coverage, areas with what was not checked, three actions with a verdict and reason, and "Not covered by this tool". For an earlier run it says "As of <date>" and that the run is earlier. **Printed: 2 pages**, where the second page holds only the last two lines and the footer (N-3). The written notice is behind the browser window (harness limit). |
| 10. Explain and Learn | Partly | **Partly** (regression) | Learn: "CRL" is first and selected (B-14 fixed); "AIA" and "NTAuth" work; nonsense shows "No term or concept matches the search" and Clear. **Explain: on the Overview nothing is underlined** (headline, actions, areas; checked 3 s after turning it on, zoomed), and Tab reaches no term. On the Findings page terms are underlined as expected (R-B10). |
| 11. Themes | Pass; HC human | **Pass**; HC **Needs a human** | The button cycles follow Windows, light, dark, follow Windows; all nine pages captured in each theme. High contrast still cannot be turned on with synthetic keys; the setting was checked unchanged afterwards. |
| 12. Palette and keyboard | Pass (1 open) | **Pass** | Ctrl+K finds and opens a finding; F6 cycles navigation, command bar, list and details; "services" opens PKI services; Esc puts the focus back; "export" gives a notice. **Tab through the Overview can now be followed**: score, How is this scored?, Executive summary, All 7 actions, then each action, named with its verdict and reason (A-1 fixed). Whether the focus outline is always visible: judged by a human. |
| 13. Cancel, close, open | Pass (2 notes) | **Pass** | Esc 5 s into a run stopped it in 0.26 s with partial results saved. X during a run: closed by itself in 2.2 s with results.json. Ctrl+O of an earlier run: all 9 pages say so, no file changed. Wrong file: plain notice "This file is not a results.json written by MSPKI Health Check ..." (B-11 fixed), window unchanged. |
| 14. Away from the office | Simulated Pass | **Simulated Pass** | Off-network demo scenario, regenerated with the current engine, opened in the real window: headline word for word; ring "Not scored"; six areas "not scored" as TESTING.md now says. A real network test still **Needs a human**. |
| 15. Administrator | Human | **Needs a human** | Not elevated by design. |
| Dark repeat (1, 3, 5) | Pass | **Pass** | Same results as in light. |

## Accuracy against the real lab

Ground truth: the private lab facts, plus read-only observations made today as the same standard user. `certutil -ping` to both CAs
still gives 0x800706BA. NDES still answers HTTP 500 to GetCACaps and GetCACert. Web Enrollment on the root CA host gives 403. The
Online Responder gives 500. All 10 complete runs gave the same 89 findings.

| | Round 0 | Round 0B |
|---|---|---|
| Findings | 84: 6 Warning, 3 Could not check, 2 Skipped, 45 Info, 24 Pass, 4 N/A; exit 6 | **89**: 1 Fail, 7 Warning, 2 Could not check, 2 Skipped, 43 Info, 30 Pass, 4 N/A; exit 4 |
| True positives | 6 of 6 | **8 of 8**: the same six, plus NDES failing (Fail, "Act now", first action) and Web Enrollment not usable (Warning) |
| Correct "could not check" / skipped | 5 of 5 | 4 of 4 (both CAs refuse this account; NDES database not read for each CA) |
| False positives | 0 | **0** |
| Wrong severity | 1 (NDES as Information) | **0** |
| Wrong confidence | 0 | 0 |
| Unclear wording | 2 | **1**: the Online Responder still "answers" when it returns HTTP 500 (still open); Web Enrollment fixed |
| False negatives | 3 | **1, new**: the issuing CA's delta CRL is past its scheduled next publication by about 32 hours at run time. The root CA published on time. The Timeline flags it ("New CRL overdue", Warning), but its findings are Pass (lifetime used), the map shows it green, and the Overview, actions and score do not mention it (N-1). Round 0's three are fixed: NDES (B-3), the issuing CA's CRLs (B-4), Web Enrollment (B-6) |
| Overall verdict | "Healthy" 92 with Partial score (B-5) | **86 "Needs attention"**, "13 of 19 checks ran", Partial score, two areas "partial": matches what was checked |

**Top causes against the real cause:** the NTAuth generation finding now gives "rebuilt or reinstalled with the same name" as the
observed cause. That **matches** the lab, where round 0 rated it only "close". The NDES cause (the SCEP application pool identity cannot
read the RA key) is the classic cause of this symptom, but it is unconfirmed from here. The others are unchanged and match.

## Robustness

| Scenario | Round 0 | Round 0B |
|---|---|---|
| 5 runs in one window | Pass; 313 to 469 MB, rising (B-17) | **Pass**: 28.2, 25.0, 23.7, 24.0, 24.6 s; private memory after each run 333, 355, 409, 463, **369** MB (it falls again, so no leak; peak 499 MB) |
| 3 cancels (Esc at 1 s, button at 6 s, Esc at 14 s) | Pass, 2.2-2.3 s | **Pass**: each stopped in 2.2-2.3 s, the window lived, all three saved results marked "not completed", 0 INTERNAL_ERROR. The late one saved its files 4.8 s after Esc, about 2.5 s after Cancel turned off. That is the same as round 0; the harness looked too early and logged a Fail, but the files are there |
| Open the last 5 runs (Ctrl+O) | 4 of 5 (B-18) | **5 of 5**, including both cancelled runs |
| Whole round | 13 runs, 0 INTERNAL_ERROR | **15 runs** (10 complete, 4 cancelled, 1 closed), **0 INTERNAL_ERROR**, no crash, no freeze |

## Timings (standard user, real lab)

| What | Round 0 | Round 0B |
|---|---|---|
| Window start to Overview | 2.5 s (3.5-4.9 s with a file) | 2.5-2.8 s (3.3-5.1 s with a file) |
| Run, F5 to finished | 21.3-24.8 s | 23.7-29.9 s (more is checked: the AD CRLs of every CA, 89 findings instead of 84) |
| F5 to Cancel on | 0.34-0.39 s | 0.24-0.45 s |
| Page switch | 0.21-0.23 s | 0.21-0.24 s |
| Details of a finding on screen | about 0.4 s | 0.35-0.37 s |
| Cancel (Esc to Cancel off) | 0.25 s | 0.26 s |
| Close during a run | 2.1 s | 2.2 s |
| Window close | | 0.36-0.40 s |
| Longest window stall (UI-thread ping) | 2.0-2.5 s at every finish | **4-17 ms** in light sessions, 613 ms once in dark |
| Palette open; open an earlier run | 0.33-0.45 s; 7-8 s | 0.6-2.2 s; 10-14 s: **not comparable**. The harness detects both by searching the UI Automation tree, which is now much larger (A-1). The whole-tree search itself takes 2.5-5.9 s at the end of a run. A stopwatch by a human, or an in-process timer, would settle it |

## Round 0 defects: status

| Id | Round 0 | Round 0B |
|---|---|---|
| A-1 | Page content invisible to UI Automation | **Fixed**: page controls, rows, menus, Compare buttons and action rows found by name; the focus inside pages can be followed |
| B-2 | Blank Overview at start | **Fixed** |
| B-3 | NDES HTTP 500 as Information | **Fixed**: Fail, "Act now", first action, red on the map and the services page |
| B-4 | Issuing CA's CRLs not checked | **Fixed**: base and delta from AD checked (but see N-1) |
| B-5 | "Healthy" on partial coverage | **Fixed**: "Needs attention", "13 of 19 checks ran", "partial" areas |
| B-6 | Web Enrollment "answers" for 403 + broken HTTPS | **Fixed**: Warning "installed ... but not usable" |
| B-7 | Score note ignores Esc | **Fixed** |
| B-8 | System close ignored while the score note is open | **Not reproduced**: every window closed in 0.36-0.40 s |
| B-9 | 2 s stall at the end of a run | **Fixed** (4-17 ms; one 613 ms) |
| B-10 | Explain underlines nothing on the Overview | **Regressed**: fixed in batch 1, broken again on the Overview (R-B10); Findings fine |
| B-11 | Raw .NET exception for a wrong file | **Fixed** |
| B-12 | TESTING.md does not match the window | **Fixed** |
| B-13 | Run options header has no name | **Fixed** ("Run options" button and group); no unnamed button at start |
| B-14 | Learn ranks "CRL" sixth | **Fixed** |
| B-15 | Timeline counts 3 CAs | **Fixed** ("2 CAs") |
| B-16 | Palette does not find action titles | **Fixed** |
| B-17 | Memory grows per run | **Fixed / not a leak** (falls back after run 5) |
| B-18 | Ctrl+O right after a cancel ignored | **Fixed** in batch 1; the robustness open of both cancelled runs worked |

## New in round 0B (for the next session; no product code changed)

| Id | Severity | Observation | Evidence / probable cause |
|---|---|---|---|
| N-1 | **Medium** | **An overdue CRL publication shows only on the Timeline.** The issuing CA's delta CRL is about 32 hours past its "Next publish" time. The Timeline marks it "New CRL overdue" (Warning) and the CA row "Warning". But its two findings are **Pass** (based only on lifetime used, 60 %), the map shows it green, and the Overview, "What to do next", the score and the summary say nothing. A CA that has stopped publishing is an early warning worth an action. | Private accuracy table. The Timeline rule and the CRL finding grade freshness differently; they should come from one rule (the batch 2 "one model" principle). The lab cause is not confirmed: the CA refuses this account, so whether its service is stopped could not be checked. |
| R-B10 | Low | **Explain mode underlines nothing on the Overview** (headline, actions, area rows) and Tab reaches no term. It works on the Findings page. | Probably batch 2's new headline and two-line action rows are built outside the decorated texts. The batch 1 window test did not catch it. |
| N-2 | Low | **An unfinished run counts as a scored run in History.** The run closed during step 13.2 is listed with a **score of 100** ("Did not finish", "3 not checked"). It peaks the score-over-time line in History and in the executive summary, and it becomes the default comparison ("8 new problems, health score 100 to 86"). The note "The older run did not finish ..." is there and honest. | Screenshots of History. Suggest: no score (or "not scored") for a run that did not finish, keep it out of the trend, and compare by default with the last finished run. |
| N-3 | Low | The executive summary prints on **2 pages** once "Score over time" has a chart (4 or more runs). Page 2 holds only the "Not covered by this tool" items and the footer. Batch 2 recorded 1 page with fewer runs. | Edge headless PDF in the evidence pack. Still within TESTING.md's "one or two pages". |
| N-4 | Low | The late cancel goes on for about 3.5 s after the Cancel button turns off before it saves. Ctrl+O in that gap is handled (B-18), but the window looks idle while it is still writing. | Robustness, cancel at 14 s; seen in round 0 too. |
| N-5 | Polish | The Findings list's Status column cuts "Could not check" to "Could not che". | Findings screenshot, light theme. |
| N-6 | Info | With 7 runs in the output folder, History still said "What changed ... shows here once the runs are read" 1.5 s after the page opened. Compare worked a moment later. | Dark session, step 8.3. Worth timing with many runs. |

## What a human still has to do

F-44 high contrast (step 11.2); step 14 on a real laptop away from the office; step 15 as an administrator; the mouse-only parts (wheel zoom
and drag on the map, hover in Explain mode, column sort, status chips and lists, Tree view, related-object path and Back); Alt+Left in the
Timeline details; whether the focus outline is visible at every Tab stop; a stopwatch check of palette-open and open-a-run times (the
harness can no longer measure them fairly).
