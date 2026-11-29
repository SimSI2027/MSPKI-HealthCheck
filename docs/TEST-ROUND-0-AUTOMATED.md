# Test round 0: automated tester on the real lab (2026-11-29)

No human testers were available, so a developer-only harness (`tools\dev\tester\`) acted as the tester. It ran TESTING.md against the
**real lab** from the dev computer as a **standard domain user, not elevated**, and drove the **real window** from outside its process,
the way a person would. Version under test: **v0.1.0-test1** (the build of the published release). The lab was only observed; nothing was
changed on any server.

This page is sanitised: roles only, no host, domain, CA or account names. The evidence pack (screenshots, OCR text, step log, checks,
timings, results and the accuracy table with real names) is private and stays outside git.

## How the harness works (and what it could not do)

- It starts the window as a user would (Windows PowerShell 5.1, STA), finds controls by their **accessible names** with the in-box UI
  Automation client, presses them, sends keys (F5, Ctrl+K, F6, Tab, Alt+Left, Esc, Shift+F10), reads the clipboard and the run's files,
  and takes a screenshot for every check.
- **The page content is not exposed to UI Automation at all** (defect A-1 below). So the harness reads what is on screen with the in-box
  Windows OCR, reaches page controls with the keyboard and the command palette, and finds a copy button or check box in the details pane
  by pressing Space on each Tab stop and watching the clipboard and `gui-state.json`. Everything outside the pages (navigation, command
  bar, status bar, title bar, tour, palette, context menu) was found by a clear name.
- No mouse: wheel zoom, drag, hover tooltips and clicking a column heading were not tested.
- Sessions: main pass in light theme (steps 0 to 7, 10, 12), a restart session (3.5, 13.3, 13.4), a follow-Windows session (8, 9, 11,
  high contrast, 13.1, 13.2), a dark-theme repeat (1, 3, 5) and a robustness session. The computer follows Windows in dark mode, so
  "follow Windows" was dark as well. Some checks were re-run after harness fixes; only valid runs are counted below.

## Results per step

**Summary:** 12 of 15 steps pass (two with an open sub-check for a human), "Start the window" fails (blank Overview), step 10 passes
only in part, steps 14 and 15 need a human (step 14's logic passes in the simulation). 18 defects: 2 High (A-1 accessibility, B-3 NDES
severity), 3 Medium, 11 Low, 2 Polish. Accuracy: 6 of 6 warnings true, 0 false positives, 1 wrong severity, 3 missed facts.

| Step | Result | What was seen |
|---|---|---|
| Start the window | **Fail** | The window opens with **no page selected and a blank Overview**: no welcome card, no buttons. After Ctrl+1 the welcome card appears with both buttons. Environment panel (domain, "Known after a run") and the "Standard user" badge are right. (B-2) |
| 1. First run | **Pass** (3 notes) | F5: Cancel on after 0.34-0.39 s, Run greys out; the live map, area rows and progress line fill; the status bar named 16-18 steps, 11-12 with an address; Ctrl+8 showed the log filling (25 lines) and Ctrl+1 went back; the window moved and switched pages during the run. Finished in 24.6-26.5 s. Headline sentence, score 92 "Healthy" with **Partial score**, all six area bars, "What to do next" (five actions), map card with Replay discovery (below the fold). "How is this scored?" opens a plain explanation. 84 findings, **0 INTERNAL_ERROR**, exit code 6 (expected for a standard user), the two expected CAs. Notes: the window does not answer for about 2 s when each run finishes (B-9); the score explanation does not close with Esc (B-7) and blocks a system close (B-8). |
| 2. Tour | **Pass** | "New here?" notice right after the first run; four distinct stops; Next and Back by name, Enter advances, Esc closes. |
| 3. What to do about a problem | **Pass** | First Overview action opened through the Findings page (the palette found nothing for the action's title, B-16). Details show "What to do about it", **Most likely** with **Observed in this run**. The copy button next to a check put `certutil -viewstore -enterprise NTAuth` on the clipboard, the same text as on screen; the window started no process. The tick was written to `gui-state.json`, and after closing, restarting and Ctrl+O on the same run it was still ticked (proved by unticking and ticking it again). 76 "how to confirm" steps in the run: none asks for a change. |
| 4. Findings | **Pass** (1 note) | Search "crl": 84 to 10 findings; Esc brings 84 back; two rows Ctrl+C copied; Shift+F10 opens a menu with four copy commands; Export filtered view wrote a CSV in the run folder and said so in a notice (no message box). Note: 3 findings say confidence **Unknown**, which TESTING.md does not list (B-12). Status chips, the three lists, Group by category and column sort: **Needs a human** (inside the page, A-1; a heading needs a mouse). |
| 5. Discovery map | **Pass** (light and dark) | Map with root CA, issuing CA, addresses and hosts; Ctrl+plus, Ctrl+minus and Ctrl+0 each change the picture; Only problems (palette) reduces the map and Esc clears it; Ctrl+F "ndes" did **not** show matches (correction, batch 1: the screen text said "19 of 19 objects · nothing matches the search"; the NDES host was not on the map at all, see P9 in TEST-ROUND-0-PERSONAS and the Fix log); a node opened with Tab/Enter shows its details; Replay plays; Export writes a PNG in the run folder with a notice. **Tree**, wheel and drag: **Needs a human**. |
| 6. Timeline | **Pass** (1 open) | Opens on what runs out first (root CA delta CRL, next update in 20 hours), open on the right. CA certificate end dates match the lab (root, issuing, older issuing generation). CRL rows with next update and the copy per address; "As of the run" shows the run time. Chain view works. **Alt+Left** after opening two rows did not visibly return to the first one in the OCR text: **Needs a human**. |
| 7. Objects and PKI services | **Pass** | 94 objects with a count; search for the root CA host gives 22 of 94; the host shows what it is, addresses, DNS, TLS, web server and an amber "Missing in 1 expected place". Six service cards (Web Enrollment, CES, CEP, NDES, OCSP, Intune connector); they match the lab (see the accuracy section for NDES). Related-object path and Back: **Needs a human** (A-1). |
| 8. History and compare | **Pass** | Second run 24.8 s. Both runs listed under the forest, newest first, with scores; What changed: 0 new, 0 resolved, 6 still open. Older run + Enter: the comparison changes; **no file in an earlier run folder changed**. |
| 9. Executive summary | **Pass** | Written to the run folder and opened in the browser (the harness closed only that tab). First line is the page title, then the whole headline sentence (no stray time). Score, areas, actions and what was not checked are there. Printed with Edge headless: **2 pages**. For an earlier run: "As of <date>" and "This summary is of an earlier run opened from disk". |
| 10. Explain and Learn | **Partly** | The Explain button works by name, but on the Overview **nothing is underlined** (B-10). Pointing at a word: **Needs a human** (mouse). Learn: search "CRL" filters (12 of 51), nonsense shows "No term or concept matches the search" and **Clear the search**. "CRL" ranks below "Certification authority" (B-14). Related words: **Needs a human**. |
| 11. Themes | **Pass**; high contrast **Needs a human** | The button cycles follow Windows, light, dark, follow Windows. All nine pages captured in light and dark (spot-checked readable). **High contrast (F-44):** Left Alt + Left Shift + Print Screen sent as synthetic keys did not start the Windows prompt, so it **needs a human**. The setting was checked unchanged afterwards. |
| 12. Palette and keyboard | **Pass** (1 open) | Ctrl+K "crl" + Enter opens a finding with its details; F6 cycles navigation, command bar, list, details; Ctrl+K "services" opens PKI services; Ctrl+K then Esc returns the focus exactly (same list item); "export" gives a notice, no message box. Palette opens in 0.33-0.45 s. **Tab through the Overview: Needs a human** (focus inside pages is invisible to UI Automation, A-1; the owner's F-43 session covered it). |
| 13. Cancel, close, open | **Pass** (2 notes) | Esc 5 s into a run stopped it in **0.25 s**: "Cancelled. Partial results are shown and were saved", files written. X during a run: the window closed by itself in 2.1 s and the newest folder holds results.json (the "stopping" text was too quick to capture). Ctrl+O of an earlier run: no scan, **all 9 pages** say "Showing an earlier run", no file changed. Wrong file: a notice "Could not open the results", the window stays as it was, but the notice shows a raw .NET exception (B-11). |
| 14. Away from the office | **Needs a human**; simulated **Pass** (1 note) | Not disconnected. Covered with the demo simulation's off-network scenario (real engine, simulated world) opened in the real window: the headline is word for word TESTING.md's (prefixed "As of <date>:" because it is an opened run); ring "Not scored: Active Directory could not be read..."; areas say "not scored". The exact text TESTING.md quotes, "Not scored: Active Directory was not read", is not on screen (B-12). |
| 15. Administrator | **Needs a human** | Not elevated by design of this round. |
| Dark theme repeat (1, 3, 5) | **Pass** | Same results as in light; the same 2 s stall at the end of the run and the same Esc issue. |

## Accuracy against the real lab

Ground truth: the private lab facts plus read-only observations made today as the same standard user (`certutil -ping` to both CAs,
anonymous GETs to the same addresses the tool probes, DNS-only reverse lookups).

| | Count | Detail |
|---|---|---|
| Findings in the run | 84 | 6 Warning, 3 Could not check, 2 Skipped, 45 Information, 24 Pass, 4 Not applicable; exit 6 |
| True positives (warnings) | **6 of 6** | Older issuing-CA generation in NTAuth but not in AIA; root CA AIA and CDP only over LDAP (2); Online Responder that nothing names; TLS handshake closed on the root CA host's 443; certificate SAN with a dead alias |
| Correct "could not check" / skipped | 5 of 5 | Both CAs refuse this account (DCOM 0x800706BA, confirmed with `certutil -ping`; the admin account works); NDES database and remote Intune check honestly skipped |
| False positives | **0** | No Fail at all; no warning about something that is fine |
| Wrong severity | **1** | The NDES host answers **HTTP 500** to every anonymous GetCACaps and GetCACert (http and https, confirmed today). The tool reports it as **Information / Inferred** ("did not answer as a SCEP service"), not in "What to do next". SCEP enrollment is broken (B-3) |
| Wrong confidence | 0 | Inferred and Unknown are used where the tool concluded or could not see |
| Unclear wording | 2 | Web Enrollment "answers" on the root CA host, but it returns 403 over HTTP and HTTPS is broken there (the PKI services card does say "not confirmed") (B-6); the Online Responder "answers" means HTTP 500 |
| False negatives (missed) | **3** | (1) NDES failure not raised as a problem (same as the wrong severity); (2) **the issuing CA's base and delta CRLs are never checked** although they are in AD and readable by any user, and their address is in certificates on this computer: the Timeline says "Could not check" (B-4); (3) Web Enrollment unusable (403 + broken HTTPS) is not raised |
| Overall verdict | 1 issue | Band "Healthy" (92) while both CAs could not be read and NDES fails; the "Partial score" badge is there, the band still reads as good news (B-5) |

**"What to do about it", top cause against the real cause:**

| Finding | Top cause given | Verdict |
|---|---|---|
| Older CA generation in NTAuth, not in AIA | Renewed with a new key; old generation left in NTAuth | Close (the lab CA was reinstalled); the fix offers both actions, including removing it from NTAuth, which fits |
| CA data only over LDAP (2) | Deliberate or inherited default | Matches |
| Online Responder nothing names | Role installed, URL never added to AIA | Matches |
| TLS handshake closed | HTTPS binding without a usable certificate | Matches |
| SAN name without DNS | Planned alias never added to DNS | Matches |
| CA refuses this account (2) | "Certificate Service DCOM Access" lost Authenticated Users in a rebuild or upgrade | Plausible: both CAs were rebuilt and the admin works. **Not confirmed**; the owner can check the group on the CA hosts |
| NDES HTTP 500 | Application pool identity cannot read what it needs | The classic cause of this symptom; unconfirmed. Right diagnosis, wrong severity |

## Robustness

| Scenario | Result |
|---|---|
| 5 runs back to back in one window | **Pass** for stability: all five finished (24.5, 21.6, 21.3, 21.3, 21.4 s); the slowest answer of the window per run was 1.2-2.0 s, always at the finish. Private memory after each run: 313, 323, 376, 417, 469 MB (+156 MB, B-17) |
| 3 cancels at different stages (Esc at 1 s while reading CA properties, the Cancel button at 6 s during the CEP/CES checks, Esc at 14 s during the web checks) | **Pass**: each stopped in 2.2-2.3 s, the window lived, every one wrote results.json (exit 6, 0 INTERNAL_ERROR). The late one wrote its files 3.5 s after the Cancel button had turned off |
| Open each of the last 5 runs (Ctrl+O) | **4 of 5**: four opened (6.9-7.7 s including typing the path into the file dialog); the first, sent while the cancelled run was still writing its files, was ignored without a message (B-18). No error, no freeze, no crash |
| Whole round | 13 real runs (exit code 6 each, as expected for a standard user), **0 INTERNAL_ERROR**, the window never crashed and never stopped answering for more than 2.5 s |

## Timings (standard user, real lab)

| What | Measured |
|---|---|
| Window start to Overview (new process) | 2.5 s (3.5-4.9 s when it opens a results file at start) |
| Run, F5 to finished | 21.3-24.8 s (8 full runs in the counted sessions; peak private memory 320-470 MB) |
| F5 to Cancel on | 0.34-0.39 s |
| Page switch (Ctrl+1..9 to navigation updated) | 0.21-0.23 s |
| Command palette open (Ctrl+K to search box shown) | 0.33-0.45 s |
| Open the details of a finding (selection to "What to do about it" on screen, incl. one OCR pass) | about 0.4 s |
| Cancel (Esc to Cancel off) | 0.25 s |
| Close during a run (X to process gone) | 2.1 s |
| Open an earlier run (Ctrl+O, path typed into the dialog, to "Showing an earlier run") | about 8 s, mostly typing; see also the robustness table |
| Longest moment without an answer from the window | 2.0-2.5 s, each time at the end of a run (B-9) |

## Defects found (for the next session; no product code changed)

| Id | Severity | Defect | Evidence / probable cause |
|---|---|---|---|
| A-1 | **High** | **Page content is invisible to assistive technology.** UI Automation sees the navigation, command bar and status bar, but nothing inside any page (no text, no buttons, no lists); with the focus inside a page, UI Automation reports only the bare window. A screen-reader user cannot read a finding or reach a page control. | The TabControl template in `Theme.xaml` has a `ContentPresenter ContentSource="SelectedContent"` **without** `x:Name="PART_SelectedContentHost"`, so WPF's TabItem automation peer has no children. Naming it should fix it. Tree dumps in the pack. |
| B-2 | **Medium** | At start no page is selected and the Overview is blank (no welcome card) until a page is chosen. First impression and TESTING.md "Start the window" fail. | `NavList.SelectedIndex` is bound two-way to `Tabs.SelectedIndex`; the empty list probably pushes -1 into the tabs at load. Seen on every start without a results file. |
| B-3 | **High** | NDES answering **HTTP 500** to GetCACaps and GetCACert is reported as Information, not a warning or failure, and is not in "What to do next". | Accuracy table. The evidence (Enroll on the RA templates, SPN on the NDES account, the mscep.dll path exists: 500 not 404) is strong enough to say NDES is failing. |
| B-4 | **Medium** | The issuing CA's CRLs are not checked for a standard user although they are readable in AD and named in local certificates. | Timeline: "Could not check, CRLs not read". The CDP container count is in the run. |
| B-5 | Medium | Band "Healthy" while both CAs could not be read and NDES fails. | Overview. "Partial score" is shown; the band should not read as healthy, or should say why it is limited. |
| B-6 | Low | Web Enrollment finding says "answers" for HTTP 403 plus broken HTTPS. | The PKI services card already says "Something answers (not confirmed)". |
| B-7 | Low | "How the score works" does not close with Esc (keyboard users); only a mouse click elsewhere closes it. | Reproduced in 4 sessions. |
| B-8 | Low | While that explanation is open, the window ignores a system close request (taskbar "Close window", UI Automation Close, WM_CLOSE) for 10 s or more; the title-bar X still works. | Reproduced in 4 sessions. |
| B-9 | Low | The window does not answer for 2.0-2.5 s at the end of every run (results loading on the UI thread). | UI Automation answer time sampled every second, 4 of 4 runs, always at the finish. |
| B-10 | Low | Explain mode underlines nothing on the Overview (only labels that are exactly a glossary term are decorated), so step 10.1 seems not to work there. | Zoomed screenshot. Fix the doc (try it on Findings) or decorate terms inside sentences. |
| B-11 | Low | The wrong-file notice shows a raw .NET exception ("Exception calling "DeserializeObject" with "1" argument(s): "Invalid JSON primitive ..."). | Say "This file is not a results.json written by MSPKI Health Check" instead. |
| B-12 | Low | TESTING.md does not match the window: "up to three actions" (the Overview shows five); confidence "Confirmed, Referenced or Inferred" (3 findings say Unknown); step 14's quoted "Not scored: Active Directory was not read" (areas say "not scored"). | Testers will report these as failures. |
| B-13 | Low | The Run options expander header has no accessible name (empty button and group). | UI Automation tree. |
| B-14 | Polish | Learn search "CRL" ranks "Certification authority" first; the exact term "CRL" is sixth. | Screenshot. |
| B-15 | Polish | Timeline footer "2 CRLs · 3 CAs" counts CA certificate generations as CAs (the forest has 2 CAs). | Screenshot. |
| B-16 | Low | The command palette finds nothing for the words of a "What to do next" action title. | Step 3 log. Actions are not in the palette index. |
| B-17 | Low (to check) | Private memory of the window grows about 40 MB per run from the third run on (313 to 469 MB over 5 runs). | Robustness table. May be garbage not yet collected; the memory check of 2026-11-29 used a stand-in engine, so repeat it with real runs and a full collection. |
| B-18 | Low | Ctrl+O right after a cancel, while the partial results are still being written, is ignored without a message. | Seen once (robustness, first open). The Cancel button turns off about 3 s before the files are written. |

Not product defects: the high-contrast shortcut could not be driven by synthetic keys (F-44 still needs a human).

## What a human still has to do

F-44 high contrast (step 11.2); step 14 on a laptop away from the office; step 15 as an administrator; the mouse-only parts (wheel zoom
and drag on the map, hover in Explain mode, column sort, status chips and lists, Tree view, related-object path and Back); Alt+Left in
the Timeline details; whether the focus outline is visible at every Tab stop inside pages (A-1 hides it from automation).

## Fix log (batch 1, 2026-11-29)

Each fix has a test that fails on the old behaviour (checked by running it against the old `src`) and passes now. "Harness" means the
fix was confirmed in the real window from outside the process with `tools\dev\tester\` on the lab, as a standard user.

| Id | Status | Commit | Test | Confirmed in the real window |
|---|---|---|---|---|
| A-1 | Fixed: the TabControl template names its `ContentPresenter` `PART_SelectedContentHost` | (A-1/B-2 commit) | `tests/TestRound0.Window.Tests.ps1` (UI Automation peers expose named controls on every page) | Harness `Probe-MspkiTesterWindow -AllPages`: every page's controls found by name (Overview "How is this scored?", "Search findings", "Search the map", "Search objects", "Search terms and concepts", ...) |
| B-2 | Fixed: the TabControl starts with `SelectedIndex="0"`, so the two-way bound navigation starts on the Overview | (A-1/B-2 commit) | `tests/TestRound0.Window.Tests.ps1` (Overview selected, welcome card and Run button visible at start) | Harness step 0: PASS (Overview selected, welcome card with both buttons); screenshot checked |
| B-3 | Fixed: a host named by NDES evidence that answers HTTP 500 to both GetCACaps and GetCACert is **Fail / SERVICE_FAILING** ("NDES on ... is failing ... devices cannot get certificates through it"), classification FailingEndpoint. Walkthrough topic NDES_SERVER_ERROR (RA private key access, RA expired or revocation failing, service account, IIS_IUSRS right / Intune module; S04, S05, S06, S40). PKI services card "Failing" (red), map node "NDES / SCEP" linked to the issuing CA and its host (the map search "ndes" finds it), "What to do next" and the executive summary through the Fail status; the related CA is no longer drawn as failing for an NDES finding. NDES messages say why the host is a lead in words, not "(ProbableCandidate)" | 7058b10+1 (B-3 commit) | `tests/Ndes.Tests.ps1` (loopback 500/500, both origins; 500 + other is not enough), `tests/TestRound0.Tests.ps1` (services card, map node and search, next action and walkthrough) | see the lab rerun row below |
| B-4 | Fixed (a one-byte placeholder value is not a CRL: no lead for a CA without delta CRLs, found by the demo world in the full suite): discovery reads the CRL objects under CN=CDP (`Get-MspkiAdCdpObject`, any user may read them) and registers the base and delta CRL of every CA the forest knows (Enterprise CA, or a CA certificate in AD by its common name) as CDP / Freshest CRL leads, so they are fetched, signature-checked, graded and shown in the Timeline even when the CA refused this account. Objects of unknown CAs are never fetched; an older key's CRL object is graded as historical (review item when stale) | (B-4 commit) | `tests/TestRound0.Tests.ps1` (leads for known CAs only, base + delta, current vs older key grading) | Lab CLI run as a standard user: the issuing CA's base and delta CRLs from AD now checked (Pass), before "Could not check" |
| B-6 (item 4) | Fixed: when no scheme of /certsrv/ lets a user in (HTTP 403 or 5xx, and HTTPS failing, closed or erroring; an HTTPS 403 is left as "answers", since it can be a deliberate restriction, found by the demo world in the full suite), the finding is a **Warning** "Web Enrollment (/certsrv/) is installed on <host> but not usable: HTTP refuses anonymous access ..., and the HTTPS connection fails (TLS handshake: ...)", with a note that it is not an NTLM relay target in that state; walkthrough topic WEB_ENROLLMENT_UNUSABLE (SSL required without a working HTTPS binding; left-over role; IP restriction). PKI services card "Not usable" / "Installed, not usable". A sign-in prompt, the page or a redirect on either scheme still "answers" | (item 4 commit) | `tests/TestRound0.Tests.ps1` (403 + TLS failure, 403 + HTTPS 401, services card), `tests/EndpointIdentity.Tests.ps1` (real loopback 403 without HTTPS) | see the lab rerun row below |
| P9 / step 5 claim | Fixed and corrected: the step 5 row above wrongly said the "ndes" search showed matches (the screen text said nothing matched, because NDES was not on the map). NDES is now on the map (B-3), and a new map search pans to its first match, so a match below the fold is not mistaken for none | (P9 commit) | `tests/TestRound0.Window.Tests.ps1` (large generated map: the bottom endpoint is out of view, its search brings it into view; fails on the old page) | Lab results in the real window: "ndes" gives "2 match the search" with the red NDES / SCEP node and its host in view; snapshot checked |
| B-10 (item 6) | Fixed: Explain mode underlines glossary terms inside sentences too (each term once per text, everyday words skipped, at most four per text), so the Overview's headline, actions and areas are explained. Each term is a focusable inline: Tab reaches it, its explanation opens as a tooltip on keyboard focus and is the screen-reader help text, Enter (or a click) opens the term on the Learn page; turning Explain off restores every text, its binding and its tooltip. Handlers are shared and tooltips built on focus, so the page stays within the 400 ms budget | (item 6 commit) | `tests/TestRound0.Window.Tests.ps1` (terms in sentences on the Overview; focus opens and blur closes the tip; help text; restore), `tests/GuiLearn.Tests.ps1` (budget, restore) | Snapshot of the lab results' Overview with Explain on: NDES, CAs, CRLs, LDAP, NTAuth, CA hierarchy ... underlined; checked |
| B-9 | Fixed: after a live run the Overview is built at once and the other pages (findings, tree, objects and palette, services, timeline) one by one as background dispatcher steps, so the window answers between them; a newer result drops the steps still queued. Opening a file and the tests keep the synchronous path. Measured on the lab results: the whole show took 1.2-2.0 s on the UI thread (summary 0.37 s, rows 0.24 s, tree 0.15 s, services 0.1 s ...) | (Lows commit) | `tests/TestRound0.Window.Tests.ps1` (deferred part well under the full show, every page filled once idle, stale steps dropped) | Lab harness rerun: see the lab rerun row below |
| B-7, B-8 | Fixed: the score explanation no longer uses `StaysOpen=False` (which holds the mouse capture and swallowed system close requests); it closes on Esc, on any click in the window, when the window is left, moved or closed, and the button toggles it. Its text says "Press Esc or select anywhere else" | (Lows commit) | `tests/TestRound0.Window.Tests.ps1` (opens, Esc closes, no mouse capture while open) | Lab harness rerun |
| B-11 | Fixed: a file that is not results.json gives "This file is not a results.json written by MSPKI Health Check: it is not readable as JSON (it may be another file, or cut short)."; any other failure says "The results in this file could not be shown. The Run log page has the technical details."; the parser's message goes to the run log only | (Lows commit) | `tests/Gui.Tests.ps1` (message is plain, no "Exception calling", "DeserializeObject" or "Invalid JSON primitive") | |
| Raw internals | Fixed: the CA refusal says "The CA host ... turned down this account's request to read the CA, so the CA was not read ..." and the RPC failure "... the CA itself could not be reached from this computer (its RPC port did not answer)"; 0x800706BA and the timing moved to the evidence. Discovery coverage reasons are in words ("not allowed to read it (access denied)") with the codes in a "Technical detail" tooltip. NDES messages no longer show "(ProbableCandidate)" (B-3 commit) | (Lows commit) | `tests/GuiConsistency.Tests.ps1` (reason without 0x code, code in Technical), `tests/Discovery.Tests.ps1`, `tests/Diagnosis.Tests.ps1` (topics still found) | Lab run: the CA findings and the Overview's coverage list read in words |
| B-12 | Fixed in TESTING.md: up to five actions (with "All N actions"), the four confidence words including Unknown, and step 14's not-scored wording as the window shows it | (Lows commit) | `tests/TestRound0.Tests.ps1` (TESTING.md agrees with the window) | |
| B-13 | Fixed: the expander header button carries the expander's accessible name ("Run options", "Discovery methods that succeeded", group names on the Findings page) | (Lows commit) | `tests/TestRound0.Window.Tests.ps1` (UI Automation name "Run options") | |
| B-14 | Fixed: with a Learn search, exact titles first, then titles that start with the query, then titles that contain it; the best match is selected | (Lows commit) | `tests/TestRound0.Window.Tests.ps1` ("CRL" first and selected) | |
| B-15 | Fixed: the Timeline footer counts distinct CAs (not certificate generations, not this computer's certificates) | (Lows commit) | covered by the lab snapshot; the fixture has no split generation | Lab results snapshot: "4 CRLs · 2 CAs" (before "3 CAs") |
| B-16 | Fixed: each finding's palette entry is also found by the title of its "What to do next" action (its diagnosis topic) | (Lows commit) | `tests/TestRound0.Window.Tests.ps1` (the first action's title finds its finding) | |
| B-18 | Fixed: Ctrl+O while a run is going, or while a cancelled run still saves its partial results, says so in a notice ("The cancelled run is still saving its partial results. The file dialog opens as soon as it has finished.") and opens the dialog when the run has finished | (persona Lows commit) | `tests/TestRound0.Window.Tests.ps1` (handled, queued, notice text) | |
| P3 (persona) | Fixed: the headline no longer says an unread CA's "CRLs and certificates were not checked" (they are checked where the CA publishes them, B-4); it says "... could not be read, so only what it publishes (in Active Directory and at its addresses) was checked." | (persona Lows commit) | `tests/TestRound0.Tests.ps1`, `tests/GuiMission.Tests.ps1` | |
| P7 (persona) | Fixed: when a CA has several certificates, each chain line names the certificate ("Chain of <CA> (certificate valid to 2028-07-20, current generation) is complete ..."); the generation word only when it is known | (persona Lows commit) | `tests/Analysis.Tests.ps1` (two generations give two different lines) | |
| G5 (persona) | Fixed: a finding's details list only the layers its check tested ("Discovery: Pass" alone instead of seven "Not tested" lines) | (persona Lows commit) | `tests/TestRound0.Tests.ps1` | |
| M5 (persona) | Fixed: tighter print styles (A4 margin 12 mm, smaller type and spacing in print only) so the summary fits one page | (persona Lows commit) | print check with the harness, see the lab rerun row | |
| M6 (persona) | Fixed: the printed summary no longer says "(see Discovery coverage)" (a window section); it points to "What this run did not check" below | (persona Lows commit) | `tests/GuiSummary.Tests.ps1` | |
| M7 (persona) | Fixed: with fewer than four scored runs the summary says "N runs of this forest so far, from X to Y: too few for a trend yet." | (persona Lows commit) | `tests/GuiSummary.Tests.ps1` | |
| G6 (persona) | No change: the Findings list is already sorted worst first (the six warnings are the first six rows); the status chips filter the rest. Recorded so the next round can judge it with a real user | | | |
| G4, G3, M4 (persona) | Partly: "(ProbableCandidate)", the raw 0x codes in the CA findings and in the coverage list are gone (raw internals row). The six "not sure" labels are a wording review for batch 2 | | | |
| Lab rerun (batch 1) | Harness on the real lab, standard user, after the fixes: step 0 Pass (B-2); `Probe-MspkiTesterWindow -AllPages`: every page's controls by name (A-1); step 1: 89 findings, exit 4, headline "Most urgent: NDES answers every SCEP request with a server error"; step 5: "ndes" gives "2 match the search" (P9); step 6 Pass (issuing CA's CRLs from AD on the Timeline, B-4); PKI services in the UI Automation tree: NDES "Failing", Web Enrollment "Not usable" (B-3, item 4); step 9: the summary prints on 1 page (M5; the 9.2 notice check failed only because the browser window covered the notice); step 1.5: Esc closes the score note (B-7); R1 x10: all finished, memory 329-528 MB in a sawtooth, 439 MB after the tenth run (B-17: no leak). Responsiveness: the harness now pings the window (one UI-thread round trip) apart from its name searches: slowest ping 79 ms through a run (B-9). Its whole-tree name search still takes up to 4 s at the finish while the pages are built, because A-1 made the tree far larger; a screen reader walking the whole tree at that moment would wait too (batch 2: consider building the page trees lazily). Accuracy: 6 true warnings as before, plus NDES Fail and Web Enrollment not usable (both true); 0 false positives | | | |

## Fix log (batch 2, 2026-11-29): honesty of the verdict

Principle: the tool never sounds more certain or more reassuring than what it checked. Each item has a test that fails on the old
behaviour (run against the previous commit's `src` in a separate worktree, or against the code before the change) and passes now.

| Item | What changed | Commit | Test |
|---|---|---|---|
| 1 Coverage model | `Get-MspkiRunCoverage` (`src/Model/Coverage.ps1`) builds, per score area, what was checked, partly checked, refused or not attempted, and what this tool never checks ("Beyond": CA-side settings ESC6/7/11/16, AD object permissions ESC5); per-CA facts (read, why not, CRLs and certificate checked). results.json `Coverage` (the adapter rebuilds it for older files). Shown under each area bar ("1 of 2 checks ran; the CAs' own template lists not read ..."), under the score ("13 of 19 checks ran."), in the headline and in the executive summary ("What this run did not check" by area, "Not covered by this tool") | b3ca498 | `tests/Batch2.Coverage.Tests.ps1` |
| 2 Score and band (B-5) | Band "Partial: not enough was checked to call it healthy." with the first coverage reason when coverage is not Full; any Fail makes a Healthy band "Needs attention"; an area that was not fully checked never shows 100 or "All checks passed" ("No problems found in what was checked (X of Y checks)", the word "partial", a bar for the share that ran); status bar "Partly checked". Rules in GUI-EXPERIENCE §6 | 8de33af | `tests/Batch2.Score.Tests.ps1` (every combination of coverage and problems) |
| 3 Map | Constructed CEP/CES addresses that never answered form one dashed, collapsed "Candidates (not confirmed)" group at the bottom of the column with the reason and every address; "Web host" only when a web server answered; the Published addresses tile does not count guesses | 5d362ef | `tests/Batch2.Map.Tests.ps1` |
| 4 Headline consistency | Headline (per-CA facts: "Their CRLs and their CA certificates were checked where they publish them; their own settings were not."), Timeline, Findings area filter, CA cards and summary read one coverage model; a test checks each headline claim against the coverage and the Timeline rows | 37d4324, 3146295 | `tests/Batch2.Consistency.Tests.ps1` |
| 5 "Observed" | The NTAuth/AIA finding states where the lifecycle came from and compares the CA versions read from the certificates; the renewal cause is observed only when the CA itself lists the generation or the version rose; both generations V0.0 make "rebuilt or reinstalled" the observed top cause | e07b42d | `tests/Batch2.Observed.Tests.ps1` |
| 6 Verdicts | Every action: Act now, Plan a fix, Accept and document or Ask the PKI owner, with a one-line reason (topic data, else status); Overview rows, summary, demo site | 1413148 | `tests/Batch2.Verdict.Tests.ps1` |
