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
