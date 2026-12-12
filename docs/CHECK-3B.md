# CHECK-3B: independent release check of main (window, Quantum Readiness page, catalog, release zip) (2026-12-11)

This is a findings report only. No product code, test, catalog text, entry state, window file, version or tag was changed, and nothing
was fixed. Every claim of GUI-8, NIGHT-3 and NIGHT-4 was treated as a claim to test. The builders' private ledgers and prompts were not
opened. Owner decisions given for this session are D83 to D87 in `CLAUDE.md`. Names are generic (`docs/NAMING.md`); the ledger with real
names is kept outside the repository.

Commit under test: **`1618893`**. Its product code is identical to `9120bb8` (GUI-8's last commit): only `CLAUDE.md` differs (the owner
decisions, the first commit of this session).

(The verdict and the tables are completed at the end of the session; the document grows item by item.)

## 1. State

| Check | Result |
|---|---|
| Local `main` equals `origin/main`, nothing uncommitted | Yes, at the start (`9120bb8`) and after the first commit (`1618893`) |
| History | The catalog-hardening merge `6de114e` is an ancestor; GUI-8's five commits `db04b8d`, `b73d092`, `cd7d9f4`, `1d54f9c`, `9120bb8` follow it |
| Highest decision number on any branch | D82 on all four branches, so this session uses D83 to D87 |
| Desktop | 3840 x 1080 |
| Memory Windows sees | 16,379 MB (17,174,319,104 bytes), 4 logical processors |
| Leftover check at the start | One entry: the owner's own web browser, whose tab title holds the product's name. Not a leftover; left alone (C3B-02) |

## 2. Frames genuine and current

- **Manifest** (`review-set.txt` of GUI-8's final set): 52 sets, 2,769 frames, none failed, rendered 22:35 to 23:12 local time from
  commit `1d54f9c`. The desktop is not recorded in the manifest (GUI-8's document says 3840 x 1080). The accounts are recorded by what the
  frames show: the normal-user set and the administrator set are NIGHT-4's two final runs (`IsAdmin` false and true in the files).
  Themes: light and dark, plus six high-contrast frames per full set. Scales: minimum (1080 x 600), 1920 x 1080, 125 %, 150 %, and
  maximised at 150 %. The fix-script frames are a staged live run with example names.
- **Changed since `1d54f9c`**: `docs/GUI-8.md`, `docs/PROGRESS.md`, `docs/ROADMAP.md` and `CLAUDE.md`. No product file, so the frames
  show the code under test.
- **Rendered again here**: not ten but two whole sets, 218 frames (the normal user in light at 1920 x 1080 and the administrator in dark
  at the minimum size, each with its high-contrast frames). **217 are identical pixel for pixel.** The last one (the palette with no
  match) differs in one column of 21 pixels: the blinking text cursor. No unexplained difference: the frames are genuine.
- GUI-8 rendered six screens in high contrast. For item 3 every page was rendered in high contrast here, from a private copy of the
  commit under test whose theme is forced, once with this computer's system colours and once with a black high-contrast colour set.
