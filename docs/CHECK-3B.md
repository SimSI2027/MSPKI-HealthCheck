# CHECK-3B: independent release check of main (window, Quantum Readiness page, catalog, release zip) (2026-12-11)

This is a findings report only. No product code, test, catalog text, entry state, window file, version or tag was changed, and nothing
was fixed. Every claim of GUI-8, NIGHT-3 and NIGHT-4 was treated as a claim to test. The builders' private ledgers and prompts were not
opened. Owner decisions given for this session are D83 to D87 in `CLAUDE.md`. Names are generic (`docs/NAMING.md`); the ledger with real
names is kept outside the repository.

Commit under test: **`1618893`**. Its product code is identical to `9120bb8` (GUI-8's last commit): only `CLAUDE.md` differs (the owner
decisions, the first commit of this session).

## Verdict

**Ready after the listed fixes.** No Release blocker was found. Ten findings are classed "Fix before release" (one more, C3B-18, only if
RP-37 becomes Offerable). Nine of them are wording, layout or colour; C3B-11 is a wrong statement by the engine.

One point needs an owner decision. The window rubric asks for 8 on every line, and seven lines are at 6 or 7. The listed fixes answer the
causes of five of them (A3, A4, A9, A10, C4). **A5 and B5 would stay at 7**: their causes (C3B-10, C3B-20) are classed "After release",
because they cost comfort and hide nothing. If the bar is applied to the letter, those two move up to "Fix before release".

## Findings

| No. | Kind | Class | Finding |
|---|---|---|---|
| C3B-01 | mechanical | Fix before release | Public pages are out of date: README, CHANGELOG, USER-GUIDE and the quantum how-to say the window has no Quantum Readiness page; README says ten pages, each one key away (there are eleven, one without a key); CHANGELOG lists exit codes 0/1/2 for 6 scripts (now 41 of 44) |
| C3B-02 | mechanical | After release | The leftover check reports the owner's own browser when a tab title holds the product's name (`tests/TestHelpers.ps1:532`) |
| C3B-03 | window | Fix before release | V2-09 is not closed: the first address of the map and its label are cut by the filter bar |
| C3B-04 | window | Fix before release | CAs and templates > Hierarchy: CA names cut or missing, pushed out by the long rights badge (new in GUI-8) |
| C3B-05 | window | Fix before release | Windows contrast themes: the selected row of every list cannot be read (1.4:1 to 1.9:1) |
| C3B-06 | window | Fix before release | Run options at the minimum height: "Run with these options" and "Close" are cut off |
| C3B-07 | window | Fix before release | The Quantum page's key and the title of PQ-03 contradict D63 on DSA |
| C3B-08 | window | Fix before release | Text cut without an ellipsis where the missing part changes the meaning ("Expires in 11") |
| C3B-09 | mechanical | After release | The fix-frame renderer skips the removal confirmation without saying so |
| C3B-10 | window | After release | Small points, among them one list row on the Timeline at the minimum height (the cause of A5) |
| C3B-11 | engine | Fix before release | Quantum criteria say "Not met" where the truth is "Could not check" |
| C3B-12 | engine | After release | A watch-list certificate alone can set stage 4, with stages 2 and 3 "Reached" beside criteria that say "Not met" |
| C3B-13 | engine | Fix before release | Internal words a customer cannot know ("owner decision D52", "hard rule 4", "ROADMAP") on the page and in the report; session names in the header of copied scripts |
| C3B-14 | window | After release | The four stage names are not explained on the page |
| C3B-15 | window | After release | The Quantum page has no Ctrl+digit; it is still reasonably reachable by keyboard |
| C3B-16 | engine | After release | A foreign certificate with only a CA's common name is called that CA's current certificate in one warning |
| C3B-17 | script | Fix before release (text); After release (script) | RP-16 does not notice a server without `/CertSrv`: add a sentence to "Where to run it" now, a real check later |
| C3B-18 | mechanical | Fix before release only if RP-37 becomes Offerable | RP-37's proof record names an older cycle than its text |
| C3B-19 | mechanical | After release | Shipped texts name documents that are not in the zip |
| C3B-20 | window | After release | The first result of a window holds it for about 1.9 s (the cause of B5) |

Sources and details are in the sections below.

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
  weak today, and the sentence of finding PQ-03 says so, but PQ-03's title leaves DSA out as well. Source:
  `src/Knowledge/QuantumReadiness.psd1:37`, `:38` and `:62`.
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
- **C3B-20 (window, After release). The first result of a window holds it once for about 1.9 s** (measured here; later results under 0.2 s
  after a 0.6 s start). This is the only cause of B5's 7.
- **C3B-01 (mechanical, Fix before release). Public pages are out of date.** "No Quantum Readiness page yet": `README.md:64`,
  `docs/CHANGELOG.md:37`, `docs/USER-GUIDE.md:259`, `docs/HOWTO/quantum-readiness.md:10`. "Ten pages, each one key away": `README.md:127`.
  Already done but still listed as open: `docs/CHANGELOG.md:64` and the Status part of README. Exit codes: `docs/CHANGELOG.md:60`.
- **C3B-02 (mechanical, After release). The leftover check** matches window titles, so a browser tab that shows the project page counts as a
  leftover (`tests/TestHelpers.ps1:532`). It was left alone.

## 4. Quantum Readiness page

32 of the 266 frames were opened: both accounts, light, dark and high contrast, minimum size, 1920 x 1080, 125 %, 150 % and maximised at
150 %. The stage logic was then run with controlled input (the product's own function, synthetic example data), and the page was
compared with the report and the exports of one live run for each account.

| Question | Verdict |
|---|---|
| a. Honesty | **Not yet.** Partial evidence, score, exit code and "no scripts" are right; three criteria say "Not met" where nothing could be checked (C3B-11) |
| b. Beginner clarity | **Mostly.** What to do next is clear; what a stage means is shown only for the current and the next one (C3B-14) |
| c. No colour-only meaning | **Yes** |
| d. Agreement with the report and the exports | **Yes**, both accounts |

### a. Honesty

Right, and checked:

- Partial evidence shows three times: "(partial)" in the heading, the pill "Partial evidence", and the box that names the exact right and
  every host it applies to (5 hosts for the normal user, 1 for the administrator).
- No effect on the score or the exit code: with the section's 10 findings taken out of each live run, the score (89 and 86) and the exit
  code (3) stay the same.
- No fix scripts: none of the 10 findings offers one for either account, and no script text is in the section, the page model or a frame.

Not right:

- **C3B-11 (engine, Fix before release). "Not met" where the truth is "Could not check".** `src/Analyzers/QuantumReadiness.ps1:553-570`.
  1. Every normal user whose CA hosts could not be read: "CA certificates and CRLs of a capable CA are published over HTTP" says "Not
     met", although the CRLs are on HTTP and the product only does not know whether the CA is capable. This is the ordinary first run
     (seen in `sample-light-fhd/38-quantum`, and reproduced).
  2. One CA host read and too old, another one refused: "At least one CA platform can issue ML-DSA" says "Not met"; the host that was not
     read could be the capable one.
  3. The product on a Windows that cannot verify ML-DSA: a working post-quantum pilot shows "chain not confirmed", "Not met" and stage 2,
     and the page says neither "partial" nor that this Windows is the reason. The run's own chain finding does say it ("Not checked: this
     Windows can't verify ..."). D49 asks for exactly that wording. In the same case two more lines say "Not met" (CRLs fetched over HTTP,
     template published) beside evidence that says the CRLs were fetched and names the template.
- **C3B-12 (engine, After release). Stage 4 without stages 1 to 3.** Any post-quantum certificate that a watch-list address presents sets
  "Stage 4 of 4: Transition", even one from another organisation's PKI, and stages 2 and 3 are then marked "Reached" while their criteria
  say "Not met" (the report shows both on the same line). The watch-list takes any address. Rare today.
- **C3B-13 (engine text, Fix before release). Internal words on the page and in the report:** "(owner decision D52)" eight times in an
  administrator run, "(hard rule 4)", "(ROADMAP, PQC-1 coverage gap)", "candidate health check on the ROADMAP". A customer cannot
  know what they mean. Source: `src/Analyzers/QuantumReadiness.ps1:80`, `:340`, `:447`, `:506`, `:512`.

### b. Beginner clarity

Good: one plain next step, the criteria of the current and the next stage with their evidence, seven learning cards with sources, and the
NIST dates on the timeline. The gap:

- **C3B-14 (window, After release). The stage names are not explained.** "Know", "Prepare", "Pilot" and "Transition" have no sentence and
  no tooltip; the user guide has a table for them, the page does not link to it. Small wording as well: "1 quantum-vulnerable CA
  certificate ... stay valid", "1 item are weak today"; "9 of 12 places were read; 1 place was not read" does not say what the other two are.

### c. No colour-only meaning

Every stage, criterion, class and date has words and an icon ("Reached", "You are here", "Not met", "Valid after 2035"). In high contrast
the two NIST years differ by a dashed and a solid line and both carry their year. No frame was found where only colour carries a meaning.

### d. Agreement

One live run for each account on `1618893` (2026-12-11, exit code 3 for both):

| | Normal user | Administrator |
|---|---|---|
| Stage, partial | 3, Pilot, partial | 3, Pilot, partial |
| Stage, next step, 8 criteria: page against report | all equal | all equal |
| CA certificates (all / quantum-vulnerable / after 2030 / after 2035 / post-quantum): page and CSV | 7 / 5 / 4 / 3 / 2 | 7 / 5 / 4 / 3 / 2 |
| Inventory rows: page, CSV, JSON | 59, 59, 59, the same rows | 61, 61, 61, the same rows |
| Hierarchy facts (2 classical, 1 post-quantum): page, report, JSON | equal | equal |
| Findings of the section and cards on the page | 10 and 10 | 10 and 10 |

### The missing Ctrl+digit shortcut

- **C3B-15 (window, After release).** All ten digits are taken, so the eleventh page has none. A keyboard-only user still reaches it: the
  navigation list takes the arrow keys, Ctrl+K and "quantum" opens it in one step, and the Overview has a link in the tab order. That is
  reasonable; only the documents must stop saying that every page is one key away (C3B-01).

## 5. Fix catalog

### a. All 44 entries, read only

| Check | Result |
|---|---|
| States | 27 Offerable, 16 Under revision, 1 Withdrawn (RP-33), as expected |
| Off the exit-code convention | RP-16, RP-33, RP-34 (they end with `throw`). **RP-16 and RP-34 are Offerable**, RP-33 is Withdrawn. The other 41 follow it |
| Offerable without a live proof record | None. Each of the 27 has a complete record (injected, detected, fixed, undone, verified) and an entry in the public session documents |
| Script text changed after its proof | None of the 27: for each one the git history puts the last change of the script text in the session that proved it |
| RP-34 on the wrong server | Refuses safely: it looks for real CES or CEP applications and stops when there are none |

### b. RP-16 on a server without Web Enrollment

Only the script's own first test was run on `web01`, which has no `/CertSrv`; the script itself was not run.

- The test (`appcmd list config "Default Web Site/CertSrv" /section:access /text:sslFlags`) ends with exit code 0 and an empty value, which
  the script reads as "None". Its refusal "does not exist on this server" therefore never appears.
- The next two tests pass as well on a server like this one: the site has an HTTPS binding, and any HTTPS answer counts, a 404 included
  (this server answers 404).
- The script would then back up the configuration and **change something**: it writes "Require SSL" and Extended Protection for a folder that
  is not there.
- Its own check at the end would most likely pass: IIS answers 403 under "Require SSL" before it looks for the content (measured read-only on
  the Web Enrollment host: a page that does not exist answers 403 there, and 404 elsewhere on the same site).

**In plain words: on the wrong server RP-16 changes IIS.** That follows from its text and the measured first test. **It would then most likely
report "fixed" with exit code 0**, while the real Web Enrollment server is still open to the relay attack. This second part is a
conclusion, not something seen: it was measured on a folder that exists, not on one that does not. If the check failed instead, the script
would end with "not fixed" and exit code 1, although 2 is right after a change; so the exit code is wrong either way. A run on a
throw-away IIS server without `/CertSrv` would settle it. The harm is small (the setting touches nothing that exists, the undo line puts the
values back, the next health check still shows the warning), and the offer names the right host. A server without HTTPS is refused safely.

**Recommendation: RP-16 stays Offerable for test release 2, with one sentence added outside the script text** (C3B-17). Its proven text stays,
as D87 says. RP-34 needs nothing for this release.

### c. RP-37 (Enrollment Services object of a retired CA)

| Evidence | Result |
|---|---|
| The old faults (wrong proof of retirement, removed too early, undo incomplete, names not escaped) | Each is answered in the text: proof from the host's own DNS servers and the directory, refused while AIA, CDP, KRA or NTAuth entries remain, every value and the access list kept for the undo, names escaped |
| Same building blocks as RP-38, RP-39, RP-40 (Offerable, live-proven) | The six shared blocks (endings, proof of retirement, two name escapes, undo record, undo line) are identical, character for character |
| Can the deletion lose more than the undo gives back? | No. The directory schema allows no child objects under this class, and there are none |
| Live cycle of exactly this text | Passed in NIGHT-3 (refusals, offer, fix, undo hash-equal, fix again); the text has not changed since |
| Not proven live | The refusal while the CA's certificate is still in NTAuth (read in the code only) |

**Recommendation: Offerable**, once its proof record in the catalog names the cycle that proved this text (C3B-18). Know before deciding: a
real retired Enterprise CA almost always still has its certificate in NTAuth. RP-37 then refuses and asks for that entry to be removed
first, and the script that does it for a retired CA (RP-41) is Under revision. So RP-37 is safe, but of limited use until RP-41 is decided.

### d. Live sample

Eligible: RP-07, 08, 09, 20, 21, 22, 26, 36. The order by SHA-256 of "`16188934953347c35acc24f4e5b41f2966a50771:<entry>`" was written to the
private ledger before any change: **RP-22, RP-36, RP-20, RP-07, RP-08, RP-21, RP-09, RP-26.** RP-36 and RP-07 were skipped because they
change a CA-wide policy flag (not allowed in this session), and RP-08 because it changes a CA-wide interface flag (read the stricter way).

| | RP-22, delta CRL refused | RP-20, CRL file missing | RP-21, wrong content type |
|---|---|---|---|
| Host | `web01` | `sub-ca02` (file on `web01`) | `web01` |
| Fault | double escaping off for `/pki` | base CRL file moved out of `/pki` | `.crl` served as `text/plain` |
| Normal user | Fail `HTTP_404`, Confirmed, right cause | Fail `HTTP_404`, Confirmed, right cause | Warning `CONTENT_WRONG_TYPE`, Confirmed, right cause |
| Administrator, live run in the window | the same | the same | the same |
| Script offered, copied with the window's button | yes; holds the catalog text unchanged | yes | yes |
| Run as | local administrator | CA administrator on the CA host | local administrator |
| Result | "fixed", exit 0 | "fixed", exit 0 | "fixed", exit 0 |
| Second run | "nothing to do", exit 0 | "nothing to do", exit 0 | "nothing to do", exit 0 |
| Restore-check | IIS configuration file hash-equal | the address serves the CA's own new CRL (hash-equal), same permissions, publication list equal | IIS configuration file hash-equal |
| Run afterwards against the baseline | equal | equal, except the CRL number (20, now 22) | equal |
| Commit | `1618893` | `1618893` | `1618893` |

All three passed. In the whole session: one CRL publication (`sub-ca02`), no restart of any CA, no change on any other host. The backup
folders were for Administrators and SYSTEM only; they were copied privately by hash and removed. "Equal" leaves out values that move
with time and the note that the OCSP responder answered from its cache.

### Findings

- **C3B-17 (catalog text, Fix before release; the script itself After release). RP-16 does not notice a server without `/CertSrv`**, changes it
  and most likely reports "fixed" (part b). Now: one sentence in "Where to run it", for example "First check that this server has the CertSrv application:
  the script does not notice when it is missing." It is outside the script text, so no new live cycle is needed. Later: a real check, with
  the conversion (ROADMAP N4-1).
- **C3B-18 (mechanical, Fix before release if RP-37 becomes Offerable, otherwise After release). RP-37's proof record is out of date.** The
  catalog still says "proven on 2026-12-06 (FIX-8)", but the text was rebuilt and proven on 2026-12-10 (NIGHT-3). The header of a copied
  script shows that line to the user. That header also shows the session name ("NIGHT-3") for every entry, which belongs to C3B-13.

## 6. C3-01 recheck: a lookalike in NTAuth

**C3-01 is fixed.** The lab has no lookalike now: FIX-15 removed its test certificate, all 5 certificates in NTAuth belong to an Enterprise CA
by thumbprint, and adding one was not authorised. So the recheck put it into the run instead of into the directory: an export of `1618893`
with one added line, which hands two extra certificates to the product's own NTAuth reader. The certificates were made in memory, newer than
the real ones, with no key kept. All the rest was the real engine against the real lab. Two runs for each account: the first pair ended with
exit code 4, because the test keys had 1024 bits by my mistake and the product rightly failed them; the pair below has 2048 bits. The results
about the lookalike and OCSP were the same in both pairs.

| | Normal user | Administrator |
|---|---|---|
| Exit code | 3 | 3 |
| Certificate with the exact subject of `Example-Sub-CA2` | Warning "a lookalike leftover, not a generation of that CA" | the same |
| `Example-Sub-CA2`'s own certificate | still its current certificate | the same |
| OCSP for the 3 CAs that use it | 3 Pass, Confirmed | 3 Pass, Confirmed |
| Script offered for the leftover | RP-04 only | RP-04 only |

In the plain live runs of item 4 (no extra certificate) OCSP is healthy for both accounts too, and no certificate is called a lookalike.

- **C3B-16 (engine, After release). A certificate with only a CA's common name is still taken for that CA in one place.** The second extra
  certificate was called `CN=Example-Sub-CA3`, without the rest of the real CA's subject (an earlier installation with another suffix looks
  like this). The product said, Confirmed: "The current certificate of Example-Sub-CA3 ... is in NTAuth but not in the AIA container". That
  is wrong, because the real CA's certificate is in both, and the advice could lead to publishing the leftover in AIA. No script is offered,
  and OCSP is not affected. Source: `src/Analyzers/HierarchyHealth.ps1:378` takes the name from the subject instead of the CA identity (D59).

## 7. Release zip

Built from `1618893` with the release script (`tools/dev/New-MspkiRelease.ps1`) into `out\`, under a name used for this check only. No
version, tag or release was made. 163 files, 1.4 MB (5.4 MB unpacked); `SHA256SUMS` matches.

| Content | Files |
|---|---|
| Top folder: `Invoke-MspkiHealthCheck.ps1`, `Start-MspkiHealthCheckGui.ps1`, `README.md`, `LICENSE` | 4 |
| `docs/`: AUDIT-4, AUDIT-4-VERIFY, CHANGELOG, CHECK-3A, FIX-15, PROGRESS, REQUIREMENTS, ROADMAP, TEST-ROUND-1, TESTING, USER-GUIDE, HOWTO/quantum-readiness, HOWTO/watch-list | 13 |
| `src/`: Analyzers 20, Discovery 20, Gui 31, Knowledge 18, Model 37, Probes 6, Reporters 9 | 141 |
| `src/`: the module's two files, `Start-MspkiHealthCheck.ps1`, `BuildInfo.psd1` (version and commit, written by the script) | 4 |
| `tests/fixtures/demo-results.json` (example data) | 1 |

| Check (done again here, apart from the script's own) | Result |
|---|---|
| Every relative link of every shipped page (22) | One missing target: `README.md` shows `site/assets/media/discovery.gif`. Known; D86 covers it. No other gap |
| Private file, ledger, frame or test result | None |
| Name guard's rule over the content and path of all 163 files (73 names), and 8 words of my own | No hit |
| Commit guard: the real script over all 163 paths, then its character rule over the text of every file | No path refused. One zero-width space inside `src/Gui/GuiModel.ps1:1021`, put there on purpose (a line-break pattern) |
| Private keys, forbidden code patterns, host names, addresses | Clean (the script's own check, run again on the finished zip) |
| Does it work? Administrator run from the unpacked zip | Exit code 3, 281 findings, no difference from the repository's run |

- **C3B-19 (mechanical, After release). Shipped texts name documents that are not in the zip.** They are names in code font, not links, so
  the link check does not see them. Pages: `README.md` (2), `docs/TESTING.md` (1), `docs/CHANGELOG.md` (1), the two how-to pages (5). Fix
  scripts: 19 comments such as "docs/FIX-MODE.md 12.6", which the user sees in the copied script. All of them are on the project page.
  `docs/PROGRESS.md`, the developers' diary, ships because README links it, and it names the folder of the private files.

## 8. Full suite

One full suite through the harness, on `349fbde` (the code of `1618893`; only this document was added), desktop 3840 x 1080:

| Run | Passed | Failed | Skipped | Time | End |
|---|---|---|---|---|---|
| 4,775 | 4,771 | **0** | 4 | 31 min 13 s | Leftover check clean |

No test was run again, because none failed. The 4 skipped tests skip themselves by design: one in `Finish1.FixStates` (RP-45 is about no
finding), two in `Fix11.SettleWait` (RP-15 has the same tests in another file), and one in `Hygiene` (it needs a private list of names that
was not set for this run).

## 9. Final runs and leftover check

| | NIGHT-4 | Now |
|---|---|---|
| Normal user | exit 3, 274 findings | exit 3, 274 findings (Fail 0, Warning 8) |
| Administrator | exit 3, 281 findings | exit 3, 281 findings (Fail 0, Warning 10) |

Leaving out values that move with time (days, percentages, clock times, delta CRL numbers), the same five findings differ for both accounts:

- **Legacy root CA, base CRL (three findings).** Two warnings "expiring" are now Pass, and one line shows a new CRL number. The CA
  published this CRL itself: in NIGHT-4's run it announced its next publication for 2026-12-12 03:23:40 UTC, and the new CRL fits that
  time to two seconds. Nothing was done on this host.
- **`sub-ca02`, base CRL (two findings).** CRL number 22 instead of 20, from the one publication of the live sample (RP-20).

No difference comes from the product. The leftover check is clean at the end.
