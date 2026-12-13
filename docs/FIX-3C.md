# FIX-3C: the last fixes before test release 2 (2026-12-12 and 13)

This session closed the findings `docs/CHECK-3C.md` wanted fixed before release preparation (C3C-01 to C3C-04), the contrast audit (C3C-06)
and the animation missing from the release zip (owner decision D86). No redesign and no new feature. Nothing in the lab was changed
(read-only product runs only). No catalog script, proof record, entry state, score rule, exit-code rule or version number was changed.

Every change started with a test that failed. Commits on `main`: item 1 `faac4f9`, item 2 `74cdf15`, item 3 `e972690`, item 4 `4800849`,
item 5 `4dfa148`, item 6 `9ae7de2` (the last code change), item 7 `13ca78c` (documents; the suite and the frames are of this commit), then
the commit that holds this record.

## 1. What changed, per item

| Item | State | What changed | Test (failed first) |
|---|---|---|---|
| 1. C3C-06, the contrast audit loses its theme | Closed | Only the test. The window looks at the Windows theme every two seconds and put its own palette back while the audit ran. The audit now stops that watch first, and a new test proves that every place was measured in the palette it is listed under. | `Gui8.Rubric` (4 tests; 1 failed first: 76 of the 80 contrast-theme places were in another palette) |
| 2. C3C-01, the Overview's CA cards | Closed | The badge says the state only ("Healthy · 6 notes"). A right that was missing has a line of its own under the name, with a lock mark, and it wraps. The accessible name of the card says the name, the state and the right. | `Fix3c.CaCards` (6 tests; 4 failed first) |
| 3. C3C-02, the list "This computer" | Closed | The list is laid out again at every width. The watch-list had the same fault and got the same repair. | `Gui9.CutText` (4 tests; 2 failed first: 27 cut texts, every row of both lists too wide) |
| 4. C3C-03, PQ-06 and PQ-07 | Closed | Both cards take their reason from the function that writes the stage line: the exact right and host, a host that did not answer, a run without network requests, a read that failed, a host without that CA, a CA object without a host, or a value that was not readable. The status code is "needs rights" only when a host refused. The page, the report and `results.json` agree. | `Fix3c.QuantumReason` (35 tests; 25 failed first for the defect, 1 more for a wrong status code in the test itself) |
| 5. C3C-04, the advice texts | Closed | The four pointers to the remediation playbook and the mention of RP-25 are gone. RP-11, RP-18 and RP-21 are offered scripts and are named in plain words. | `Fix3c.Pointers` (11 tests; 1 failed first, on exactly those five places) |
| 6. D86, the release zip | Closed | The zip ships every file README.md and the user guide link to: one file more, the animation. The build now fails when a shipped page names an image that is not in the zip. | `Release` (14 tests; 3 failed first) |
| 7. Documents | Done | ROADMAP: C3C-05, C3C-07 to C3C-13 and RP-37's live proof (F3C-1) after the release. PROGRESS: CHECK-3B, GUI-9, CHECK-3C and this session. CHANGELOG "Unreleased". | `Docs`, `Hygiene` |

## 2. Numbers

**The contrast audit, with the theme held.** 20 places in each of six palettes (light, dark, Aquatic, Desert, Dusk, NightSky): 120 places,
all 80 contrast-theme places in their own palette, 32,522 texts, none under its floor, none skipped.

**The width of the CA's name on the Overview** (narrowest name, sample estate of a normal user):

| Window | Before | After |
|---|---|---|
| Opening size, 1360 x 860 | 11 px | 299 px |
| Minimum size | 11 px | 247 px |
| 150 % scaling | 11 px | 259 px |
| 125 % scaling, 1536 x 864 | 30 px | 387 px |

**The lists of certificates** after the window was made smaller: rows of 697 px and 807 px in lists of 623 px before; 60 rows measured after
the repair, each as wide as its list.

## 3. Doubts, and the smaller change taken

- The two certificate lists now create all their rows at once (they no longer skip rows that are out of sight). They are short lists. Three
  other lists with the same construct (Timeline, Objects, Hierarchy) showed no fault in the audit and were left alone.
- A CA card with a missing right is one or two lines taller. Cards in one row stay equally high, so its neighbour has some empty room.
- PQ-06 lists "the platform was not read" as its first cause; its text now names all the reasons, not only rights. PQ-07 has no such cause in
  its list, and none was added: its message gives the reason.
- The catalog scripts still say "playbook RP-nn" in their headers, and one message of RP-20 says "see the playbook". Script text was not to be
  changed in this session, so the new test looks in the catalog only at the script numbers. The rest is C3C-09 on the ROADMAP.
- One reason in the coverage table names RP-29, which is not offered. It is never shown (the window has a fixed sentence for that state), so
  the test leaves that state out and says so.
- The release check does not run its text patterns over the bytes of an image (chance matches); the name guard still reads them.
- Seen in the frames and not touched: in a contrast theme the rounded corners of the watch-list's card are not fully drawn.

## 4. Frames

`out\review-set\fix3c-20261213`, 45 frames from commit `13ca78c` on a 3840 x 1080 desktop (the manifest `review-set.txt` names both). They hold
lab names and are never committed. All 45 were opened; nothing had to go back to work.

- Names: `<set>-<theme>-<size>-<place>`. Themes: `light`, `dark`, `contrast` (NightSky). Sizes: `min` (the minimum size), `open` (1360 x 860),
  `s150` (150 % scaling).
- `user-*-overview-ca-cards`, `admin-*-overview-ca-cards`: item 2, 9 frames for each account.
- `user-*-local-after-shrink`, `admin-*-local-after-shrink`: item 3, 9 frames for each account; the list was on show at 1920 x 1080, then the
  window was made smaller.
- `sample-*-watch-after-shrink`: the watch-list in the same way, 9 frames from a generated sample (the lab runs have no watch-list).

## 5. The full suite and the final runs

**The one timed full suite**, through `tests\Invoke-MspkiTestSuite.ps1` on the 3840 x 1080 desktop, on commit `13ca78c`: 5118 run, 5114 passed,
0 failed, 4 skipped, 35 min 3 s. Leftover check: clean.

**The final runs**, both accounts, compared with GUI-9's:

| | Normal user (`IsAdmin` false) | Administrator |
|---|---|---|
| Exit code | 3, as before | 3, as before |
| Findings | 274, as before | 281, as before |
| Score | 89 partial, as before | 86 partial, as before |
| Status, status code, severity, confidence and category of each finding | equal | equal |
| Messages that differ | 49 | 49 |

- All message differences are numbers that move with time: CRL lifetimes and hours left, days left, and the next delta CRL number of one CA.
  No wording differs. PQ-06 and PQ-07 read as before, because on this lab the reason really is the missing right.
- The first pair of runs had one finding less each (273 and 280): the information note about the responder's cached answer, which is
  written only when that answer is more than ten minutes old. GUI-9 saw the same. The pair in the table was made 13 minutes after the first,
  and the note was there again.
- The other reasons of PQ-06 and PQ-07 (no answer, no network requests, a failed read) are proven by tests only, not by a lab run.
