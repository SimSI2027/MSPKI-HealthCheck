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
