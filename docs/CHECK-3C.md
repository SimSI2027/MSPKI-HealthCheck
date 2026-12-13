# CHECK-3C: targeted independent check of the CHECK-3B fixes (2026-12-12)

This check judges only what FIX-3B and GUI-9 changed (`docs/FIX-3B.md`, `docs/GUI-9.md`). Nothing was fixed: no product code, test, catalog
text, entry state, window file, version or tag was changed, and nothing in the lab was touched. The builders' claims were treated as claims
to test, and their private folders were not opened. The owner decision given for this session is D93 in `CLAUDE.md`. Names are generic
(`docs/NAMING.md`).

## Verdict

**Ready after the listed fixes.** No release blocker. Four findings, all small, stand before release preparation: C3C-01 to C3C-04. Every defect
CHECK-3B named in the places this check covers is closed where it was named. Two window repairs (C3B-04 and C3B-08) did not reach a second place
with the same cause, and that holds four rubric lines at 7. One small session can do all four; afterwards a check of two window places and two
texts is enough, not another full round.

### Findings

| Id | Class | Kind, size | Finding | Where; what would settle it |
|---|---|---|---|---|
| C3C-01 | **Fix before release** | window, small | Overview, CA cards: for a normal user the long rights badge hides the CA's name, host and icon, also at the size the window opens at; at 1536 x 864 the name is still cut. C3B-04 in a second place | `src/Gui/MainWindow.xaml`, template `CaCard`: use the short badge and the rights line that already exist (`StatePill`, `RightsText`). Test: sample estate with an unread right; a CA name is whole at every audited size |
| C3C-02 | **Fix before release** | window, small | CAs and templates > This computer: after the window was made smaller, rows stay too wide and the status badge is cut to a stub. C3B-08's Learn list in a second place | `src/Gui/MainWindow.xaml`, `PkiLocalList`: the repair of `LearnList`; look at `PkiWatchList` too (same construct, no rows in my data) |
| C3C-03 | **Fix before release** | engine, small | Quantum cards PQ-06 and PQ-07 always blame missing rights, also when a host did not answer or the run made no network checks; the stage line beside them gives the true reason | `src/Analyzers/QuantumReadiness.ps1:621-643`: give the reason the criterion already has |
| C3C-04 | **Fix before release** | engine text, small | Four advice texts send the user to "the remediation playbook (RP-nn)", a document that is not in the release; one of them names a script that is not offered (RP-25) | `src/Knowledge/Diagnosis.Topics.Network.psd1:270`, `.Services.psd1:157, 191`, `.Pki.psd1:320`: drop the pointer |
| C3C-05 | After release | engine, small | Three uncommon ways to "Not met" without evidence; the stage is not raised | Section 2a |
| C3C-06 | After release | mechanical, small | The contrast audit loses its theme while it runs: 56 of its 80 contrast-theme places were measured in the dark theme. The window passes when the theme is held | `tests/Gui8.Rubric.Tests.ps1:177`: stop the theme watch first. Best done with C3C-01, since it checks that repair |
| C3C-07 | After release | mechanical, small | The cut-text audit covers less than `docs/GUI-9.md` section 2 reads: five of nine size and theme pairs, not the welcome page, options, tour or toasts; a name shrunk to nothing passes when it has a tooltip | `tests/Gui9.CutText.Tests.ps1` |
| C3C-08 | After release | mechanical, small | The text-only rule accepts three kinds of change that alter what a script does. None is in the catalog | `tests/ScriptTokens.ps1`; section 2b |
| C3C-09 | After release | mechanical, small | The plain-words scan does not know labels like "F12-1", decisions from D100 on, or the names of project papers; script headers and one message of RP-20 still say "playbook" | `tests/Fix3b.PlainWords.Tests.ps1` |
| C3C-10 | After release | window, small | An open results file and open run options at the minimum size: the read-only bar is squeezed to a strip until the options close | Section 2c |
| C3C-11 | After release | window, small | Windows contrast themes: the focus ring on a selected row and on the page on show is weak (1.4:1 to 1.9:1) | Section 5a |
| C3C-12 | After release | window, small | Hierarchy list: three CAs at the minimum size | Section 5b |
| C3C-13 | After release | window, small | The details pane shows the raw value "QuantumVulnerable"; a date column is 2 px too narrow | Section 4 |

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
| a | C3B-11, "Not met" where the truth is "Could not check" (stage criteria) | **Closed** for the cases CHECK-3B named. Two cards of the same page still give a wrong reason (C3C-03); three uncommon ways to a "Not met" without evidence remain (C3C-05) |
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
  addresses could not be read, and when one of several watched addresses did not answer (C3C-05). The first two are rare. The third can
  happen on any day, but the line beside it counts the certificates seen, and the stage is never raised by it.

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

## 4. Frames and rubric

64 of the allowed 75 frames were opened from `out\review-set\gui9-20261212-final`: light, dark and the high-contrast themes, both accounts,
the minimum size, 150 % and 1920 x 1080; 14 of them show the Quantum Readiness page. The set holds no dark frame at 150 %.

| CHECK-3B finding | Result | Seen in |
|---|---|---|
| C3B-03, the map's first address under the filter bar | **Closed** | `user-light-min/30-map`, `admin-dark-min/30-map`, `admin-light-s150/30-map` |
| C3B-04, CA names in the Hierarchy list | **Closed there**; the same defect stands on the Overview's CA cards (C3C-01) | `user-dark-fhd/45-pki-hierarchy`, `admin-dark-min/45-pki-hierarchy`, `user-light-s150/98-contrast-dusk-hierarchy` |
| C3B-05, the selected row in Windows contrast themes | **Closed**, all four themes | `user-light-min/98-contrast-aquatic-hierarchy`, `user-light-s150/97-contrast-desert-findings`, `admin-dark-min/97-contrast-dusk-findings`, `user-dark-min/97-contrast-nightsky-findings` |
| C3B-06, the buttons of the run options | **Closed** | `user-light-min/01-welcome-options`, `user-dark-min/01-welcome-options`, `user-light-w150/01-welcome-options` |
| C3B-08, text cut without an ellipsis | **Closed** where CHECK-3B named it; one list with the same cause was missed (C3C-02) | `admin-light-s150/35c-timeline-row-open`, `user-dark-min/37-learn` |
| C3B-10, window parts | **Closed** | `admin-dark-min/35-timeline-crls` (a group and two rows), `user-light-s150/94a-high-contrast-timeline` (marks, not only colours), `admin-dark-min/80-services` |
| C3B-20, window part | **Closed** | `user-dark-min/03c-live-probing`, `user-dark-min/05-build-0300ms`; numbers in section 2 |

Frames marked "own" are my pictures of the same results files, in `out\check-3c\probe\real`; the review set has no picture of these two places.

| Line | Category | CHECK-3B | Now | Evidence (frame) and reason |
|---|---|---|---|---|
| A3 | Typography | 7 | **7** | Own `cards-user-min`: three of five CA cards on the Overview show no readable CA name, also at the size the window opens at (C3C-01). Everything CHECK-3B named is repaired |
| A4 | Colour and contrast | 7 | **8** | `user-light-s150/97-contrast-desert-findings`: the selected row is readable; no text under its floor in six colour sets (120 places). The weak focus ring (C3C-11) keeps it from 9 |
| A5 | Information density | 7 | **8** | `admin-dark-min/35-timeline-crls`: a CA and two rows where there was one. A narrow 8: the Hierarchy still shows three CAs at the minimum size (C3C-12) |
| A9 | Data readability | 6 | **7** | `admin-light-s150/30-map` and `user-dark-fhd/45-pki-hierarchy` read well now; the Overview's cards do not say which CA they are about (C3C-01) |
| A10 | Polish | 6 | **7** | Own `local-min-after-fhd`: status badges cut to a stub after the window was made smaller (C3C-02); also C3C-01 and C3C-10 |
| B5 | Feedback and responsiveness | 7 | **8** | `user-dark-min/03c-live-probing`: live progress and what is being checked; the first result no longer holds the window |
| C4 | Pride | 7 | **7** | Own `cards-user-s150`: the first page, shown by a normal user in a meeting, would have nameless CA cards. Nothing else I saw needs an apology |

Four lines stay under the release bar of 8 (D88). C3C-01 and C3C-02 are the only causes: with both repaired I expect 8 on all four; a
short check of those two places is enough to confirm it. **Regressions on other lines: none seen.**

Small points seen on the way (C3C-13): the details pane shows the raw value "QuantumVulnerable" where every other place says
"Quantum-vulnerable", and the date column of the Quantum inventory is 2 px narrower than its widest date. Both are older than these fixes.

## 5. GUI-9's three leftovers

**a. The focus ring on a selected row in Windows contrast themes: After release, window, small (C3C-11).** Contrast of the ring against the
selected row, calculated from the theme's own colours as CHECK-3B did (a recommended floor for such marks is 3:1):

| | Light | Dark | Aquatic | Desert | Dusk | Night sky |
|---|---|---|---|---|---|---|
| Ring on a selected row | 15.4:1 | 13.1:1 | **1.46:1** | **1.44:1** | **1.91:1** | **1.78:1** |

It is wider than GUI-9 wrote: not only the Timeline row, also the entry of the page on show in the page list, which is where Tab lands. The
text of the row and the highlight itself stay clearly visible, every key still works, and only the mark "the keyboard is here" is weak. That
is why it can wait; a ring in the highlight's own text colour would repair it. My attempt to confirm the numbers on the pixels of a real window
failed (Windows draws the ring only after a real key press), so they stand as calculated values.

**b. Three CAs in the Hierarchy list at the minimum size: After release, window, small (C3C-12).** Confirmed for both accounts; for a normal
user the lower line of the third CA is partly under the footer. An open results file costs another 30 px for the blue bar. At 150 % the list
shows four CAs, at 1920 x 1080 all seven. The names, states and dates it shows are whole, and the page works. Line A5 holds its 8 only narrowly.

**c. The removal-script card: judged on frames, no finding.** The test fixture exists (`Gui9.Dialogs`). I rendered the card and the
confirmation sheet (locked, wrong name, right name) in light, dark and two contrast themes, at the minimum size and 150 %: 32 frames, 188
places, 11,208 texts, none cut, none under its contrast floor. Eight were opened. The warning wraps and is whole in each, and Copy and Save stay
off until the exact name is typed. The review set should hold these frames next time (C3B-09 is the older finding for that).

## 6. Quantum Readiness honesty (CHECK-3B item 4a)

**Not yet. The stage passes; two cards on the page do not.**

| Question | Result | Evidence |
|---|---|---|
| Does a criterion say "Could not check" where nothing was read? | Yes, in every case CHECK-3B named | `Fix3b.QuantumCriteria` (20 tests) and my own cases on a private copy; the three uncommon ways that remain are C3C-05 |
| Is the stage ever raised without evidence? | No | None of my cases raised it; the rule that stage 4 needs a certificate seen in use is unchanged |
| Does the page say that its evidence is partial? | Yes, three times: in the title, in a badge and in a box that names every unread host with the exact right | `user-light-min/38-quantum`, `admin-light-s150/38-quantum` |
| Does the same PKI look no better to the account that saw less? | Yes: both accounts show stage 3 "(partial)" | `user-light-s150/38-quantum`, `admin-light-min/38-quantum` |
| Does "Not met" show what was seen? | Yes: "0 in use, 3 certificates seen" | `admin-light-s150/38-quantum` |
| Are the reasons right everywhere on the page? | **No** | The cards PQ-06 and PQ-07 blame missing rights whatever the cause (C3C-03) |

For the lab's two results files the reason on those cards happens to be the true one, so no frame shows the fault; it appears when a CA host is
switched off or the run is made without network checks. With C3C-03 repaired this item passes.

## 7. What this check did not do

- No full suite, no product run, nothing in the lab. `Release.Tests` was not run; release preparation runs it.
- No person sat at the window: pictures and measurements come from rendered windows on one computer. A live look at the contrast themes with the
  keyboard would settle C3C-11.
- The entry states were not judged. RP-37 keeps the state the owner decides (D91).
