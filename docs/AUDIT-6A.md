# Audit 6A: independent release audit, first half (2026-12-02)

Find and report only: no product code, test, tool or rubric was changed, nothing was fixed, and nothing was changed on a lab server.
Scope: the groups of `docs/AUDIT-6-SCOPE.md` whose commits carry the co-author line of Fable 5.2 (FIX-1 `6fff2eb..6712d48`, GUI-1
`2ac59d6..358da3a`, GUI-2 `7f06de2..e0ed169`) or Sonnet 5.5 (FIX-3 `52ca942..5fd9319`); the whole window as a user sees it; the Part B
sweeps over the whole product. The groups built by Opus 5.5 are audited later by another model: they were not judged here, and what was
seen there anyway is marked "(Opus area)". Lab names are replaced with the generic names of `docs/NAMING.md`; the sample uses the demo
world of `docs/DEMO-WORLD.md`.

## Verdict in one line

**Not ready for a test release.** The scan engine stays safe (read-only, anonymous, bounded, no secrets: every sweep is clean) and the
whole suite passes (2,919 of 2,919). But the fix-script screen can produce a "Run it like this" line that runs more than the script
(A6A-01, High), the window fails the fixed rubric (A6A-02, High), the first page draws the new hierarchy with its sub CA missing
(A6A-03, High), and the issued-certificate table can list every certificate under the label "Expire within 30 days of the run"
(A6A-35, High). Counts: Blocker 0, High 4, Medium 19, Low 14 (37 findings).

## How this audit was done, and its limits

- One timed full suite, then 30 heavy files and one small baseline file timed one at a time (all through `tests/Invoke-MspkiTestSuite.ps1`). Three results
  files: a fresh administrator run with the issued-certificate option, a fresh normal-user run through the scheduled task (not elevated,
  the standard account), and the two-hierarchy simulator sample. Each was rendered in light and dark at the minimum size and 1920 x 1080.
- The repository renderer of the review set fails (A6A-10), so the same steps were run from a private copy. Its issued-certificate state
  files carry the derived second hierarchy twice (an artefact of that copy, not of the product): those frames were used for wording and
  layout only, never for counts.
- Code was read with line numbers; claims were proven by running the product's own functions off screen, by parsing (never running)
  generated script text, and by reading frames at full resolution (a suspected defect seen on a half-scale contact sheet was always
  checked on the full frame first).
- The window was driven by keyboard only with the developer tester harness as the administrator, on the administrator's results and
  (for the issued-certificate job, which the lab runs cannot fill) on the sample; UI Automation read every answer.
- Not possible here: a person with a screen reader, real Windows high contrast, DPI above 100 %, the window run as the normal user
  (E2), and execution policy with a downloaded zip (see the last section).

## Findings

Fix type: **GUI design** (look or behaviour of the window), **mechanical** (a clear change, no decision), **engine** (scan engine data),
**design decision** (the owner decides first). Group: who built the code the finding is in.

| ID | Sev. | Area | Evidence | Why it matters | Suggested fix | Fix type |
|---|---|---|---|---|---|---|
| A6A-01 | High | Fix scripts, command line (FIX-3 / GUI-2) | `src/Model/FixScriptView.ps1:36-44` (`ConvertTo-MspkiFixScriptLiteral`) doubles only the ASCII apostrophe; every filled value goes through it (`:108`, `:111`, `:120`). Windows PowerShell also ends a single-quoted literal at U+2018 to U+201B. Proven by parsing only (nothing run): a name holding one typographic apostrophe breaks the line, and a crafted name parses as extra statements with no error. Values come from AD names and URLs (RP-12, 13, 14, 30, 31, 33, 35, 37 to 40, 42; RP-13 URL-decodes its value). `tests/Gui2.FixScript.Tests.ps1:72-76` tests the ASCII quote only | The line is made to be pasted into an elevated window on a CA or a domain controller. Class: command injection through unescaped Unicode quote characters. The estates that need RP-14 (template ACL) are those where others can write template objects | Escape with `[System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent` (public in 5.1), or leave the placeholder when a value holds any of U+0027 and U+2018 to U+201B; a test that parses the line for each of the five characters | mechanical |
| A6A-02 | High | GUI (all groups) | Rubric below: A3 7, A5 6, A9 6, A10 6, C1 7, C4 7 | The fixed PASS gate (every category at 8 or more, no defect a customer would notice) is not met | Fix the GUI findings below, then a fresh independent round | GUI design |
| A6A-03 | High | Overview map card (GUI-2) | Frames `*-fhd/12-summary-map` of the normal-user and administrator runs (both themes): the new offline root's edge ends at an empty point; the new sub CA has no node and no label, but its 11 outgoing edges start from that point; edges leave the card's top edge; the last address is cut under "Open the whole map". The rule that causes it, `docs/GUI-DESIGN.md:958`: "a node cut by the top edge of the map card is not drawn" (its edges still are). The full map page shows the sub CA (`*-fhd/30-map`) | The first page of a run shows the new hierarchy's root issuing to nothing. The GUI-2 builder listed only the faded last label (`GUI-DESIGN.md:535-536`) | Fit the card to the graph, or show a subset in which every drawn edge ends at a drawn node; a test that fails on an edge without both ends | GUI design |
| A6A-35 | High | Issued certificates, quick filter (GUI-1 `c41c3e3`; palette route FIX-3) | E1 on the sample, keyboard only: Ctrl+3, Ctrl+K "expire 30", Enter. The tile "Next 30 days 0" is selected and the chip says "Expire within 30 days of the run", but the table holds all 84 certificates (the first rows valid to January 2027 and 2028) and its footer says "Showing all 84 certificates" (E1 screenshot `e1-sample/001-J4`, kept under `out\`). Cause: `src/Gui/GuiPkiPage.ps1:878-886` marks the tile and, when the rows are not loaded yet, starts the load and returns; the load is sent with `Filter = ''` (`:817`) and its answer is bound as it is (`:861-867`); a tile, search or CA chosen while the rows load is dropped the same way (`:800`). Once loaded, "expire 90" gives "Showing 8 of 84", right. `tests/Fix3.Accessibility.Tests.ps1:134-142, 219-225` check only the chip and the stored filter after this palette entry, never the rows | The view's first question is "what expires soon?", and the palette offers exactly this entry. The table contradicts its own label and the tile's count; with a large CA database (a load of seconds) a tile clicked during the load does the same | After a load, apply the current search, CA and quick filter (or send them with the load); a window test that chooses a tile before the rows arrive and checks the rows and the "Showing" line | mechanical |
| A6A-04 | Medium | Honesty, area lines (FIX-1 3.1; areas older) | Score areas `src/Gui/GuiMission.ps1:5-12` ("CA hierarchy" = categories CA and Hierarchy) against coverage areas `src/Model/Coverage.ps1:182, 205` (the CA-side settings read, category CA, filed under "Enrollment security"). Normal user: window "CA hierarchy 85 · All 3 checks ran" (`user-*-min/10-summary`), executive summary "CA hierarchy 85 · 2 warnings, 8 not checked". Administrator: "69 · All 3 checks ran" against "4 warnings, 5 not checked" | The area that holds the refused checks reads complete in the window and incomplete in the summary; for the normal user it also reads 16 points healthier than the administrator's | One area table for score, coverage and summary; "not checked" on the area whose findings were not checked | mechanical |
| A6A-05 | Medium | Honesty, hierarchy (GUI-1; model older) | Pure model call on an inventory of an Enterprise root plus a self-signed partner root published only in AD: `Kind OfflineRoot`, `ExpectedOff True`, "Offline root CA" (`src/Discovery/CACertificates.ps1:129`, `src/Model/Hierarchy.ps1:88, 92`, `src/Gui/GuiMap.ps1:184`); the pane says "A standalone root is normally kept switched off ... that is how it should be". Seen in a frame too: a root with "no CA under it in this forest" is still "Offline root CA · Expected off" and counted in "3 offline roots (expected to be off)" (`issued-denied-light-fhd/45`). No test of a root with no CA under it (`tests/Gui1.Hierarchy.Tests.ps1`) | Many forests publish partner or public roots in the Certification Authorities container. The window then calls a stranger's root "your offline root, expected off": an inference shown as fact (rule 8) | "Offline root" only when a CA of this forest chains to it; otherwise "Root published in AD (no CA of this forest under it)"; add the test | design decision |
| A6A-06 | Medium | Honesty, issued certificates (GUI-1) | `src/Gui/GuiPki.ps1:784`: state NotRead always says "Not read (network checks were off, or the CA has no usable address)". Sample: network checks on, the CA had an address; the run's own finding says the CA "did not answer this account earlier in the run" (`sample-*/47`, `47a`). "Not read" also names three states in three tones (`:781`, `:875`, `:1148`), the same refusal is "Could not check" in the full-state list (`:782`, `:1147`), and the hierarchy's Issued column says "Not read" for both "refused" and "component missing" (byte-identical frames `issued-denied-*-fhd/45` and `issued-componentmissing-*-fhd/45`) although `GUI-DESIGN.md:968-969` promises the reason | The pane gives a cause the data rules out, next to a run-options line that says "network checks on"; one fact reads three ways | Take the reason from the CA's own finding; one word per state; the reason under "Not read" in the hierarchy | mechanical |
| A6A-07 | Medium | Honesty, fix-script card (GUI-2) | `src/Model/FixScriptView.ps1:195` excludes only Pass and NotApplicable, so Information findings get repair cards. Guided card on normal states (`*-light-min/25g` of both lab runs): "KRA object ... (normal when key archival is not used)" with "No proven fix script for this finding. Key archival is a sensitive decision. Follow the guided steps below." (administrator run: 6 such notes; sample: 9). "Proven fix script" on two preventive notes (RP-42 on Information findings that say "nothing is lost yet", `src/Analyzers/CertPublishers.ps1:78`; `user-light-min/25a`) with no word that the change is optional | A normal state reads as a repair to do; a preventive change reads as a fix of a fault | No repair card on Information findings, or a neutral line ("Nothing to repair: a note"; "Optional, preventive") | mechanical |
| A6A-08 | Medium | Honesty, actions and summary (older; Opus area for the topics) | `src/Gui/GuiMission.ps1:294` default verdict "Plan a fix · Nothing is failing yet: fix it in a planned change before it causes an outage." on "This computer reported an enrollment problem": three Confirmed warnings that record enrolments that failed through the forest's enrolment web service. Administrator Overview action 4; normal user's executive summary, top action 3 | The page for managers says "nothing is failing yet" beside "the service answered with a fault" | Verdict from the finding (a failed enrolment is failing now); a test per verdict | mechanical |
| A6A-09 | Medium | Honesty, areas (older; Opus area for the services page) | The same three warnings (category LocalEvidence) are in no score area (`GuiMission.ps1:5-12`); the executive summary says "Enrollment services: No problems found in what was checked" and the PKI services page "no service has a finding that needs attention" (`*/80-services`) | The area and the page a reader checks for enrolment read clean while enrolment failed | Score LocalEvidence enrolment failures in "Enrollment services" and link them on the services page | design decision |
| A6A-10 | Medium | Review tooling (FIX-3 C1; broken by FIX-5 D1, Opus) | `tools/dev/Render-MspkiReviewSet.ps1:70` reads `samples\base`, which `New-MspkiEstateSample.ps1:46-60` no longer writes for the default call since `42468d8`: "Cannot find path ...\samples\base", exit 1 after 19 s, no frame. `tests/Fix3.ReviewSet.Tests.ps1:25-29` only greps the source and passes. Given a base that already holds the second hierarchy, the sample tool adds it again (`:57-69`) | The set `docs/TESTING.md` requires for every review cannot be rendered by its own tool since 2026-12-01 | Pass an explicit base; one test that runs the sample step to its first frame; refuse a base that already holds the second hierarchy | mechanical |
| A6A-11 | Medium | Findings page at minimum size (GUI-2 layout) | `user-dark-min/20-findings`, `*-light-min/25a`, `sample-*-min/20`: the filters take three or four rows and the grid shows four rows; the right pane says "Nothing selected" | The page the product is built around shows four findings at a time at the supported minimum size | One chip row that scrolls, or filters behind one button; at least eight rows at the minimum size | GUI design |
| A6A-12 | Medium | Findings grid, cut text (GUI-2) | Severity column 80 px, a plain text column (`src/Gui/MainWindow.xaml:1523`): "Review required" shows as "Review rec" at 1920 x 1080 (`sample-light-fhd/20-findings`, crop at full resolution) and "Review re" at the minimum size (`sample-*-min/25g`), no ellipsis, no tooltip; also in the committed `docs/img/gui-2/fix-script-card-dark.png`. The builder listed the 1920 case (`GUI-DESIGN.md:534`), not the minimum size. The walk test checks only TextBlocks that trim (`tests/Gui2.Window.Tests.ps1:63`) | A severity value is cut on the main grid at both sizes, and the test cannot see this kind of cut | Size the column to its longest value or trim with a tooltip; extend the walk to grid cells (realised width against text width) | GUI design |
| A6A-13 | Medium | Consistency (GUI-1 hierarchy; Objects is an Opus area) | Same CA, same run: Objects "Certification authority ... skipped" with a Skipped pill and 45 findings (`admin-light-fhd/70-objects`, crop); the hierarchy "Healthy · 7 notes" (`admin-light-min/45`) | The same fact must read the same everywhere | One rule for a CA's state, used by the hierarchy, Objects, the map and the cards | mechanical |
| A6A-14 | Medium | Template matrix (GUI-1) | `sample-light-min/46b`, `issued-capped-light-min/46c`: a template row shows a warning cell "(!) No object i" (cut, `src/Gui/GuiPki.ps1:425`) while the chip says "With findings 0" (`:436` counts template-targeted findings only; the warning targets the CA) | A reader who filters "With findings" finds nothing; the cell is cut at the minimum size | Count the row, or call the column "Notes"; room or a tooltip for the cell | mechanical |
| A6A-15 | Medium | Discovery map at minimum size (map: Opus area; layout GUI-2) | `admin-*-min/30-map`: the first view shows the "Root CAs" and "Issuing CAs" columns empty (every CA is out of view at 84 %); the zoom bar and the mini-map cover map content; Fit (`30h`) shows all 37 objects at 25 %, unreadable | The headline page looks empty at the supported minimum size | Open on the CAs; keep the zoom bar off the content | GUI design |
| A6A-16 | Medium | Fix-script screen order (GUI-2) | `src/Gui/MainWindow.xaml:3071-3148`: "How to verify" and "How to undo" come after the script (`:3140-3142`; frames `*/25c`, `25e`, `25f`). Risk and restart are on the first screen | C3 asks for risk, restart and undo before the script; undo is reached only by scrolling past the script or with "Copy undo steps" | Undo beside risk and restart on the first screen | GUI design |
| A6A-17 | Medium | Fit of offered scripts (FIX-3 D; topics and catalog: Opus area) | State One shows no "confirm the cause first" (`FixScriptView.ps1:199`). RP-42 offered as "Proven fix script" on an Inferred finding ("?" in the grid; `user-light-min/21-findings-grouped`); RP-03 offered for a leftover test certificate in the computer's personal store whose name is in the partner forest (`user-light-min/25c`, `admin-light-min/25b`; the diagnosis's own advice is to reissue the certificate without the name); RP-15 for every unreachable NDES although `FixCoverage` calls the firewall case guided | TEST-ROUND-1 asks for no misfit script; a confident card on an inferred or ambiguous finding invites the wrong change | "Confirm the cause first" on every Inferred finding; RP-03 only for a name that appears in a published address or a CA certificate | design decision |
| A6A-18 | Medium | Keyboard focus (GUI-2 / FIX-3) | `src/Gui/Theme.xaml:710-725`: the read-only `ValueText` box has `FocusVisualStyle` null and a bare template (no border, no trigger), yet it is a Tab stop. 13 of the fix-script screen's 21 Tab stops use it. E1, in the real window: five Tabs from "Why it happens" to "Rights needed" left the window pixel-identical (two screenshots with the same SHA-256) | A keyboard user tabbing through the fix-script screen loses the focus for most stops | A focus border for `ValueText`, or `IsTabStop` false where the text is also in a named group | GUI design |
| A6A-19 | Medium | Release package (Opus tool) | `tools/dev/New-MspkiRelease.ps1:55-56` allow-list; package built into `out\` (134 files): `README.md` has 8 of 11 relative links to files not shipped; `docs/TEST-ROUND-1.md`, the testers' own page, links `CHANGELOG.md` and `docs/USER-GUIDE.md`, neither shipped | Testers open the package and the guide they are told to read is missing | Ship the user guide and the changelog; check every relative link in the release test | mechanical |
| A6A-20 | Medium | Consistency, statuses (Opus area) | "CA database reader not installed": Skipped/UNSUPPORTED, "Could not check", for the issued inventory, and Skipped/NOT_APPLICABLE, "Skipped", for the NDES evidence, in the same run (`admin-light-fhd/25b`; results) | One cause, two statuses | One status code for "component not on this computer" | mechanical |
| A6A-21 | Medium | Template matrix, one CA (GUI-1) | `admin-*-min/46b`, `user-light-min/46b`: with "CA: <legacy sub CA>" chosen, "Showing 23 of 50 templates", but that CA's column is the fourth and off-screen; the visible CA columns are almost empty | The 23 rows look unrelated to the filter until the reader scrolls sideways | Show the chosen CA's column first, or only that column | GUI design |
| A6A-34 | Medium | Responsiveness, the 50 ms rule (window; all groups) | C5: ten deferred shows per file after a warm-up, every sample kept. With both real files three stages hold the window's thread longer than 50 ms on every show: Findings 112 to 158 ms, Services 106 to 160 ms, Objects 66 to 91 ms. Only the small fixture stays under (Findings 28 to 48 ms; Services once 105 ms in ten). The stage test uses that fixture and the best of three (`tests/TestRound0.Window.Tests.ps1:106-141`), so it cannot see the real case. GUI-2 disclosed Findings and Objects as open (`docs/GUI-DESIGN.md:508-509`); the Services stage is named by no one | The rule holds for the test's file, not for a real estate: each result shown freezes the window up to 160 ms, three times | Split the three stages into steps under 50 ms; a stage test on a results file of real size (200 or more findings) with every sample under the rule | mechanical |
| A6A-22 | Low | Test suite duration (the history scan is older; growth from all groups) | Full suite 28 min 0 s (1,680 s) for 2,919 tests, against 633 s two days earlier. 31 files timed alone: `Hygiene.Tests.ps1` 742 s (44 %); its two history scans run about 650 `git grep` passes over the full content of every commit (`tests/Hygiene.Tests.ps1:527-534`, `:553-563`; 382 commits, 61 names) and were still running nine minutes into the file's twelve; `DemoGenerator` 114 s; `Release` 94 s; 18 window files 316 s | The harness limit (90 min) is far, but the suite grew 2.65 times in two days and its largest part grows with every commit; a 28-minute suite pushes builders to run only the files they touched | Scan only commits not scanned before (a cache under `out\` keyed by the list's hash), or one `git grep -f` per batch for all names; keep the full scan for a release | mechanical |
| A6A-23 | Low | Fix-script values (GUI-2) | Switch parameters (Required false, default empty) show as `''` "Script default" (`*/25d`) | Reads as an empty string value | "Off unless you add -Name" | mechanical |
| A6A-24 | Low | Docs | `docs/GUI-DESIGN.md:931` "byte for byte the catalog's"; `FixScriptView.ps1:93, 146` make every line end CRLF. `docs/REQUIREMENTS.md:16, 206, 339, 373` name `-CertificateFile` and `-IncludeCertUtilVerify`; `Invoke-MspkiHealthCheck.ps1` has neither | Claims that read as stronger or more complete than the code | "The same text (line ends CRLF)"; mark the two parameters as planned | mechanical |
| A6A-25 | Low | Docs, frames | `docs/img/gui-1/cas-hierarchy.png` (an unread CA's CRL "Healthy"), `docs/img/gui-1/cas-issued-certificates.png` (expired rows "Issued"), `docs/img/gui-2/fix-script-card-dark.png` ("Review rec") | The design document shows defects that were fixed (or A6A-12) | Re-render from the review set | mechanical |
| A6A-26 | Low | Tests | Names that promise more than the body: `tests/Fix1.ExitCode.Tests.ps1:80` ("in REQUIREMENTS.md and in the README", checks REQUIREMENTS only). A static XAML check that passed while the glyph was wrong (`tests/Fix3.Honesty.Tests.ps1:76-84`; the realised-cell test now covers it). Untested rules: A6A-01's five quote characters; a root with no CA under it (A6A-05); A6A-27; focus visuals (A6A-18); the renderer end to end (A6A-10); a quick filter chosen before the issued rows load (A6A-35); stage timings on a results file of real size (A6A-34) | Rules that can break unseen | One test each; rename or drop the static check | mechanical |
| A6A-27 | Low | Service state (FIX-1) | `src/Discovery/CAServiceState.ps1:53` (Running only when the state is "Running") and `src/Discovery/CAProperty.ps1:345-348`: a service that is starting, stopping or paused becomes SERVICE_STOPPED, Fail, Confirmed, "is not running ... While the service is down the CA issues no certificates" | A CA that is starting during the run is reported down, with confidence "Confirmed" | Report the state as read ("starting", "paused"), Inferred, and re-read once | engine |
| A6A-28 | Low | Wording, issued states (GUI-1) | Component missing: "the in-box certificate database view that comes with the AD CS management tools" (`admin-*-min/47`, `issued-componentmissing-*/47`); the per-CA list repeats the same reason four times in three-line wraps (component missing and denied, minimum size) | "In-box" and "comes with the management tools" contradict; repetition hides the one fact | "The CA database view of the AD CS management tools, which is not on this computer"; one line when every CA shares the reason | mechanical |
| A6A-29 | Low | Issued grid at minimum size (GUI-1) | `sample-light-min/47`, `47a`: CA "Aurora Iss...", template "Alcyone-Au..." cut on every row (`GUI-DESIGN.md:955` "names whole first" does not hold at this size); with a capped notice and a filter the table shows one to three rows (`issued-capped-light-min/47a`) | Templates that share a prefix cannot be told apart; at this size the table nearly disappears | The template's short name; a one-line notice | GUI design |
| A6A-30 | Low | Unexplained marks (older) | The "Observed" chip on actions (`src/Gui/GuiMission.ps1:359`); the Findings column "Sure" with check, link and "?" glyphs (`MainWindow.xaml:1530`, `src/Gui/GuiModel.ps1:44`) has no legend at the minimum size | Marks a reader must guess | Tooltip and a legend line | GUI design |
| A6A-31 | Low | Other pages (Opus areas, seen) | Welcome at 1920: a narrow card, about 60 % of the window empty (`*-fhd/00-welcome`); Timeline at the minimum size about two rows of bars; History "forest unknown", "Start time unknown", six "not scored"; Objects "Forest mode: Unknown" in the administrator's run | Wasted space and unfinished values a customer notices | GUI polish session | GUI design |
| A6A-32 | Low | Review set (FIX-3 tooling) | Byte-identical frames inside one set (SHA-256 of 1,244 frames): 45a = 45 (32 of 32 sets), 81 = 80 (12 of 12), 05-build-1250ms = 05-build-2100ms = 10-summary (6), 36b = 36 (4), 33 = 32 (4), 25-walkthrough-checked = 20 (2) | A reviewer is told a state was rendered when it was not | Choose a state that differs, or fail the render when two frames are equal | mechanical |
| A6A-33 | Low | Severity data (engine, Opus area) | Fail findings with Severity None show an empty Severity cell beside Warnings marked Medium (sample: three); the hierarchy's Status column then says "Critical" for one failing CA and "Failing" for another (`src/Gui/GuiView.ps1:581-597`, `issued-*-fhd/45`) | Reads unfinished; a sort by severity puts failures last (A5-16 class) | A severity for every Fail | engine |
| A6A-36 | Low | Keyboard, F6 into a details pane (older) | E1: on Findings, F6 from a grid row puts the focus on the pane host, a `ContentControl` that is focusable but has no name (`src/Gui/MainWindow.xaml:664-666`, `:1549`; `src/Gui/GuiApp.ps1:2218`, `:2244`). UI Automation then reports the window itself as focused; four Tabs reach "Open the fix script" | After F6 a screen reader has nothing to announce but the window's title | Move the focus to the pane's first control, or name the host | mechanical |
| A6A-37 | Low | Palette, template filters (GUI-1 / FIX-3) | E1: Ctrl+K "on no CA" offers a single template first; the template chips "On no CA", "AD and CA disagree" and "With findings" have no palette entry, and the matrix command's words have no "no CA" (`src/Gui/GuiPalette.ps1:94`), while the issued-certificate tiles have entries | The palette is the promoted way to everything (the tour names Ctrl+K); one view's filters are missing from it | Palette entries for the template chips | mechanical |

Counts: **High 4** (A6A-01, 02, 03, 35), **Medium 19** (A6A-04 to 21, 34), **Low 14** (A6A-22 to 33, 36, 37). A6A-34 to 37 came from the
measurements and the keyboard run after the frames had been judged; the table is ordered by severity, not by number.

## Part A: start

**A1. Leftover check, suite and time.** Leftover check at the start: clean. One timed full suite through
`tests/Invoke-MspkiTestSuite.ps1`: **2,919 run, 2,919 passed, 0 failed, 0 skipped, 28 min 0 s** (leftover check after: clean). The
suite took 565 s for 2,062 tests at AUDIT-5 and 633 s for 2,455 tests at REVIEW-GUI-1 (2026-11-30); two days later 464 more tests cost
about 1,050 s more. Where the time goes (31 files timed alone through the harness; the other 111 by subtraction):

| Files | Tests | Seconds | Share |
|---|---|---|---|
| `Hygiene.Tests.ps1` (most of it the two history name scans, `:527-534` and `:553-563`) | 562 | 742 | 44 % |
| `DemoGenerator.Tests.ps1` (builds the demo world) | 14 | 114 | 7 % |
| `Release.Tests.ps1` (builds and checks a package) | 9 | 94 | 6 % |
| 18 window files (`Gui1.PkiWindow` 66 s, `GuiMemory` 41 s for 3 tests, `Gui` 36 s, `TestRound0.Window` 26 s, ...) | 370 | 316 | 19 % |
| `Reporters`, `DemoSite`, `Fix3.FixScripts`, `Fix5.EstateEngine`, `Audit.Probes` and five small files | 187 | 148 | 9 % |
| the other 111 files | 1,777 | about 266 | 16 % |

A risk, but not yet to the release: the harness stops at 90 minutes; the risk is to the work. Nearly half of the time is one scan that
grows with every commit and every private name, and a 28-minute suite pushes each builder to run only the files they touched (A6A-22).

**A2. Three results files.**

| File | How | Exit | Findings | Coverage | Fix scripts attached | Score in the window |
|---|---|---|---|---|---|---|
| Administrator | fresh run, issued-certificate option, 76 s | 3 | 223 (Pass 128, Information 71, Warning 11, Skipped 10, Not applicable 3) | Partial 18 of 20 | RP-42 x3, RP-06 x2, RP-03 x1 | 88 "Needs attention", "Partial score" |
| Normal user | scheduled task, standard account, not elevated, 72 s | 3 | 218 (Pass 125, Information 68, Warning 9, Skipped 13, Not applicable 3) | Partial 18 of 20 | RP-42 x3, RP-03 x1 | 91 "Partial" |
| Sample | two-hierarchy simulator (an engine run on the demo world) | n/a | 175 | partial | 8 | 50 "At risk" |

The issued-certificate option read nothing in either lab run: the CA database view is not on this computer (D14), so every CA reads
"component missing". The FIX-1 claim that a normal user's lab run now ends with exit 3 holds.

## Part B: objective sweeps (whole product)

**B1. AV/EDR safety: clean.** No `Invoke-Expression` or its alias, encoded command, execution-policy switch, hidden window, compiled
`Add-Type`, P/Invoke, private reflection, download cmdlet, `Start-Process`, WMI method run or `certutil` call in `src\` or the entry
scripts. `Add-Type -AssemblyName` only for WPF (`src/Gui/GuiApp.ps1:34-36`) and `System.Web.Extensions` (`src/Model/JsonReader.ps1:42`);
Base64 decoding only in `src/Model/BinaryData.ps1:33`. Runspace scripts are literal blocks or literal reader names. `src\` never
references `tools\dev\`. **The fix-script catalog cannot be run:** it is loaded only with `Import-PowerShellDataFile`; its text goes only
to a text box, the clipboard (`src/Gui/GuiFixPage.ps1:100`), a file (`src/Gui/GuiState.ps1:212`) and the HTML report, encoded
(`src/Reporters/Export-MspkiHtml.ps1:192`). The only hand-off to the shell, `Open-MspkiGuiPath` (`GuiApp.ps1:1688-1702`), is called for
the report beside the results file, the output folder and the executive summary only (`GuiApp.ps1:2435, 2442`; `GuiSummary.ps1:240`);
no path reaches a saved script. 44 catalog entries, 43 offerable; RP-45 is not.

**B2. Read-only and credentials: clean.** No enrol, request, revoke, publish, restart or configure call in the scan engine; the CA-side
reads use only `Get*Value` methods of StdRegProv (`src/Discovery/CAConfiguration.ps1:38-61`); the service read is `Get-Service`
(`CAServiceState.ps1:14`). LDAP referrals off (`src/Discovery/Ldap.ps1:65`). Web requests anonymous: `UseDefaultCredentials` false, no
credentials, no pre-authentication, no automatic redirect, no proxy unless `-UseSystemProxy`, a size cap (`src/Probes/WebProbes.ps1:128-133`).
Redirects recorded and followed by hand only to the same host (same port or 80/443) or a host named by trusted evidence, at most five
(`WebProbes.ps1:244-294`); never followed for OCSP, `/certsrv/`, the plain-HTTP CES probe, the standard OCSP path and NDES. Links in a
downloaded CRL are followed only after its signature verified (`src/Analyzers/EndpointHealth.ps1:1087-1107`). The NDES admin page is
opt-in. No private key, export, SecureString, credential object, challenge password or client certificate anywhere in `src\`.
Every network call, its target source and its trigger:

| # | Call | Where | Target from | When |
|---|---|---|---|---|
| 1 | DNS A/AAAA/CNAME | `NetworkProbes.ps1:61, 102` | hosts of leads (AD, CA properties, verified certificates and CRLs) | every lead |
| 2 | DNS SRV for domain controllers | `AdContext.ps1:87` | this computer's and the forest's domains | start of every run |
| 3 | DNS SOA, PTR, A | `DnsIdentity.ps1:139, 232, 256` | addresses of discovered PKI hosts | identity stage |
| 4 | LDAP RootDSE (integrated) | `AdContext.ps1:47` | the located DC | every run |
| 5 | LDAP searches (integrated, no referrals) | `Ldap.ps1:50-65`; `CertPublishers.ps1:116-130` | the selected DC, the GC, DCs of other domains from Configuration server objects | every run |
| 6 | LDAP URL content | `WebProbes.ps1:517`, gate `HostScope.ps1:72` | `ldap://` AIA/CDP of allowed hosts only (rule 4) | endpoint stage |
| 7 | TCP connect | `NetworkProbes.ps1:146` | lead hosts | reachability |
| 8 | HTTP GET AIA/CDP/delta | `EndpointHealth.ps1:385` -> `WebProbes.ps1:128` | URLs in certificates, CRLs, CA properties | endpoint stage |
| 9 | OCSP request (D15, D20) | `EndpointHealth.ps1:620, 681, 734` | responder from a verified certificate or CA configuration | endpoint stage |
| 10 | OCSP standard path | `HierarchyHealth.ps1:598` | Enterprise CA hosts | every networked run |
| 11 | Web Enrollment standard path | `EndpointIdentity.ps1:380, 383` | proven PKI hosts | identity stage |
| 12 | CES/CEP | `EnrollmentServices.ps1:288, 433` | URLs on the Enrollment Services objects | services stage |
| 13 | NDES GetCACaps, GetCACert (admin page opt-in) | `NdesProbe.ps1:122-124` | NDES hosts from AD and CA evidence | services stage |
| 14 | TLS handshake | `WebProbes.ps1:414, 434` | https hosts of leads | TLS layer (the chain engine may fetch the server certificate's AIA: documented limit) |
| 15 | CA properties (DCOM) | `CAProperty.ps1:71` | Enterprise CAs from AD | every run |
| 16 | CA database, issued inventory | `IssuedCertificates.ps1:19` | Enterprise CAs | only with `-IncludeIssuedCertificates` |
| 17 | CA database, NDES evidence | `NdesEvidence.ps1:27` | Enterprise CAs | every run (administrator-only, D19) |
| 18 | Service state (SCM) | `CAServiceState.ps1:14` | an Enterprise CA host | only after a CA read timed out or failed with 0x800706BA/6D9 |
| 19 | CA-side settings (WS-Man, StdRegProv `Get*Value`) | `CAConfiguration.ps1:29, 35` | Enterprise CA hosts (D11) | every run |

**B3. Bounded discovery: clean.** The CA-side read loops over the Enterprise CAs of AD Enrollment Services only
(`src/Analyzers/CAConfiguration.ps1:257-259`); the service read runs only for the host of an Enterprise CA whose read failed
(`CAProperty.ps1:491, 513`); constructed web paths go only to Enterprise CA or CES hosts. No probe target without an authoritative source
was found.

**B4. Public-repo hygiene: clean.** The suite's history test scans 382 commits on all refs with the private list of 61 names: no hit.
Exemptions added since AUDIT-5 (two exact host look-aheads with self-tests; three source host names; two RFC section numbers; the
catalog files by full path) are exact and still needed. `.gitignore` now covers private folders, captures, snapshots, keys and backups.
`docs/img/` (9 PNGs) and `site/` hold demo-world names only. The Pages workflow is least-privilege (contents read; pages and id-token
write on deploy only; `persist-credentials: false`) and its five actions are pinned to commit SHAs that equal their tags today.

**B5. Release package.** `tools/dev/New-MspkiRelease.ps1` into `out\` only: 134 files (two entry scripts, README, LICENSE, two docs,
one fixture, `src\` with BuildInfo), no tests code, no `tools\`, no `site\`, no `ref\`. Missing: the linked docs (A6A-19). From a fresh
folder: the command line ran (`-SkipNetwork`, exit 5 as expected, every output written) and the window rendered 65 frames from the
packaged fixture.

## Part C: the Fable-built and Sonnet-built work

**C1. Claims of `docs/AUDIT-6-SCOPE.md`.**

| Group | Claim | Result | Evidence |
|---|---|---|---|
| FIX-1 | A stopped CA service is a Fail with its own code; a refused read stays "needs rights" | Holds | `CAProperty.ps1:345-367`; `tests/Fix1.CaRead.Tests.ps1` (16 behavioural cases). Gap: starting or paused service (A6A-27) |
| FIX-1 | Exit codes: admin-only checks never decide 5 or 6 (D19); a normal user's lab run is 3 | Holds | both lab runs exit 3; `tests/Fix1.ExitCode.Tests.ps1` |
| FIX-1 | Area scores and coverage agree | Does not hold | A6A-04 |
| GUI-1 | Hierarchy from AKI/SKI, offline roots "expected off" | Holds for this forest; the offline-root rule over-reaches | A6A-05 |
| GUI-1 | Template matrix: AD against the CA, "On no CA" | Holds | `*-light-min/46c` (19 of 50 on no CA, legend); A6A-14, A6A-21 |
| GUI-1 | Issued certificates: every state designed, expiry tiles agree with rows | Holds for layout and counts; one wrong reason | `sample-*/47a`, `47b` (49 days left, in "Next 60 days"); A6A-06 |
| GUI-2 | Nothing cut without a tooltip (pills, tile labels, headers, names) | Holds for pills and tile labels in the frames opened; not for grid cells and issued names at the minimum size | A6A-12, A6A-14, A6A-29 |
| GUI-2 | The Overview map card never cuts a node | Does not hold | A6A-03 |
| GUI-2 | Copy fix script: what is copied and saved equals the model's text | Holds | E1 in the real window: the clipboard after "Copy the fix script" and the saved file both equal the model's text (5,515 characters, ordinal comparison); the file is UTF-8 with a byte order mark, inside the run folder |
| GUI-2 | The report's fix section lists the same findings | Holds | administrator: 6 in the window, 6 in the report |
| FIX-3 | Nothing in the product runs a script; only offerable entries attach | Holds | B1; RP-45 never attaches |
| FIX-3 | Coverage counts (144 topics, 32 offerable, 26 entries) | Outdated, not wrong at the time | now 160 topics, 45 offerable, 44 entries (BUILD-3/4) |
| FIX-3 | The review set renders | Does not hold since FIX-5 D1 | A6A-10 |

**C2. Honesty across the three files.** Compared with `results.json` page by page, the report and the executive summary (written with
the window's own code, nothing opened):

| Place | Administrator | Normal user | Sample | Verdict |
|---|---|---|---|---|
| Overview headline, score, band | 88, "Needs attention", "Partial score", 18 of 20 checks | 91, "Partial: not enough was checked to call it healthy" | 50, "At risk", held down by Revocation 20 | honest; the normal user's higher number is explained by the band |
| Area lines | "CA hierarchy 69 · All 3 checks ran" | "85 · All 3 checks ran" | partial areas named | A6A-04 |
| Actions | top 3 = results; action 4 says "Nothing is failing yet" on failed enrolments | same in the executive summary | "A CRL has expired" first: right | A6A-08 |
| Hierarchy and CA cards | offline root "Expected off"; branch sub CA "Could not check" | same | unread CA's CRL "Not checked" (REVIEW-GUI-1 D1 fixed) | right; A6A-05, A6A-13 |
| Template matrix | 19 of 50 on no CA = results | same | "With findings 0" beside a warning cell | A6A-14 |
| Issued certificates | component missing on 4 CAs = results | same | one CA's reason wrong | A6A-06, A6A-28 |
| Findings | status, confidence glyph and counts = results | same | same | right; A6A-12, A6A-33 |
| Fix-script card and report | 6 = 6 | 4 = 4 | 8 | right; A6A-07, A6A-17 |
| Executive summary | score, top 3, not checked, "Causes are probable, never proven" = window | same | n/a | right except A6A-04, A6A-08, A6A-09 |

Nothing on screen claims a check that did not run or a confidence higher than the results. The places that read **more reassuring than
the data**: A6A-04 (area complete), A6A-08 ("nothing is failing"), A6A-09 ("no problems found"). The places that read **more alarming**:
A6A-07 (normal states as repairs), A6A-27 (a starting service as down).

**C3. The fix-script screen.** Parameters are filled only where certain (a zone and an alias are not split out of a host name: "3 values
left to fill"); placeholders are counted on the card, on the screen and after a copy ("Copied the script (44 lines). 3 values are still to
fill."); non-offerable entries never appear (RP-45); the copied and saved text equals the model's text, which is the comment header plus the
catalog's script with CRLF line ends (`src/Model/FixScriptView.ps1:146-160`; E1: 5,515 characters, equal for the clipboard and the file); the lab proof says
"A proof in a lab is not a guarantee"; "This tool never runs a script". Not met: undo is after the script (A6A-16; in the E1 layout
risk and restart sit above the script, undo about 900 pixels below its first line); the command line's
quoting (A6A-01); fit (A6A-07, A6A-17); the "byte for byte" wording (A6A-24).

**C4. Test quality.** Read in full, at least 70 tests: `Gui1.Hierarchy` 12, `Gui2.FixWindow` 17, `Fix1.CaRead` 16, `Fix3.Accessibility`
12, `Fix3.Honesty` 13, `Fix3.FixScripts` 17, `Fix3.ReviewSet` 5, `Gui2.FixScript` 13, `Fix1.ExitCode` 8, the `Gui2.Window` walk.
- **They prove behaviour** where it matters most: the hierarchy model on synthetic inventories (AKI/SKI, issuer-name fallback, three
  levels), the CA read classes with only the time-limited runner mocked, the catalog's "never run" proof (a poisoned payload with a
  marker file, an AST scan of command names, every script parsed), the real fix screen driven in a window.
- **Weak or able to pass while the feature is broken:** `Fix3.ReviewSet` (static only; the renderer is broken, A6A-10); the `Gui2.Window`
  cut-text walk (cannot see a cut grid cell, A6A-12); `Gui2.FixScript:72-76` (ASCII quote only, A6A-01); the earlier static XAML check
  (A6A-26); `Fix3.Accessibility` B4 (`:134-142`, `:219-225`), which checks the chip and the stored filter after the palette's 30-day
  entry, the two parts that are right, and never the rows, the part that is wrong (A6A-35); the stage-time test, which uses a small
  fixture and the best of three (A6A-34).
- **Changed expectations:** `634cfae` (template matrix timing: median of seven with a forced collection) measures ideal conditions and
  hides the first-use cost: questionable (see C5); `fcd05c1` and `05f8ef1`: right.
- **Untested rules:** listed in A6A-26.

**C5. Performance (the 50 ms rule).** Measured in this machine's window code off screen, ten times after one warm-up, every sample kept
(the suite's performance scale on this machine is 1, so the budget is 50 ms as written). Milliseconds, lowest to highest (median):

| Measurement | Builder said | Fixture (`demo-results-v2.json`) | Administrator (223 findings) | Sample (175 findings) | Holds |
|---|---|---|---|---|---|
| Stage Findings (FIX-5 measured 34, once 63) | 34 | 27.6 to 48.0 (30.5) | 144.6 to 157.8 (149.7) | 112.2 to 121.3 (117.0) | fixture only, every run; never with a real file |
| Stage Services | not named | 29.8 to 104.9 (31.7), once over | 139.3 to 160.1 (148.4) | 105.9 to 114.8 (110.9) | no |
| Stage Objects (FIX-5: 21) | 21 | 20.7 to 25.5 (22.5) | 78.5 to 91.1 (82.4) | 66.1 to 76.7 (68.4) | fixture only |
| Stage Tree (GUI-2: about 91; FIX-5: 4) | 4 | 3.8 to 6.6 (4.5) | 4.6 to 9.5 (5.3) | 4.2 to 8.5 (5.4) | yes |
| Stages Pki, Timeline | not named | 0.9 to 36.5 | 2.5 to 17.7 | 2.1 to 13.3 | yes |
| Fix-script screen open, with layout (GUI-2: 14 to 16) | 14 to 16 | no script in the file | 15.0 to 20.5 (17.3) | 14.3 to 17.4 (15.6) | yes, every run |
| Template filter key, natural / forced collection (`634cfae` uses the second) | 29 to 34 (500 x 20) | 0.4 to 8.8 / 1.1 to 7.8 | 21.0 to 37.4 (22.7) / 11.3 to 13.4 (12.9) | 16.3 to 31.3 (17.7) / 10.5 to 12.0 (11.4) | yes; the forced collection halves the figure |
| Fix-script list job (off the window's thread) / applying it | 407 to 437 / 6 to 19 | none | 2,083 / 36.7 | 1,811 / 27.0 | the applying step yes |

**Plainly:** the rule holds on every run for the fix-script screen, the template filter and the Tree, Pki and Timeline stages. It fails on
every run, by two to three times, for the Findings, Services and Objects stages with both real files; it holds for them only on the small
fixture the test uses (A6A-34). The Findings case that once measured 63 ms is the fixture case: in ten runs here it stayed under 50 ms.
The template filter was measured on the real matrices (50 templates x 5 CAs), not on the builder's synthetic 500 x 20. The
administrator's file was measured twice; the table shows the second run, and the first gave the same picture (Findings 137.8 to 155.7,
Services 139.3 to 146.7, Objects 78.8 to 85.8: twenty of twenty shows over the rule). The fix-script list job took about four times
the builder's figure; it runs off the window's thread, so the rule does not apply to it.

**C6. Accessibility in code.** High contrast: every new brush of GUI-1 and GUI-2 maps to a system colour (`src/Gui/GuiTheme.ps1:100-122`;
frame `90-high-contrast-mapping`). Reduced motion is honoured (`src/Gui/GuiMapView.ps1:25-36`; no motion added since). 185 interactive
elements carry plain names; the fix screen's groups are named ("Why it happens", "Risk and impact" and so on). Not met: a visible focus for
the read-only value boxes (A6A-18). Needs a person: a screen reader on the fix screen, real Windows high contrast, DPI above 100 %.

## Part D: the window, judged from images

**D1. Render.** 1,244 frames: the normal-user run, the administrator run and the sample at 88 to 91 frames each in light and dark at the
minimum size and 1920 x 1080, and the five other issued-certificate states (176 frames); every render exit 0. 1,022 distinct images
(A6A-32).

**D2. Frames opened.** About 175 distinct frames of 1,244 (14 %): "CAs and templates" about 105 of 268 (every view and every issued
state at least once, light at the minimum size and dark at 1920 for the states); the fix-script screen 74 of 84; Findings and Overview 52 of
72 (Overview, its bottom, the map card and Findings in all four variants for all three files); every other page in all four variants for
the administrator run. Not opened: most secondary states of the map, Timeline, History, Learn, Objects and services in dark at the minimum
size and light at 1920.

**D3 and D4. Scores.** Mine are from the frames only, written before reading `GUI-DESIGN.md` section 7. The first judge's are from
`docs/REVIEW-GUI-1.md`; the builder's latest are GUI-2's (`GUI-DESIGN.md:511-531`).

| # | Category | First judge | Builder (GUI-2) | This audit | What holds this audit's score back |
|---|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | 8 | Findings at the minimum size: three or four filter rows compete with the grid |
| A2 | Alignment and spacing | 8 | 8 | 8 | Ragged chip wrap at the minimum size; map-card edges leave the card |
| A3 | Typography | 7 | 8 | 7 | Key text cut without a tooltip: severity, a matrix cell, issued names (A6A-12, A6A-14, A6A-29) |
| A4 | Colour and contrast | 8 | 8 | 8 | Not measured with a contrast tool |
| A5 | Information density | 6 | 8 | 6 | Findings four rows and issued one to six rows at the minimum size; Welcome 60 % empty at 1920 |
| A6 | Control consistency | 8 | 9 | 8 | "Not read" in three tones; "Critical" and "Failing" in one Status column |
| A7 | Iconography | 8 | 8 | 8 | Confidence glyphs and "Observed" unexplained |
| A8 | Empty, loading, error, partial states | 8 | 9 | 8 | A wrong reason in one state (A6A-06); the per-CA reason repeated four times |
| A9 | Data readability | 7 | 8 | 6 | Map card drops a node (A6A-03); map empty at the minimum size (A6A-15); chosen CA's column off-screen (A6A-21) |
| A10 | Polish | 6 | 8 | 6 | Edges out of the card, the zoom bar over nodes, cut cells with no ellipsis |
| B1 | First-run clarity | 8 | 8 | 8 | Read-only and "How is this scored?" are clear; the grid's marks need the legend |
| B2 | Findability | 8 | 8 | 8 | The palette finds templates, CAs and fix scripts by name; the template filters are not in it (A6A-37) |
| B3 | Task-completion speed | 8 | 8 | 8 | E1 jobs in 2 to 10 key presses; the "with a proven fix script" chip is seven Tabs past the status chips |
| B4 | Error recovery | 8 | 8 | 8 | Error page with causes, checks and actions; Back restores the state |
| B5 | Feedback and responsiveness | 8 | 8 | 8 | Live progress, copy and save confirmations are clear. Measured after the scores were set: three stages over the rule on real files (A6A-34) and a filter shown as applied that is not (A6A-35); with them this audit would give 7 |
| C1 | Engagement | 7 | 8 | 7 | History's unknowns; the map looks empty at the minimum size |
| C2 | Moments of insight | 8 | 8 | 8 | "Held down by", "Observed in this run", expiry tiles, "At a glance" |
| C3 | Motion quality | 7 | 7 | 8 | Mid-run frames are composed and the build ends within 1.25 s |
| C4 | Would users show it to colleagues | 7 | 8 | 7 | The map card and the cut severity would need an apology on a shared screen |

**Pass: no** (six categories below 8, and customer-visible defects). Where this audit differs from the builder by a point or more: A3,
A5, A9, A10, C1 and C4 by the defects named in the last column (A6A-03 and A6A-21 are new since the first judge, A6A-15 was not judged
by either); A6 and A8 by one point because the issued states use one word for three facts and one state gives a wrong reason. From the
first judge: A9 one lower (two new defects in GUI-1 and GUI-2 work), C3 one higher (the live frames were judged as composed motion; the
judge weighed that no motion was added).

**Defects by page** (Sev.: as in the findings; "Glance": a customer sees it without looking for it):

| Page, view | Theme, size | Defect | Sev. | Glance |
|---|---|---|---|---|
| Overview, map card | both, 1920 | sub CA missing, edges to an empty point and out of the card (A6A-03) | High | yes |
| Overview, area lines | both, both | "All 3 checks ran" on the area that holds refused checks (A6A-04) | Medium | no |
| Overview, actions | both, both | "Nothing is failing yet" on failed enrolments (A6A-08) | Medium | yes |
| Findings | both, minimum | four rows visible (A6A-11) | Medium | yes |
| Findings | both, both | "Review rec" / "Review re" (A6A-12) | Medium | yes |
| Findings, details | both, both | Guided card on normal-state notes (A6A-07) | Medium | no |
| Fix-script screen | both, both | undo after the script (A6A-16); `''` for switches (A6A-23) | Medium / Low | no |
| CAs and templates, hierarchy | both, 1920 | stranger's root as "Offline root, expected off" (A6A-05) | Medium | no |
| CAs and templates, templates | both, minimum | "(!) No object i" cut; "With findings 0" (A6A-14); chosen CA off-screen (A6A-21) | Medium | yes |
| CAs and templates, issued | both, both | wrong reason (A6A-06); names cut (A6A-29); wording (A6A-28) | Medium / Low | yes |
| CAs and templates, issued (seen in E1) | light, default size | the 30-day tile and chip over all 84 rows on first use (A6A-35) | High | yes |
| Discovery map | both, minimum | empty CA columns, zoom bar over nodes (A6A-15) | Medium | yes |
| Objects | both, both | "skipped" where the hierarchy says healthy (A6A-13); "Forest mode: Unknown" | Medium / Low | no |
| PKI services | both, both | "no service has a finding that needs attention" (A6A-09) | Medium | no |
| Welcome | both, 1920 | 60 % empty | Low | yes |
| Timeline, History | both, minimum / both | two rows of bars; "forest unknown", "not scored" | Low | yes |

## Part E: use it

**E1. The real window by keyboard, as the administrator** (tester harness; the window started as a person would, keys sent to it,
UI Automation reading every answer; three runs, every window closed at the end). The five jobs of REVIEW-GUI-1 and the seven added here:

| Job | Keys (presses) | What UI Automation read | Hesitation or missing |
|---|---|---|---|
| 1. Which CA publishes template Example-TLSWebServer | Ctrl+3, Ctrl+K and the name, Enter (3) | "Published on 1 CA"; the cell "...: Example-Sub-CA2: published, the CA confirms it" | none |
| 2. Templates on no CA | Ctrl+K "Show which CA publishes which template", Enter, Ctrl+F, Shift+Tab x3, Space (about 7) | "Showing 19 of 50 templates" | Ctrl+K "on no CA" offers a single template, not the filter (A6A-37) |
| 3. What the new sub CA serves | Ctrl+K and the CA name, Enter (2) | "Example-Sub-CA2: what it serves"; "What it serves (5 templates)" | none |
| 4. Certificates that expire within 30 days (sample: the lab runs read none) | Ctrl+3, Ctrl+K "expire 30", Enter (3) | tile "Next 30 days 0" and chip "Expire within 30 days of the run" over "Showing all 84 certificates" | **wrong answer on first use (A6A-35)**; once the rows were loaded, "expire 90" read "Showing 8 of 84 certificates", right |
| 5. Is the offline root expected to be off | Ctrl+K "Show the CA hierarchy", Enter (2) | "Example-Root-CA2, Offline root CA, expected to be off, valid until 30 Nov 2046, 19 years left, CRL healthy, no templates (not an Enterprise CA)"; "2 hierarchies · 5 CAs · 4 Enterprise · 1 offline root (expected to be off)" | none |
| 6. A finding with a proven fix: its risk and undo | Ctrl+2, Ctrl+K "fix script", Enter (3) | the screen "Turn on CA auditing ..." for F0061; "Low risk, why = It turns on auditing that Microsoft recommends; the CA restarts for about a second and the Security log receives more events"; "Restarts Certificate Services, what it means = About 1 second ..."; "How to undo = Remove the AuditFilter value ..." | undo only after the 4,176-character script (A6A-16). The way through the grid: F6 from a row lands on an unnamed pane (A6A-36), four Tabs to "Open the fix script" |
| 7. Copy the script, check the clipboard | Enter (1: the focus starts on Copy) | "Copied the script (52 lines)." | none; the clipboard equals the model's text (C3) |
| 8. Save it, check the file | Tab x3, Enter (4) | "Saved to <run folder>\fix-scripts\Fix-CaAuditing-F0061.ps1. It was not opened and not run." | none; the file equals the clipboard and is inside the run folder |
| 9. Filter Findings to those with a fix | Ctrl+2, Ctrl+F, Tab x7, Space (10) | "Showing 6 of 223 findings · with a proven fix script" | seven Tabs past the six status chips |
| 10. The same through the palette | Ctrl+K "Show findings with a proven fix script", Enter (2) | the same line | "fix script" alone lists the six scripts first; the filter needs its full name |
| 11. A CA from the hierarchy on the map | Ctrl+3, Down, M (3) | the Discovery map with "Example-Sub-CA3" selected | none; the CA's pane also has a "Show on the map" link |

Also seen: the fix-script screen keeps the Tab key inside it (21 stops) and Esc returns the focus to the Findings row; 15 of the 21 stops
are read-only boxes, 13 of them with no visible focus (A6A-18). In the Findings grid Tab walks every cell (20 presses to leave a grid of
six rows); F6 is the way out. UI Automation also reads the page behind the open fix-script screen (a screen-reader check for a person).
Every answer was in plain language, except the window's bare title after F6 (A6A-36).

**E2. The normal user's window: not possible with the existing method.** The scheduled task `MSPKI-StdUserRun` runs as the standard
account in its interactive session, not elevated, but its action is fixed: `Run-StdUser.ps1` runs the command line with `-NoOpen` and
reads only a label and an optional "issued" line. Starting the window (and the harness) as the normal user needs a changed task or script,
which this audit may not make, and D5 forbids simulating the normal user from the administrator account. What a normal user sees after a
run was judged from that user's own results in the window (352 rendered frames); the live window as the normal user needs the owner.

**E3. Personas** (`docs/TEST-ROUND-0-PERSONAS.md`), on the whole product as it is now (both lab runs, the sample, the window, the
report and the executive summary):

| Persona | Ease (1 to 5) | What delighted | What annoyed | The one change that would raise the score |
|---|---|---|---|---|
| PKI administrator | 4 | The hierarchy with "Offline root CA, expected to be off" and its validity; the template matrix that sets AD against what each CA says, with "On no CA"; the fix-script screen: a proven script with its lab proof, risk, restart and a confirmation for every copy and save | The new sub CA missing from the Overview map (A6A-03); a partner root called an offline root (A6A-05); "Not read (network checks were off ...)" when they were on (A6A-06); the 30-day tile listing every certificate (A6A-35) | Show in the hierarchy and the issued views only what the data proves |
| Generalist system administrator | 3 | Overview's ordered actions with a verdict each; Ctrl+K; plain sentences; scripts to copy instead of steps to type | Four findings at a time at the minimum size (A6A-11); "Review rec" (A6A-12); marks to guess ("Observed", the "Sure" glyphs, A6A-30); notes about normal states with "Follow the guided steps below" (A6A-07); "Nothing is failing yet" beside failed enrolments (A6A-08) | A Findings page that shows eight or more whole rows at the minimum size, with whole severity words |
| Security reviewer | 3 | Every sweep clean and one table of every network call; "This tool never runs a script"; sources, evidence and confidence on every finding; "Causes are probable, never proven" in the executive summary | The script's command line can be broken by a value from AD (A6A-01); confident "Proven fix script" cards on an inferred finding and on a test certificate (A6A-17); "All 3 checks ran" on the area whose checks were refused (A6A-04) | Fix A6A-01, and put "confirm the cause first" on every inferred finding that offers a script |

**Average 3.3** (4, 3, 3), below the target of 4 and the same as REVIEW-GUI-1's 3.3. Test round 0 gave 4, 3, 4 (with the manager, 3.75);
the security reviewer drops a point because the fix-script screen is new surface that a reviewer must trust, and A6A-01 is in it.

## Part F: release readiness

**F1. Against the exit criteria of `docs/TEST-ROUND-1.md`, what blocks a test release today, in order:**

1. **"No Blocker and no High open": not met.** Four Highs: A6A-01 (the command line of a script for elevated windows), A6A-35 (a table
   that contradicts its own filter), A6A-03 (the Overview map card), A6A-02 (the rubric gate).
2. **"No fix script offered for a finding it does not fit": not met.** RP-03 on a test certificate, RP-42 on an inferred finding,
   repair cards on normal-state notes (A6A-17, A6A-07). Testers asked to read a script would start from a misfit.
3. **Testers cannot follow their own page.** The package lacks the user guide and the changelog that `docs/TEST-ROUND-1.md` links
   (A6A-19).
4. **"Average ease 4 or higher": not met** (3.3, E3).
5. **"Every false positive explained or fixed": open.** A partner root as "offline root, expected off" (A6A-05), a starting service as
   stopped and Confirmed (A6A-27), "Not read" with a reason the data rules out (A6A-06).
6. **"Normal-user and admin runs compared, with needs rights understood": at risk.** The window's area lines say "All 3 checks ran"
   where the checks were refused (A6A-04); a tester comparing the two runs would be told the wrong thing.
7. **"The high-contrast check (F-44) by at least one tester": not done** (needs a person, real Windows high contrast).
8. Not a criterion, but needed to judge the fixes: the review set cannot be rendered with its own tool (A6A-10).

## What is good and must not be broken

- The scan engine's safety: every Part B sweep is clean, with one table of every network call and what triggers it.
- The fix-script catalog is data and nothing can run it; the screen says so, counts what is left to fill, and confirms each copy and save
  in its own line; the lab proof says a lab is not a guarantee.
- Honest bands: "Partial: not enough was checked to call it healthy" for the normal user; "Causes are probable, never proven" and a "Not
  covered by this tool" list in the executive summary; an unread CA's CRL is "Not checked" (REVIEW-GUI-1 D1 fixed and holding).
- Every empty, error and partial state seen is designed with an action ("Clear filters", "Show the findings", "Open run options").
- The issued-certificate details: "49 days left, as of the run" and tiles that agree with the rows.
- The diagnosis pane: "Most likely · Observed in this run" with "Why this run points to it" and read-only checks.
- 2,919 passing tests, with strong behavioural tests for the hierarchy model, the CA read classes and the catalog's "never run" rule.
- Keyboard use (E1): the palette reaches templates, CAs, fix scripts and views in two or three keys; the fix-script screen keeps the
  focus inside it, starts on Copy, and Esc returns the focus to the row; the copied and saved script is exactly the model's text.
- The fix-script screen, the template filter and the map tree meet the 50 ms rule on every run with real files (C5).

## Not checked, and why (needs a human)

- A screen reader on the fix-script screen and the "CAs and templates" page (UI Automation also exposes the page behind the open
  fix-script screen: whether a screen reader wanders there); real Windows high contrast; DPI above 100 %.
- The builder's synthetic 500 x 20 template matrix (C5 measured the real matrices).
- The window run live as the normal user (E2).
- A downloaded release zip with mark-of-the-web under a RemoteSigned execution policy (this machine's policy differs).
- Contrast ratios measured with a tool (A4 was judged by eye).
- About 1,070 of 1,244 rendered frames were not opened (D2).
- The Opus groups' design and correctness (audited later); only what was seen is reported here.

## Status after FINISH-1 (2026-12-05): fixed, awaiting final verification

The session that built the fixes wrote this table; none of it is verified by a second session yet. "Fixed" means: a test that failed
on the old behaviour passes now (named in `docs/PROGRESS.md`, FINISH-1 Parts A to C, and in the commit of that ID). Findings not in the
table were not touched.

| ID | Status | What changed, or why it is left |
|---|---|---|
| A6A-01 | Fixed | A filled value is one literal for every quote character PowerShell honours (`tests/Finish1.FixShown.Tests.ps1`) |
| A6A-02 | Open | The gate is not declared by the builder. Scores of the builder's round are in `docs/GUI-DESIGN.md` section 7, "awaiting final verification" |
| A6A-03 | Fixed | The Overview map card draws no link without both of its ends (`tests/Finish1.MapCard.Tests.ps1`) |
| A6A-04, 08, 09 | Fixed | Area lines, verdicts and the services line say what the run found (`tests/Finish1.Honesty.Tests.ps1`) |
| A6A-05 | Fixed | A root with no CA of this forest under it is a "published root", not "your offline root, expected off" |
| A6A-06 | Fixed | "Issued certificates not read" gives the reason the run recorded |
| A6A-07, 17 | Fixed | By owner decision D23: only a Confirmed finding with a confirmed cause is offered a script; a note gets no fix card |
| A6A-10 | Fixed | `Render-MspkiReviewSet.ps1` reads the sample where the generator writes it; the full set renders again (32 sets) |
| A6A-11, 12, 18, 21 | Fixed | Findings at the minimum size (filters behind one button, eight rows); Severity whole; focus ring on read-only values; the chosen CA's column first (`tests/Finish1.Layout.Tests.ps1`) |
| A6A-13, 14, 20 | Fixed | One state per CA on Objects and in the hierarchy; the matrix chip counts "No object in AD"; one code for the missing database reader |
| A6A-15 | Partly | The map opens on the CAs at the minimum size. Open: the zoom bar and the mini-map still lie over the lower right corner |
| A6A-16, 23 | Fixed | Undo and verify stand before the script; a switch reads "Off unless you add -Name" |
| A6A-28, 30, 36, 37 | Fixed | Issued-state wording; the "Observed" chip and the "Sure" column are explained; F6 lands on a named element; palette entries for the template chips |
| A6A-34 | Fixed for the stages | Findings, Objects and Services hold the 50 ms rule on every one of ten shows of a 245-finding estate (`tests/Finish1.StageTimes.Tests.ps1`). Found on the way and open: the Overview itself is built on the window's thread (about 1.4 s once per run; ROADMAP) |
| A6A-35 | Fixed | A quick filter chosen before or during the load of the issued rows filters the rows (`tests/Finish1.IssuedFilter.Tests.ps1`) |
| A6A-19, 22, 24, 25, 26, 32 | Open | Release package, suite duration, documents, frames in the documents, test names, identical frames: not in this session's scope (tooling and documents) |
| A6A-27, 33 | Open | Engine (a service that is starting; a severity for every Fail): next engine session |
| A6A-29, 31 | Open | Issued names cut at the minimum size; Welcome at 1920, Timeline at the minimum size, History's "unknown" rows |

**After Part D (the quality loop, same day).** A6A-02 (an independent rubric round) stays open: the builder's own round is in
`docs/GUI-DESIGN.md` section 7 (FINISH-1) with the scores it starts from, and is not a declared pass. A6A-10: the full review set
rendered twice with the repaired tool (32 sets each). A6A-15: the second half (zoom bar and mini-map over the map at the minimum
size) is still visible. A6A-04: `tests/Fix1.Report.Tests.ps1` now reads the "not covered" lines of both areas, because the CA-side
settings moved to "CA hierarchy" with this fix (found by the full suite, not by the targeted runs of Part B).

## Status after FIX-6 (2026-12-06): fixed, awaiting final verification

Written by the session that built the fixes (unattended, owner-approved); not verified by a second session. Each row is a commit of
FIX-6 with a test that failed on the old behaviour (`docs/PROGRESS.md`, FIX-6).

| ID | Status | What changed, or why it is left |
|---|---|---|
| A6A-17 | Fixed | A certificate name of another forest that this computer cannot resolve is an Information note (`SAN_NAME_OUTSIDE_FOREST`), not a Warning |
| A6A-19 | Partly | The release package ships `docs/USER-GUIDE.md` and `docs/CHANGELOG.md` and checks the relative links of the shipped pages. Open: the README's links to pages that are not shipped |
| A6A-24 | Fixed | REQUIREMENTS marks `-CertificateFile` and `-IncludeCertUtilVerify` as planned; GUI-DESIGN says "the catalog's text, with every line ending CRLF" |
| A6A-26 | Fixed | The test name of `tests/Fix1.ExitCode.Tests.ps1` says what its body checks |
| A6A-27 | Fixed | A CA service that is starting, stopping or paused is read again after 3 s and, if still pending, is a Warning ("was starting"), Inferred, never "down" (`tests/Fix6.ServicePending.Tests.ps1`; unit-tested, no live proof) |
| A6A-33 | Fixed | A Fail without a severity becomes Medium when it is made; History reads an older file the same way (`tests/Fix6.FailSeverity.Tests.ps1`); no score moves |
| A6A-34 | Fixed | The Overview's computation (graph index, summary, score, actions) runs in the background worker; the synchronous part of a show is 0 ms and applying the answer 51 to 56 ms on the 245-finding estate (`tests/Finish1.StageTimes.Tests.ps1`, `tests/Fix6.OverviewOffThread.Tests.ps1`) |
| A6A-22, 25, 32 | Open | Suite duration, frames in the documents, identical frames in the review set |
