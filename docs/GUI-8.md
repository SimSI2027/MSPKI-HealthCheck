# GUI-8: the window for test release 2, with the Quantum Readiness page (2026-12-11)

Session GUI-8 worked on the window only: the defects left open for it (D45, VERIFY-2 Part D, FIX-15 F15-1), the Quantum Readiness page
of `docs/PQC-DESIGN.md` section 8 on the data model of `docs/PQC-1.md`, and rubric lines A4, A9, A10 and C4. Nothing in the lab was
changed. No engine check, catalog entry, entry state, exit-code rule or version number was changed, and no check was added. The product
still never runs a script. Design decisions are in `docs/GUI-DESIGN.md` section 18.

Tests named here are in `tests\`. "Pure" tests need no window; "window" tests open the real window off-screen and close it.
Commits on `main`: group 1 `db04b8d`, group 2 `b73d092`, group 3 `cd7d9f4` and `1d54f9c`, then the closing commit that holds this document.

## 1. Defects (Priority 1)

Pure tests: `Gui8.Defects.Tests.ps1` (30). Window tests: `Gui8.DefectsWindow.Tests.ps1` (18). Each was red on the code before GUI-8.

| Id | Defect | Change | Test |
|---|---|---|---|
| V2-03 | The Administrator badge in the title bar could not be read in high contrast, on every page | The badge has its own three palette keys (back, line, text). In high contrast they are the caption's own system colours, so the word "Administrator" and its glyph carry the meaning, never a colour | Both files, "V2-03" |
| G7-6 | The window's minimum height (700) did not fit a 1920 x 1080 screen at 150 % with the taskbar | Minimum height 600. A window lower than 740 px uses a short layout: tighter page margins, no line under the page title, the environment block of the page list as one line (its facts in the tooltip and on the Overview), the map's legend behind a "Legend" button. What still overflows scrolls | Both files, "G7-6" (1280 x 672 drawn at 150 %, and the true minimum) |
| V2-09 | On the map at 125 %, at 150 % and at the minimum size the top node of a column was half under the filter bar, and the minimap lay over a label | The opening view is snapped so the top edge cuts no node. The minimap takes the first corner where it covers no object (bottom right, bottom left, top left, top right); when every corner would cover one it is hidden, except on an estate of 300 objects or more | Both files, "V2-09" |
| F15-1 | A certificate that only copies a CA's subject (D59) read like a CA generation in places | It is labelled "lookalike leftover · not a certificate of <CA>" in the Timeline, the chain picker, the chain card and the CA certificate sheet: never a generation, never "replaced" or "current", and its dates are not coloured as a deadline | `Gui8.Defects`, "F15-1" |
| D69 | Window lines said "needs rights" without the right or the host | Every such line names the exact right and the host or CA (CA card, Objects, coverage, issued certificates, retire pane, score lines, verdict, welcome line). The words come from the finding's own text where it names the right, so the window and the report agree; otherwise from `Get-MspkiRightPhrase`, now exported (a read-only accessor) | `Gui8.Defects`, "D69 in the window" |

Kept as it was, on purpose: the headline shown when Active Directory refuses the read (`docs/TESTING.md` quotes it word for word and was
outside this session's scope). Seven older tests that pinned the vague rights wording now expect the exact right.

## 2. The Quantum Readiness page (Priority 2)

A new page, tenth in the page list (after "Run log", before "Learn"), reached from the page list, the command palette and a line on the
Overview. It reads `Inventory.QuantumReadiness` exactly as the engine writes it; the window adds no check and no judgement of its own.
It never changes the PKI score or the exit code and offers no fix script (D53). Files: `src/Gui/GuiQuantum.ps1` (pure view model),
`src/Gui/GuiQuantumPage.ps1` (window side), the page in `MainWindow.xaml`, frames in `GuiSnapshot.ps1`.

| Part | What the user sees | Tested |
|---|---|---|
| Stage | A four-step stepper with the stage reached ("Stage 1 of 4: Know"), each criterion in words ("met", "not met", "could not check"), and one sentence: the next step, in the engine's own words | Pure and window |
| Timeline | 2026 to 2040, the 2030 line (dashed) and the 2035 line (solid) drawn over the bars with their words, one bar per CA certificate placed by its dates. A bar opens the CA certificate sheet (mouse, Enter or Space). Every bar has an outline, and its class is written beside it | Bar positions by date; the sheet opens |
| Hierarchies | One card per hierarchy with the chain as chips (algorithm in words) and the fact "Classical", "Mixed" or "Post-quantum" (or "Not classified", said plainly) | Pure and window |
| Inventory | Every certificate and CRL the run read: search, four filters, a "Sort by" box with an order button, and sorting from the column headings with the keyboard. The table is one Tab stop. Columns are fitted to the page and to the data, so nothing scrolls sideways; on a narrow window the kind of item stands under the name, so the name is whole; a post-quantum key shows its level (D51) | Filters, search, Ctrl+F, Esc, sort, Tab, no sideways scroll |
| What to plan | One plan card per Quantum Readiness finding: what was found, why it matters, what to plan, and "Open the finding" | Window |
| Learn | Learning cards with their sources; a source copies its address (the window opens no browser) | Window |
| Export | CSV and JSON of the inventory, written by the engine's own converters into the run's folder only | The CSV equals the engine's CSV |

Honest about partial evidence: when the run could not read something (a normal user on a CA host, for example), the page heading says
"(partial)", a pill says "Partial evidence", and a box names what was not read and the exact right that unlocks it (D69). Results
without this section (an older version, or a run that stopped early) get one plain sentence that says so, never an empty page, and the
exports are off.

Colour never carries the meaning alone: every class, state and date line has words (and a shape or glyph); the two lines and the bar
outlines have 3:1 or more in the light, dark and high-contrast palettes (tested). Sizes tested: the minimum, 1280 x 672 at 150 %,
1536 x 816 at 125 % and 1920 x 1032.

## 3. Rubric lines A4, A9, A10 and C4 (Priority 3)

The lines are not scored here (CHECK-3B scores them from the frames). What changed per line:

| Line | What lowered it (VERIFY-2 table) | What changed in GUI-8 |
|---|---|---|
| A4 Colour and contrast | V2-03, the badge in high contrast | The badge (section 1). New: `Gui8.Rubric.Tests.ps1` measures every text of an enabled element against what is behind it, on 20 places (eleven pages, five more views of "CAs and templates", the command palette, three sheets) in the light, dark and high-contrast palettes: 4.5:1, or 3:1 for large text and icons. It found one defect, now fixed: after a theme switch the full-page Discovery map kept the node icons of the other theme (1.5:1 to 2.4:1) until a filter changed; `Set-MspkiGuiTheme` now draws that map again with the same filters, zoom and selection |
| A9 Data readability | V2-02, a type name on the map's labels (fixed in FIX-12); the cut top node | The cut node and the minimap (section 1). The same test looks on every one of those places for text that is a type name or a format placeholder, the V2-02 kind of defect, not only on the map where it was found. The Quantum inventory fits its columns to the data |
| A10 Polish | The same two, the minimap over a label, the badge | All four are closed (sections 1 and FIX-12) and each has a test that fails if it returns. The short layout keeps the pages whole at 600 px of height |
| C4 Would users show it to colleagues | A map showing a type name | No raw text anywhere (tested). The Quantum Readiness page is the screen to show: one page that answers "where are we, what is the next step, and by when" |

No other line was worked on, and nothing was traded away for these four: the changes are fixes and one new page.

Limits of the new test, said plainly: a background drawn by a sibling of the text (not an ancestor) is not seen; table rows that were
never created (virtualised) are not measured; tooltips and menus are not opened; the high-contrast palette is the one this computer's
system colours give, not each of Windows' own high-contrast themes.

## 4. Frames and the full suite (Finish)

**Frames for CHECK-3B.** `tools\dev\Render-MspkiReviewSet.ps1` (window snapshot mode, never a screen capture) rendered 52 sets,
2,769 frames, none failed, from commit `1d54f9c`, into the usual frames folder under `out\review-set\` (`gui8-20261211-final`; it
holds lab names, so it is never committed):

- both accounts: a normal-user run and an administrator run of the lab, made in an earlier session (nothing was run in the lab now);
- the estate sample, the derived certificates sample, the five issued-certificate states and the staged fix-script frames;
- light and dark, at the minimum size and at 1920 x 1080; high-contrast frames 90 to 96 at the end of every full set;
- the sizes a 1920 x 1080 screen has at 125 % (1536 x 864 drawn at 1.25) and 150 % (1280 x 720 drawn at 1.5), and new in GUI-8 a
  maximised window at 150 % with the taskbar (1280 x 672 drawn at 1.5): sets `-s125`, `-s150`, `-w150`;
- the Quantum Readiness page in every full set: frames 38 to 38i (page, timeline, hierarchies, inventory, filtered, no match, plan,
  learn, how to read, the CA certificate sheet from a bar), and 95 and 96 in high contrast: 266 frames.

A first set showed real CA names cut to a few letters in the inventory at the minimum size; that was fixed (`1d54f9c`) and the whole
set rendered again, so every frame is of the final window.

**The one timed full suite**, through `tests\Invoke-MspkiTestSuite.ps1` on a 3840 x 1080 desktop, on commit `1d54f9c`: 4775 run,
4771 passed, 0 failed, 4 skipped, 29 min 51 s. Leftover check before and after: clean.

New test files: `Gui8.Defects` (30), `Gui8.DefectsWindow` (18), `Gui8.Quantum` (64), `Gui8.QuantumWindow` (41), `Gui8.Rubric` (3).

## 5. What is left

The table "GUI-8 follow-ups" in `docs/ROADMAP.md` (G8-1 to G8-7) holds these:

- **Documents (G8-1, G8-7).** README.md, `docs/TESTING.md` and the user guide do not name the Quantum Readiness page; GUI-8 could not
  change them. `Docs.Tests` holds the page in a named list and fails when the row is added, so nobody forgets to empty the list.
- **Owner decision (G8-2).** Whether Quantum Readiness gets a keyboard shortcut of its own.
- **Not scored (G8-3).** Rubric lines A4, A9, A10 and C4: CHECK-3B scores them.
- **Needs a person (G8-4).** Windows' own high-contrast themes, a real display at 125 % and 150 %, and Narrator on the new page.
- **Limits of the audit (G8-5)**, as section 3 says.
- **A choice (G8-6).** At the true minimum height (600) the Findings and Templates lists show five rows and scroll; eight rows stay
  the rule from 700 px. Chasing the last row would need three more padding rules.
- The demo site's `site/assets/tokens.css` was generated again from the palettes (three badge colours); its test compares the two.