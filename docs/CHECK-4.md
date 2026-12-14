# CHECK-4: real-key focus ring, and independent check of main's after-release work and both feature branches (2026-12-14)

This check judges three bodies of work: what `main` gained after test release 2 (`8d3552f..87ea892`), `feature/quantum-readiness-2` (`5968857`)
and `feature/migration-planner` (`a91794b`). First it presses real keys in a Windows contrast theme, which no test can do. Nothing was fixed:
no product code, test, catalog text, entry state, window file, version or tag was changed, and nothing in the lab was touched. The builders'
claims were treated as claims to test, and their private folders were not opened. Names are generic (`docs/NAMING.md`); "the standard
account" is the dev VM's standard account.

## 1. State and release

| Check | Result |
|---|---|
| Local and origin agree | Yes: `main` `87ea892`, `feature/quantum-readiness-2` `5968857`, `feature/migration-planner` `a91794b`, all as named in the order |
| Tag `v0.1.0-test2` | On `8d3552f` |
| SHA-256 of the published zip, downloaded again | `fb6f0c0d33cb7b72fd99574280bbda0618b5ef49b8deae3cfa71d3c0f2ad1d91`: as expected, and the same as in the attached `SHA256SUMS.txt` |
| Content of the zip | 165 entries, no unsafe path. 164 files equal the tagged commit (line endings aside); the one other file is the generated `src/BuildInfo.psd1` (0.1.0-test2, `8d3552f`) |
| Leftover check at the start | Clean; desktop 3840 x 1080, 100 % |

## 2. The focus ring with real keys (Night sky contrast theme)

**How.** In the standard account's own interactive session, through a one-off scheduled task that held no password and was removed after each
run. The window was started, the keys went through Windows' own input queue (SendKeys), and the ring was measured on screen pixels. The
contrast theme's system colours equal the product's own Night sky table. Pass is 3:1.

| Place | Published release (`8d3552f`) | `main` (`87ea892`) |
|---|---|---|
| Page list, selected row: ring against the highlight | **1.78:1, fails** | **7.96:1, passes** |
| Timeline, selected row: ring against the highlight | **1.78:1, fails** | **7.96:1, passes** |
| A row that is not selected: ring against the background | 21:1 | 21:1 |
| Hierarchy list, selected row | no ring is drawn; the highlight is 11.81:1 against the background | the same |

- **The release fails, `main` passes.** The release was built before the repair of C3C-11 (`f5c47c0`), and its release notes already say
  that the ring on a selected row is faint in contrast themes. Nothing new for testers; the next build carries the repair.
- On `main` the ring against the window background itself is 1.48:1. That does not matter in practice: one pixel of highlight always lies
  between the two, and both of its edges are clear (11.81:1 and 7.96:1).
- **The Hierarchy list draws no ring at all,** in either build. Its pixels are the same with the keyboard on the row and after it left. The
  highlight shows which row is selected, not whether the keyboard is there. Objects, Learn, Run log and This computer behave alike.
- **History shows nothing.** Tab lands on a run row that is not selected, and no pixel changes. A keyboard user cannot see where they are
  until they press an arrow key. `docs/GUI-DESIGN.md` promises a visible ring on everything that takes the keyboard (finding C4-01).
- The release's own run in the window, as the standard account: 123 s, 274 findings, score 89 (partial).
- One early attempt lost the window's focus and a few Tab, Ctrl+number and F1 keys reached the Windows desktop. Nothing was opened or
  changed; the driver now stops at the first key that would go elsewhere.

**Back to normal.** The contrast theme was turned off again for the standard account (confirmed: high contrast off, 100 %, 3840 x 1080) before
any suite, frame or timing work.

## 3. Main's after-release work (`8d3552f..87ea892`)

**Verdict: sound.** No Merge blocker and nothing to fix before the next build. One finding, for later: C4-01.

### 3a. Every change and its test

Each change was read together with its test, and the question asked was: would this test fail if the fault came back?

| Closed item | The change does what it says | The test would catch the fault again |
|---|---|---|
| C3B-02 A browser tab with the project page counted as a leftover | Yes | Yes |
| C3B-09 Five frames of the removal confirmation skipped in silence | Yes | Yes: a frame that cannot be drawn fails the run |
| C3B-16 A certificate with only a CA's common name called that CA's current one | Yes; the advice and the missing removal script are right too | Yes |
| C3C-05 "Not met" without evidence, three cases | Yes, and the discovery really writes the values it looks at | Yes. Remark: a CA property that is simply absent reads as "the CA did not give it", not as "not met": the careful side |
| C3C-07 Cut-text audit | Yes: nine size and theme pairs, and the places that were missing | Yes |
| C3C-08 Text-only rule | Yes: the three kinds of change are refused | Yes |
| C3C-09 Plain-words scan | Yes: it sees the labels it missed. 51 known places in the script texts are pinned as "at most" | Yes: a 52nd place fails |
| C3C-10 Read-only bar squeezed | Yes: 28 px in all eight looks of section 3b | Yes |
| C3C-11 Faint focus ring | Yes: sections 2 and 3c | For the page list and the Timeline, yes. It looks at no other list, so C4-01 passed unseen |
| C3C-12 Three CAs at the minimum size | Yes: four stand there whole on real lab data, for both accounts | Yes |
| C3C-13 Raw class word; narrow date column | Yes: "Quantum-vulnerable" on a real CA certificate, no raw word on the pane; the dates fit | Yes |
| R2D-2 Corners of the card | Yes | Yes, pixel by pixel in six palettes |

### 3b. Frames

48 frames were drawn through the harness from the last lab runs of both accounts: six places (run options open, Hierarchy, Watch-list,
details pane, Quantum inventory, Timeline), in light, dark and the four contrast themes, at the minimum size and at 150 %. 14 of them were
opened, plus three of the screen pictures of section 2. Nothing is cut, covered or squeezed that should not be. The "New here?" notice lies over
part of the page in them; it is the one-time offer of the tour and leaves after 15 seconds.

### 3c. The ring in all four contrast themes

Colours as the window draws them, ratio computed with a formula of this check's own:

| Theme | Ring on the highlight | Highlight on the background | The old ring, for comparison |
|---|---|---|---|
| Aquatic | 7.89:1 | 11.17:1 | 1.46:1 |
| Desert | 7.00:1 | 7.27:1 | 1.44:1 |
| Dusk | 7.33:1 | 6.80:1 | 1.91:1 |
| Night sky | 7.96:1 | 11.81:1 | 1.78:1 |

Night sky agrees with the screen pixels of section 2 in both builds (7.96:1 on `main`, 1.78:1 in the release), so the other three can be trusted.

### 3d. Area runs

`Rel2d.*`, `Fix3b.*`, `Gui9.*` and every file that uses the shared timing helper (31 files), once, machine quiet: **619 run, 618 passed,
1 failed, 13 min 28 s, leftover check clean.** The failure is a timing limit: filtering the large template matrix took 58.7 ms where 50 ms is the
limit (`tests/Gui1.PkiWindow.Tests.ps1`). It is not a slowdown: the same file alone, run in turn on the release's source and on `main`, passed
every time (release 30.2 and 28.9 ms, `main` 31.6 and 31.7 ms).
