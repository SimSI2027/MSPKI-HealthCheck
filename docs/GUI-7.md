# GUI-7: the window at release quality (2026-12-07)

Session GUI-7 worked on the window only: the defects a tester would notice (VERIFY-1 Part E), rubric line A10, the screens the window
was missing, and accessibility in code. Nothing in the lab was changed. No engine check, catalog entry, entry state, exit-code rule or
version number was changed. The product still never runs a script. Design decisions are in `docs/GUI-DESIGN.md` section 16.

Tests named here are in `tests\`. "Pure" tests need no window; "window" tests open the real window off-screen and close it.

## 1. Defects (Priority 1)

Pure tests: `Gui7.Defects.Tests.ps1`. Window tests: `Gui7.DefectsWindow.Tests.ps1`. Page list: `Gui7.PageList.Tests.ps1`.
34 of the 36 tests of the first two files failed on the code before GUI-7 (the other two guard W-05 and W-31, see below).

| Id | Defect (VERIFY-1 Part E) | Change | Test |
|---|---|---|---|
| W-01 (V1-25) | A CA with no warning read "Could not check" for a normal user | Closed by FIX-7; verified here, no change | `Fix7.*` |
| W-02 (V1-05) | "Score over time" compared an administrator run with a normal-user run | Closed by FIX-7; verified here, no change | `Fix7.*` |
| W-03 (V1-26) | The fix-script link on the Overview was cut ("... Show th") | The link's words wrap | window |
| W-04 (V1-27) | Internal ids and a session name on the fix-script sheet | The ids moved to one small "Reference for support" line; the session name left the proof line | pure; `Gui2.FixScript` |
| W-05 (V1-23) | "1 check needs an administrator" told to an administrator | Closed by FIX-7; verified here, no change | `Fix7.*` |
| W-06 | "Limits of this run" in body weight, two sentences starting alike | A heading and a bullet list | window |
| W-07 | "1 failed" in the coverage line with no item marked failed | The line counts the words the badges show | pure |
| W-08 | Headline said 2 checks, the score column listed 3 | The headline counts what the score column counts | pure |
| W-09 | Ragged chip and sentence; an 8-line paragraph in a narrow column | The chip has its own line with the reason under it; the unread checks are named in short | pure |
| W-10 | Message column cut to about 20 characters; header "Sure" | Below 680 px the Severity and Confidence columns go (both are in the details); the icon column has a glyph header named "Confidence" | pure, window |
| W-11 | "Export filtered view" enabled with 0 rows | Off with 0 rows | window |
| W-12 | Help under a real value repeated the example name | The example is hidden under a value that came from the finding. **Left:** RP-03's Alias is not filled (needs a catalog change, not allowed here) | pure |
| W-13 | Address filters took two rows at the minimum size | One bar; a "Filters" button on a short window (the Findings page rule) | window |
| W-14 | "Found in" was one run-on string | One place per line; a certificate by its common name and the first eight digits of its thumbprint | pure |
| W-15 | Certificate subjects broke over 3 to 4 lines | The label is the common name | window |
| W-16 | Names and URLs broke in the middle of a word | Break hints after `/` and `?` and before `%20`; a copy of selected text never carries the hints | pure, window |
| W-17 | The lock meant "needs rights" and also "component missing" | "Not available here" has its own glyph; the lock is for "needs rights" only (GUI-DESIGN section 8) | pure |
| W-18 | "Seen or named in 0 places" beside "Named in the SAN of ..." | The badge says how the run knows the object: through the objects it is linked to | pure |
| W-19 | Map nodes with the same label and icon | Each label carries the short part of its address that tells it apart | pure |
| W-20 | The error page's actions sat below the fold | The actions sit right under the error, before the meaning and the causes | window |
| W-21 | A small card floated in a large blank area | Welcome is centred; the Learn card is sized to its content. **Left:** the empty state of Issued certificates at 1920 x 1080 is kept as a standard empty state | window |
| W-22 | Zoom bar and minimap covered nodes | The zoom controls are in the map's footer; the minimap shows only where it takes less than a tenth of the view | pure, window |
| W-23 | The chain picker's text was cut | The selection trims with an ellipsis | window |
| W-24 | Findings, CA and template columns cut | Names take a second line when the plan cuts columns | window |
| W-25 | The tour mentioned "Held down by" when it was not on screen | Step 1 names it only when a cap applies | pure |
| W-26 | "Why and what to do" on some rows only | The CA-host and NDES-host rows link too | pure |
| W-27 | A toast covered part of the actions | Notices sit at the lower left of the page, above a table's footer | window |
| W-28 | "Only problems" was not re-fitted | Any change of the map filter fits the view again | window |
| W-29 | Three timeline rows read the same | Rows whose titles read the same get their end date after the title; a certificate of this computer is named by its common name | pure |
| W-30 (V1-29) | The page changed on focus (WCAG 3.2.1) | The page list uses manual activation: arrow keys and Tab only move the focus; Enter or Space opens the page | `Gui7.PageList` |
| W-31 | After Enter in the palette the focus was on the window | A second focus pass once the page is idle. The live cause did not reproduce in-process, so the test is a guard, not a red-then-green proof | window (guard) |
| W-33 | "Result: Pass (code OK)" | "Result" in words; a "Status code" row only when it is not OK | pure |
| V1-24 | Snapshot frames that did not show what their name said | Running hero, a live target from the set, no-CA data without CA entities, the History root beside the file | pure |
| V1-28 | No frames of the fix-script screens of a live run | `tools\dev\Render-MspkiFixFrames.ps1` (a staged live run, example names) and the "fix" set of the review set | rendered |

W-32 was closed before this session.

## 2. Rubric line A10 (Priority 2)

Not scored here; this is what changed for the line. Test: the Describe "GUI-7 Priority 2 (rubric A10)" in `Gui7.Defects.Tests.ps1`.

- A finding's message folds only where "Show more" is offered; otherwise it wraps in full.
- The counts of a History row wrap instead of being cut.
- A long address breaks before `%20`.
- Every A10 item closed in section 1: W-03, W-10, W-13, W-16, W-21 to W-24, W-27, and the heading of the fix card.
- Seen and left: the tree view of the Discovery map scrolls sideways at the minimum size (normal tree behaviour); "Only problems" fits
  to the 84 % readable floor at the minimum size.

No other rubric line was targeted. The changes of section 3 add screens; they take nothing away from an existing one.

## 3. Screens built (Priority 3)

Pure tests: `Gui7.Screens.Tests.ps1`. Window tests: `Gui7.ScreensWindow.Tests.ps1` (every test there fails on the window before GUI-7:
the controls did not exist). Frames: `49-*`, `25h-*` of the snapshot set.

| Screen | What it is | Where |
|---|---|---|
| a. Watch-list | Add (a host, `host:port`, an IP address or a full `https://` address), remove and list addresses. For each: subject, alternative names, issuer chain, each expiry against its threshold, trust from this computer, name match, every problem in words. "Check again" reads one address of the user's own list in the background and never changes the findings or the score on show. An address with a user name or password is refused and never kept | "CAs and templates", view "Watch-list"; palette "Watch-list" |
| b. Results file opened from disk (D27, D28) | One slim bar over every page: "Read-only report." and the one line "Fix scripts are off, because they are offered only for a check run in this window on this computer.", with "Run the check now". Which run it is shows where there is room and is in the tooltip and the accessible name | every page |
| c. "Confirmed through an address you listed" (D34) | A card in the finding's details: the address, the three things the run proved (or the step that failed and what was not reached), that a listed address never adds a server, and a link to the Watch-list | Findings, details pane |
| d. This computer's certificates | The certificates of this computer that come from this forest's PKI, the soonest to expire first, with a details pane | "CAs and templates", view "This computer" |
| e. CA certificate | Every certificate of a CA the run read (a renewed CA has several), with subject, issuer, validity, key, identifiers, thumbprints, where the run read it and the saved file | the CA's pane, "View the CA certificate" |
| f. Thresholds | Nine values for the runs of this window (never saved); a refused value is marked with its reason. The thresholds of the run on show can be read | Run options, "Thresholds"; Overview, "Thresholds this run used" |
| g. Which right unlocks which check | One block per check from the checks' own required-rights data, with who is expected to complete it and what happened in the run on show. No effective-access calculation | Overview; palette "Which right unlocks which check" |

Read-only accessors added for these screens (no logic change): the module now exports `ConvertTo-MspkiWatchTarget`,
`Invoke-MspkiWatchListAnalysis`, `Get-MspkiThreshold` and `Get-MspkiRightsTable`.

Changed because of these screens:

- The Overview note of an earlier run keeps only which run is on show; the fix-script sentence and the button moved to the bar
  (`Fix7.LiveOnly`, `GuiMap` and the tester step read the bar now).
- The minimap rule (W-22) is "less than a tenth of the view" (at least 720 x 340), because the bar takes room from a loaded file's page.
- The first build of the bar (two lines and a button, 52 px) cost the Findings page two of its eight rows at the minimum window size
  (`Finish1.Layout`, A6A-11). The bar is now one line there (28 px), and each page gives back 20 px of margin while it shows.
- A fault found while building g: the second badge of a rights row was never drawn (its visibility was bound on the badge, not on the
  row). Fixed, with a window test that looks for the badge on screen.

## 4. Accessibility in code (Priority 4)

Window test: `Gui7.Access.Tests.ps1` (26 tests; 15 of them fail on the window code before this part). It presses Tab as the window
gets it, walks every page, reads every control through its automation peer, lays the window out at the sizes of 125 % and 150 %
scaling, and reads every colour drawn with the high-contrast palette. Pure test: the last Describe of `Gui7.Screens.Tests.ps1`.
Decisions: `docs/GUI-DESIGN.md` section 17.

| What | Before | Now | Test |
|---|---|---|---|
| Tables (Findings, Templates, Issued, Addresses) | Tab walked every cell of every row before it left the table | One Tab stop each; arrow keys move inside; Tab and Shift+Tab leave. Grouped Findings: each group's header and once in its rows | window |
| Order inside a panel | The footer's buttons came before the table or list | Filters, content, footer, details, on six panels | window |
| Watch-list | "Add" came before its box; the actions before the list | Box, Add, list, Check again, Remove, Copy, details | window |
| This computer | Copy came before the list | List, Copy, details | window |
| Sheets (CA certificate, thresholds, rights, fix script) | Close cross first, actions next, content last | Content, actions, Close; Tab never leaves the sheet | window |
| Reach | Not checked page by page | On 16 page states every button, box, picker and slider on show is reached with Tab alone, and Tab comes back to where it started. The four title-bar buttons are exempt by name; the theme is also three palette commands | window |
| Names | Checked on the older pages (`Fix3.Accessibility`) | The same audit on the new views, the run options, the D34 card and the five sheet states: no unnamed control, no engine type name. A refused threshold is said in a live region | window |
| High contrast | Palette and contrast pairs tested (`GuiTheme`) | 665 colours drawn in the new screens are all Windows system colours; no change was needed. Frames `92`, `93`, `94` show them | window |
| 125 % and 150 % scaling | Not checked | At 1536 x 864 and 1280 x 720 no button, box or picker is cut, every sheet fits, the Findings table shows eight rows or more | window |
| Read-only bar in a low window | Two lines at 1280 x 720: the Findings table showed seven rows | One line below 780 px of height; the date stays in the tooltip and the accessible name | pure, window |

The snapshot helper renders the scaled frames with the window's own `-SnapshotScale` (1536 x 864 at 1.25 and 1280 x 720 at 1.5).

## 5. Frames and the full suite (Finish)

**Frames for the independent check:** `out\review-set\gui7-20261207-214331` (not in the repository), rendered off-screen from commit
`6c2ebda` with `tools\dev\Render-MspkiReviewSet.ps1`: 48 sets, 2,234 frames, every set ended with exit code 0 and an empty error file.

| Set | What it shows | Variants |
|---|---|---|
| `user`, `admin` | The final runs of FIX-11 of a normal user and of an administrator, opened as results files: every page, pane and dialog (99 frames each) | Light and Dark, each at the minimum size and at 1920 x 1080; Light at 125 % and 150 % scaling |
| `sample` | The populated example estate (102 frames) | the same six |
| `issued-*` (five states) | Issued certificates: not requested, component missing, refused, capped, partial | Light and Dark, minimum and 1920 x 1080 |
| `certs` | The screens of section 3 on an example estate that has a watch-list, certificates of this computer and a finding confirmed through a listed address (17 frames) | the same six as `user` |
| `fix` | What a results file can never show (D28): the fix card, the list to choose from, the fix-script screen, the removal confirmation; a staged live run with example names, said so in its index | Light and Dark, minimum and 1920 x 1080 |

High contrast: frames `90`, `92`, `93` and `94` of the `user`, `admin`, `sample` and `certs` sets (the palette of system colours; a real
Windows high-contrast theme still needs a person, section 6). The `user` and `admin` frames hold the lab's real names and stay under `out\`.

Reading the first render of the set (`gui7-20261207-192156`, from commit `973050c`, kept beside the final one) found three faults in the
frame tooling, none in the window. All three are fixed and the final set was rendered again in full:

| Frame | Fault | Fix |
|---|---|---|
| `fix-*` at 1920 x 1080 | The window was 1360 x 860 in a corner of the canvas, its right pane cut | `Render-MspkiFixFrames.ps1` gives the window the frame's size |
| `25h` | Scrolled to a label inside the D34 card: the heading "Confirmed through an address you listed" was cut off | Scrolls to the card from its heading down |
| `49d` | Opened the first CA certificate of the run, while another CA was selected behind the sheet | Opens the certificate of the selected CA |

**Full suite**, through `tests\Invoke-MspkiTestSuite.ps1`, desktop 3840 x 1080 throughout, leftover check clean before and after each run.
It took four runs to get a clean one; all four are listed because the first three each failed for a reason worth knowing:

| Run | Commit | Result | What failed |
|---|---|---|---|
| 1 | `973050c` | 4,070 run, 4,063 passed, 3 failed, 4 skipped, 23 min 18 s | Three guards the new screens tripped: the walkthrough's list of pane commands did not know "Open your watch-list" (added, with an assertion that it only opens a page); a window test of section 3 waited with a stopwatch, which makes `TestQuality` read every value of that block as a time (the wait is counted now) |
| 2 | `2b4fa4f` | 4,070 run, 4,065 passed, 1 failed, 4 skipped, 22 min 36 s | `Finish1.Addresses`, the 50 ms rule: 52.5 ms |
| 3 | `6c2ebda` | 4,070 run, 4,065 passed, 1 failed, 4 skipped, 22 min 46 s | `Gui1.PkiWindow`, the 50 ms rule on the apply step: 54 ms |
| 4 | `6c2ebda` | **4,070 run, 4,066 passed, 0 failed, 4 skipped, 23 min 47 s** | nothing |

The two timing failures are not GUI-7 changes. Each test was run alone, several times, on this commit and on the commit before GUI-7
(`77c70e3`), on an idle machine:

| Test | What it measures | This commit | Before GUI-7 |
|---|---|---|---|
| `Finish1.Addresses` | The worst of 47 timed steps (median 13 ms) | worst 33 to 42 ms in five runs; 54.3 ms once in three harness runs | worst 30 to 52 ms in six runs (one fails) |
| `Gui1.PkiWindow` | One sample of the apply step | 39, 36, 35, 67 ms | 41, 36, 34, 61 ms |

The slowest step of the Addresses test is a different one in every run (the test prints its five slowest steps now), which points at a
pause in the process, not at a slow operation. The rule and its budget were not changed (ROADMAP G7-10).

## 6. What is left

Defects and screens:

- **W-12, RP-03's Alias** is not filled from the finding: it needs a change of the catalog entry's fill rule, and the catalog was not
  to be changed here.
- **W-21, Issued certificates with no rows at 1920 x 1080:** kept as a standard centred empty state; for the owner to judge.
- **W-31** has a guard test only: the live cause (focus on the window after Enter in the palette) did not reproduce in-process.
- **Addresses view:** "Check again" exists for the addresses of the user's own watch-list only, not for the addresses a run found
  (FINISH-1 follow-up 5), and the list does not fill live during a run.
- **Discovery map, tree view at the minimum size:** scrolls sideways with a cut "contains ..." pill (normal tree behaviour).

Tests:

- **Two window tests of the 50 ms rule fail now and then with nothing wrong** (section 5; ROADMAP G7-10). Both do the same on the
  commit before GUI-7. The rule and its budget were not changed here; how to measure a pause apart from a slow step is an owner decision.

Accessibility:

- **The minimum height of the window (700) is higher than the work area of a 1920 x 1080 screen at 150 % scaling with the taskbar on
  show (1280 x 672).** The frames at 150 % are laid out at 1280 x 720 (the whole screen). Lowering the minimum means proving the
  short-window layout again (eight findings on show, A6A-11). An owner decision.
- **The owner's keyboard checklist** (`docs/TESTING.md`, 15 steps) still holds as written (step 9: Tab into the findings list, then
  arrow keys). It has no step yet for "one more Tab leaves the table"; that file was not in this session's scope.
- **Needs a person, as before:** a screen reader on the new views and sheets; a real Windows high-contrast theme (the frames use the
  system colours of the dev machine, which is not in high contrast); a real display at 125 % and 150 %; focus visibility with a real
  keyboard (the tests press Tab in-process and cannot make a real Shift+Tab).
- **Not scored here:** rubric line A10 and every other line are for the independent check.

Normal-user check (D5): the "user" set is rendered from the normal-user results file of the FIX-11 cycle (kept under `out\`; its
RunInfo says the account was not an administrator). No normal-user run was made or simulated in this session.
