# GUI-9: the window findings CHECK-3B left open (2026-12-12)

Session GUI-9 worked on the window only: the findings `docs/CHECK-3B.md` left open for it (C3B-03, 04, 05, 06, 08 and the window parts
of C3B-10 and C3B-20; the list with files and places is in `docs/FIX-3B.md`, "For GUI-9"), a fit check of the texts FIX-3B made longer,
and an accessibility pass on everything changed. No redesign, no new page, no new feature. Nothing in the lab was changed (read-only
product runs only). No engine check, report, export, catalog text, entry state, proof record, finding, score rule, exit-code rule or
version number was changed. The rubric lines are not scored here: section 5 lists, per line, what changed and the frames that show it.

Tests named here are in `tests\`. "Window" tests open the real window off-screen and close it. Every fix started with a test, or a
measurement, that failed on the code before it; the number that failed first is given with each.
Commits on `main`: item 1 `1256d14`, item 2 `2e624b6`, item 3 `ca58688`, item 4 `b1681c0`, item 5 `45fa2a6` and `b00ce9d`, item 6
`fab848b`, item 7 `3f5ddb6`, item 8 `20bc42f`, the frame tool `9469562`, one test file `974e6f7` (the last code change; the suite, the
frames and the final runs are of this commit), then the commit that holds this document.

## 1. What changed, per finding

| Finding | State | What changed in the window | Test (failed first) |
|---|---|---|---|
| C3B-05, the selected row in Windows contrast themes | Closed | In a contrast theme a selected row is drawn with the system highlight colour and the highlight's own text colour, for every text and mark inside the row. It holds for every list, table and tree that selects rows (15 of them, among them the page list and the command palette, which showed no selection at all in a contrast theme), focused or not. Light and dark are unchanged. Lowest text contrast in a selected row, with the colours of the four contrast themes Windows ships, measured as CHECK-3B measured it: 1.46, 1.44, 1.91 and 1.78 before; 7.89, 7.00, 7.33 and 7.96 after (4.5 needed) | `Gui9.Selection.Tests.ps1`, 5 tests (2 failed first for the defect) |
| C3B-04, CA names in the Hierarchy list | Closed | The badge says the state only ("Healthy · 6 notes"). The right that was not there stands on a line of its own under the row, with a lock mark, across the whole list width, and it wraps: "CA-side settings not read: needs local Administrators on <host>". The details pane has it as a fact, and under "Place in the hierarchy" the badge is the state alone and the right is the second line, in full. The accessible name of a row holds the CA name, the state and the right. A CA name is never shortened to make room for a badge | `Gui9.Hierarchy.Tests.ps1`, 11 tests (8 failed first) |
| C3B-08, text cut without an ellipsis | Closed | "Runs out first" on the Timeline: the countdown ("Expires in 11 months") is laid out first and is never cut; the name gives way and ends in an ellipsis; tooltip and accessible name hold the whole line. The warning on the card of a removal script, and the line that says what is left, wrap. Everything else the new audit found (section 2) is fixed the same way: an ellipsis with the whole text in the tooltip and the accessible name, or a wrap | `Gui9.CutText.Tests.ps1`, 3 tests (39 cut texts found first); `Gui9.SmallPoints.Tests.ps1`, 24 tests (20 failed first) |
| C3B-10, window part: one Timeline row at the minimum height | Closed | In a short window the "Runs out first" strip shows the first line and a "Show all" button, the legend is behind a "Legend" button (as on the Discovery map), and the time of the run stands beside the view switch. The list has 150 px instead of 96 at the minimum size. The footer line of the Hierarchy is 28 px in a short window (40 before) | `Gui9.SmallPoints.Tests.ps1` |
| C3B-10, window part: legend marks alike in high contrast | Closed | Every mark of the Timeline legend and of both map legends carries its own sign beside or inside its colour, so the marks differ by shape as well | `Gui9.SmallPoints.Tests.ps1` |
| C3B-10, window part: "Found at" in the narrow Quantum inventory | Closed | When the column has no room, the place stands in the second line of the name cell ("Found at: <place>", or "<place> · <kind>"), so one certificate seen in two places reads as two places; the tooltip holds both | `Gui9.SmallPoints.Tests.ps1` |
| C3B-06, the run options at the minimum height | Closed | The options scroll above a fixed row that holds "Run with these options" and "Close"; both are whole at every size. An option that takes the keyboard focus is scrolled into view; the Tab order is as before. Every other dialog (the three sheets, the fix-script screen with a repair and with a removal script, the command palette, the four stops of the tour) was checked the same way at the minimum size and at both 150 % sizes: they were whole already | `Gui9.Dialogs.Tests.ps1`, 11 tests (5 failed first, all on the run options) |
| C3B-03, the map's first address under the filter bar | Closed | The opening offset of the map is exact: each node forbids the offsets that would cut what it really draws (circle, badge, label), and the nearest free offset is taken; there always is one. A map a little wider than its view opens centred on its objects, and when it is too wide by no more than the last column's labels can give, those labels end in an ellipsis (tooltip and accessible name keep the name). A map the user has not moved is fitted again after the window changes size. Measured on the real estate, both accounts, six sizes (minimum, 1280 x 672 and 1280 x 720 at 150 %, 1536 x 864 at 125 %, 1360 x 860, 1920 x 1080), the full-page map included: nodes cut by the top edge 1 before, 0 after, at every size; labels cut by the right edge 1 before, 0 after | `Gui9.Map.Tests.ps1`, 23 tests (15 failed first: 8 on behaviour, 7 because a new function or parameter did not exist) |
| C3B-20, the first Overview holds the window | Closed against the budget taken (section 3) | The first result of a new window is put on screen in five short steps with input and drawing between them, not in one | `Gui9.FirstOverview.Tests.ps1`, 9 tests (7 of the first 8 failed first) |

Three older window tests were corrected on the way (`45fa2a6`): one pinned a column width that item 3 changed by 3 px; two measured the
high-contrast palette with the desktop's own colours even when Windows was in no contrast theme (see section 2).

## 2. The new whole-window audit for cut text

`Gui9.CutText.Tests.ps1` walks the 20 places of GUI-8's audit (eleven pages, five more views of "CAs and templates", the command
palette, three sheets) at the minimum size, at 1280 x 672 and at 1920 x 1080, in the light, dark and high-contrast palettes, and once
more at the minimum size after the window was shrunk from 1920 x 1080. It fails on any text that is drawn with less room than it
needs and does not end in an ellipsis, and on any text that ends in an ellipsis without its whole text in the tooltip.

What it found on the code before item 3, in 100 combinations of place, size and palette and 23,837 texts: **39 texts cut without an
ellipsis.**

- 32 on the Learn page: after the window shrank, the rows of the list kept their old width (57 px cut on the right). Rows now follow
  the width of the list.
- 3 in the issued-certificates table and 1 in Addresses: a column narrower than its header ("Requester (CORP)" lost 17 px at
  1920 x 1080), and columns that stayed at their minimum width after a shrink. No column is narrower than its header now, and the set
  widths of every table come back when they fit.
- 2 status badges on Findings and 1 class cell in the Quantum inventory: cut in the middle of a word. They now end in an ellipsis,
  with the whole text in the tooltip.

All 39 are fixed and the audit passes. It also runs over the cards and the sheet of the fit check (section 4).

GUI-8's contrast audit (`Gui8.Rubric.Tests.ps1`) had a blind spot that CHECK-3B named: it measured "high contrast" with this computer's
ordinary colours. It now shows the window as each of the four contrast themes Windows ships when Windows itself is in none (120 places,
32,527 texts, none under its floor), and with Windows' own colours when it is in one.

Limits, said plainly: a table row that was never created (virtualised) is not measured; tooltips and menus are not opened; the audit
knows a cut by comparing the room a text has with the room it asks for, so a text hidden behind another element is not seen.

## 3. Timing of the first Overview (item 6)

CHECK-3B measured about 1.9 s for the first result of a window and named no budget. FIX-3B brought the longest hold to 290 ms and left
the window part: the first use of the Overview's templates, in one step. The budget taken here is **150 ms**, the bound the suite already
holds the Overview step to (REQUIREMENTS section 11.11), now measured on a window that was not warmed up.

Method: each sample is a new process (the cost is paid once per process, so a second window in the same process does not show it); a
generated estate of real size (245 findings); one sample not counted, then the median of five.

| Measure | Before | After |
|---|---|---|
| The Overview's answer, longest single step | 287 ms (one step) | 85 ms (five steps: 85, 74, 45, 62, 41 ms) |
| Longest time the window takes no input during the first show | 364 ms | 133 ms |
| The same step on a warmed-up window (`Finish1.StageTimes.Tests.ps1`) | 53 ms | 36 ms |

A second measurement with a hook on the step itself gave 264 ms before and 86 ms after; until input is taken again 349 ms before and
126 ms after. The longest step of a first show is now the first selected finding (about 107 ms, the first use of the details pane); it
is under the budget and was not changed.

## 4. Fit check and accessibility pass (items 7 and 8)

**Fit check.** `Gui9.Fit.Tests.ps1` (63 tests) shows the five texts FIX-3B lengthened, and the key's "Weak today" line of C3B-07, each
at its longest, at the minimum size, at 125 % (1536 x 864) and at both 150 % sizes (1280 x 720, 1280 x 672), in the light, dark and
high-contrast palettes: the conditions of a Quantum Readiness stage with evidence that names four hosts and the right; the key line and
the title and reason of plan card PQ-03; "Where to run it" of RP-16 with its warning sentence; the line of a PKI services card that
stands for five CAs; the Timeline footer with a lookalike. Nothing was cut, so the window was not changed for this item (0 failed on
the product). The key line is one line at all of these sizes and wraps when it has less room.

**Accessibility pass.** `Gui9.Access.Tests.ps1` (26 tests) covers what GUI-9 changed: the run options by keyboard (nine stops in reading
order, forwards and backwards, each scrolled into view, each with a focus mark and a name); the Timeline by keyboard; the Hierarchy to
a screen reader (the CA name in every row, and for a CA that was not read the exact right and the host); the focus ring in the light
and dark palettes and the four contrast themes (3:1 or more against a card and the window); a result shown in steps (the keyboard
stays on the button it was on; the Overview has the same Tab order as before).

It found one defect, 2 tests failed first: in a short window the two buttons item 3 added came in the wrong order ("Show all" before
its line, "Legend" before the rows). The Timeline card's four parts now carry their place in the Tab order; nothing moved on screen.
A walk of every page with Tab, old code against new, at two sizes, shows the same order everywhere else. Its first run had six more
failures: four were the focus ring on a selected row in the four contrast themes, which is left and written down in section 7 (the
test now asks there that the selected row stands out from the rows around it), and two were faults of the test itself.

## 5. Rubric lines: what changed and where to look (not scored here)

Frame names are `<set>/<frame>` inside the review set of section 6. Sets: `user` and `admin` are the two lab runs; `-light`, `-dark`;
`-min` the minimum size, `-fhd` 1920 x 1080, `-s125` 125 %, `-s150` 150 %, `-w150` maximised at 150 %.

| Line | What lowered it in CHECK-3B | What changed in GUI-9 | Frames |
|---|---|---|---|
| A3 Typography | CA names cut at 1920 x 1080 (C3B-04); "Expires in 11" (C3B-08) | The CA name is whole at every size and the right has its own line (item 2). The countdown is never cut; whatever has too little room ends in an ellipsis with its whole text in the tooltip and the accessible name, or wraps; the audit of section 2 holds that for every place (item 3) | `user-light-fhd/45-pki-hierarchy`, `user-light-min/45-pki-hierarchy`, `user-light-s125/45-pki-hierarchy`; `admin-light-s150/35c-timeline-row-open`, `user-light-s150/35c-timeline-row-open`, `user-light-min/35g-timeline-runs-out-all`. The card of a removal script is in no frame of the set (section 6); its warning is held by the test |
| A4 Colour and contrast | The selected row in Windows' contrast themes (C3B-05) | Highlight colour with the highlight's own text colour for everything in a selected row, 7.0:1 or more in the four themes (item 1). Legend marks differ by shape as well as colour (item 3). The contrast audit now runs with the colours of the four themes | `user-light-min/97-contrast-aquatic-findings`, `user-light-fhd/97-contrast-desert-findings`, `user-light-min/98-contrast-dusk-hierarchy`, `user-light-fhd/98-contrast-nightsky-hierarchy` (and the same four pairs in every full set); `user-light-min/94a-high-contrast-timeline`, `user-light-fhd/94b-high-contrast-map` |
| A5 Information density | One list row on the Timeline at the minimum height; three CAs in the Hierarchy list at the minimum size | The Timeline's short layout: the group and two rows where there was a group header alone (item 3). The Hierarchy list: see the note under this table | `user-light-min/35-timeline-crls`, `user-light-min/35h-timeline-legend`, `user-light-w150/35-timeline-crls`; `user-light-min/45-pki-hierarchy`, `admin-light-min/45-pki-hierarchy` |
| A9 Data readability | The map's first address under the filter bar (C3B-03); the Hierarchy list (C3B-04) | Items 5 and 2. In the narrow Quantum inventory the place stands under the name (item 3) | `user-light-min/30-map`, `user-light-fhd/30-map`, `user-light-s125/30-map`, `user-light-s150/30-map`, `user-light-w150/30-map`, `admin-light-min/30-map`; `user-light-min/38c-quantum-inventory` |
| A10 Polish | C3B-03, C3B-04, C3B-06 and C3B-08 | Items 5, 2, 4 and 3; no text cut without an ellipsis in any of the audited places, also after the window was made smaller | `user-light-min/01-welcome-options`, `user-light-w150/01-welcome-options`, `user-light-s150/01-welcome-options`; `user-light-min/37-learn`, `user-light-min/20-findings`; the map and Hierarchy frames above |
| B5 Feedback and responsiveness | The first result of a window held it for about 1.9 s | Section 3: the longest step of the first Overview 287 ms before, 85 ms after; the longest time without input 364 ms before, 133 ms after. A frame cannot show time: the numbers and `Gui9.FirstOverview.Tests.ps1` are the evidence | `user-light-fhd/10-summary` shows the Overview complete after its five steps |
| C4 Would users show it to colleagues | The Hierarchy list, where the names of the user's own CAs were cut | Item 2: names whole, the state short, the missing right in plain words on its own line | `user-light-fhd/45-pki-hierarchy`, `user-light-s125/45-pki-hierarchy`, `user-dark-min/45-pki-hierarchy` |

Said plainly about A5 and the Hierarchy list: at the minimum size it still shows three CAs. For a normal user the row of a CA whose
settings were not read is 18 px higher than before, because the right now has its own line; the footer gave 12 px back in a short
window. The frames are of a results file opened from disk, which adds the read-only bar (30 px); a live run has that room for the list.

## 6. Frames, the full suite and the final runs (Finish)

**The one timed full suite**, through `tests\Invoke-MspkiTestSuite.ps1` on a 3840 x 1080 desktop, on commit `974e6f7`: 5062 run,
5058 passed, 0 failed, 4 skipped, 33 min 43 s. Leftover check before and after: clean.
A first run, on `9469562`, had one failure and is not the one counted: the suite's rule for window tests
(`Recover1.NoLeftovers.Tests.ps1`) found that `Gui9.FirstOverview.Tests.ps1` showed its windows in processes of their own with a limit on
the process only. Inside its process each window now runs as every window test does (a time limit that closes its windows, and a close
in a finally block); the rule was not changed. That was `974e6f7`, a test file only, and the suite was run again from the start.

New test files of GUI-9: `Gui9.Selection` (5), `Gui9.Hierarchy` (11), `Gui9.CutText` (3), `Gui9.SmallPoints` (24), `Gui9.Dialogs` (11),
`Gui9.Map` (23), `Gui9.FirstOverview` (9), `Gui9.Fit` (63), `Gui9.Access` (26); shared code in `Gui9.Shared.ps1`.

**Frames for the next independent check.** `tools\dev\Render-MspkiReviewSet.ps1` (window snapshot mode, never a screen capture)
rendered 52 sets, 3,073 frames, none failed, from commit `974e6f7`, into `out\review-set\gui9-20261212-final` (it holds lab names, so it
is never committed). Its index, `review-set.txt`, names the commit and the desktop (3840 x 1080); the tool writes the desktop size since
this session. The matrix is GUI-8's: both accounts (the normal-user run and the administrator run of FIX-3B's final runs; the engine
did not change since), the estate sample, the certificates sample, the five issued-certificate states and the staged fix-script
frames; light and dark at the minimum size and at 1920 x 1080; 125 % (1536 x 864), 150 % (1280 x 720) and maximised at 150 %
(1280 x 672) as `-s125`, `-s150`, `-w150`.

New in every full set: `35g-timeline-runs-out-all` and `35h-timeline-legend` (short windows only), `94a-high-contrast-timeline`,
`94b-high-contrast-map`, and for each of the four contrast themes Windows ships (Aquatic, Desert, Dusk, Night sky)
`97-contrast-<theme>-findings` and `98-contrast-<theme>-hierarchy`. Frames 90 to 96 are drawn with this desktop's own system colours,
which are those of no contrast theme; frames 97 and 98 are drawn with the colours of the theme they name.

Not in the set: the card of a removal script and the removal confirmation (C3B-09, classed "after release": the frame tool skips
them). The wrapped warning of that card is held by `Gui9.SmallPoints.Tests.ps1` alone.

45 frames were opened after the render, and nothing wrong was found:
`user-light-min`: `01-welcome-options`, `20-findings`, `30-map`, `35-timeline-crls`, `35g-timeline-runs-out-all`, `35h-timeline-legend`,
`37-learn`, `38-quantum`, `38c-quantum-inventory`, `38h-quantum-read`, `45-pki-hierarchy`, `47-pki-issued`, `80-services`,
`94a-high-contrast-timeline`, `97-contrast-aquatic-findings`, `98-contrast-dusk-hierarchy`;
`user-light-fhd`: `10-summary`, `30-map`, `45-pki-hierarchy`, `94b-high-contrast-map`, `97-contrast-desert-findings`,
`98-contrast-nightsky-hierarchy`;
`user-dark-min`: `30-map`, `35h-timeline-legend`, `45-pki-hierarchy`;
`user-light-s125`: `30-map`, `45-pki-hierarchy`; `user-light-s150`: `01-welcome-options`, `30-map`, `35c-timeline-row-open`;
`user-light-w150`: `01-welcome-options`, `30-map`, `35-timeline-crls`;
`admin-light-min`: `30-map`, `45-pki-hierarchy`; `admin-dark-fhd`: `35-timeline-crls`; `admin-light-s125`: `35a-timeline-certificates`;
`admin-light-s150`: `35c-timeline-row-open`; `admin-light-w150`: `45-pki-hierarchy`;
`sample-light-min`: `47-pki-issued`; `sample-light-fhd`: `47-pki-issued`; `sample-dark-min`: `48-pki-addresses`;
`certs-light-min`: `10-summary`; `fix-light-fhd`: `fix-11-sheet-top`; `fix-light-min`: `fix-10-card-one-script`.

**Final runs**, both accounts, read-only, compared with FIX-3B's final runs (by finding key: status, status code, severity, confidence
and category; the counts; the exit code; the score and its six areas):

| Account | FIX-3B | GUI-9, first pair | GUI-9, second pair (11 minutes later) |
|---|---|---|---|
| Normal user | exit 3, 274 findings, score 89 (partial) | exit 3, 273 findings, score 89 (partial) | exit 3, 274 findings, score 89 (partial) |
| Administrator | exit 3, 281 findings, score 86 (partial) | exit 3, 280 findings, score 86 (partial) | exit 3, 281 findings, score 86 (partial) |

The one difference of the first pair, the same for both accounts: the note that an Online Responder answered from its response cache
(Information, never part of the score or the exit code) was not there. The engine writes that note only when the responder's stored
answer is more than ten minutes old, and at the first pair the responder on the legacy root CA host held no such answer: the one it
stores now was produced at 22:57 UTC, by the first of these runs. This is the state of the lab's responder, not a change of the
product: GUI-9 changed no file outside `src/Gui`, `tests` and `tools/dev`. To show it, both runs were made again eleven minutes
later: the note is back (it names the answer of 22:57 UTC), and the second pair equals FIX-3B's runs in every finding, count, status
and score. The 37 messages that still differ, differ only in numbers that follow the clock (days and hours left, per cent of a CRL's
lifetime, times). Why the responder had dropped its older stored answer was not looked into (nothing on a lab server was touched).

## 7. Doubts and choices

Where the session was unsure it took the smaller change. Each point is something a person may want to look at.

- **Item 1.** The highlight rule holds for every selected row, also the page list and the command palette, which CHECK-3B did not
  name: both showed their selection with the window's colours in a contrast theme, the palette with no visible selection at all.
- **Item 2.** The row of a CA whose settings were not read is 18 px higher (the line with the right). Found by the new test and fixed
  with it, a little outside C3B-04: the "Issued" column of the Hierarchy list was switched on from a list width of 650 px but needs
  about 750, so at a 1280 px window it stood outside the list; it is now switched on from 760 px.
- **Item 3.** A short window has two new buttons on the Timeline ("Show all", "Legend"): a visible change, taken because the list
  cannot get its rows otherwise. The tooltip of a "Runs out first" line now begins with the line itself, so a screen reader hears some
  of it twice. The test estate has no CRL rows, so the rows of the CRL view were judged in the frames of the lab runs.
- **Item 5.** "Fit" at the minimum size (the whole map at about 25 %) is left as it is: a whole estate in 235 px is small by nature.
  The labels of the last column are shortened only when the view is narrower than the map's objects at 84 %. New behaviour: a map
  the user has not zoomed or moved is fitted again after the window changes size (after a pause of about a quarter of a second).
- **Item 6.** CHECK-3B named no budget; 150 ms was taken because the suite already holds the Overview step to it. Between the first
  step and the score step (about 0.1 s) the score ring is still empty, or still says "100 % checked" after a run. The whole-show
  measure allows 16 ms for the Windows timer, and no more.
- **Item 8.** In a Windows contrast theme the focus ring on a selected Timeline row is weak against the highlight colour (1.4:1 to
  1.9:1). It was so before GUI-9 and was left: a stronger ring there needs a new palette colour. The highlight itself marks the row
  (6.8:1 or more against the rows around it), and the ring has 3:1 or more everywhere else. The Tab order of the Timeline card is set
  with tab indexes in a scope of its own, not by moving parts in the XAML.
- **A5, the Hierarchy list at the minimum size:** see the note under the table in section 5.
- **System colours of the desktop.** During the session the desktop's own highlight colour read 4.499:1 under white where it had
  read 4.53:1, with no change in the product; two tests that measured "high contrast" with those colours failed by 0.001. They now use
  the colours of the four contrast themes when Windows is in none (section 2).
- **Documents.** `docs/PROGRESS.md` and `docs/ROADMAP.md` were not on the list of files this session may change, so this file is the
  session's only record; the rubric file (`docs/GUI-DESIGN.md` section 6) was not changed and no line was scored.

**Needs a person:** Windows itself switched to each contrast theme on a real display (the frames are drawn with the themes' colours,
not with Windows in the theme); a real display at 125 % and 150 %; Narrator on the Timeline's new buttons and on the Hierarchy rows;
the focus ring of item 8.
