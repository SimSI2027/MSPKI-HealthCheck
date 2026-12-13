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
