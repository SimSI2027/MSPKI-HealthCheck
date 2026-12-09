# FIX-14: no timing test fails on one noisy sample (2026-12-09)

Closes ROADMAP G7-10 and F13-3. Only tests and test helpers changed. No budget value changed. No product code, catalog or lab change.

## 1. The helper
`tests\TestTiming.ps1` (loaded by `TestHelpers.ps1`; window tests and `InModuleScope` blocks dot-source it themselves):
- `Measure-TestMedianOfFive { ... }`: runs the block six times, drops the first (warm-up) and returns the median of the other five.
- `Get-TestMedian`: the median of samples already collected.

FIX-12's version (its item 9) was written out inside each test file, so one shared helper was extracted. `tests\Fix14.Timing.Tests.ps1`
proves that one slow sample in five passes, three slow samples fail, and the warm-up is not counted.

## 2. Every test that asserts an elapsed time
Budgets are in ms unless marked, before the machine scale of `Get-TestPerfBudget`. "Medians" are from the five consecutive runs of
section 3, lowest to highest.

### Changed: one sample, or a worst case that one pause could fail
| Test file: test | Budget | Measured before | Medians now |
|---|---|---|---|
| `Gui`: a cancelled DNS/TCP/TLS wait ends quickly | 2 s | one sample | 0.202 to 0.215 s |
| `Gui`: a long time-limited call ends after a cancel | 5 s | one sample | 0.773 to 0.783 s |
| `Model`: a time-limited script stops after its limit | 10 s | one sample | 1.027 to 1.030 s |
| `Finish1.StageTimes`: no step of Findings, Tree, Objects, Services, Timeline, Pki over the rule (6 tests; F13-3) | 50 | worst of every sample in 10 shows | slowest step per stage 4.1 to 26.5 |
| `Finish1.StageTimes`: synchronous part of a deferred show | 50 | worst of 10 | 0.3 |
| `Finish1.StageTimes`: applying the Overview's answer | 150 | worst of 10 | 54.8 to 58.9 |
| `Gui1.PkiWindow`: asking for 50,000 issued rows | 50 | one sample | 5.0 to 5.3 |
| `Gui1.PkiWindow`: asking to open an earlier run | 50 | one sample | 1.2 |
| `Gui2.FixWindow`: applying the fix-script answer | 50 | one sample | 5.4 to 5.9 |
| `Gui2.PolishWindow`: hierarchy to map by the link | 50 | one sample | 1.4 to 1.6 |
| `Gui2.PolishWindow`: hierarchy to map by the M key | 50 | one sample | 1.5 to 1.7 |
| `GuiHistory`: Ctrl+8 opens History | 150 | one sample | 2 to 3 |
| `GuiTimeline`: Ctrl+5 opens the Timeline | 150 | one sample | 71 to 77 |
| `GuiMap`: switch to the map page | 150 | one sample | 49 to 52 |
| `GuiMap`: longest drawing slice | 100 | worst slice of one drawing | 22 to 30 (median of five drawings' worst) |
| `GuiMap`: one pan move | 5 | one batch of 50 moves | 0.28 to 0.31 |
| `GuiKeyboard`: the command palette opens | 100 | slowest of 5 | 25.3 to 34.4 |
| `GuiLearn`: Explain mode switches on | 400 | one sample | 110 to 113 |

### Left as they are: one noisy sample cannot fail them
| Test file: test | Budget | How it measures |
|---|---|---|
| `Finish1.Addresses`: filtering, opening a row, switching view | 50 | median of 5 after a warm-up (FIX-12) |
| `Finish1.Retire`: showing the readiness view | 50 | median of 5 after a warm-up (FIX-12) |
| `Gui1.PkiWindow`: a new run's hierarchy and matrix on screen | 50 | median of 5 after a warm-up (FIX-12) |
| `Gui1.PkiWindow`: every action on the matrix and on the 50,000-row table | 50 | median of 7 after a warm-up |
| `Gui1.Pki`: 500 x 20 matrix filtered | 25 | median of 5 after a warm-up |
| `Gui2.FixWindow`: fix screen opens (two figures); confirmation box answers | 50 | median of 5 |
| `Gui2.PolishWindow`: tile mark; service columns | 50 | median of 5 |
| `GuiPalette`: search of 5,000 items | 400 | median of 3 |
| `GuiHistory`: compare two estates; put a big comparison on screen | 3000; 50 | best of 3 |
| `GuiTimeline`: timeline job; put the large estate's rows on screen | 300; 50 | best of 3 |
| `GuiMap`: view and layout of a 500-object estate | 300 | best of 5 |
| `GuiMap`: 99th percentile of the drawing ticks | 50 | percentile of about 90 ticks |
| `TestRound0.Window`: every step of filling the pages | 50 | best of 3 per stage |
| `TestRound0.Window`: deferred show against a full show | 0.75 x full | best of 3 of each |

A best-of or median-of-3 test cannot fail on one slow sample, so these were not touched (changing "best of" to a median would make them
stricter).

## 3. Proof
The 12 changed or new test files, five times in a row: 283 of 283 passed each time (6 min 50 s to 7 min 0 s a run).

## 4. What the tests no longer see
- A median needs three slow samples out of five to fail. A step that is slow now and then (the old "on every show" rule of
  `Finish1.StageTimes`) is printed in the test output but no longer fails.
- With a warm-up, the very first occurrence of an action in a window is not timed. This matters most for the page switches: History,
  Timeline and map are now timed on a freshly opened run in a window that has shown the page before.

## 5. Finish
Full suite through the harness (desktop at least 1920 x 1080): 4,273 run, 4,269 passed, 0 failed, 4 skipped, 27 min 47 s; leftover check clean.
