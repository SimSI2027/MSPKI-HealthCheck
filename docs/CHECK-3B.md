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

## 3. Window score

**Sample.** 119 different frames opened for items 3 and 4: GUI-8's final set, plus frames rendered here (high contrast for every page, the
removal confirmation, a lookalike certificate, the map before and after a theme switch). Every page of the list (eleven with Quantum
Readiness; the prompt says ten) was seen in light, dark and high contrast; every dialog once: run options, palette, tour, Explain,
toasts, CA certificate, rights, thresholds (refused), watched address, this computer's certificate, decommission readiness, fix script,
script chooser, removal confirmation. Each account and each scale was seen at least twice.

**Scores** (rubric: `docs/GUI-DESIGN.md` section 6; release bar 8 on every line and no defect a Fortune 500 customer would notice).
"Before" is VERIFY-2. GUI-8 gave no numbers; for four lines it claims that every lowering cause is closed.

| Line | Category | Before | Now | GUI-8's claim | Evidence (frame) and reason |
|---|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | | `user-light-min/10-summary`: score, headline, next action in that order |
| A2 | Alignment and spacing | 8 | 8 | | `user-dark-fhd/38b-quantum-hierarchies`: even gutters and card edges |
| A3 | Typography | 7 | **7** | | `user-light-fhd/45-pki-hierarchy`: CA names cut at 1920 x 1080 (C3B-04); `admin-light-s150/35c-timeline-row-open`: "Expires in 11" (C3B-08) |
| A4 | Colour and contrast | 7 | **7** | Closed, 4.5:1 tested | Light and dark are clean and V2-03 is closed, but the selected row cannot be read in Windows' own contrast themes: rendered with the Aquatic colours, `20-findings` (C3B-05) |
| A5 | Information density | 7 | **7** | | `user-light-min/35-timeline-crls`: one list row at the minimum height; `user-light-min/45-pki-hierarchy`: three CAs |
| A6 | Control consistency | 8 | 8 | | `admin-light-s125/38c-quantum-inventory`: the new page uses the same filters, pills and buttons |
| A7 | Iconography | 8 | 8 | | `admin-dark-fhd/30-map`: one family, clear badges |
| A8 | Empty, loading, error, partial | 8 | 8 | | `user-dark-min/60-no-ca`, `issued-denied-dark-min/47-pki-issued`: the state, the reason and the next step |
| A9 | Data readability | 6 | **6** | Closed | `user-light-min/30-map`: the top address and its label are cut by the filter bar (C3B-03); the Hierarchy list (C3B-04) |
| A10 | Polish | 6 | **6** | Closed | C3B-03, C3B-04, C3B-06 (`user-light-min/01-welcome-options`: the main button of the options is cut off) and C3B-08 |
| B1 | First-run clarity | 8 | 8 | | `user-light-min/00-welcome` |
| B2 | Findability | 8 | 8 | | `user-dark-min/26-palette`: 45 entries; every page named in the list |
| B3 | Task-completion speed | 8 | 8 | | `fix-light-min/fix-11-sheet-top`: cause, evidence and Copy on one screen |
| B4 | Error recovery | 8 | 8 | | `user-light-min/04-error`, `user-dark-min/49f-sheet-thresholds-refused` |
| B5 | Feedback and responsiveness | 7 | **7** | | `user-dark-min/03c-live-probing` is good; measured here: the first result of a window holds it once for about 1.9 s (later ones under 0.2 s after a 0.6 s start) |
| C1 | Engagement | 7 | 8 | | `user-light-fhd/38-quantum`: the stage track and the dated bars invite a look |
| C2 | Moments of insight | 8 | 8 | | `admin-dark-fhd/38a-quantum-timeline`: which CA certificate outlives 2030 and 2035 |
| C3 | Motion quality | 8 | 8 | | `user-dark-min/05-build-1250ms`: composed in the middle of the build |
| C4 | Would users show it to colleagues | 7 | **7** | Closed | The Quantum page: yes. The Hierarchy list, where the names of the user's own CAs are cut, needs an apology |

**Below the bar: A3, A4, A5, A9, A10, B5, C4.**

**The specific checks**

| Check | Result |
|---|---|
| V2-03, Administrator badge in high contrast | **Closed.** Readable with the system colours and with two other contrast colour sets |
| Minimum height 600, short layout under 740 px | Works on every page (no subtitle, one-line environment, Legend button). **One miss:** the run options (C3B-06) |
| Map nodes at 125 %, 150 % and minimum | **Not closed** on a real estate (C3B-03) |
| Minimap | Closed: covers no node at 125 % and 150 %, hidden at the minimum size and maximised at 150 % |
| "Lookalike leftover" label | Correct (results copy with one lookalike added): its own group "Lookalike of <CA>", "lookalike leftover, not a certificate of <CA>", never "generation" or "replaced". Small: the footer still counts it as one more generation and one more CA (C3B-10) |
| Rights texts against the report | Word for word the same: all 21 rows of "Which right unlocks which check" and every "local Administrators on <host>" phrase, both accounts, 0 differences |
| Map icons after a theme switch | Closed. Light to dark and dark to light, each equal to a fresh window pixel for pixel; six other pages also |
| CA names in the narrow Quantum inventory | Whole at the minimum size, in light, dark and high contrast |

**Findings of this item**

- **C3B-03 (window, Fix before release). V2-09 is not closed.** On the real estate the first address of the map and its label are cut
  by the filter bar, for both accounts, at the minimum size, 125 %, 150 %, maximised at 150 % and 1920 x 1080. Cause:
  `Get-MspkiGuiMapSnapY` (`src/Gui/GuiMap.ps1:1041`) looks for an offset that leaves 26 units free on both sides of an edge, but a dense
  address column has a pitch of about 46 units, so no such offset exists and the fallback leaves a cut node. The test uses a sparser
  sample and passes. Also at the minimum size: the label of the directory node is cut at the right edge, and "Fit" (25 %) cannot be read.
- **C3B-04 (window, Fix before release). CAs and templates > Hierarchy lost its CA names; new in GUI-8 (`db04b8d`).** The status badge
  now holds the whole right ("Healthy · 6 notes · needs local Administrators on <host>"). It takes the width of the CA column: names are
  cut even at 1920 x 1080 with empty space beside them, the Host column is clipped without an ellipsis, at 125 % two columns are gone,
  and at the minimum size the badge itself is cut. In the details pane, "Place in the hierarchy" shows the badges with no CA name at
  all. The right belongs in a second line or the tooltip; the badge should stay short.
- **C3B-05 (window, Fix before release; accessibility). The selected row cannot be read in Windows' contrast themes.** The row gets the
  system highlight colour but keeps the normal text colour. From the colours of the four contrast themes of this Windows: 1.91:1,
  1.78:1, 1.46:1 and 1.44:1 (needed 4.5:1); the highlight's own text colour gives 7.0:1 to 8.0:1. It applies to every list (Findings,
  Objects, Templates, Hierarchy, Learn). GUI-8's test passes because it runs with this computer's normal colours. Source:
  `src/Gui/GuiTheme.ps1:101` and the selected-row triggers of `src/Gui/Theme.xaml`.
- **C3B-06 (window, Fix before release). Run options at the new minimum height.** The open panel is higher than the window and does not
  scroll: "Run with these options" and "Close" are cut off. The panel is whole from 1280 x 672 up. New since the minimum height went to 600.
- **C3B-07 (window text, Fix before release). The page's key contradicts owner decision D63.** "Quantum-vulnerable" is explained as
  "RSA, ECDSA, EdDSA or DSA at a size that is acceptable today", and "Weak today" does not name DSA. The engine classes every DSA key as
  weak today, and finding PQ-03 says so. Source: `src/Knowledge/QuantumReadiness.psd1:37` and `:38`.
- **C3B-08 (window, Fix before release). Text cut without an ellipsis where the missing part changes the meaning.** Timeline, "Runs out
  first", at 150 %: "Expires in 54 d" and "Expires in 11" (months). Findings, card of a removal script, at 1920 x 1080: the warning that
  you must confirm in words ends in the middle of a word.
- **C3B-09 (mechanical, After release). The review set never showed the removal confirmation.** `tools/dev/Render-MspkiFixFrames.ps1`
  promises five frames of it, but its staged message no longer matches entry RP-04, so it skips them without a word. Rendered here with
  the right message: locked, wrong name, confirmed; the dialog is correct (Copy and Save stay off until the exact name is typed).
- **C3B-10 (window, After release). Small points.** The Timeline footer counts a lookalike as a generation and a CA. In high contrast
  the colour marks of the Timeline and map legends are all alike (the rows still say it in words). At the minimum height the Timeline
  shows one list row. On PKI services the same "could not check" finding about the CA database stands five times. In the narrow Quantum
  inventory the "Found at" column is gone, so the same certificate seen in two places looks like a double entry.
- **C3B-01 (documents) and C3B-02 (leftover check)** are in the findings table.