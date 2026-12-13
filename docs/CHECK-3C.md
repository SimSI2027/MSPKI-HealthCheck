# CHECK-3C: targeted independent check of the CHECK-3B fixes (2026-12-12)

This check judges only what FIX-3B and GUI-9 changed (`docs/FIX-3B.md`, `docs/GUI-9.md`). Nothing was fixed: no product code, test, catalog
text, entry state, window file, version or tag was changed, and nothing in the lab was touched. The builders' claims were treated as claims
to test, and their private folders were not opened. The owner decision given for this session is D93 in `CLAUDE.md`. Names are generic
(`docs/NAMING.md`).

## 1. State

| Check | Result |
|---|---|
| Local `main` equals `origin/main` at the start, nothing uncommitted | Yes, `824b90f` |
| Files changed from `974e6f7` (the commit the frame set names) to `824b90f` | `docs/GUI-9.md` only; since then `CLAUDE.md` (D93) and this file. No product file, test or window file |
| Highest decision number on any branch | D92, so this session uses D93 |
| Desktop | 3840 x 1080 |
| Leftover check at the start | Clean |

**Frames rendered again.** Not five but three whole sets, 361 frames, from the same two results files and with the same arguments as the
review set: the normal user in light at the minimum size, the administrator in dark at 1920 x 1080, the administrator in light at 150 %.

| Set | Frames | Identical pixel for pixel | Different |
|---|---|---|---|
| Normal user, light, minimum size | 121 | 120 | `30g-map-replay-1400ms`: 129 pixels |
| Administrator, dark, 1920 x 1080 | 119 | 118 | `06-build-map-0300ms`: 810 pixels |
| Administrator, light, 150 % | 121 | 120 | `28-palette-nomatch`: 33 pixels in one column |

All three are explained. The first two are pictures taken in the middle of an animation (a node fading in, a few milliseconds apart); the
third is the blinking text cursor. The frames are genuine and show the code under test.

## 2. Code review of the fixes

Read: every change from `f95f1cf` to the code under test, and every existing test the two sessions changed. No existing test was weakened
without a stated reason. My own probes ran on private copies; the numbers below are theirs unless a test is named.

| | Fix reviewed | Result |
|---|---|---|
| a | C3B-11, "Not met" where the truth is "Could not check" (stage criteria) | **Closed** for the cases CHECK-3B named. Two cards of the same page still give a wrong reason (C3C-03); three rare ways to a wrong "Not met" remain (C3C-05) |
| b | Text-only changes to proven scripts (D89) | **The rule holds for today's catalog:** of 28 Offerable entries 27 have the proven code and RP-16 differs by one literal message. The comparison itself has holes (C3C-08) |
| c | Plain-words scan (C3B-13, D92) | Real outputs (window, report, exports, copied scripts) are **clean of decision, rule and session labels**. One pointer to an internal document reaches users (C3C-04); the scan's patterns have gaps (C3C-09) |
| c | Cut-text audit (`Gui9.CutText`) | It judges well, also below the fold, and its header states most limits. **It does not cover every surface the document claims** (C3C-07), and two defects slipped through (C3C-01, C3C-02) |
| d | RP-16 warning sentence | **Pass.** Plain and correct, says to run the script only on the server the health check named, and is one literal message, so D89 holds |
| e | C3B-20, first result in short steps | **Pass; the measurement is sound.** See below |

**a. Stage criteria.** Each criterion now has a path for "could not read", and the stage reached is never raised by missing evidence. Left over:

- The cards PQ-06 and PQ-07 (`src/Analyzers/QuantumReadiness.ps1:621-643`) always say "needs local Administrators on <host>" when a server's
  build was not read, also when the host did not answer, when the run was made without network checks, or when the host was read and only
  the update level was missing. The stage line on the same page gives the true reason, so the page contradicts itself (C3C-03).
- "Not met" without evidence is still possible when the Enrollment Services container is refused, when a capable CA's publication
  addresses could not be read, and when one of several watched addresses did not answer (C3C-05). All three are rare.

**b. Text-only rule.** `tests/ScriptTokens.ps1` compares the script without its messages, but not where a message stands. It accepts three
changes that alter behaviour: a message before `param(...)` (the parameters stop working), a message between a command and the `$?` test
that follows it (the test then judges the message), and a changed `Write-Output` value inside a hashtable argument (the value is data).
None is in the catalog today.

**c. Cut text.** The audit renders 100 places: all pages in light at three sizes, dark and high contrast at the minimum size only. Not
covered: the welcome page, run options over an open file, the tour, toasts, 125 %, 1280 x 720, and the other Timeline views. Its sample estate
has no unread right, and it accepts any text that ends in an ellipsis with a tooltip, however little of it is left. I rendered what was
missing, on the sample estate and on two real results files (964 places, about 174,000 texts), and found three window defects:

- **C3C-01.** Overview, "CA cards": the long rights badge pushes out the CA's name, its host and its icon. This is C3B-04 again in another
  place: the repair gave the Hierarchy list a short badge and a line for the right (`StatePill`, `RightsText`), and the card
  (`src/Gui/MainWindow.xaml`, template `CaCard`) still uses the long one. Room left for the name, for a normal user:

  | Window | Room for the name | The names need |
  |---|---|---|
  | Minimum, 1280 x 672, 1280 x 720, and **1360 x 860, the size the window opens at** | 11 px | 101 to 134 px |
  | 1536 x 864 | 17 to 73 px | 101 to 134 px |
  | 1920 x 1080 | 204 px or more | whole |

  Three of five cards show no readable name for a normal user; for the administrator one of five (the CA in the other domain).
- **C3C-02.** CAs and templates > This computer: after the window was made smaller the rows keep their old width. 68 px stand outside at the
  minimum size, and 47 px after leaving the view and coming back; the status badge is cut to a stub. Same cause as the Learn list in C3B-08,
  which got its repair (one attribute) while this list did not.
- **C3C-10.** With a results file open, opening the run options at the minimum size squeezes the blue read-only bar to a thin strip. It comes
  back when the options close.

**Contrast audit.** `Gui8.Rubric` sets a contrast theme by hand, and the window's own theme watch (every two seconds) puts the dark colours
back while the test runs. On this machine 56 of its 80 "contrast theme" places were measured in the dark theme, so GUI-9's "120 places, none
under its floor" was not proven for contrast themes (C3C-06). With the watch stopped in a private copy all 80 places kept their theme
and all passed: the window is right, the test proves less than it says. `Gui9.CutText` and `Gui9.Fit` use the same construct; there the theme
held.

**e. First result (C3B-20).** A new process per sample, one warm-up not counted, the median of five, each step and the longest silence of the
whole show measured, the limit scaled by processor speed. It would have failed on the old values, and one slow sample cannot fail it.

| Measured here | Value | Limit |
|---|---|---|
| Longest single step, median of five | 88 ms | 150 ms |
| Longest silence of the whole show, median of five | 142 ms (samples 130 to 146) | 166 ms |
| First step of the Overview on screen after the result is in | 2.3 to 2.9 s | none set |
| Every page ready | 6.5 to 7.3 s | none set |

The margin on the silence is about 15 %. The last two lines were measured apart (four new windows); in that time the window answers.

## 3. Test areas

Each area was run once through the harness, on the 3840 x 1080 desktop. The full suite was not run.

| Area | Passed | Time | Area | Passed | Time |
|---|---|---|---|---|---|
| Docs | 27 | 2 s | Gui9.Fit | 63 | 21 s |
| Fix3b.Dsa | 5 | 2 s | Gui9.Hierarchy | 11 | 12 s |
| Fix3b.FirstResult | 7 | 6 s | Gui9.Map | 23 | 21 s |
| Fix3b.PlainWords | 30 | 8 s | Gui9.Selection | 5 | 21 s |
| Fix3b.ProvenText | 32 | 5 s | Gui9.SmallPoints | 24 | 58 s |
| Fix3b.QuantumCriteria | 20 | 7 s | Gui8.Rubric (window audit) | 3 | 42 s |
| Fix3b.Rp16 | 5 | 3 s | Gui8.DefectsWindow (window audit) | 18 | 15 s |
| Fix3b.ViewData | 7 | 3 s | Gui8.QuantumWindow (window audit) | 41 | 18 s |
| Gui9.Access | 26 | 20 s | Recover1.NoLeftovers | 11 | 7 s |
| Gui9.CutText | 3 | 22 s | | | |
| Gui9.Dialogs | 11 | 18 s | | | |
| Gui9.FirstOverview | 9 | 73 s | **Total, 21 areas** | **381** | **about 384 s** |

Failed 0, skipped 0.
