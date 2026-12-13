# FIX-3B: the CHECK-3B findings outside the window's layout (2026-12-12)

Session FIX-3B closed the findings of `docs/CHECK-3B.md` that are engine, text, script or document work. What needs a change of the
window's layout, sizes or colours is left to session GUI-9, with the list below. Owner decisions given for this session are D88 to D92 in
`CLAUDE.md`. Names are generic (`docs/NAMING.md`). **No lab server was changed, and no entry state, version, tag or release.** The fixes
have not been checked by another session yet.

## What changed, per finding

Every change was tested red first, then green.

| Finding | State | What changed | Test |
|---|---|---|---|
| C3B-01, public pages out of date | Closed | README, TESTING, the user guide, the quantum how-to and the changelog name and describe the Quantum Readiness page: the tenth page, no Ctrl+number key, "could not check" with the exact right, never the score or the exit code, no fix scripts. Eleven pages everywhere. Exit codes: 41 of the 44 scripts, read from the catalog by the test | `Docs.Tests.ps1` (9 failed first; the list that held the GUI-8 reminder is gone) |
| C3B-07, DSA on the Quantum page | Closed | The key and PQ-03's title and reason put DSA under "weak today"; "quantum-vulnerable" no longer names it | `Fix3b.Dsa.Tests.ps1` (3 of 5 failed first) |
| C3B-11, "Not met" without evidence | Closed | One function judges every condition of the four stages as met, not met or "could not check", always with evidence (`Get-MspkiQuantumStageCriteria`). See below | `Fix3b.QuantumCriteria.Tests.ps1` (17 of 20 failed first) |
| C3B-13, internal words | Closed | No decision number, rule number, session name or finding number in any text of the engine, the window, the knowledge files or the catalog. The header of a copied script says only the day it was proven | `Fix3b.PlainWords.Tests.ps1` (3 failed first; 354 places in the catalog alone) |
| C3B-17, RP-16 without `/CertSrv` | Closed for test release 2 | One plain sentence on the screen, in the report, in the copied text and as a warning when the script starts. The real check is ROADMAP F3B-8 | `Fix3b.Rp16.Tests.ps1` (4 failed first) |
| C3B-18, RP-37's record | Closed | The record names the cycle of 2026-12-10, the commit of the text that ran, and both hashes | `Fix3b.ProvenText.Tests.ps1` (3 new tests failed first) |
| C3B-10, non-window parts | Closed | The Timeline footer counts a lookalike apart ("4 certificate generations, 2 CAs, 1 lookalike"). A PKI services card shows one line for the same "could not check" on several CAs, with the number of CAs; the findings and their count are unchanged | `Fix3b.ViewData.Tests.ps1` (6 of 7 failed first) |
| C3B-20, non-window part | Closed | See below: the longest hold went from 1,817 ms to 290 ms | `Fix3b.FirstResult.Tests.ps1` (the Overview job failed first) |

### C3B-11 in detail

- **Not met** is said only when the run holds the evidence. Everything else is **could not check**, with the reason: the exact right and
  host or CA, a host that did not answer, a run without network requests, Active Directory not read, or an algorithm this Windows cannot
  verify (D49).
- One host too old and another one refused is "could not check": the refused one could be capable. Only the hosts that matter are named.
- The three conditions of stage 3 are judged each on its own evidence. On a computer that cannot verify ML-DSA the chain is "could not
  check", while the CRLs and the template, which the run did see, stay "met".
- The stage a PKI reaches is the same as before in all nine cases of the test, and so are the score and the exit code. The stage is now
  also marked partial when this Windows could not verify the pilot's chain.
- The page, the report and `results.json` are compared word for word for every condition of every case. `QuantumInventory.json` carries the
  stage and its partial reasons, and they agree; `QuantumInventory.csv` is a list of items and holds no stage.

### C3B-20 in detail

The cause was not layout. The window's background worker had not loaded the engine when its first job, the Overview, ran. The job failed on a
missing function, its answer was thrown away, and the window worked out the whole Overview again on its own thread. A later job loaded
the engine, which is why every later result was quick. The worker now loads the engine before that first job. Measured off screen on the
generated large estate of the tests: longest hold 1,817 ms before, 290 ms after.

## The text-only rule (D89)

`tests/Fix3b.ProvenText.Tests.ps1` reads the proven text of each entry from the commit its record names and compares the tokens.
**28 entries checked: all 27 Offerable ones and RP-37. None fails.** RP-16 differs by comments and one literal warning (D90); the others
differ by comments only.

## RP-37: recommendation for release preparation

**Recommended: Offerable.** Its state was not changed; it is still Under revision.

- The text-only rule holds: the present text differs only in comments from the text at commit `a59cb03`, whose ghost-CA cycle passed on
  2026-12-10 (`docs/NIGHT-3.md`, Part 2). That cycle had the refusals with exit 1, the confirmed cause for both accounts, the fix with exit 0,
  an undo that re-created the object hash-equal, the fix again, and "nothing to do" on the second run.
- So no live cycle was needed, and none was made.
- Know before deciding: the refusal while the CA's certificate is still in NTAuth was read in the code, not seen live. A retired CA usually
  still has that certificate, and the script that removes it (RP-41) is Under revision, so RP-37 will often refuse until RP-41 is decided.

## For GUI-9

Window findings to fix before test release 2 (D88: every rubric line at 8 or above).

| # | Finding | Place | What is wrong |
|---|---|---|---|
| 1 | C3B-03 (A9, A10) | `src/Gui/GuiMap.ps1:1041` `Get-MspkiGuiMapSnapY`, used in `src/Gui/GuiMapPage.ps1:567` | The first address of the map and its label are cut by the filter bar. The function looks for 26 free units on both sides; a dense address column has a pitch of about 46. The test needs a sample as dense as a real estate. Also at the minimum size: the directory node's label is cut on the right, and "Fit" (25 %) cannot be read |
| 2 | C3B-04 (A3, A9, A10, C4) | `src/Gui/GuiView.ps1:630` `Get-MspkiGuiCaStatusPill` (the text); `src/Gui/MainWindow.xaml:2702` `PkiHierRow`, badge at `:2777`; `src/Gui/GuiPki.ps1:723` (details pane) | The status badge holds the whole right and pushes the CA names out, in the list and under "Place in the hierarchy". Keep the badge short; put the right in a second line or the tooltip |
| 3 | C3B-05 (A4) | `src/Gui/GuiTheme.ps1:104` to `:115`; the `IsSelected` triggers of `src/Gui/Theme.xaml` (`:818`, `:1108`, `:1154`, `:1211`) | In Windows' contrast themes the selected row keeps the normal text colour on the highlight colour: 1.4:1 to 1.9:1. Use the highlight's own text colour, and test with the colours of the four themes |
| 4 | C3B-06 (A10) | `src/Gui/MainWindow.xaml:1163` (`BtnOptionsRun`) and its panel | At the minimum height the run options do not scroll: "Run with these options" and "Close" are cut off. Whole from 1280 x 672 up |
| 5 | C3B-08 (A3, A10) | `src/Gui/MainWindow.xaml:2087` (`TlNext`); `:366` (`RemovalText`) | Text cut without an ellipsis: "Expires in 11" (months) at 150 %, and the warning on the card of a removal script at 1920 x 1080 |
| 6 | C3B-10 (A5), window part | `src/Gui/MainWindow.xaml:2122` (`TlList`) with the bars above and below it (`:2084`, `:2103`) | At the minimum height the Timeline shows one list row |
| 7 | C3B-10, window part | `src/Gui/MainWindow.xaml:2106` (`TlLegend`), `:1437` (`MapLegend`); colours from `GuiTheme.ps1` | In high contrast the colour marks of the two legends are all alike |
| 8 | C3B-10, window part | `src/Gui/MainWindow.xaml:3753` (`ColQrTouchpoint`) | In the narrow Quantum inventory "Found at" is gone, so one certificate seen in two places looks like a double entry |
| 9 | C3B-20 (B5), window part | `src/Gui/GuiApp.ps1:991` `Show-MspkiGuiResult`, the steps at `:1109` (`Update-MspkiGuiMission`, about 130 ms) and `:1111` (`Request-MspkiGuiTourOffer`, about 65 ms) | The first Overview of a window still takes about 280 ms in one step (about 60 ms later): the first use of its templates |

**Text that grew in this session.** All of it stands in text that wraps, so nothing needs a change for certain; look at each once at the
minimum size and at 150 %:

| Text | Place | From |
|---|---|---|
| The conditions of a stage: the evidence can now name several hosts and the right | `src/Gui/MainWindow.xaml:3511`, partial reasons `:3527` | Item 5 |
| The key's "Weak today" and the title and reason of PQ-03 | `src/Gui/MainWindow.xaml:3848` (key); the plan cards of the Quantum page | Item 6 |
| RP-16's "Where to run it" | `src/Gui/MainWindow.xaml:4047` | Item 4 |
| The line of a service card for several CAs: three lines at most, then an ellipsis; the tooltip holds all of it | `src/Gui/MainWindow.xaml:84` | Item 8 |
| The Timeline footer with a lookalike | `TxtTlStats`, set in `src/Gui/GuiTimelinePage.ps1` | Item 8 |

## Doubts and choices

- **Window code, not layout.** C3B-10 and C3B-20 were fixed in pure functions of `src/Gui` (counts, a list of lines, what the background
  worker loads). No XAML, size, style or colour was touched. I read "the non-window parts" that way.
- **The five "could not check" findings stay five in the engine.** Merging them there would change the number of findings, which this
  session had to keep.
- **The reasons why an entry is not offered** (`StateWhy`) were rewritten in plain words. The old text is kept word for word in the proof
  record (`Proof.History`), which is never shown.
- **`docs/REMEDIATION-PLAYBOOK.md` and `docs/FIX-MODE.md` section 11** were not on the list of files this session may change. Tests compare
  both with the catalog word for word, so they were kept in step, and nothing else in them was changed.
- **RP-nn and PQ-nn stay visible.** They are the names a user quotes, not internal labels.
- **Script comments that name documents** which are not in the release zip are left (C3B-19, ROADMAP F3B-7).
- **"The tenth page".** The window has eleven pages; Quantum Readiness is the tenth from the top and Learn the last.
- **D86** (every file README links to, images included, in the release zip) names "the CHECK-3B fix session". This session's prompt did
  not list it and did not allow a change of the release builder, so it is ROADMAP F3B-11. README names `docs/CHECK-3B.md` and this file
  without a link, because a link would be dead inside the zip.
- **C3B-12** (stage 4 without the stages before it) was left for after the release, as classed.
- The line numbers in "For GUI-9" are those at the end of this session.

## Checks at the end

- **Full suite** (one timed run through the harness, desktop 3840 x 1080): 4886 run, 4882 passed, 0 failed, 4 skipped, 30 min 24 s;
  leftover check clean.
- **Final runs**, compared with CHECK-3B's final runs:

  | Account | CHECK-3B | FIX-3B |
  |---|---|---|
  | Normal user | exit 3, 274 findings | exit 3, 274 findings |
  | Administrator | exit 3, 281 findings | exit 3, 281 findings |

  No finding was added, removed or changed its status, code, severity or confidence, and the whole score is equal, for both accounts. The
  differences are wording only: one note about sign-in endpoints says "By design" instead of a decision number; four lines of evidence about CA
  platforms lost a decision number (administrator); and the conditions of stages 3 and 4 show their own evidence (none changed between
  met and not met, because this lab's pilot can be read and this Windows verifies ML-DSA). No internal label is left in any output file.
- **What the live runs do not show:** the "could not check" cases of C3B-11 do not occur in this lab. They are proven by the test only.
