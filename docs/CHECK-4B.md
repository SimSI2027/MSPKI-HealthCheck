# CHECK-4B: are the CHECK-4 findings closed, and can both branches be merged? (2026-12-14)

This check tests the repairs of FIX-4 (the session of 2026-12-14) against the findings of `docs/CHECK-4.md` and the list "What CHECK-4B must confirm" in
`docs/PROGRESS.md`. The builder's records are treated as claims to test. Nothing is fixed here: no product code, test, catalog text, entry state or
window file was changed, and nothing in the lab. Names are generic (`docs/NAMING.md`); "the standard account" is the dev VM's standard account.

## 1. State

| Check | Result |
|---|---|
| Local and origin agree | Yes, after a fetch: `main` `3d75e7f`, `feature/quantum-readiness-2` `ed656c7`, `feature/migration-planner` `1c65531`, all as named in the order |
| Both branches stand on main's last product commit | Yes: the merge base of each with `main` is `a1fde08`; only `docs/ROADMAP.md` and `docs/PROGRESS.md` changed on `main` after it |
| Working copy | On `main`, nothing uncommitted, no stash |
| Leftover check at the start | Clean; desktop 3840 x 1080, 100 %, no contrast theme |

## 2. Main (FIX-4 part 1)

| Item | Verdict | Why |
|---|---|---|
| C3C-09 Plain words in the fix scripts | **Closed** | A scan of this check's own read 42,392 strings of the product (scripts, window, knowledge, catalog) and the report files of the last lab run. No script, window text or report says "playbook" or names an internal paper. One display text does, in an entry that is not offered: C4B-01 |
| Text-only rule (D89, D98) | **Holds** | All 28 proof records were recomputed from the git history: the text at the named commit has the recorded hash, the present text has the recorded hash, and the two differ in comments and message texts only. That is the 27 Offerable entries and RP-37 |
| RP-20's live cycle (D99) | **Recorded** | 2026-12-14: fault, detection by both accounts, fix, verify, undo, one CRL publication. The present text equals the text that ran |
| F3B-8 RP-16 checks `/CertSrv` | **Closed** | The real script, cut off before its backup step, was run on a real web server without Web Enrollment: exit 1, "... has no /CertSrv folder: Web Enrollment is not installed here. Run the script on the server that the health check named. Nothing was changed." In a window that is not elevated the same sentence is wrong: C4B-02 |
| F3B-9 RP-34's exit codes | **Closed, with a gap** | Every ending is one plain sentence with 0, 1 or 2; the tests run the whole script against stand-ins. The gap is C4B-03 |
| R2D-1 Timeline icon size | **Closed** | The unused value is gone; every icon is drawn at 12 as before. The test fails on the old files |
| C4-01 The keyboard's place in every list | **Closed** | Section 2a. The test fails on the old window files in all six palettes (8 failures), and passes on the new ones |

**RP-34, said plainly.** Its health-check finding was **not seen** in the cycle of 2026-12-14: the enrolment web site has no HTTP binding, so there was
nothing to find, and adding one was outside the authorisation. `-RemoveHttpBinding` was **not run live** with the present text. What speaks for it: the
code that finds the fault is the same as when it was last seen live (2026-12-09; one note was reworded since), and the switch itself ran live on
2026-12-05 with the earlier text. Read line by line, the switch's path is right except for one thing: the undo line for an IPv6 binding (`[::]:80:`) comes
out as `-IPAddress '[' -Port  -HostHeader ']'` and would not work. Class: Later (C4B-03).

### 2a. The focus ring with real keys

In the standard account's own interactive session (one-off task without a password, removed afterwards) the Aquatic contrast theme was turned on, the window was
opened on the last lab run, keys went through Windows' own input queue, and screen pixels were compared with the keyboard on the row and after it left.
CHECK-4 had used Night sky, so two of the four contrast themes are now proven with real keys.

| Place | Chosen row: ring against the highlight | Other row: ring against the background |
|---|---|---|
| Page list | 7.89:1 | 16.29:1 |
| Hierarchy | 7.89:1 (no ring at all in CHECK-4) | - |
| Timeline | 7.89:1 | 16.29:1 |
| History | 7.89:1 | 16.29:1 (nothing at all in CHECK-4) |
| Objects | 7.89:1 (no ring at all in CHECK-4) | - |
| Findings table, the cell | 7.89:1 | - |

All four sides of every row were measured; the smallest counts. 7.89:1 is the value CHECK-4 had computed for Aquatic. (A dash: Tab lands on the chosen row there.)
The theme was on for 100 seconds and is off again: a fresh process says so, the theme file is the same byte for byte, 100 %, 3840 x 1080. Windows keeps the
name of the contrast theme used last; that name is now another one.
