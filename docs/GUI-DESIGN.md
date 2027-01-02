# GUI design

The window (`Start-MspkiHealthCheckGui.ps1`, `src/Gui/`) is pure XAML on Windows PowerShell 5.1 / .NET Framework 4.x, in-box WPF
only. Styles live in `src/Gui/Theme.xaml`; `src/Gui/MainWindow.xaml` only uses them. No environment data appears here.

The design is judged with an adversarial loop: a **generator** builds the window, a **discriminator** judges only the rendered
PNGs (never the code) against the reference standard below, using the fixed rubric. Rounds are logged at the end of this file.

## 1. Reference standard ("real" enterprise admin software)

Qualities shared by Windows 11 Fluent design, Windows Admin Center and Microsoft's web admin portals. Qualities only: no logo,
brand asset or product name is copied.

**Layout**
- A fixed frame: a slim title bar, a left navigation pane with icon + label items, a command bar of verbs above the content, a
  thin status bar. The frame never moves; only the content area scrolls.
- One primary action per screen (filled accent button); every other command is a quiet secondary or subtle button.
- Content is built from cards on a light neutral canvas: white surfaces, 1 px hairline strokes, no heavy shadows.
- Master/detail: a list or tree on the left, a details pane on the right with a resizable divider.
- Every page starts with a page title and one line that says what the page is for.
- Layout adapts to width without overlap, clipping or horizontal page scroll; wide screens get more data, not bigger gaps.

**Spacing**
- A 4 px base grid (4, 8, 12, 16, 20, 24, 32). Page gutters 24, card padding 16–20, gaps between cards 16.
- Controls share one height (32 px); grid rows 32–36 px; nav items 36–40 px. Labels align to a common left edge.

**Typography**
- Segoe UI throughout; a small type ramp used consistently: caption 12, body 13–14, body strong (semibold), subtitle 16–20,
  title 20–28, display numbers 28+. Sentence case for labels and headings (no shouting caps).
  *As built (GUI-2 C1):* the ramp is exactly 11 (counts, key hints and the second line in tight places), 12 (caption), 13 (body),
  14 (strong body, labels), 16 (subtitle, card titles), 18 and 20 (section and pane titles), 24 (page title), 28 (display) and 40 (the
  score). One weight for emphasis: SemiBold. `tests/Gui2.Polish.Tests.ps1` reads the markup and fails on any other text size or on bold
  text (icons are sized to the text beside them and are not counted).
- Monospace only for machine data (evidence, logs, identifiers). Long text truncates with an ellipsis and a tooltip.

**Colour**
- Neutral greys carry the structure (canvas ~#F5F5F5, surfaces #FFFFFF, strokes ~#E0E0E0, text ~#242424, secondary ~#616161).
- One accent (a Microsoft-style blue) for the primary button, selection, focus and links.
- Status colours are soft tints with dark foregrounds (success green, warning amber, danger red, info blue, a purple for
  "needs elevation"), always paired with an icon and a word. WCAG AA: 4.5:1 for text, 3:1 for icons and control boundaries.

**Density and data**
- Admin tools are dense but calm: many rows on screen, light header rows, hairline row separators, clear selection.
- Status is a compact tinted badge (icon + word), not a big coloured block.
- Grids sort, filter and group; counts are always visible ("Showing 12 of 47").

**Controls and states**
- One family of controls: same corner radius (4 px for controls, 8 px for cards), same border, same hover/pressed/disabled
  behaviour, a visible keyboard focus ring on everything focusable.
- Icons from one monoline icon font, one size per context (16 in nav and command bars, 12–14 inline).
- Every view has designed empty, loading, error and partial states: an icon, a sentence that says what happened and what to do,
  and the action to do it. Never a blank area, never a raw exception.
- Busy work never freezes the window; progress is shown in place (progress bar, current step, elapsed time).

## 2. Scoring rubric (fixed; do not change after round 0)

Each category is scored 1–10 by the discriminator from the PNGs only.

| # | Category | 10 means | 5 means |
|---|---|---|---|
| 1 | Visual hierarchy | The eye lands on health first, then KPIs, then detail; one primary action per screen | Several elements compete; primary action unclear |
| 2 | Alignment and spacing grid | Every edge sits on the 4 px grid; equal gutters; columns line up across cards | Uneven gaps, ragged edges, odd one-offs |
| 3 | Typography | One ramp, sentence case, clear weights, no truncation of key text | Mixed sizes/weights, caps labels, cramped text |
| 4 | Colour and contrast (WCAG AA) | Neutral frame, one accent, soft status tints, all text ≥ 4.5:1 | Loud blocks, low-contrast greys, colour as the only signal |
| 5 | Information density (admin tool) | Lots of data visible without crowding; no wasted bands | Sparse or crammed |
| 6 | Control consistency | Same heights, radii, borders and states everywhere | Mixed control styles, default OS controls leaking through |
| 7 | Iconography | One icon family, consistent sizes and alignment, meaningful glyphs | Mixed sizes, misaligned or missing glyphs (boxes) |
| 8 | Empty, loading, error and partial states | Every state designed, with guidance and an action | Blank areas or bare text |
| 9 | Data readability (grid, tree, details) | Scannable columns, clear selection, readable details | Dense walls of text, unclear selection |
| 10 | Polish | No clipping, blur, overlap, overflow or misalignment at any size | Visible glitches |

**PASS** = every category scores 8 or more **and** there are zero defects a Fortune 500 customer would notice.

Checked at three sizes (minimum size, 1920 x 1080, maximised) and in every state: welcome, running, finished, cancelled/partial,
error (run ended without results), no CAs found, plus every tab and the details panes.

## 3. Design specification (the generator's target)

**Frame.** Custom title bar (in-box `WindowChrome`, no compiled code): app mark, name, version, a "Read-only" badge, the user
badge and caption buttons (minimise, maximise/restore, close; close turns red on hover). Under it, left: navigation pane
(Overview, Findings, CAs and templates, Discovery map, Timeline, Objects, PKI services, History, Run log with Ctrl+1..9 in that order, and Learn with F1: section 11.2) and the environment the run sees (forest, domain, domain
controller, run as). Right: command bar (Run = the only primary button, Cancel, Open results, Open report, Open folder), the
run-options strip (collapsed summary; expands to the form), a 3 px progress bar while running, then the page.

**Palette (light).**
| Role | Colour | Role | Colour |
|---|---|---|---|
| Title bar | `#1C1F26` | Title bar secondary text | `#AEB6C2` |
| Accent / hover / pressed | `#0F6CBD` / `#115EA3` / `#0C3B5E` | Accent tint / tint stroke | `#EBF3FC` / `#B4D6FA` |
| Canvas | `#F5F5F5` | Surface (cards, grid, panes) | `#FFFFFF` |
| Nav pane | `#FAFAFA` | Subtle hover / pressed | `#F0F0F0` / `#E6E6E6` |
| Stroke (cards, dividers) | `#E0E0E0` | Control stroke / strong | `#D1D1D1` / `#8A8A8A` |
| Text / secondary | `#242424` / `#616161` | Disabled text | `#A6A6A6` |
| Success fg / tint / stroke | `#0E700E` / `#F1FAF1` / `#9FD89F` | Warning fg / tint / stroke | `#7A4F00` / `#FFF8E6` / `#F2CF7A` |
| Danger fg / tint / stroke | `#B10E1C` / `#FDF3F4` / `#EEACB2` | Info fg / tint / stroke | `#0F548C` / `#EBF3FC` / `#B4D6FA` |
| Elevation (admin) fg / tint / stroke | `#5C2E91` / `#F7F4FB` / `#C6B1DE` | Neutral fg / tint / stroke | `#424242` / `#F5F5F5` / `#D1D1D1` |
| Data: good / warning / danger | `#107C10` / `#C27C0E` / `#D13438` | Data: admin / neutral / info | `#8764B8` / `#8A8A8A` / `#0F6CBD` |

Data colours fill the score ring and the area bars only (at least 3:1 on white); text and icons keep the foreground colours.

Tones: Good = Pass / succeeded, Warn = Warning / unsupported, Bad = Fail / Critical / failed, Info = Information,
Admin = Error / permission denied / administrator, Neutral = skipped / not applicable / not tested.

**Type.** Segoe UI. Caption 12, body 13, body strong 13 semibold, card title 14 semibold, page title 20 semibold, KPI 28
semibold. Sentence-case section labels (12 semibold, secondary colour). Consolas 12 for evidence, logs and identifiers.

**Shape and spacing.** 4 px grid; page gutter 24; card padding 16–20; card radius 8; control radius 4; badges radius 4; filter
chips fully rounded. Controls 32 px; grid rows 36 px; nav items 36 px; title bar 40 px; command bar 48 px; status bar 28 px.

**Icons.** `Segoe Fluent Icons` with `Segoe MDL2 Assets` as the fallback (one `FontFamily` value; WPF falls back per glyph).
16 px in nav and command bar, 12–14 px inline. Glyph code points for data live in `GuiModel.ps1` / `GuiView.ps1`.

**Accessibility.** Icon + text on every status, never colour alone. Full keyboard path: Tab order through the frame, arrow keys in
nav, grid and tree; F5 run, Esc cancel / clear filter, Ctrl+F search, Ctrl+O open, Ctrl+K command palette, Ctrl+1..9 pages in navigation order (top row or number pad), F1 Learn, F6 to the details pane, Alt+Left back. Visible focus ring on every
focusable control. Layout rounding on, so lines stay crisp from 100 % to 200 % DPI.

## 4. Feature inventory (every one must survive a redesign)

Mission control on the Overview (GX0): health score ring with band, "Partial score" and "How is this scored?"; area bars that open the
Findings page filtered to the area; "What to do next" (top 3 ranked actions with their most probable cause and an Observed mark, "All
actions"); the discovery map that builds itself (Replay discovery; each node opens its object; legend; reduced motion respected).
Run (F5) / Cancel (Esc) with a background runspace; open an earlier results.json (Ctrl+O); open report and output folder;
run options (timeout, skip network, system proxy, NDES admin probe opt-in) with a one-line summary; header facts and the
Administrator / standard-user badge; welcome state; health banner with exit code, state and start time; partial/loaded note;
KPI tiles; status and severity tiles that filter the Findings page; CA cards; top issues that open a finding; discovery
coverage (problems listed, successes collapsed) and run limits; Findings grid with free-text search, status chips, severity /
category / confidence filters, group by category, clear filters, sort, multi-select copy (Ctrl+C and context menu), export of the
filtered view, empty-grid text, split details pane with copy; Discovery map tree with expand/collapse all, item count, details
pane, drill into a finding and back; Run log with filter, level filter, auto-scroll, copy shown lines, count and empty text;
status bar with state icon, current stage, current target, elapsed time, finding count and output folder; Objects page (Ctrl+6:
every object of the graph grouped by type, search, type filter, "needs attention", count, empty text); object details pane (what it is
and why it matters, properties, host identity, where it exists, expected-but-missing places apart, related objects, findings,
breadcrumbs and Back) opened from the Findings pane, the Discovery map pane, the Objects list, KPI tiles and CA cards; PKI services page
(Ctrl+7: Web Enrollment, CES, CEP, NDES/SCEP, OCSP, Intune connector, each with its state, instances, findings and what this run
can see; "not found", "cannot be checked from here" and "not checked in this run" kept apart; opens details on the right); developer snapshots
(`-Snapshot`, writes only under `out\`).

## 5. Rounds

### Round 1 (generator: new design; discriminator: PNGs at 1080x700, 1920x1080, maximised)
Scores: hierarchy 7, alignment 7, typography 7, colour 8, density 6, controls 8, icons 8, states 6, data readability 6,
polish 6. **Not a pass.**
Top defects: KPI labels cut off at minimum size ("Certification aut..."); Findings filter header takes half the panel at
minimum size and the grid hides Message/Confidence behind a horizontal scroll; tree rows show an Information + Confirmed
badge on every row (noise) and the root's "worst below" text is clipped; Overview has no running state (only welcome text);
the error state repeats its message in a second notice; "Needs review: 0 item(s) need a review" contradicts itself;
"(s)" plurals and " | " separators read as debug text; coverage reasons wrap in a narrow column; top-issue badge column
leaves a gap; details-pane badges wrap under the Copy button; Environment shows dashes before a run.
Fixed in round 1: maximised padding measured at 8 px (overhang = (3856 - 3840) / 2).
Next (round 2): value-first KPI tiles; compact nav under 1280 px; grid columns Status, Target, Message first; self-labelled
filter combos on one wrap row; icon-only status in the tree; a running panel on Overview bound to the status bar; single error
notice; proper plurals and separators; pill + title on one line in top issues and coverage; icon-only Copy.

### Round 2
Generator: value-first KPI tiles; compact navigation (icons only, environment in a tooltip) under 1280 px; grid columns
Status, Target, Message first; self-labelled filter drop-downs ("Severity: All"); icon-only status in the tree with confidence
as quiet text and "worst below" as a small badge; running panel on the Overview bound to the status bar; one error notice;
proper plurals (`Format-MspkiGuiCount`) and middle-dot separators; badge + title on one line in top issues and coverage;
icon-only Copy; "Known after a run" instead of dashes; "Needs review" no longer says "0 items need a review".
Scores: 8/7/8/8/7/8/7/8/7/7. Top defects: status chips overflow the panel at minimum size; "Information" badge clipped in the
grid; status tiles 380 px wide with little in them at 1920; expand/collapse icons do not match; "CA  name" double space.

### Round 3
Generator: chips on their own wrapping row; wider Status column; status tiles in one row of eight from 1600 px; chevron icons
for expand/collapse; "Category · Target" titles.
Scores: 8/8/8/8/7/8/8/7/7/8. Top defects: partial run said "partial" three times (banner, note, meta); on an ultra-wide maximised
screen the details pane and search box stretch to 200-character lines; Findings shows only ~4 rows at minimum size.

### Round 4
Generator: partial note removed (the banner says it); details pane capped at 640 px and search box at 640 px; page subtitles
hidden in compact navigation. Also rendered at 200 % DPI (crisp, no blur).
Scores: 9/8/8/9/8/8/8/9/8/8. Remaining defect: long URL rows in the tree pushed their confidence text past the panel edge.

### Round 5 (final)
Generator: tree labels capped so the confidence text stays visible; the stopwatch in the status bar hides when no time is shown.
Discriminator (PNGs at 1080x700, 1920x1080, maximised on a 3840 px screen, 200 % DPI): **PASS** on the rubric.
Scores: hierarchy 9, alignment 8, typography 8, colour 9, density 8, controls 8, icons 8, states 9, data readability 8, polish 8.

What still separates it from a top-tier product (known, not fixable within the constraints or out of scope):
- Message boxes (export done, open errors) are the standard Windows dialog, not themed content dialogs.
- No Windows 11 snap-layout flyout on the maximise button and no Mica backdrop (both need P/Invoke, which is banned).
- Light theme only: no dark theme and no tailored high-contrast theme (system high contrast falls back to these colours).
- At the minimum size the Findings grid shows about five rows; Category, Severity and Confidence scroll horizontally.
- No column chooser or remembered layout (column widths, splitter position, last page) between sessions.
- No motion (page transitions, progress shimmer); the container icon in the tree is a generic library glyph.

### WP7 round 1 (2026-11-22, new views: Objects page, object details, PKI services; example fixture at 1080x700 and 1920x1080)
Scores: hierarchy 8, alignment 8, typography 8, colour 9, density 7, controls 8, icons 8, states 8, data readability 7, polish 7. **Not a pass.**
Defects: host details listed its DNS/TLS facts twice (Host identity and Properties); the "what this is" box took four lines of the details
pane at minimum size; breadcrumbs repeated the Back link and pushed the current object onto an orphan second line; a state line broke
inside "-SkipNetwork"; long ids wrapped and were clipped in Objects rows (fixed during WP5).
Generator: host identity facts shown once; the note is one compact line-wrapped paragraph ("What it is: ..."); breadcrumbs only from the
third object, listing the objects before the current one; state texts without switch names.

### WP7 round 2 (1080x700 and maximised on a 3856 px screen)
Defect found and fixed: on the ultra-wide screen the service card prose ran to 200+ character lines (capped at 880 px, as the details pane
and search box already are).
Scores: hierarchy 8, alignment 8, typography 8, colour 9, density 8, controls 8, icons 8, states 8, data readability 8, polish 8. **PASS.**
Known, accepted: on an ultra-wide screen the state badge of a service card sits far from its title (right-aligned in a wide card); the object
id is a second, long monospace line under the title; generator and discriminator were the same model in this loop.

## 6. Upgraded rubric (fixed from 2026-11-23; do not change after its round 0)

Replaces §2 for every round from the GUI program (GX work packages in `docs/ROADMAP.md`) on. The experience it judges is in
`docs/GUI-EXPERIENCE.md`. The discriminator judges only rendered PNGs (still frames, including frames captured mid-animation) and, for
the usability and delight categories, a written click path of the journeys J1-J6 replayed on those PNGs. It assumes the window is **not**
enterprise grade until the images prove otherwise, lists every defect by page and control, and scores 1-10 per category.

### A. Visual (the ten categories of §2, unchanged)
| # | Category | 10 means | 5 means |
|---|---|---|---|
| A1 | Visual hierarchy | The eye lands on health first, then KPIs, then detail; one primary action per screen | Several elements compete; primary action unclear |
| A2 | Alignment and spacing grid | Every edge sits on the 4 px grid; equal gutters; columns line up across cards | Uneven gaps, ragged edges, odd one-offs |
| A3 | Typography | One ramp, sentence case, clear weights, no truncation of key text | Mixed sizes/weights, caps labels, cramped text |
| A4 | Colour and contrast (WCAG AA) | Neutral frame, one accent, soft status tints, all text >= 4.5:1 | Loud blocks, low-contrast greys, colour as the only signal |
| A5 | Information density (admin tool) | Lots of data visible without crowding; no wasted bands | Sparse or crammed |
| A6 | Control consistency | Same heights, radii, borders and states everywhere | Mixed control styles, default OS controls leaking through |
| A7 | Iconography | One icon family, consistent sizes and alignment, meaningful glyphs | Mixed sizes, misaligned or missing glyphs (boxes) |
| A8 | Empty, loading, error and partial states | Every state designed, with guidance and an action | Blank areas or bare text |
| A9 | Data readability (grid, tree, map, details) | Scannable columns, clear selection, readable details and node labels | Dense walls of text, unclear selection, overlapping labels |
| A10 | Polish | No clipping, blur, overlap, overflow or misalignment at any size or animation frame | Visible glitches |

### B. Usability
| # | Category | 10 means | 5 means |
|---|---|---|---|
| B1 | First-run clarity | A first-time user knows what the tool does, that it changes nothing, and what to press, from the welcome screen alone; the finished screen explains its own score | The user must guess what Run does or what the numbers mean |
| B2 | Findability | Every journey's goal is visible or one obvious click away; the palette, nav labels and links name things the way users think of them | Key functions hidden in menus or only reachable from one place |
| B3 | Task-completion speed | Journeys J1-J6 meet their targets in `docs/GUI-EXPERIENCE.md` §3 (clicks and seconds) | Each journey needs detours, scrolling or the Findings grid |
| B4 | Error recovery | Every failure says what happened, what it means and what to do, with the action next to it; nothing is lost; Back always works | Raw errors, dead ends, lost context after an error |
| B5 | Feedback and responsiveness | Every action answers within 100 ms (visual change); long work shows live progress and what is being checked; the window never freezes | Silent clicks, frozen frames, progress that does not move |

### C. Delight
| # | Category | 10 means | 5 means |
|---|---|---|---|
| C1 | Engagement | The window invites exploring: the map, the walkthrough and the history reward curiosity; users want to open it again | Functional but inert |
| C2 | Moments of insight | At least one "now I see it" moment per journey (the chain shows which link breaks; the timeline shows the CRL will lapse on Friday) | Facts without meaning; users must connect the dots |
| C3 | Motion quality | Motion has meaning (something found, checked or done), is smooth and short, never delays input, and stops with reduced motion; mid-animation frames look composed | No motion, gratuitous motion, or janky frames |
| C4 | "Would users show it to colleagues" | A PKI admin would put it on a shared screen in a meeting without apology | It works, but nobody would show it off |

**PASS** = every category (A1-A10, B1-B5, C1-C4) scores **8 or more** **and** there are **zero defects a Fortune 500 customer would
notice**. Checked at minimum size, 1920 x 1080 and maximised, light and dark (once dark exists), in every state of §2 plus the live
discovery frames (start, mid-build, probing, finished, healthy celebration), with reduced motion on and off.

## 7. Rounds on the upgraded rubric

### GX0 round 1 (2026-11-23; prototype: mission-control Overview + discovery map; demo-world `mixed-sample` results; PNGs at 1080 x 700 and 1360 x 788, build frames at 300 / 1250 / 2100 ms)
Before the round, the generator fixed what its own first render showed: status foreground brown on the ring and bars (data colours added),
a red run-state icon beside the amber band (icon removed), causes wrapping to three lines, the map below the fold (note moved under the map).
Scores: A1 8, A2 8, A3 7, A4 8, A5 8, A6 8, A7 7, A8 7, A9 8, A10 7; B1-B5 8; C1 8, C2 8, C3 8, C4 8. **Not a pass.**
Defects: action titles cut at minimum size ("...ends at a root that is n..."); map status badges 14 px with a 7 px glyph (unreadable); no-CA
state showed "no score" on the ring but scored the areas, and the reason was only a tooltip; at 300 ms the area numbers stood next to empty
bars; links from shared hosts crossed three times.
Generator: titles wrap to two lines; badges 16 px with a 9 px bold glyph; without a CA no area is scored and the reason is shown under the
ring; each number fades in with its bar; addresses grouped by host inside each CA, hosts placed at the median of their addresses.

### GX0 round 2 (same sizes and frames)
Scores: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 8, A9 8, A10 8; B1 8, B2 8, B3 8, B4 8, B5 8; C1 8, C2 9, C3 8, C4 8. **PASS** (prototype scope:
the Overview and its states; the other pages were not changed).
Known, accepted for the prototype (each has a GX work package): one long link remains where a root's own CRL is served by a shared host;
"Top issues" lower on the page repeats part of "What to do next" (GX2); the map replays the finished graph instead of building during a
live run (GX1); no healthy celebration yet (GX9); a 1920 x 1080 frame could not be rendered because WPF clamps the window to this
session's 1386 x 788 screen; in the synthetic no-CA frame the map still shows the CAs of the unchanged graph (a real run without a CA has
none); generator and discriminator were the same model.

### GX2 round 1 (2026-11-23; Overview in production form; Alcyone `mixed-sample` results plus a real lab run kept under out\ only; PNGs at 1080 x 700 (minimum), 1360 x 860 and 1920 x 1080; live frames at 6 / 28 / 55 / 86 percent and one with motion on)
Scores: A1 9, A2 8, A3 8, A4 8, A5 8, A6 7, A7 8, A8 8, A9 8, A10 7; B1-B5 8; C1 8, C2 8, C3 7, C4 8. **Not a pass.**
Defects: (1) the first minimum-size frames were cut at the right edge (area bars missing): the snapshot laid the content out at the fixed size but left the
navigation at its wide mode, because the compact-navigation rule read the real window's width (a method defect, fixed: width-dependent rules read the fixed
width, and the fixed size is now the content's own size so later layout passes keep it); (2) "How is this scored?" opened a Windows message box (A6);
(3) the live motion had never been seen (C3); (4) at minimum size the cause line of an action was cut hard (kept: one line keeps the map near the first screen,
the full text is in the tooltip and the walkthrough).
Generator: the score explanation is a themed popup in the window; animations are asserted in tests (the first batch of nodes fades in, a node pulses exactly while
its probe runs and stops when it ends); a frame is captured 150 ms into the live motion.

### GX2 round 2 (same sizes and frames)
Scores: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 8, A9 8, A10 8; B1 8, B2 8, B3 8, B4 8, B5 8; C1 8, C2 8, C3 8, C4 8. **PASS** (scope: the Overview, in its running,
finished, partial and no-CA states).
Journeys: J1 starts on the Overview (Run, then the same hero turns into the live mission control: ring = progress, the map fills as the engine announces objects,
probes pulse, the controls stay in the hero); J2 is answered by the headline sentence at the top (no scrolling at 1360 x 860); the ring, the area bars and "All N actions"
lead to the Findings page or the full list.
Known, accepted (each has a work package): the popup is a separate window, so it is not in the PNGs (judged from its code and a test); the live colours say "answered" or
"did not answer", health is graded when the run ends (findings only exist then); a redraw of the live map repositions earlier nodes when a batch changes the columns (GX6
adds clustering and a stable layout); no healthy celebration yet (GX9); generator and discriminator are the same model.

### GX3 round 1 (2026-11-27; guided walkthrough in the details pane; Alcyone `mixed-sample` results plus a real lab run kept under out\ only; PNGs at 1360 x 860; frames 23 opened from the first Overview action, 24 the causes, 25 one check marked and its copy button answering)
Scores: A1 8, A2 7, A3 7, A4 8, A5 8, A6 8, A7 8, A8 7, A9 8, A10 8; B1 7, B2 8, B3 8, B4 8, B5 8; C1 7, C2 8, C3 8, C4 8. **Not a pass.**
Defects: (1) three nested cards (section, accent frame, cause) left a cause heading about 200 px wide, wrapped to seven lines (A2, A3); (2) the walkthrough sat
below the fold, under the finding's own "Suggested action" (B1, J3 needed scrolling); (3) the storage note ("checked marks last...") stood between the heading
and the causes (A8); (4) the snapshot of a marked check showed nothing new: the frame scrolled to the section heading, not to the check (a method defect).
Generator: one card per cause with a 3 px accent strip when this run observed something for it and the pills ("Most likely", "Observed in this run") on their own
row above the heading; no outer card; the walkthrough follows "What was found" directly and the suggestion moves below it; the storage note sits under the causes
and is shorter; a marked check turns muted at once (bound to its own box, not to the view model); frame 25 scrolls to the first check.

### GX3 round 2 (same frames at 1080 x 700 (minimum), 1360 x 860 and 1920 x 1080, world and lab)
Scores: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 8, A9 8, A10 8; B1-B5 8; C1 8, C2 8, C3 8, C4 8. **PASS** (scope: the walkthrough). One defect fixed in the
round: a tick box sat about 10 px below the first line of its check (now aligned). J3: the first Overview action opens the finding with the walkthrough in view (1
click), a check's copy button copies it (2 clicks); the button answers with a green check mark for 1.4 s, with no animation (reduced motion needs nothing).
Known, accepted: the details pane keeps its width (about 400 px at 1360 x 860), so long checks wrap; the tick boxes are keyboard-reachable but there is no shortcut yet
(GX4 command palette); generator and discriminator are the same model.

### GX4 round 1 (2026-11-27; command palette and toasts; Alcyone `mixed-sample` results; PNGs at 1080 x 700 (minimum) and 1360 x 860; frames 26 palette opened, 27 a search, 28 no match, 29 two toasts)
Scores: A1 8, A2 7, A3 7, A4 8, A5 8, A6 7, A7 8, A8 7, A9 8, A10 8; B1 8, B2 7, B3 8, B4 8, B5 8; C1 8, C2 8, C3 7, C4 8. **Not a pass.**
Defects: (1) an empty grey box stood where a result's status pill should be, and findings showed no pill (the visibility binding sat on the ContentPresenter whose own
data is the pill: A6); (2) a search for "crl" gave seven results with the same title ("CRL - CN=...": B2), and their detail wrapped to three lines (A3); (3) with
nothing typed, "How is this scored?" came first and "Run health check" sixth (Sort-Object in Windows PowerShell 5.1 is not stable: A8); (4) the toast frame was caught
mid-fade (a method defect).
Generator: the pill sits in a Border that carries the visibility; a finding's title is its message and the detail line is category, target and id, both trimmed to one
line; every entry has a sequence number, so commands keep the command-bar order and findings the worst first; the snapshot shows toasts at full opacity.

### GX4 round 2 (same frames and sizes)
Scores: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 8, A9 8, A10 8; B1-B5 8; C1 8, C2 8, C3 8, C4 8. **PASS** (scope: palette, toasts, keyboard paths). The backdrop dims
the window (measured: 250 -> 169 grey) so the card reads as the one thing in focus; toasts carry a tone strip, an icon and a word, never colour alone.
Journeys by keyboard only (tests/GuiKeyboard.Tests.ps1): J1 Ctrl+K "run" (or F5); J2 Ctrl+1; J3 Ctrl+K, part of the finding, Enter, then F6 to the walkthrough; J4 Ctrl+O or
Ctrl+K "open results" until history arrives (GX8); J5 and J6 arrive with GX9 and GX10. Palette opens in under 100 ms (measured in the test, five opens).
Known, accepted: a Windows message box remains for a failure before the window is on screen; the palette has no fuzzy matching (every typed word must appear);
generator and discriminator are the same model.

### GX5 round 1 (2026-11-27; themes; Alcyone `mixed-sample` results and a real lab run kept under out\ only; dark at 1080 x 700, 1360 x 860 and 1920 x 1080; light at 1360 x 860; a high-contrast mapping frame)
Scores (dark): A1 6, A2 8, A3 8, A4 6, A5 8, A6 5, A7 8, A8 7, A9 8, A10 7; B1-B5 7; C1 7, C2 7, C3 8, C4 7. **Not a pass.**
Defects: (1) black text on the dark surface in the details pane, the walkthrough, the welcome steps and the map labels (WPF's own styles for TabControl, TabItem,
ListBox, DataGrid and others set the system text colour, which overrides the inherited one; the light theme hid it because #000 and #242424 look alike: A4, A6);
(2) the caption buttons and the selected navigation item were invisible (white "on accent" text on the dark header; a fixed #EBEBEB selection: A6); (3) about twenty
fixed colours in the templates (focus ring, scroll bars, check boxes, badges, hover lines) stayed light (A1).
Generator: every control style that WPF gives a system colour now sets the theme text colour, and the root sets it too; two new keys (B.OnHeader for text on the dark
header, B.OnData for glyphs on data colours) and twelve more for the fixed colours, in both palettes; map and area labels take the theme colour by reference.

### GX5 round 2 (same frames)
Scores (dark): A1 8, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 8, A9 8, A10 8; B1-B5 8; C1 8, C2 8, C3 8, C4 8. Light unchanged (0.5 to 1 % of sampled pixels differ: the new
theme button and #242424 text where WPF drew #000). **PASS** (scope: theming). Contrast is measured, not judged: tests/GuiTheme.Tests.ps1 checks 43 pairs in each palette
(text 4.5:1, data colours, control borders and badge glyphs 3:1).
Known, accepted: the high-contrast frame shows this computer's normal SystemColors (a real high-contrast theme changes them; the mapping is tested key by key); the role
badge in the header keeps its fixed colours (the header is dark in every theme); the palette backdrop and shadows are fixed; generator and discriminator are the same model.

### GX6 round 1 (2026-11-27; full-page Discovery map and the owner's nine review items; Alcyone `mixed-sample` results; light at 1360 x 860; frames 12 Overview map, 30 map, 30a opened, 30b keyboard focus, 30c only problems, 30d search, 30e zoomed with minimap, 30f no match, 30g replay at 1400 ms)
Scores: A1 8, A2 8, A3 7, A4 8, A5 7, A6 6, A7 8, A8 7, A9 7, A10 7; B1 8, B2 8, B3 8, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not a pass.**
Defects: (1) the three filter boxes showed "@{Text=All statuses; Value=All}" (the FilterCombo template ignores DisplayMemberPath: A3, A6); (2) Replay and Export image stayed
disabled after the map was drawn (A6); (3) the details pane opened on the tree's forest item, unrelated to the map (A8); (4) with "Only problems", the directory node stood
alone without the addresses that lead to it (A9); (5) the map opened at 64 % because of generous column spacing (A5).
Generator: plain-text choices with the value looked up by position; the buttons follow the drawn map; the pane belongs to the view on show (a hint on the map, the tree's
item in Tree); the context of a shown problem is everything upstream of it (a host's addresses, an address's CA, the CA's issuers); link spacing 52 px and labels 200 px.

### GX6 round 2 (same frames, plus a generated 500-object estate (light, 1360 x 860), a 300-object estate (dark, 1920 x 1080), the world at minimum size (dark), at 150 % (dark) and 200 % (light), and a real lab run kept under out\ only)
First pass of the round: (1) on a dense fan the link markers stacked in one column in the middle of the links (A10); (2) the 500-object map opened at 25 % (unreadable, A9);
(3) the Overview card grew to about 1100 px for the large estate (A5); (4) at 150 % the "shown for context" line wrapped onto the next label (A10).
Generator: one marker per target and tone, 78 % along the link, beside the node it belongs to; a new run opens at 67 % or more, centred, with the minimap showing the whole
(Fit and Ctrl+0 still show everything); the Overview map is at most 560 px tall and fades into an "Open the whole map (N objects)" button; map labels never wrap.
Scores after the fixes: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 8, A9 8, A10 8; B1 8, B2 9, B3 8, B4 8, B5 9; C1 9, C2 9, C3 8, C4 8. **PASS** (scope: the Discovery map page,
the Overview map card, the status bar and banner of an earlier run).
Owner review: (1) Zenith Issuing CA has a dashed "issuer not confirmed" link to Lodestar Root CA (the only root found), with the reason on hover; a placeholder "Unknown issuer"
when there is no single root; (2) crossings on the demo world go from 12 to 0 (asserted); (3) pulses stay under the opaque label boxes and within the row spacing, the canvas
clips; (4) badges are 18 px with a 9 px glyph, up and right of the circle (never on the icon), with the status word in the tooltip and the pane; (5) a link into a failing
address is red dashed with a cross marker, a warning amber with a warning marker; (6) every link explains itself in plain words on hover; (7) one icon table (section 8), an
earlier run is information; (8) the status bar keeps "Showing an earlier run", the banner has the full sentence and "Run now"; (9) Open report follows report.html (or
<name>-report.html) beside the loaded file, checked again when the window comes back to the front (verified on the lab run).
Known, accepted: link hover text and node hover cards are tooltips (popups are not in the PNGs; their text is asserted in tests); links between a root and an address skip
the issuing column, and such long links can pass behind a label box (the box hides them, by design); the generated estate's random host assignment keeps many crossings
(the count still goes down: 6694 to 6028); generator and discriminator are the same model.

### GX7 round 1 (2026-11-28; Timeline page: Certificates, CRLs and Chain views; Alcyone `expired-crl` and `renewal-drift` samples; light at 1360 x 860; frames 35 CRLs, 35a certificates, 35b range 3 months, 35c a row opened, 35d Back, 35e chain, 35f an address of the chain opened)
Scores: A1 8, A2 8, A3 7, A4 8, A5 7, A6 7, A7 8, A8 7, A9 7, A10 7; B1 8, B2 8, B3 7, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not a pass.**
Defects: (1) CA names cut in the group rows ("Alcyone Meridian Issuin...", A10); (2) in Certificates the CA pill said Failing because of its CRL (A8, honesty of
the view); (3) "Runs out first" listed CRLs in the Certificates view (A8); (4) "Replaced · expired 2 years 6 months ag" cut (A10); (5) the leaf card of the chain was
green while every CDP address failed (A8); (6) the chain's start was cut in its box (A10); (7) the details pane showed raw property names ("CAVersion", "Crl Number")
and ISO times ("2026-11-17T08:00:00Z") and a distinguished name as the heading (A3, B3); (8) a month axis said "2027" between "Dec 2026" and "Feb 2027" (A3); (9) the page
subtitle left "it." alone on a line (A2).
Generator: group titles wrap (two lines at most); each view has its own CA status and its own "runs out first"; a replaced generation's countdown uses the largest unit;
a card whose CDP addresses all fail is failing, some failing or warning is a warning; the chain's start fills the toolbar, name first, full text in its tooltip; pane
property names in sentence case with the usual acronyms (one helper), UTC times as "17 Nov 2026, 08:00 UTC", headings use the common name (the DN stays in the properties);
months always carry their year; subtitle shortened.

### GX7 round 2 (same frames, plus dark at minimum size (renewal-drift), light at 150 % (expired-crl), and a real lab run kept under out\ only)
First pass of the round: (1) at minimum size "Copies at each address" was cut (the toolbar no longer wrapped, A5); (2) the last date of the axis was cut at the right edge
(A10); (3) on the lab run, a root that could not be read showed "Could not check" in the CRLs view although its CRLs were read from AD (A8); (4) "Issued by · 0 of 1 AIA
addresses served it" above an address that served it with a warning (A8, B3); (5) the run's line crossed a date label (A10); (6) a CA card whose only CDP answered with a
warning was shown failing (A8).
Generator: the range and copies wrap again and the chain's start overlays them in the Chain view; date labels that would be cut, crowd the one before, or sit under the
run's line are left out (the tick stays) and the axis is redrawn when the lane's width changes; "could not check" per view only when that view has nothing read (the CA row's
tooltip says the CA itself was not read); an address with a warning served the issuer ("its AIA address served it, with a warning"); only all-failing CDPs fail a card.
Scores after the fixes: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 9, A9 8, A10 8; B1 8, B2 8, B3 8, B4 8, B5 9; C1 8, C2 9, C3 8, C4 8. **PASS** (scope: the Timeline
page in its three views, the details pane's properties and headings everywhere).
Known, accepted: a long copy title ("Active Directory (LDAP) · ...") and a long chain start are cut with the full text in the tooltip; the root's own CDP (a root that names
one) is shown as it is; the CRL heartbeat of a CA this run could not read appears only when its CRLs were read elsewhere; generator and discriminator are the same model.

### GX8 round 1 (2026-11-28; History page: runs of a forest, score over time, What changed; three-run demo history (`tools/dev/New-MspkiDemoHistory.ps1`, under out\ only); light at 1360 x 860; frames 36 the run on show against the run before it, 36a against the oldest, 36b the bottom of the comparison)
Scores: A1 8, A2 8, A3 7, A4 8, A5 8, A6 7, A7 8, A8 6, A9 7, A10 7; B1 8, B2 8, B3 7, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not a pass.**
Defects: (1) a resolved finding said "Was pass, now warning": the before and after were swapped (A8, data honesty); (2) status words as codes ("pass", "critical") and
distinguished names as titles ("CRL · CN=Alcyone Meridian Issuing CA, DC=...", A3, B3); (3) an area scored in neither run showed "— → —" (A3); (4) the run count stood twice,
in the forest box and beside it (A6); (5) a first render failed: a local variable named like a parameter replaced it (PowerShell names ignore case), and the page's own
status-rank table replaced the Findings page's sort order (one script scope for all GUI files).
Generator: every compared finding carries Before and After; "Was failing, now passing", "Not in the older run; now failing"; titles use the common name; "not scored";
the count beside the forest box only says what the box does not (other forests, runs still being read); renamed the clashing variables and added a test that no two GUI files
define the same script variable; a results file's yes/no read as true/false or "True"/"False" ([bool]'False' is true in PowerShell).

### GX8 round 2 (same frames, plus dark at minimum size, a single saved run (light), and the real lab history under out\ only: 54 runs read in the background)
First pass of the round: (1) the "On show" mark took the row's score colour (red on a failing run, A8: a mark is not a status); (2) at minimum size the counts line wrapped (A5);
(3) with 54 runs the trend's dots crowded and the text said "53 runs" beside "54 runs" (one run had no score, A9); (4) the empty comparison used a library glyph (A7).
Generator: the marks carry their own (information) tone; counts and folder never wrap (full text in the tooltip); smaller dots above 20 runs, "over 53 scored runs"; the
History glyph for the empty comparison.
Scores after the fixes: A1 9, A2 8, A3 8, A4 8, A5 8, A6 8, A7 8, A8 9, A9 8, A10 8; B1 9, B2 8, B3 8, B4 8, B5 9; C1 8, C2 9, C3 8, C4 8. **PASS** (scope: the History page,
its palette commands and shortcuts; J4 is Ctrl+7 or one click on History, and a second click on Compare for another run).
Known, accepted: at most 60 runs are listed (the newest); a run without a score is listed but is not a point of the trend; findings of the older run cannot be opened
(that run is not on show: Open shows it); the demo history's runs are hand-made samples; generator and discriminator are the same model.

### GUI-1 (2026-11-30): the "CAs and templates" page and the rubric failures of AUDIT-5 (A5-03). NOT declared a pass: awaiting independent discriminator
The session that wrote the code also judged the frames, so the scores below are a self-assessment made as strictly as it could and are
**not** a verdict. Frames: every page, light and dark, at the minimum size and at 1920 x 1080, for a real lab run (real names: under
out\ only) and for the two-hierarchy estate sample (generic names, `tools/dev/demo-site/New-MspkiEstateSample.ps1`). Every frame of
the new page was looked at in every set that was rendered; of the other pages at least one frame per page and theme.
Before (AUDIT-5, the independent audit of the window before this session): A1 7, A2 8, A3 6, A4 8, A5 7, A6 8, A7 8, A8 9, A9 7, A10 6;
B1 9, B2 8, B3 8, B4 8, B5 7; C1 8, C2 8, C3 8, C4 7.

#### GUI-1 round 1 (after Part C; lab run: light and dark at both sizes; estate sample: light at 1920 x 1080)
Scores: A1 8, A2 7, A3 7, A4 8, A5 7, A6 8, A7 8, A8 9, A9 8, A10 7; B1 9, B2 8, B3 8, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not a pass.**
Defects, by page: **Overview** (1) estate sample: the notes under "By area" still ended in an ellipsis after two lines (A3); (2) a CA
card said "1 dependent service with a warning ( on <host>)": the service name was empty (A10); (3) Discovery coverage read "Could not
read the CA (certificateAuthority.View is not registered on this computer; s)": a plural marker taken for a reason and a class name
lower-cased (A3, A10); (4) minimum size: the advice of an action was cut ("Fine when every c..."). **Findings** (5) minimum size: the
message column had 129 px. **CAs and templates, Hierarchy** (6) "19 years left" was indented under its date by an empty mark (A2);
(7) at 1920 x 1080 four CAs leave most of the card empty (A5; inherent with a small estate, kept). **Templates** (8) minimum size:
template names cut at 184 px (a name of 27 characters lost its last third). **Issued certificates** (9) the per-CA reasons of the
"component not present" state wrapped under the CA name; (10) "Reque" as a column header, CA and template names cut at 1920 x 1080.
**History** (11) in a developer snapshot the page lists the runs under the output root, not the run on show (a property of the snapshot
mode, not of the window). Kept as it is: a CA whose worst finding is informational shows "Information" as its status, as on the CA card.
Generator: the note keeps what was and was not checked and leaves the bracketed reason to the tooltip; the finding is kept in a variable
of its own inside the `switch`; a bracket of fewer than three characters is not a reason, a row count is not a cause, the component is
named in words; the advice flows after its verdict and wraps under it; narrower fixed columns at the minimum size; no indent without a
mark; the template name takes what three CA columns leave; a three-column row for the per-CA reasons; wider Request, CA and template
columns ("Valid from" only on a very wide table). Each with a test that failed first (`tests/Gui1.Rubric.Tests.ps1`).

#### GUI-1 round 2 (after those fixes; estate sample: light and dark at both sizes; lab run: light at 1920 x 1080 and dark at the minimum size)
Scores: A1 8, A2 8, A3 7, A4 8, A5 7, A6 8, A7 8, A8 9, A9 8, A10 7; B1 9, B2 8, B3 8, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not a pass.**
Defects: **Overview** (1) minimum size, estate sample: the detail under the headline ran to seven lines and pushed "What to do next"
below the fold (A1). **Templates** (2) the CA filter box cut the selected name without an ellipsis ("CA: Alcyone Aurora Issu"); (3)
minimum size: the wider name column made the grid 20 px wider than its card: a horizontal scroll bar, the third CA column cut (A10).
**CA pane** (4) an offline root listed under "Place in the hierarchy" carried "Pass" where the Hierarchy list says "Expected off"
(A6, one word for one thing). **Issued certificates** (5) minimum size: seven tiles of 80 px broke their labels ("Unpublish ed
templ..."); (6) minimum size: in the pane's "By CA" list the reason of an unread CA stood in five short lines beside a long pill and the
CA name was cut; (7) the per-CA reasons of the state panel did not line up (names of different widths). A regression caught by the
suite, not by a frame: an Explain refresh rebuilt a term that held the keyboard focus (the focus and its open explanation were lost).
Generator: the detail is at most four lines (the whole text is its tooltip, and Discovery coverage lists every part); the CA filter
shows the short names of the column headers; the scroll bar's width is counted; the pane uses the pill the Hierarchy list shows; tiles
carry a short label below 790 px ("All", "In 30 days", "No CA now"; tooltip and accessible name keep the full one); the second line of
a pane link has the whole row width and an unread CA says "Not read"; a shared name column; a term that has the focus is not rebuilt.
#### GUI-1 round 3, the last (after the round-2 fixes; estate sample: dark at the minimum size, light and dark at 1920 x 1080; lab run: light at the minimum size)
Confirmed in the frames: the detail under the headline is four lines at most and "What to do next" is on screen at the minimum size;
the matrix has no horizontal scroll bar and whole template names at the minimum size; the CA filter shows "CA: Aurora Issuing CA"
whole; the offline root reads "Expected off" in the pane; the pane's "By CA" list reads "Not read" with its reason on two lines; the
per-CA reasons stand in one column. Found in this round and fixed after it, each checked on one re-rendered frame (no fourth round
of scores): the tile "Unpublished" still ended in an ellipsis at 80 px (its short label is now "No CA now"); the per-CA reasons had not
lined up (the edit had not been applied); "Enterprise subordinate CA" was cut under an indented CA at the minimum size (the Status
column gave 14 px to the name).
**Scores after round 3 (self-assessed; not a verdict):** A1 8, A2 8, A3 7, A4 8, A5 7, A6 8, A7 8, A8 9, A9 8, A10 8; B1 9, B2 8,
B3 8, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not a pass (A3, A5 and C4 are below 8). Awaiting independent discriminator.**
Still visible, by page and theme (both themes unless said):
- **Issued certificates:** requester, common name and serial number end in an ellipsis in some rows at every size (the details pane
  and the tooltip have the whole value); at the minimum size template and requester are cut for most rows (A3).
- **Findings, minimum size:** the message column is about 160 px, so most messages end in an ellipsis (the pane has the text) (A3).
- **Overview:** a long detail under the headline ends in an ellipsis after four lines at the minimum size (tooltip and Discovery
  coverage have it) (A3); the "Limits of this run" paragraph is a wall of small text (A9).
- **CAs and templates, Hierarchy, 1920 x 1080:** an estate of four or five CAs fills a quarter of the card (A5). **PKI services,
  1920 x 1080:** one column of cards, the pane now opens on a service (A5).
- **CA status:** a CA whose worst finding is informational shows the pill "Information" (on the Hierarchy list, the CA card and the
  map alike); a reader may expect "Healthy" (A9; a wording decision for the owner, ROADMAP).
- **Discovery map:** a dotted "issuer not confirmed" link can cross a CA label; fit-to-window at 1920 x 1080 leaves the map at 84 %
  (A5-31 rest).
- **History, in developer snapshots only:** the page lists the runs under the output root, so it does not show the run of the frame.
- Not judged from frames at all: focus visibility, real Windows high contrast, DPI above 100 percent, a screen reader (need a person).
What was measured instead of looked at is in section 11.11 (the 50 ms rule; the real window driven from outside by keyboard).
### GUI-2 (2026-11-30): nothing cut, "Copy fix script", the weak categories. NOT declared a pass: awaiting the release audit

**Sets.** The full review set of `docs/TESTING.md`, rendered twice with `Render-MspkiReviewSet.ps1`: a normal-user lab run, an
administrator lab run, the simulator's estate sample, and the five other issued-certificate states (not requested, component not
present, permission denied, capped, partial); light and dark; the minimum size and 1920 x 1080. 32 sets and 1,224 frames per round,
kept under `out\review-set\` (the lab sets hold real names and are never committed).

**What the builder looked at (said plainly).** Not every frame. Round 1: 19 frames opened; round 2: 16 frames; before round 1, 12
working frames of the same code. They cover every changed page and every state of the new screen at least once in each theme and at
each size, but not every combination of file, theme and size: the release audit should open the rest. The starting point was the
independent judge's scores (`docs/REVIEW-GUI-1.md`), not the builder's; a score was raised only where the things the judge named were
visibly gone in a frame the builder opened.

**Round 1** (after Parts A, B and C). Seen and fixed, each with a test that failed first (`09eac8d`):
(1) Hierarchy, minimum size, both themes: the hint under the list wrapped to two lines; the type under an indented CA name ended in
an ellipsis. (2) Templates pane, every size: "Authorised signatures" wrapped (now "Signatures"). (3) Overview, sample and normal-user
run: "Also not checked: cA-side settings" (an abbreviation lost its capital). (4) Overview, minimum size: the "Partial" note under the
score ran to eight lines (now two short sentences; the reason is in the headline beside it and in the tooltip). (5) Templates,
1920 x 1080, lab run: a sideways scroll bar with three CA columns (the name column took 26 px too many). (6) PKI services, 1920 x 1080,
two columns: the reason beside a long state pill wrapped to five short lines (now under the title). (7) Hierarchy, the "denied" and
"component not present" states: no Issued column although the option was on. (8) Fix-script screen: the note about `<REPLACE-ME:Name>`
was shown when nothing was left to fill. (9) Issued certificates, the "no rows" states: the card and the pane said the same sentences.

**Round 2** (the same sets, rendered again). The nine items of round 1 are gone in the frames opened. One more seen and fixed
(test first): the Overview tile said "next expiry in 597 days" beside cards that say "1 year left". No third round was rendered:
that last fix is covered by its test and was not seen in a frame.

**The real window, driven from outside** (developer tester harness, keyboard only, the estate sample): the palette entry and the
card's "Open fix script" both open the screen with the keyboard on "Copy script"; Enter copies; the clipboard equals the model's text
exactly (4,872 characters), as do the verify steps, the undo steps and the saved file; the screen confirms each in its own line; Esc
closes and the keyboard is back on the button that opened it; the window started no process. UI Automation reads the screen in the
designed order (What is wrong, Why it happens, Why the fix works, Risk and impact, Rights needed, Where to run it, Values, Run it
like this, the script, How to verify, How to undo, the lab proof). **Found by the harness and fixed (`6e72696`):** the rows of the
Findings grid were named by the text of their object ("@{Id=...}") for a screen reader; a row is now named by its status, target and
message.

**The 50 ms rule (window thread, measured in the suite):** opening the fix-script screen 5 to 6 ms (14 to 16 ms with layout); the
background job that finds the scripts 407 to 437 ms off the window's thread, applying its answer 6 to 19 ms; hierarchy to map 2 to 21 ms
(two steps); marking a tile 0.1 ms; PKI services between one column and two 18 to 21 ms; the template matrix (500 x 20) 29 to 34 ms;
50,000 issued rows 18 ms. **Above the rule, open:** three stages that put results on screen (Findings about 156 ms, Objects about
163 ms, the map tree about 91 ms).

| # | Category | Judge (GUI-1) | Builder after GUI-2 | Why (what is gone, what is still there) |
|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | One pill per CA in the pane (gone). No filled primary action on the pages; the fix-script screen has one |
| A2 | Alignment and spacing | 8 | 8 | The wrapped label and the orphan digit are gone. CA headers still take two lines at the minimum size (by design) |
| A3 | Typography | 7 | 8 | Cut pills, cut names, "(s)" and broken host names are gone; one type ramp with a test. The Findings message is still cut at every size |
| A4 | Colour and contrast | 8 | 8 | Not worked on in GUI-2 (FIX-3 did the tick on expired rows and the lock) |
| A5 | Information density | 6 | 8 | 8 template rows at the minimum size; the pane is used in the "no rows" states; cards under a small hierarchy; services in two columns. The Learn card is still mostly empty at 1920 |
| A6 | Control consistency | 8 | 9 | Copy is off with 0 rows; the chosen tile is marked |
| A7 | Iconography | 8 | 8 | One new icon (the wrench) with one meaning in the table of section 8 |
| A8 | Empty, loading, error, partial states | 8 | 9 | The no-match state is below the header and clears the pane; all six issued states are in the rendered set |
| A9 | Data readability | 7 | 8 | One tile label at every width; names whole first in the issued table; break hints. With several CAs the issued table has no CA column by default |
| A10 | Polish | 6 | 8 | Every item the judge named is gone in the frames opened. Still there: text wrapping around a pill in an Overview action at the minimum size; an empty band between a small hierarchy and its cards at 1920; three filter lines on Findings at the minimum size |
| B1 | First-run clarity | 8 | 8 | The "Partial" note is short. The page's own words still need the legend |
| B2 | Findability | 8 | 8 | Not judged from frames (the palette's page ranking is tested, not visible) |
| B3 | Task-completion speed | 8 | 8 | Same |
| B4 | Error recovery | 8 | 8 | Not worked on |
| B5 | Feedback and responsiveness | 8 | 8 | Every copy and save is confirmed in the screen. Three stages are above 50 ms |
| C1 | Engagement | 7 | 8 | A hierarchy row opens that CA on the map (link and M key); the cards select what they name. The hierarchy is still a table |
| C2 | Moments of insight | 8 | 8 | "Runs out first" and "Need attention" are new; left at 8 for the audit |
| C3 | Motion quality | 7 | 7 | No motion was added |
| C4 | Would users show it to colleagues | 7 | 8 | The fix-script screen is the thing to show. Left one step up, for the audit to confirm |

**Defects still visible (page, theme, size).** Findings, both themes, both sizes: the message column ends in an ellipsis on most rows
(tooltip and pane have it whole), and "Review required" is cut in the Severity column at 1920. Findings, both themes, minimum size:
the filters take three lines. Overview, both themes, minimum size: the text of an action wraps around its pill. Overview map card,
both themes, 1920, lab run: the last nodes fade under "Open the whole map" (by design, but the button sits on a faded label).
Hierarchy, both themes, 1920, small estate: an empty band between the rows and the cards. Issued certificates, both themes, both
sizes, several CAs: no CA column by default. Fix-script screen, both themes, both sizes: long script lines scroll sideways (fixed-width
block, not wrapped, by design). PKI services and Findings: some finding messages name engine words ("ConfirmedEndpoint", the CA
database reader's component name). Learn, 1920: a mostly empty detail card. Timeline and Discovery map at the minimum size: unchanged.

**Not checked in this session:** focus visibility, real Windows high contrast, DPI above 100 percent, a person with a screen reader
on the new screen, and every frame the builder did not open.

Frames of the estate sample (demo-world names): the fix card, the screen, the script block and the confirmation, and the hierarchy
with its cards, in `docs/img/gui-2/`.

| | |
|---|---|
| ![The fix card in a finding's details, dark theme](img/gui-2/fix-script-card-dark.png) | ![The fix-script screen: what is wrong, why, risk, rights, values](img/gui-2/fix-script-screen.png) |
| ![The script block of the fix-script screen, dark theme](img/gui-2/fix-script-screen-script-dark.png) | ![After "Copy script" at the minimum window size: the confirmation and the lab proof](img/gui-2/fix-script-screen-copied-minimum-size.png) |
| ![The hierarchy with its "At a glance" cards, dark theme](img/gui-2/cas-hierarchy-at-a-glance-dark.png) | |
### FINISH-1 (2026-12-05): one quality loop after the fix-script gate and two new views. NOT declared a pass: awaiting final verification

**Sets.** The full review set of `docs/TESTING.md`, rendered twice with `Render-MspkiReviewSet.ps1` (repaired first: it had not run
since FIX-5, A6A-10): a normal-user lab run, an administrator lab run made in this session (read-only), the simulator's estate sample
and the five other issued-certificate states; light and dark; the minimum size and 1920 x 1080. 32 sets; 1,377 frames in round 1 and
1,384 in round 2, kept under `out\review-set\` (the lab sets hold real names and are never committed).

**What the builder looked at (said plainly).** Not every frame. Round 1: 35 of 1,377 frames opened; round 2: 11 of 1,384; and 5 of
the 28 screenshots the keyboard harness took of the real window. They cover every page that FINISH-1 changed or added (Overview,
Findings, the fix-script screen, "CAs and templates" with its two new views, the Discovery map) at least once in each theme and at
each size, but not every combination of file, theme and size: the final verification should open the rest. The starting point was
the AUDIT-6A judge's scores, not the builder's; a score was raised only where the things that judge named were visibly gone in a
frame the builder opened, and by one step only where some of them are still there.

**Round 1** (after Parts A, B and C). Seen and fixed, each with a test that failed first (`a631bb0`): (1) the review tool itself did
not start (a folder that an earlier change stopped creating). (2) Runs without issued rows had no frame of the Addresses view (the
frames sat inside the issued-rows branch). (3) Decommission readiness, minimum size, both themes: a section title was cut at the
pane's edge (it now wraps). (4) Overview, every size: the caption in the score ring ("or lower, out of 100") ran over the ring's
edge (two centred lines). (5) Findings and Objects said "Showing 175 of 175" where the other tables say "Showing all 175" (one
wording, one function). (6) Overview: the note under the ring joined two sentences without a full stop. (7) Addresses: the pane
kept showing an address that a filter had just taken out of the table. Checked against the data and not defects: the "not
contacted" rows are https and http addresses that the run did not probe, and a label that looked cut on the map card was whole.

**Round 2** (the same sets, rendered again). The seven items are gone in the frames opened; the normal-user sets now hold the
Addresses frames. Two more faults were found in this round, not in a frame but by driving the real window, and fixed test first
(see the next paragraph); the second was fixed while round 2 was rendering and was then seen in a harness screenshot, not in the
set. No third round was rendered.

**The real window, driven from outside** (developer tester harness, keyboard only; steps FIXJOBS, RETIRE, ADDR in
`tools/dev/tester/TesterSteps6.ps1`; the estate sample and the administrator lab run). Sample: 23 checks pass, 1 is information
(no finding of the file is offered two scripts, so the list is covered by the window tests only). Administrator run: 21 pass, 1
information. What they check: Ctrl+K "fix script" lists every offered script by name; Enter opens the screen; UI Automation reads the
title, then "The cause this script repairs" and "Confirmed by this run" as plain sentences before anything else; "Copy the fix
script" puts on the clipboard exactly the header (comment lines that name the finding, the cause and what the run confirmed) plus
the catalog's script text, unchanged; "Save" writes one file under `fix-scripts` in the run folder that equals the clipboard, and
the screen says it was not opened and not run; Esc closes. For the removal script of the sample: Copy and Save are off and the
screen holds no script text until the CA's name is typed; another text keeps it locked and says so. "Can <CA> be retired?" answers
in words with no code or engine word in any text read; Alt+Left goes back. Addresses: the palette entry opens the view with the
keyboard in the table, a row is read as its address and result, Ctrl+C copies the address alone, Ctrl+F reaches the search and
Esc clears it. Key presses from Ctrl+K: repair script to the saved file 18 to 19; removal script 79 (27 of them the CA's name, 19
Tab presses from the box to "Copy script"); the retirement verdict 13; an address on the clipboard 21 to 25.
**Found by the harness and fixed, test first:** (a) the removal script for a leftover certificate of an earlier installation asked
the user to confirm that "the CA is retired", although that CA runs today (it is the run's own proof). The words now come from the
cause: "confirm that the earlier installation of <CA> is retired" (section 12.9; FIX-MODE 12.6). (b) For a CA the run holds no
data on (an offline root known only from a chain) the readiness pane said "This run was asked about these CAs only: all CAs of the
run" and advised to run again. It now says how many CAs the answer was worked out for, that this one is not among them, and that
running again will not change it. Three faults of the harness's own steps were corrected on the way (row names, the sheet's
automation ids, two findings with one script title).

**The 50 ms rule (window thread, measured in the suite on a results file of real size, every sample kept):** ten shows of 245
findings and 300 objects: Findings 25 ms, Objects 9 ms, PKI services 19 ms, the map tree 17 ms, Timeline 10 ms, "CAs and
templates" 3 ms (worst of each; the audit measured 112 to 158, 66 to 91 and 106 to 160 ms for the first three). Decommission
readiness: median 11 ms, worst 34 ms. Addresses (view, filter, row, pane): median 13 ms, worst 35 ms, 50 ms once while the review
set was rendering beside it. **Above the rule, open, found in this session:** the Overview itself is built on the window's thread
when the results of a run appear, about 1.4 s for that file, once per run (section 13.1; ROADMAP).

| # | Category | AUDIT-6A judge | Builder after FINISH-1 | Why (what is gone, what is still there) |
|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | Findings at the minimum size: the filters are behind one button and eight rows show (gone). Addresses at the minimum size has two filter lines |
| A2 | Alignment and spacing | 8 | 8 | No link leaves the Overview map card (gone). The Overview action text still wraps around its pill at the minimum size |
| A3 | Typography | 7 | 7 | Severity is whole at 1920 and ends in an ellipsis with a tooltip at the minimum size; the matrix cell counts its row (gone). Issued names are still cut at the minimum size (A6A-29), so no step up |
| A4 | Colour and contrast | 8 | 8 | Not worked on, not measured |
| A5 | Information density | 6 | 7 | Eight Findings rows at the minimum size (gone). Still there: few issued rows at the minimum size, Welcome mostly empty at 1920. One step for the one part |
| A6 | Control consistency | 8 | 8 | One word per "not read" state; one "Showing" wording in every table. "Critical" and "Failing" still share the Status column |
| A7 | Iconography | 8 | 8 | No new icon meaning; the two new views use icons of the table in section 8 |
| A8 | Empty, loading, error, partial states | 8 | 8 | The wrong reason of A6A-06 is gone (test, and the "not requested" frames). Both new views have every state; left for the final verification to raise |
| A9 | Data readability | 6 | 8 | All three things the judge named are gone in the frames opened: the map card keeps both ends of every link, the map at the minimum size opens on the CAs, the chosen CA's column is first |
| A10 | Polish | 6 | 7 | Links out of the card and cells cut without an ellipsis are gone. The zoom bar and the mini-map still lie over the lower right of the map at the minimum size |
| B1 | First-run clarity | 8 | 8 | The partial score says in words what was not read. Not otherwise worked on |
| B2 | Findability | 8 | 8 | The palette finds the template filters, the retirement question and the address filters (harness). Not visible in frames |
| B3 | Task-completion speed | 8 | 8 | Repair script to a saved file in 18 key presses. The removal script needs 19 Tab presses between the box and Copy |
| B4 | Error recovery | 8 | 8 | Not worked on |
| B5 | Feedback and responsiveness | 8 (7 with A6A-34, A6A-35) | 7 | The two the judge named are gone (measured; rows and footer follow the chip). This session found a larger one: the Overview holds the window for about 1.4 s once per run |
| C1 | Engagement | 7 | 7 | The map no longer looks empty at the minimum size. History still shows "unknown" rows for older files |
| C2 | Moments of insight | 8 | 8 | "Can this CA be retired?" answers a real question in words; left at 8 for the final verification |
| C3 | Motion quality | 8 | 8 | No motion was added or changed |
| C4 | Would users show it to colleagues | 7 | 8 | The map card and the cut severity, the two the judge named, are gone in the frames opened |

**Defects still visible (page, theme, size).** Discovery map, both themes, minimum size: the zoom bar and the mini-map lie over the
lower right of the map. Issued certificates, both themes, minimum size: CA and template names end in an ellipsis (A6A-29).
Addresses, both themes, minimum size: the filters take two lines (six rows on show). Findings, both themes, minimum size: "Review
required" shows as "Review..." (tooltip has it whole). Findings, both themes, both sizes: some Failing rows have an empty Severity
(A6A-33, engine). Overview, both themes, minimum size: the text of an action wraps around its pill, and the note under the ring
breaks a long CA name at its hyphen. Objects, both themes, both sizes: "Forest mode: Unknown". Addresses pane, both themes, both
sizes: "Status code: OK" (a code). Decommission readiness, both themes, both sizes: every row of the certificate list is labelled
"Certificate". Fix-script screen (removal), both themes, both sizes: 19 Tab presses from the confirmation box to "Copy script";
after Esc from a screen that the palette opened on the Overview the keyboard is on the window, not on a control. Not opened again
in this session and so unchanged as far as the builder knows: Welcome and Learn at 1920, Timeline at the minimum size, History's
"unknown" rows.

**Not checked in this session:** focus visibility in frames, real Windows high contrast, DPI above 100 percent, a person with a
screen reader on the new views, the removal chooser with two offerable scripts on real data (no finding has two today), and every
frame the builder did not open.

## 8. Icon meanings (one table for the whole window; GX6 audit)
One glyph means one thing everywhere: status pills, badges on map nodes and links, banners, toasts, the status bar and the palette. Icons
are Segoe Fluent Icons with Segoe MDL2 Assets as the fallback; colour is never the only signal (the word or the tooltip is always there).
| Glyph | Code | Meaning | Tone | Where |
|---|---|---|---|---|
| circled cross | EA39 | Critical finding; the overall level "At risk" / "Action needed" | Bad | status pills, score band, health banner |
| cross | E711 | Failing (Fail status, a failed check, a failing map node or link, an expired item, a failed action); in a button: Cancel / close | Bad | pills, map badges and link markers, toasts, status bar, Cancel |
| warning triangle | E7BA | Warning, or a risk rated High/Medium (severity), or a place where an object is expected and missing | Warn (Bad for High severity) | pills, map badges and link markers, banner "Needs review", missing places |
| lock | E72E | Could not check: this account was refused (the engine's Skipped with PERMISSION_DENIED), or a CA whose properties could not be read | Admin | pills, chips, CA cards, tiles, coverage, map badges |
| component | E950 | Could not check: the part of Windows the check needs is not on this computer (the engine's UNSUPPORTED). GUI-7 W-17: it had the lock, which then meant two things | Admin | finding pills, Discovery coverage ("Not available here"), the issued-certificates state |
| error badge | E783 | The check itself failed (Error status) | Admin | pills |
| stopwatch | E916 | Timed out | Warn / Bad | pills, coverage rows |
| clock | E823 | Days left before an expiry; a countdown ("Expires in", "Next update in", "As of the run") | Warn / Bad (Neutral on the as-of pill) | CA card pills, timeline countdowns, validity pills |
| check mark | E73E | Pass, done, confirmed, copied | Good | pills, status bar, copy buttons |
| info | E946 | Information: a note, an earlier run loaded, a hint; never a problem | Info | banners, status bar, toasts, pills |
| sync | E895 | Running / updating | Info | status bar, run hero, "Updating the map" |
| question in a circle | E9CE | Not confirmed / unknown (the "Unknown issuer" node, the "issuer not confirmed" link marker), and "How is this scored?" | Neutral | map, palette |
| question | E897 | Inferred or unknown confidence | Warn / Neutral | confidence pills |
| dash (minus) | E738 | Not applicable, not tested, not scored; on History, an object only the older run found (paired with plus E710, an object only the newer run found) | Neutral | pills, History |
| skip (next track) | E893 | Skipped on purpose (for example a cancelled run or a check that does not apply). Never the power button E7E8 | Neutral | pills, coverage |
| wrench | E90F | A proven fix script fits this finding (GUI-2, section 12): the script is shown, copied or saved, never run | Accent (not a status) | the Findings message cell, the "Fix script" chip, the fix card, the fix-script screen, the "Fix script" pill of an action, the palette |
Object glyphs (no status): CA EB95, address E774, web host E968, directory E8D4, address group E8B7 (the group shows its count instead), map E81E,
tree E8A4, timeline page E787 (calendar), Certificates view EB95 (the CA glyph), CRLs view and every CRL EA41 (a list; E8C9 is an exclamation mark and read as a warning), History page E81C (history), Chain view E71B
(link), certificate on this computer E977 (a computer; never the key E8D7: the tool never reads keys), AD container E8D4 (the directory glyph); History: better E70E (chevron up), worse E70D (chevron down), changed E8AB (switch), object added
E710 (plus), object gone E738 (minus, see the table). Commands: refresh E72C, run E768, open E8E5, folder E838, export E896 (CSV) and EB9F (image), copy E8C8, search E721, zoom in E8A3, zoom out
E71F, fit E9A6. CAs and templates page (GUI-1): the page and every CA EB95; Hierarchy view E8A4 (the tree glyph); Templates view and every
template E8A5; Issued certificates view and one issued certificate EB95 (a certificate, as in the Timeline's Certificates view); matrix
cell "AD says so" E8D4 (the directory glyph: only the directory was read), "Published" E73E, "AD only" / "CA only" E7BA; requester E77B
(the account glyph).

## 9. Terms (use these words, and only these)
| Say | Not | Meaning |
|---|---|---|
| finding | issue, alert, result | one thing the run checked and what it saw |
| failing / warning / could not check / healthy / no finding | error, broken, red, OK | the five map and status words (Error status = "the check failed") |
| published address (address) | URL, endpoint, link | an AIA, CDP, OCSP or enrollment URL a CA names |
| host | server, machine | the computer an address names |
| link (on the map) | edge, line, arrow | a relationship between two objects; its hover text says what it means |
| issuer not confirmed | orphan, unknown parent | the CA's issuer could not be read; the most likely one is shown dashed |
| group | cluster | the addresses one host serves, folded into one counted node |
| earlier run | old run, history file | a results.json opened from disk; nothing is scanned |
| run | scan | one health check |
| Discovery map | graph, topology | the page and the Overview card |
| Explain cards | tooltips | the "What it is" notes (GX9 adds the glossary) |
| runs out / expires | lapses, EOL | the end of a certificate's validity (Not After) or a CRL's Next Update, counted from the run |
| next update | NextUpdate | when a CRL stops being valid; "next publish" is when the CA writes the next one (the overlap between them is drawn) |
| copy (of a CRL) | replica, instance | the CRL as one address (or the CA itself) served it; copies can differ |
| chain | path, trust path | from a certificate up to its root, with the result of each AIA and CDP address |
| as of the run | now, today | every countdown counts from the time the run read the data, not from today |
| replaced | historical, superseded | an older CA certificate generation that a newer one replaced |
| run on show | current run, loaded run | the run whose results the window shows now (a live run or an opened results.json) |
| History / compare | diff, delta | the History page; "What changed" compares an older run with a newer one of the same forest |
| new problem / resolved / changed / still open | added, fixed, modified | a failure or warning the newer run has and the older did not / the older had and the newer does not / in both with another status, code or severity / in both, the same |
| objects added / gone | new entities, deleted | objects (by their ids, which are the same in every run) found by only one of the two runs |
| hierarchy | tier, trust tree, PKI | a root CA and every CA signed under it; a forest can hold several ("Hierarchy 1 of 2") |
| offline root CA; expected to be off | standalone root (on its own), unreachable, down | a root with a certificate in AD and no Enterprise CA object, that a CA of this forest chains to: normally switched off, never a fault |
| root published in AD (no CA of this forest under it) | offline root, your root, expected off | FINISH-1 (A6A-05): a self-signed certificate in AD that no CA found in the run was issued by (a partner's root, a public root, a new root before its first CA). The run knows it is published and trusted, nothing else: it never says "offline" or "expected to be off" for it, and a CRL of it that was not read is a note, not a warning |
| issuer not known / issuer not found in this run | orphan CA | the CA's own certificate was not read / it names an issuer whose certificate the run did not find |
| published (the CA confirms it); AD says so; AD only / CA only | enabled, assigned, mismatch | the states of a template on a CA: both lists agree; only AD was read; the two lists disagree |
| on no CA | unused, orphaned template | a template no CA publishes |
| serves | offers, hosts | "what a CA serves": the templates it publishes |
| issued certificates | CA database, inventory dump | what a CA has issued, read only when the run option is on |
| capped | truncated, cut off | the list was read up to the row limit and the CA holds more |
| requester | enrollee, caller | the account that asked for a certificate |
| fix script; proven fix script | remediation, auto-fix, repair button | a script that repairs one fault, shown for the user to read, copy or save and run themselves; the tool never runs it |
| proven in a lab | tested, certified, guaranteed | injected, detected, fixed, verified and undone in a test PKI, with dates; never a promise for another environment |
| value to fill; "You must fill this" | required parameter, missing argument | a value of a fix script the run cannot know for certain, written `<REPLACE-ME:Name>` |
| guided steps | manual fix, workaround | the probable causes with their read-only checks and the fix for its owner; what a finding offers when no script is proven |
| copy / save (a fix script) | run, apply, execute, deploy | the only two things the window does with a script |


### One voice: the states every page has (GUI-10, January 2027)
The same state has the same words on every page. Three functions make the sentences (`src/Gui/GuiView.ps1`), so a page cannot drift;
`tests/Gui10.OneVoice.Tests.ps1` and `tests/Gui10.WayIn.Tests.ps1` hold them, and scan the window's source for other ways of saying it.

| State | The words | Made by |
|---|---|---|
| No run yet | "No results yet. Run the health check, or open an earlier run, to see <what the page shows>." | `Get-MspkiGuiWaitText` |
| A run is going on | "The run is in progress. This page shows <what> when it finishes; the Overview shows the run live." | `Get-MspkiGuiWaitText -Running` |
| A finished run is being put on the pages | "The results are arriving. This page shows <what> in a moment." | `Get-MspkiGuiWaitText -Arriving` |
| A search or a filter leaves nothing | "No <thing> matches the search and the filters." (or "the search", or "the filters", whichever the list has), with "Clear filters" beside it | `Get-MspkiGuiNoMatchText` |
| The run on show has none of it | "This run found no <things>." for things of the PKI (objects, certificates, addresses, CAs); "This run has no findings." for what belongs to the run itself | `Get-MspkiGuiNoneText` |
| A check did not happen | The status word is "Could not check", with the reason beside it ("needs rights" names the exact right and the host or CA; "Not available here" for a missing component). "Cannot be checked from here" is another state: nothing this computer could do would check it | the status tables of `GuiModel.ps1` |
| Nothing to do | "Nothing needs action", with what that rests on ("every finding is passing or informational") | the Overview |
| A results file of an older version | "These results were written by an older version of the tool, without <the part>. Run the health check again to see <it>." | each page |

A page that has a title and a line under it in its empty state (Addresses, Quantum Readiness, Plan a migration) uses the first words as the
title ("No results yet", "The run is in progress", "The results are arriving") and says the rest in the line. The command palette keeps
its own sentence, "Nothing matches. Try fewer words, or part of a name.", because it searches everything at once.

### GX9 round 1 (2026-11-28; Explain mode, Learn page, tour, celebration; Alcyone `expired-crl`; light at 1360 x 860; frames 15 explain, 16-tour-1..4, 37 Learn, 37a search, 37b no match)
- Defects: Explain mode underlined everyday words ("3 findings", "1 finding", action titles through "finding") so the page looked like a page of links
  (A7, B2); tour stop 4 pointed at Run while its text was about Ctrl+K and Explain (B1). Strong: the Learn page (two panes, search, designed
  no-match), tour cards placed beside their target inside the window, the scrim keeps the page readable.
- Fixes: everyday words are explained only when they are the whole label; stop 4 points at the Explain button.

### GX9 round 2 (same frames, plus dark at minimum size)
- Explain mode marks the terms only (area names, acronyms, "Partial score", "Held down by", "Could not check"); the tour fits at minimum size in
  dark with its card inside the window; Learn reads well in dark. Celebration has no frame (it needs a healthy live run; its rule is unit-tested,
  and with reduced motion only the notice shows). Verdict: PASS (generator and discriminator are the same model; GX11 uses a separate session).

### GX10 round 1 (2026-11-28; executive summary; Alcyone `expired-crl` as an earlier run with a three-run trend; the HTML rendered by headless Edge at 820 x 1180 and printed to PDF, both under out\ only)
- Defects: "out of 100" wrapped under the score; the not-checked line repeated the method name ("Reading the CA's properties: Reading the
  CA's properties for ..."); the trend had no numbers (A9, B2). Strong: "As of" and the earlier-run notice before the score, the held-down
  sentence, plain causes with honest wording, the footer's limits.
- Fixes: the score block keeps its width; the reason is used alone when it already names the method; a caption under the trend.

### GX10 round 2 (same render)
- One page, nothing wraps badly, every section reads in under a minute. Verdict: PASS (same-model caveat as before).

### GX11 round 1 (2026-11-28; adversarial round on the upgraded rubric; generated LARGE estate in dark at minimum size, Alcyone `expired-crl` at 150 %, GX9/GX10 frames; frames.csv checked by the window test)
- Defects: grid targets of the LARGE estate showed cut-off raw URLs ("http://pki28.corp.exa...") and finding titles carried the whole URL (A3,
  B2); eight "Not Tested" layer chips (Title Case) on findings where nothing was tested (A5); the Error status read "could not be checked"
  in the headline counts and in grouped actions, which §9 reserves for permission/support skips (C1 honesty of words).
- Fixes: an address target reads "host · file" with the protocol once ("pki28 · x.crt (HTTP)"); the layers section hides when nothing was
  tested, and layer words are sentence case; the Error status says "check failed" everywhere.

### GX11 round 2 (same sets)
- Targets and titles are readable at minimum size in dark; no Title Case or raw status word left on the pages checked; 150 % renders crisp.
  Verdict: PASS on the builder's own round. Not met from the review's GX11 plan: an independent discriminator (a fresh session given only the
  PNGs, the rubric and REVIEW-GX); this project runs single-agent, so the owner has to start that session. Also open: D-09 (Overview card
  centring), D-34, D-46, D-47; frames for keyboard focus on nav, buttons, chips and pane links (WPF shows focus visuals only after real
  keyboard input, which the off-window snapshot cannot send); a real high-contrast theme and maximised on a physical 1920 x 1080 screen.

## 10. Whole-window review before GUI-1 (2026-11-30)

Read as a demanding enterprise user would, from frames of a real two-hierarchy lab run (kept under `out\` only) at 1920 x 1080 (light)
and at minimum size (dark). Only the points that matter. "Now" = done in GUI-1; "Later" = listed in `docs/ROADMAP.md`.

| # | What a PKI owner sees | Why it matters | When |
|---|---|---|---|
| R1 | No page answers "which CAs do I have, under which root, and what does each one issue". Two hierarchies look like three sibling CAs; the offline root sits under "seen only in AD" | The first question of every PKI review; the old tool had it as a top-level page | Now (section 11) |
| R2 | The Overview headline is a 55-word paragraph in title type (three lines at 1920, seven at minimum size); it pushes "What to do next" down | The eye should land on one short sentence, then the detail | Now |
| R3 | Text cut where there is room: the area notes under "By area", Timeline row labels ("Active Directory (LDAP) · ...-Of..."), Findings categories ("ADDepende...") at 1920 | Reads as unfinished; the full-HD frames are the ones shown in meetings | Now |
| R4 | The Overview map card opens with its top clipped (links enter from above the card, a label is cut in half) | The first picture a user sees looks broken | Now |
| R5 | The map and the CA cards list CAs with no sign of which root signed which | Same as R1, on the two pages people open first | Now (grouping only) |
| R6 | Opening an earlier run freezes the window for about a second | Breaks the "never freezes" promise on the most used path after Run | Now |
| R7 | The earlier-run banner prints the whole file path inside the sentence | Noise in the one line that must be read | Now |
| R8 | A green tick beside an area that is partial or has a warning | A tick must mean "all good" | Now |
| R9 | NDES sits under "Addresses the CAs publish" on the map; a dotted link crosses a CA label | A service is not an address | Now (column); link routing Later |
| R10 | Page-number shortcuts stop at 9 and a tenth page arrives | Shortcuts must follow what the eye sees | Now (section 11.2) |
| R11 | Internal words on screen ("WebEnrollment", "FreshestCRL", a switch name) | Jargon the user never typed | Now |
| R12 | No remembered layout (column widths, splitter, last page, last view); no column chooser | Power users set a tool up once | Later |
| R13 | Windows message boxes for the few errors before the window is ready; no content dialogs | The last default OS surface | Later |
| R14 | The PKI services page leaves a third of a 1920 screen saying "Nothing selected" | Wide screens should get more data | Later (select the first service by default is done Now) |
| R15 | Findings at minimum size: five rows under three filter rows | Density on a laptop | Later (a collapsible filter row) |
| R16 | No "density" setting and no font scaling of its own; no print of a single page other than the summary | Enterprise tools offer both | Later |
| R17 | Keyboard focus is invisible in frames, so nobody has judged it; real high contrast was never looked at by a person | Accessibility claims need a human check | Human check (TESTING) |

What would make it impressive, in order: the hierarchy and matrix page (R1), a headline that reads like a status line (R2), nothing cut at
full HD (R3, R4), and a window that never stalls (R6).

## 11. The "CAs and templates" page (GUI-1 design)

**Name.** "CAs and templates" (kept: it is what the owner asked for, what a PKI administrator would type into the palette, and the name of
the requirement group CT). The page has three views, chosen with the same segment control as the Timeline: **Hierarchy**, **Templates**,
**Issued certificates**. It closes REQUIREMENTS CT-01, CT-02 and IC-04 for the window, parity rows 2, 6 and 12, and SCENARIOS B2-01.

**Purpose.** Answer, in this order: which CAs exist and who signed whom; what each CA is allowed to issue (templates) and whether AD and
the CA agree; what each CA has issued (only when the run read it). It is an inventory page: health stays on the Overview and Findings,
and every status shown here links to the finding behind it.

### 11.1 Place in the navigation
Third, after Findings: health first (Overview, Findings), then the estate (CAs and templates), then the pictures (Discovery map, Timeline),
the lists (Objects, PKI services) and the housekeeping pages (History, Run log, Learn). Its icon is the CA glyph (EB95, section 8).

### 11.2 Shortcut scheme (changed)
`Ctrl+1` to `Ctrl+9` open the first nine pages **in the order of the navigation pane**, on the top row and on the number pad:
1 Overview, 2 Findings, 3 CAs and templates, 4 Discovery map, 5 Timeline, 6 Objects, 7 PKI services, 8 History, 9 Run log.
**Learn is `F1`** (the key every Windows user tries for help). Before GUI-1, `Ctrl+3` to `Ctrl+9` were Discovery map to Learn: each moved
by one. One table in code (`Get-MspkiGuiPageList`) feeds the navigation tooltips, the palette and the key handler, so they cannot drift.
On the page: `Ctrl+F` search of the view on show, `Esc` clears it, arrow keys in the list or grid, `Enter` opens the selection in the
details pane and moves the focus there, `F6` / `Shift+F6` between navigation, command bar, view and pane, `Alt+Left` back in the pane,
`Ctrl+C` copies the selected rows as tab-separated text. The palette (`Ctrl+K`) has the page, its three views, the two exports, every CA
and every template by name.

### 11.3 Layout
Page title and one line of purpose (hidden with compact navigation), the view switch on the right of the title. Below, the same
master/detail as the other pages: the view on the left (two thirds, at least 420 px), a splitter, the details pane on the right (one
third, 300 to 560 px: this page gives its view more room than the 5 : 3 of the other pages, because its rows are wide). The pane is the
window's one pane component, with new contents: a **template**, a **CA (what it serves)**, the **issued-certificate summary** and one
**issued certificate**.

| | Minimum size (1080 x 700, compact navigation) | 1920 x 1080 |
|---|---|---|
| Hierarchy | One block per hierarchy with a header ("Hierarchy 1 of 2 · root name · 2 CAs under it"). Rows are two lines (name; type), indented under their issuer with a connector. Columns: Status, Valid until (date and time left), CRL, Templates; Issued joins when the run read what a CA issued and the view is at least 650 px wide. About 6 rows visible. CA names drop the first word they all share (the organisation), as the map does; the full name is in the tooltip and the pane | The same columns plus Host (from 1020 px) and Key and signature (from 1240 px); nothing wraps or is cut |
| Templates | Count chips on one row (All, Published, On no CA, AD and CA disagree, With findings), search and two filters (CA, Purpose) on the next, then the grid: Template column frozen (184 px), Findings, then one column per CA (104 px) in hierarchy order, each header saying the CA and "Hierarchy n". Three CAs fit; more scroll sideways under the sticky header | Template column 400 px with the display name and, in grey, the template's own name; CA columns 150 px; about 22 rows |
| Issued certificates | Seven summary tiles on one row (certificates, expire in 30 / 60 / 90 days, unpublished template, revoked, expired), each a filter; search and CA filter; the table (Request, Template, Requester, Common name, Valid to, Status). The pane holds the summary (the result for each CA, the templates with the most certificates, the top requesters; each line filters the table) or the certificate selected in the table | The table adds CA (from 800 px), Valid from and Serial number (from 960 px) |

### 11.4 Hierarchy view
- One hierarchy per trust anchor. A CA sits under the CA whose key signed its current certificate (AKI = SKI: confirmed; by name only:
  "issuer not confirmed", dashed connector, section 9). A CA whose issuer was not found heads its own block: "Issuer not found in this run".
- **Offline root.** A root that has a certificate in AD and no Enterprise CA object is shown as "Offline root CA" with a neutral
  "Expected off" mark in the Status column ("Expected to be off" in its pane and in the summary line) and the sentence "A standalone
  root is normally kept switched off and off the network; that is how it should be. This run never contacts it: it checks the root's
  certificate and its CRL where they are published." It never takes a failing or "could not check" colour for being unreachable, and it
  never counts as a CA that was not read. Its CRL and its certificate are graded like any other, from their findings; a warning or a
  failure among them replaces the mark.
- A CA whose own certificate was not read heads a block "Issuer not known" (the run does not know who signed it); a CA whose
  certificate names an issuer that is not in the run heads "Issuer not found in this run". Neither is "expected to be off".
- Each row: type (Enterprise root CA, Enterprise subordinate CA, Offline root CA, Standalone CA), status (worst finding of the CA
  itself, the CA card rule), validity (end date and time left as of the run, with the run's own warning and critical thresholds), CRL
  state (from the CRL findings of that CA key; "Not checked" says why), templates served (the CA's own count when it answered, else the
  AD count marked "AD"), certificates issued ("Not read" with the reason when the run did not read them; a count with "+" when capped).
- Selecting a row opens the CA in the pane: the facts of the row in words, its issuer and the CAs it signed, **what it serves** (every
  template with its cell state, each a link to the template), its findings, and "Open the CA object" for where it exists.

### 11.5 Templates view (the matrix)
- Rows are templates, columns are CAs. A cell is an icon and a word, never colour alone:
  check mark "Published" (the CA's own list confirms it) · directory glyph "AD says so" (AD lists it; the CA was not read) · warning
  "AD only" / "CA only" (AD and the CA disagree) · empty (not published; read out as "not published"). A legend under the grid repeats them.
- Templates published on no CA stay in the grid, muted, sorted after the published ones, with "On no CA" in the Findings-side column;
  the chip "On no CA (19)" shows only them and "Published (28)" hides them. A name a CA lists without a template object says "No object in AD".
- Search matches name, display name, purpose and OID. Filters: CA (also opens that CA in the pane: what it serves), Purpose, and the chips.
  Sorting on every column (a CA column sorts published first). "Showing 28 of 47 templates" is always visible.
- Selecting a row opens the template in the pane: purposes, validity and renewal, where the subject comes from, approval and signature
  requirements, minimum key size, schema version and OID, who may enrol and auto-enrol (broad groups by name, others as a count: the
  results file holds no account names), where it is published (one line per CA with the cell state, each a link to the CA), and its risk
  findings, each a link that opens the finding with its walkthrough.
- Copy (`Ctrl+C`, context menu) and "Export CSV" (the rows and columns on show, to the run folder; same quoting as findings.csv).
- Scale: rows and columns are virtualised with recycling; filtering replaces the row list in one pass. Budget: 500 templates x 20 CAs
  never hold the window's thread for more than 50 ms (measured in `tests/Gui1.PkiWindow.Tests.ps1`, numbers in section 7).

### 11.6 Issued certificates view
- The rows are not in results.json. The window reads `issued-certificates.csv` beside the results file in the background worker into an
  in-memory table; filtering and sorting are computed in the worker and only the finished view is handed to the grid, so 50,000 rows stay
  smooth. Nothing is written.
- Summary tiles are buttons that filter the table: expiring within 30, 60, 90 days; from templates no CA publishes now; revoked;
  expired. The lines of the summary pane filter it by CA, template or requester. The filter on show is a removable chip above the table.
- Selecting a row opens the certificate in the pane (every column in words, the time left as of the run, links to its template and its
  CA); Back returns to the summary. Sorting a column is done in the worker too; the page keeps the sort column and direction itself.
- A capped list says so in a warning strip above the table: "Capped: the first 50,000 rows of <CA> (lowest request ids). The CA holds
  more; counts and this table cover only these." with the way to raise the cap.

### 11.7 States (every one designed: icon, what happened, what to do, the action)
| State | Hierarchy | Templates | Issued certificates |
|---|---|---|---|
| No run yet | "Run a health check, or open an earlier results.json" with the Run button | same | same |
| Loading | "Building the hierarchy..." (a results file being opened; the page fills when its stage is done) | same | "Reading issued-certificates.csv (n rows)..." with a progress line; with reduced motion the bar does not move |
| Populated | blocks and rows | grid | tiles and table |
| Partial | A CA that was not read keeps its row from AD: "Not read: <reason>"; counts say "AD" | Its column says "AD says so"; a strip names the CAs that were not read | Per-CA status list: read, capped, stopped at the time limit, cancelled; the table holds what was read |
| Empty | "No CA was found in this run" (or why AD was not read, as on the Overview) | "No certificate template was read" with the reason | "The CAs were read and have issued no certificate" |
| Needs rights | A CA that refused the account: lock icon, "This account may not read the CA" and the walkthrough link | (AD only: every authenticated user can read the lists) | "The CA refused this account: reading what a CA issued needs the Read permission on the CA" + the finding's walkthrough |
| Component missing | n/a | n/a | "This computer does not have the CA administration component (it comes with the AD CS management tools). Run the check from a computer that has them. This tool installs nothing." |
| Not requested | n/a | n/a | "Issued certificates were not read in this run", what the option reads, why it is off by default, and the button "Open run options" |
| Rows file missing | n/a | n/a | Tiles from results.json, and "issued-certificates.csv is not beside this results file" in place of the table |
| Older results file | "These results were written before the hierarchy view existed" is never needed: the hierarchy is rebuilt from the file's own inventory | "This results file has no template matrix (older version)" | as "Not requested" |

### 11.8 Run option
Run options gains "Issued certificates: also read what each CA has issued (opt-in)". The line under it: "Reads the request id, template,
requester, common name, validity, serial number and status of every issued or revoked certificate (never a certificate or a key), up to
50,000 rows per CA. Off by default: a CA database can be very large, the read can take minutes, and it needs the CA administration
component on this computer and the right to read the CA." The summary line of the collapsed options says "issued certificates on" when set.

### 11.9 Accessible names and UI Automation
- Navigation item "CAs and templates"; view switch "View: Hierarchy / Templates / Issued certificates"; lists "CA hierarchy",
  "Templates and CAs" and "Issued certificates"; search boxes, filters, chips and buttons carry their visible label as their name.
- A hierarchy row's name is the whole row in words ("Example-Sub-CA2, Enterprise subordinate CA under Example-Root-CA2, valid until
  30 Nov 2036, CRL healthy, 3 templates, issued certificates not read"). A matrix cell's name is "<template> on <CA>: published, the CA
  confirms". The grids are real data grids, so UI Automation exposes rows, column headers and cell text; tiles and links are buttons.
- State panels are text, read in order: title, sentence, action.

### 11.10 High contrast and reduced motion
- Every brush is a theme key, so Windows high contrast maps to system colours like the rest of the window. No state on this page is
  told by colour: cells and pills are an icon and a word; the muted "on no CA" rows also carry the words; selection uses the system
  highlight; the frozen column keeps a 1 px border so it stays apart from the scrolling cells.
- The page adds no animation. The page change and the pane's slide follow the window rule (skipped with reduced motion); the loading
  line shows a still bar and the text.

### 11.11 As built (GUI-1, 2026-11-30): what differs from the design above, and why
- **Issued certificates: the summary lives in the details pane.** The tiles stay above the table; "by CA", "templates with the most
  certificates" and "top requesters" are lists in the pane (each line filters the table), so the table keeps the height. Selecting a
  certificate replaces the summary with that certificate; Back returns.
- **Matrix headers show a short CA name and "Hierarchy n".** When every CA name starts with the same word, that word is dropped in the
  header (the tooltip and the accessible name keep the full name). At the minimum size the template name takes what three CA columns
  leave (at least 184 px).
- **An offline root's status reads "Expected off"** in the Status column (a neutral pill), unless a finding about it warns or fails.
- **The Overview follows the hierarchy too:** the CA cards are ordered root first, hierarchy by hierarchy, each says where its CA sits
  ("Hierarchy 2 of 2 - issued by <root> (offline root CA, expected to be off)"), and "Open the hierarchy" beside the heading opens this
  page. The discovery tree groups the CAs per root when a run has more than one trust anchor.
- **Pane title for UI Automation:** the title of what the pane shows has the automation id `PkiPaneTitle` (the pane's host is a content
  control and has no automation peer of its own); the tester harness reads it.
- **Fit into the product:** five glossary terms (hierarchy, offline root CA, published template, issued certificates, requester), a
  tour stop on the navigation item, palette commands and objects ("pki:ca:", "pki:tpl:"), a "What exists" line in the executive summary.
- **Measured (development machine, median of three, time on the window's thread, layout included).** 500 templates x 20 CAs: a new
  run on screen 15 to 22 ms, search 23 to 25, clear 24 to 40, filter chip 22, sort 20, page down 6, page right 21 to 29, select 0.4,
  template pane 26, CA filter 23 to 27, CA pane with 98 links 28, view switch 28 to 31; the build of the table (1.2 to 1.45 s) runs in
  the worker. 50,000 issued rows: ask 7 to 12 ms, apply a view 18 to 20, page down 4 to 6, jump 6 to 7, select 0.3, certificate pane
  10, typing 0.2; reading the file (about 4 s) and each filter or sort (15 to 33 ms) run in the worker. Opening an earlier run: under
  50 ms to ask; read and parse in the worker. These are asserted in `tests/Gui1.PkiWindow.Tests.ps1` with the suite's budget helper.
- **Driven from outside the process** (`tools/dev/tester/TesterSteps5.ps1`, steps `PKI` and `KEYS`): keyboard only, read through UI
  Automation, on the estate sample and on a real lab run: Ctrl+3 opens the page; the hierarchy rows and the offline root's "expected to
  be off" are read; F6, arrows and Enter move through the list, the matrix and the table and the pane follows; Ctrl+F, a search with no
  match and Esc; Ctrl+1 to Ctrl+9 and F1 follow the navigation pane. 13 of 13 checks passed on both.
- **Needs a human:** Narrator or another screen reader speaking the page; real Windows high contrast (the resources are system
  colours by construction, nobody has looked at it); focus visibility; DPI 125 to 200 percent; a normal-user run on a computer that
  has the AD CS management tools (the "permission denied" state).

Frames of the page (the two-hierarchy estate sample, demo-world names only; rendered with `-Snapshot`):

| Hierarchy (light, 1920 x 1080) | Templates (light, 1920 x 1080) |
|---|---|
| ![Hierarchy view: two hierarchies, each under its offline root](img/gui-1/cas-hierarchy.png) | ![Templates view: the template and CA matrix](img/gui-1/cas-templates.png) |

| Issued certificates (light, 1920 x 1080) | Templates (dark, minimum size) |
|---|---|
| ![Issued certificates view: tiles, table and summary pane](img/gui-1/cas-issued-certificates.png) | ![Templates view at the minimum window size, dark theme](img/gui-1/cas-templates-dark-minimum-size.png) |

## 12. "Copy fix script" (GUI-2 design, 2026-11-30; REQUIREMENTS FS-01, FS-02, FS-06)

**What it is.** A finding whose fault has a lab-proven repair shows that repair as a script the user reads, copies or saves, and runs
themselves. **The product never runs it**: there is no Run button, the text is shown as text, and the only actions are copying to the
clipboard and saving a file under the run's own folder (hard rule 1; `tests/Fix3.FixScripts.Tests.ps1` proves it). Only entries the
catalog marks offerable and that fit the finding are ever shown (FS-06); the fit is checked again when a results file is opened, so an
older file never shows an entry that is no longer offered.

**Terms** (section 9): *fix script* (the script text), *proven in a lab* (injected, detected, fixed, verified and undone there, with
dates), *value to fill* (a parameter the user must supply), *guided steps* (the causes and fixes under "What to do about it").

### 12.1 The four states of a finding (the card in its details)
The card stands directly under "What was found", before "What to do about it", in every place a finding is opened (Findings, Discovery
map, Timeline, Objects, PKI services, CAs and templates: they share one pane).

| State | What the card shows | Action |
|---|---|---|
| **One proven script** | A wrench mark and "Proven fix script"; the script's title; two pills, risk ("Low risk", "Medium risk", "High risk") and restart ("No restart", "Restarts a service"); one line "Proven in a lab on 30 Nov 2026" and, when values are missing, "2 values to fill" | **Open fix script** (the card's one button; Enter on it) |
| **Several proven scripts** | The same heading with the count ("2 proven fix scripts"), one line "Each repairs a different cause: confirm the cause first (the causes are below)", then one row per script with its title and its two pills | One **Open** per row |
| **Guided steps only** | A quiet line, no mark: "No proven fix script for this finding." and why in one sentence from the coverage table ("CA renewal is a key ceremony: never a script."), then "Follow the guided steps below." | none (the guided steps are the next section) |
| **Nothing to repair** | A quiet line: "Nothing to repair:" and why ("An offline root is meant to be off.") | none |

A passing finding, and a finding without a diagnosis, shows no card. The card never promises more than the catalog holds: a topic that
has a script for one cause only says for which ("For a stopped NDES application pool (HTTP 503); other server errors are guided.").

### 12.2 Where a proven script is marked
- **Findings grid:** a narrow column "Fix" after Status: the wrench mark in rows that have a proven script (tooltip and accessible name
  "A proven fix script fits this finding"); empty otherwise. A chip beside the status chips, **"Fix script n"**, shows only those rows.
- **Overview, "What to do next":** an action whose findings have a proven script carries the pill "Fix script"; a line under the list
  says how many findings of the run have one and opens the Findings page filtered to them.
- **Command palette:** "Show findings with a proven fix script" and one entry per finding and script ("Fix script: <title>"), which opens
  the fix-script screen on that finding.
- **report.html and the executive summary:** section 12.6.

### 12.3 The fix-script screen
A sheet over the window (the scrim and card of the command palette, wider: up to 980 px, never wider than the window less 48 px), because
a script needs a hundred columns of fixed-width text and the details pane has forty. It keeps the keyboard inside (Tab cycles), Esc
closes it and puts the focus back on the button that opened it. One scroll bar: the sheet's (the script box scrolls sideways only).
The order is the order a careful engineer asks in; **risk and restart stand before the script**:

1. Head: "Fix script" and the catalog id; the title; "For finding: <id> <title>"; Close.
2. **What is wrong:** the finding's message, one line (the whole text in its tooltip).
3. **Why it happens**, then **Why the fix works**, then **What the script refuses to do** (its built-in safety: the prechecks).
4. **Risk and impact**, as two rows with a pill and the reason: *Risk* (Low green, Medium amber, High red; the word is in the pill, never
   colour alone) and *Restart* ("None" neutral, or what restarts, for how long and who notices, amber).
5. **Rights and place:** rights needed; where to run it; "In this finding: <host>" when the finding names the host for certain.
6. **Values:** how many are left to fill ("2 values left to fill" amber, or "Nothing to fill" green), then one row per parameter: name,
   value, where the value comes from, what it is. Three kinds, each with a word: *From this finding* (filled), *Script default* (shown,
   not passed), *You must fill this* (a placeholder).
7. **Run it like this:** the command line with the values as shown, in fixed-width type, with its own Copy.
8. **The script:** fixed-width, read-only, selectable, with line numbers off and its length in lines.
9. **How to verify**, then **How to undo**.
10. **Proven in a lab on <date>**: the five dates (injected, detected, fixed, verified, undone) and the session, then one honest line:
    "A proof in a lab is not a guarantee for your environment. Read the script, and try it where a mistake is cheap, before you run it
    in production. This tool never runs it."
11. Foot (always on screen): **Copy script** (the primary button of the sheet), **Copy verify steps**, **Copy undo steps**,
    **Save as file**, and the confirmation line.

### 12.4 Values: only what is certain
A parameter is filled from the finding only when the catalog names the field and the exact shape (`FillFrom`: the finding's target,
endpoint, related CA or message, and a pattern the whole value must match); anything else is never guessed. Examples: the thumbprint in
the target of an NTAuth leftover; the template name of a template finding; the address of a CRL that answers 404; the subnet of a missing
reverse zone. A value the user must supply is written `<REPLACE-ME:Name>` **without quotes**, so the command line cannot run until it
is replaced (PowerShell refuses the angle bracket). The screen counts them, names them, and repeats the count in the copied text.

### 12.5 Actions and their confirmation
- **Copy script** copies a short comment header (the finding, the catalog entry and its lab date, where to run, the rights, the command
  line with the values as shown, how many values are left, the review sentence) and then the script **unchanged** (the proven text is
  never rewritten: values go into the command line, not into the script).
- **Copy verify steps**, **Copy undo steps**: the text of those sections with the finding and the entry named on the first line.
- **Save as file** writes the same text as Copy script to `<run folder>\fix-scripts\<script name>-<finding id>.ps1` (only under the
  output root; refused elsewhere) and says where. It is not opened and not run.
- Each action answers in the sheet's foot (a check mark and a sentence, announced to screen readers as a live region), never with a
  system toast: "Copied the script (112 lines). 2 values are still to fill." / "Saved to ...\fix-scripts\Fix-...ps1".

### 12.6 The same in report.html and the executive summary
Each finding with a proven script gets a block "Proven fix script" in the report's own style, in the order of 12.3 (what is wrong is the
finding itself; why; why the fix works; safety; risk and restart; rights and place; values and the command line; the script in a
`<pre>`; verify; undo; the lab dates and the honest line). The report is one offline file without scripts of its own, so there is no
copy button: the text is selectable. The executive summary says "n findings have a proven fix script" (or says that none has).

### 12.7 States of the sheet, accessibility, limits
- Loading is not a state: the sheet's content is plain text from the catalog and opens in one step (measured in section 7).
- Error: an entry that cannot be shown (the catalog failed to load) gives the guided-steps state and a line in the run log; never a
  half-filled sheet.
- Every control has a plain-language name ("Copy the fix script", "Save the fix script as a file in the run folder", "Close the fix
  script"); the script box is named "Fix script text"; pills are icon and word; the three value kinds are words; high contrast uses the
  theme keys; nothing moves (the sheet appears with the palette's fade, skipped with reduced motion).
- Not in this version: typing values in the window (the user replaces the placeholders in their own editor), and running anything.

### 12.8 As built (GUI-2, 2026-11-30): what differs from the design above, and why
- **The script text is never rewritten.** Values go into the command line of "Run it like this" and into the comment header of what is
  copied or saved; the proven script below is the catalog's text, with every line ending CRLF (a test compares them).
- **Placeholders are not editable in the window.** A value the run cannot know is written `<REPLACE-ME:Name>` and counted; the user
  replaces it in their own editor. An editor inside the sheet is in the ROADMAP.
- **A value is filled only from a field the catalog names** (`FillFrom`: the finding's target, endpoint or message, with an exact
  pattern). Nothing is derived, split or guessed: a DNS alias is not cut into zone and name, for example.
- **The window matches findings against the catalog it ships**, in the background (one job after the results are on show); ids stored
  in an older results.json are not trusted.
- **Saving** writes `<run folder>\fix-scripts\<script name>` as UTF-8 with a byte order mark, through the window's guarded writer
  (inside the output folder or nothing). The file is not opened and not run; the sheet says so.
- **The palette** offers the finding before its fix script for the same words; "fix script" brings the scripts up.
- **The note about `<REPLACE-ME:Name>`** is shown only when the command line holds one (round 1).
- Not built: a "several scripts" chooser with a comparison (the card lists each script with its own Open button, which is enough for
  the two-script cases in the catalog).

### 12.9 FINISH-1 (2026-12-05): a script only for a confirmed cause (replaces what 12.1 to 12.8 say where they differ)
Design and rules: `docs/FIX-MODE.md` section 12 (owner decisions D23 to D26). Status: fixed, awaiting final verification.
- **Words.** "Proven fix script" is gone from every screen. The card's heading is "Fix script for a confirmed cause"; "proven in a
  lab" stands only with the lab date. The chip, the Overview line, the palette, the summary and the report count findings that are
  offered a script, and nothing else.
- **The card (states).** One or Several: each row says first "Repairs: <cause>" and "Confirmed by this run: <evidence>", then
  "Optional" when the finding is a note, the removal line when it is a removal script, then the script's title, pills, lab date and
  Open. With several rows nothing is preselected and nothing opens "the first" (card, palette, `fix:<finding>`): a notice sends the
  user to the list. Quiet lines, no button: a script under revision ("No fix script is offered for this finding. A proven script for
  this problem is being revised. Use the guided steps below."), a cause that was not confirmed (it names the cause), guided steps
  only, nothing to repair. A withdrawn script is never mentioned. A note without an offer has no card.
- **The screen, in order.** The cause this script repairs; confirmed by this run; (a removal script: the confirmation box); what is
  wrong; why it happens; why the fix works; what the script refuses to do; risk and restart; how to undo; what your security
  software may report; rights; where to run; values; command line; the script; how to verify; lab proof.
- **Removal scripts.** A warning panel with why, the prompt, a text box and a line that says in words what is missing (a polite
  live region). The panel names what is retired, from the cause: the CA, or only an earlier installation of a CA that runs today
  (heading "Removal script: confirm that the earlier installation of the CA is retired"; box name "Name of the CA. Type <name> to
  confirm that the earlier installation of <name> is retired."). It never asks anyone to confirm that a running CA is retired
  (Part D, found with the keyboard harness). The keyboard starts in the box. Until the name is typed: Copy script, Copy command
  line and Save are disabled and the script and command boxes are replaced by one sentence; the screen model holds no script text.
  The foot answers "You confirmed that <what> is retired. Copy and Save now work." Changing the text locks it again; closing the
  screen forgets it.
- **Pills.** The risk pill is never green (Low is neutral, with the information mark); a removal script reads "Removal: High risk".
- **Measured** (`tests/Gui2.FixWindow.Tests.ps1`): opening the screen and answering the confirmation box each stay under 50 ms on
  the window's thread (median of five, layout included).

## 13. GUI-2 Parts A and C as built (2026-11-30)

**Nothing cut, nothing overlapping (Part A).** The rule: no status pill, tile label, column header or name ends in an ellipsis unless
the whole text is its tooltip and its accessible name. `tests/Gui2.Window.Tests.ps1` walks every page at the minimum size and at
1920 x 1080 and fails on a cut text without one. How each place keeps the rule:
- Hierarchy: the Status, Valid until, CRL and Templates columns are as wide as the widest cell on show (shared size), so a pill is
  never cut; one status pill in a CA's pane.
- Templates: 8 rows at the minimum size (rows of 30 px, one-line notice, the legend behind a button below 700 px); a template name
  wraps to a second line; in the wide layout the name column is as wide as the longest name, but never wider than the room the CA
  columns leave (no sideways scroll bar with three CAs at 1920 x 1080).
- Issued certificates: a column plan shows names whole first and then as many columns as fit; a column chooser ("Columns") lets the
  user add or remove columns and go back to the plan; the "no rows" states put the reasons per CA in the details pane.
- Host names, distinguished names and OIDs break after dots and commas only; a serial number is shown in blocks of eight.
- Overview: a node cut by the top edge of the map card is not drawn; the headline detail is short sentences.

**The weak categories (Part C).**
- *Typography:* one ramp (section 3). One label per issued tile at every width.
- *Use of space:* the hierarchy shows four "At a glance" cards under its rows when a small estate leaves room on a tall window (the CA
  certificate that runs out first, CAs that need attention, CRLs, templates); each card selects what it names; a CRL that was not
  checked is never counted as healthy. PKI services lay their cards out in two columns when the list is at least 900 px wide, in
  reading order, balanced by what each card holds. The Learn detail keeps a 760 px measure. The limits of a run are lines of their own.
- *Polish and consistency:* the issued tile that is the filter on show is marked (accent edge, soft fill, "Selected" for a screen
  reader); "Next 60 days" says in its tooltip and name that it includes the next 30; the Overview's CA cards say "9 years left" as the
  hierarchy does; a template fact the results do not hold says "Not in this run's data"; the hierarchy has an Issued column whenever
  the option was on, also when no CA could be read ("Not read", with the reason); the note under the score says only "Partial: not
  enough was checked to call it healthy" and how many checks ran (the reason is in the headline beside it and in the tooltip).
- *Delight and engagement:* "Show on the map" in a CA's pane and **M** on a hierarchy row open the Discovery map on that CA, selected
  and in view; the palette ranks the entries of the page it was opened on first among equally good matches (a finding on Findings, an
  object on Objects and on the map, a CA or template on this page), and opens with the page's own commands; a command of the window
  never ranks behind them. No motion was added (reduced motion needs no new case).

### 13.1 FINISH-1 Part B (2026-12-05): what changed on screen, by AUDIT-6A finding

Honesty first (each has a test that fails on the old behaviour: `tests/Finish1.*.Tests.ps1`):

- **Score (B1, D27).** A score computed without the administrator-only checks is shown as partial and names what was not read
  (GUI-EXPERIENCE section 6).
- **Issued certificates (A6A-35, A6A-06).** A filter chosen before or while the rows load is applied to the rows, not only to the
  chip. "Not read" gives the reason the run recorded, one word per state, in the hierarchy, the summary and the state pane.
- **Overview map card (A6A-03).** The card shows a subset in which every link has both of its ends; no node is cut at an edge; the
  button says "N of M objects are on this card".
- **Verdicts and areas (A6A-08, A6A-04, A6A-09).** No verdict says "nothing is failing yet" beside a failure. The CA-side settings
  are listed under "CA hierarchy" in the coverage. An enrolment that failed on this computer counts in "Enrollment services".
- **Roots (A6A-05).** A self-signed certificate in AD with no CA of this forest under it is a "root published in AD", not "your
  offline root, expected off".
- **One state per CA (A6A-13).** The Objects page uses the hierarchy's rule: an optional read of the CA database that was not made
  is listed and counted, and is never the CA's status.
- **Template matrix (A6A-14, A6A-21).** "With findings" counts every row whose Findings cell warns. With one CA chosen, that CA's
  column is the first CA column; "All" puts the columns back.
- **One code for the missing reader (A6A-20).** "Could not check" in both reads of the CA database.

Layout:

- **Findings at a short window (A6A-11).** When the Findings panel is lower than 520 px the status chips and the three lists are
  behind one "Filters" button beside the search box; the grid then shows eight findings or more at the minimum size. The button
  says how many filters are on ("Filters (2 on)"), also to a screen reader, so a filter that is out of sight is never silent.
  On a taller window nothing changes. Decision: a button, not one scrolling row of chips: a row that scrolls sideways hides chips
  without saying so, and the lists would still need a second row.
- **Severity column (A6A-12).** 118 px where the message keeps its room (the grid 900 px or wider): "Review required" is whole. On
  narrower grids the cell ends in an ellipsis and the tooltip has the whole word.
- **Read-only value boxes (A6A-18).** They stay Tab stops (their text can be selected and copied) and now show the focus ring.
- **Discovery map at a short window (A6A-15).** A map taller than its view opens on its CAs: at its top while every CA is on show
  from there, else centred on them with the first CA whole. A map drawn before its page was first shown is now fitted when the
  page gets its size (it opened at 100 %, top left). Still open: at the minimum size the view is about 310 px high, so the zoom
  bar and the mini-map still lie over the lower right corner of the map.
- **Fix-script screen (A6A-16).** Closed by Part A: "How to undo" follows "Risk and impact", before the script.
- **Small things (B3: A6A-28, 30, 36, 37).** One sentence for "component missing"; the "Sure" header explains its marks; F6 from a
  grid lands on the first control of the details pane (the pane is named "Details"); the three template chips are palette entries.

Responsiveness:
- **The 50 ms rule on every show (B4, A6A-34).** `tests/Finish1.StageTimes.Tests.ps1` shows an estate of real size (245 findings,
  300 objects) ten times and keeps every sample of every step on the window's thread. Before: Findings 157 to 175 ms, Objects 137 to
  142 ms, Services 143 to 168 ms on every show (the audit's numbers). Cause: the Findings and Objects views were given a PowerShell
  row predicate and then refreshed three times (filter, two sort or group lines), each a call per row; the service cards were worked
  out on the window's thread. Now: the views carry a predicate only while a filter is on and are set up in one refresh; the cards
  and the three filter lists come from the background worker; the chips are counted in one pass. Worst of ten shows: Findings
  25 ms, Objects 9 ms, Services 19 ms, Tree 17 ms, Timeline 10 ms, Pki 3 ms.
- **Still above the rule, and said so (found with B4, not in the audit).** The Overview itself is built on the window's thread when
  the results of a run appear: the graph index (about 120 ms), the summary (about 590 ms), the score (about 100 ms) and the actions
  (about 470 ms) for that estate, about 1.4 s in all, once per run; a live run also reads the object graph back from results.json
  first. What a user notices: at the moment the results appear the window does not answer for that long (keys and clicks are kept
  and handled afterwards; the progress bar stands still). Why it is not fixed here: the four computations are pure and belong in the
  background worker, but the code that follows the show (status line, toast, celebration) and the tests read the summary the moment
  the show returns, so the end of a run has to become a two-step hand-over. That is one change of its own, listed in ROADMAP; the
  test bounds the pause (4 s) so it cannot grow unseen. Typing in a filter still runs the predicate once per row (about 0.2 ms a
  row: 50 ms at 250 findings, more above).
  **FIX-6 D5 (2026-12-06), awaiting final verification:** done. A deferred show asks the background worker for the Overview's pure
  part (`Invoke-MspkiGuiStageJob`, stage Overview; `Get-MspkiGuiMissionData`) and returns at once; the answer is applied in one step
  (FIX-7 V1-30, measured: median 53 ms, worst 61 ms on that estate; median 46 to 48 ms, worst 57 to 58 ms on the real lab files; so
  above the 50 ms rule, the stated exception of REQUIREMENTS 11.11, bounded at 150 ms in the suite) unless a newer show came since, and what was on screen stays until then. The status line says
  "Working out the results..."; the "Finished" line, the toast and the celebration follow the Overview (`Complete-MspkiGuiRunShown`).
  The live run's read-back of the object graph is still on the window's thread.
## 14. Views from the old tool: one built, four backlog (FIX-5 C2 data; FINISH-1 Part C, 2026-12-05)

### 14.1 The "Addresses" view (parity PW-3 and PW-4, rows 4 and 5). Built in FINISH-1 Part C. Fixed, awaiting final verification

**The question it answers:** "Which addresses does this PKI publish, did the run reach them, and at which layer did one fail?" It
reads `Inventory.EndpointTable` (DATA-MODEL); the worker makes the table, so the window's thread only binds it.

- **Where it lives.** The fourth view of the "CAs and templates" page (Hierarchy, Templates, Issued certificates, Addresses): the
  addresses are what the CAs write into certificates and what Active Directory names for them. No new page.
- **What it shows.** A summary line (addresses, contacted, failing, with a warning, not contacted). A table, the worst first: Address,
  Kind, Result (icon and word), then DNS, TCP, TLS, HTTP and Content as "OK", "Failed", "Refused", "Warning" or a dash (not tested),
  then "Found in". The table shows the columns that fit its width and never scrolls sideways: at the minimum size Address, Kind and
  Result; the layers from about 940 px; "Found in" from about 1260 px. The details pane beside it always has everything: the host as
  title, the whole address (selectable), the result, where the run found it, what each layer saw, and its findings as links.
- **Filters.** Search (every word must be in the address, kind, where found, CA or status code), Kind, Result, and the chip "Not
  contacted". A native row filter: no script runs per row. "Showing N of M addresses" is always true to the rows.
- **States.** Populated; no match ("No address matches", with "Clear filters"); empty ("This run found no address"); older results
  file ("This results file has no address table", what to do; the filters and the footer are hidden). Loading: none (the table
  arrives with the page's data). Needs rights and component missing do not apply: the table is built from what the run already read.
- **Keyboard.** The view is a segment of the page's switcher (arrow keys); Ctrl+F lands in its search; Esc clears the search; F6
  walks table and pane; Ctrl+C copies; Ctrl+K has "Addresses: all", "Addresses: failing" and "Addresses: not contacted".
- **Copy and CSV.** One selected row copies as the address alone ("Copy address"); several rows as tab-separated text with a header;
  the pane's Copy starts with the address. "Export CSV" writes the rows on show into the run's folder (addresses-view-<time>.csv).
- **Accessibility.** A row is read as "address, kind, result"; a cell as "column: value"; the result is a word, never colour alone.
- **Explain mode** underlines AIA, CDP, CRL, OCSP, CES, CEP, NDES in the view. **The 50 ms rule, measured** (47 samples on the
  sample: typing in the search, the lists, opening a row with its layout, switching the view): median 13 ms, worst 35 to 45 ms.
- **Not built:** "Check again" for one address (it needs the engine in the window's worker for one bounded probe), and the list
  filling live during a run ("what this run will contact"). Both are in ROADMAP.
### 14.2 Still backlog: data ready, no screen (FIX-5 C2; order of use decided in FINISH-1: this computer, rights, CA certificate dialog, run options)

- **CA certificate dialog (parity PW-1, rows 1, 7, 11).** A "Show certificate" action on a CA card, a hierarchy row and a CA certificate in
  Objects opens the Windows certificate dialog for the public `.cer` file the run saved beside results.json (`Inventory.CaCertificateFiles`:
  thumbprint, CA name, file name). Nothing is written by the window; "Save as" offers only the run folder. When the file is missing (an older
  run), the action says so instead of opening an empty dialog.
- **This computer (parity PW-6, row 8).** A section of the Objects page (or its own view) over `Inventory.LocalCertificates`: subject, the CA
  that issued it, template, valid to and days left, store and how it got there, soonest expiry first; expired and "within 30 days" as chips;
  the certificate dialog for a row (public part only).
- **Run options (parity PW-7, row 10).** The threshold parameters (CA certificate warning and critical days, CRL warning and critical percent
  for root and issuing CAs, the CRL publication grace minutes) with their defaults, for this session only (never saved); the values a run
  used are in `RunInfo.Parameters` and are shown read-only for a loaded run.
- **Which right unlocks which check (parity PW-8, row 13).** A Learn topic built from `src/Knowledge/Rights.psd1` and the run's coverage:
  check, what it needs, who has it by default, whether a normal user is expected to complete it, and what happened in the run on show.

## 15. The "Decommission readiness" view (BUILD-3 F3 data; built in FINISH-1 Part C, 2026-12-05). Fixed, awaiting final verification

**The question it answers:** "Can I retire this CA?" It reads `Inventory.DecommissionReadiness` as the run wrote it (DATA-MODEL) and
changes nothing; it has no button that changes anything and no wizard.

- **Where it lives.** A view inside the details pane of the "CAs and templates" page (no new page, no new tab): the CA's pane has the
  link "Can I retire this CA?" under "Open the CA object" and "Show on the map"; the palette has one entry per CA, "Can <CA> be
  retired?" (words: retire, decommission, remove, migrate). The palette route selects the CA in the hierarchy first, so the list and
  the pane agree and "Back to <CA>" returns to the CA. A name that is only an unknown issuer has no such link.
- **What it shows, in this order.** The title "Can <CA> be retired?"; the verdict as words in a pill ("Not ready", "Ready except for
  the listed items", "Nothing found": the report's words), with a second pill "N parts not checked" when a part a user can close is
  missing; the meaning of the verdict in one sentence, ending "This page changes nothing". Then one section per kind that blocks
  (valid certificates: count, last expiry, one line per template, and a link to the Issued certificates table filtered to this CA;
  CA certificates it issued, each a link to that CA; templates only it publishes, each a link to the template; this computer's
  certificates; services, with the finding that saw each one), each closed by the advice for that kind. Then the clean-up (directory
  entries, with "keep it until <date>" on AIA and CDP). Then "What could not be checked". Then "How a retirement goes" (the staged
  plan in six clauses) and where the same list is on disk (decommission-readiness.csv, the report).
- **States.** Populated (the three verdicts). Partial: every unread part is one line with a plain state word and the one action that
  closes it: "Needs rights" (run as an account that may read the CA), "Component missing" (run on a computer with the CA database
  reader), "Not asked for" (turn on "Also read what each CA has issued"), "Not readable from here" (a CA that is not an Enterprise CA
  of this forest: look on the CA), "Stopped at the time limit", "Run was cancelled", "Not read"; and always "Outside this tool"
  (certificates on other computers, Group Policy). No parameter name is shown: users only use the window. Empty: a result without the
  readiness, or a run that was asked about other CAs, gives "Not worked out", says why, and gives no verdict; so does a CA the
  run holds no data on (an offline root known only from a chain): the pane says for how many CAs the answer was worked out, that
  this one is not among them, and that running again will not change it (Part D). Loading: none; the data
  is in the result and the pane is built in one step (measured below).
- **Keyboard.** F6 from the hierarchy into the pane, Tab to the link, Enter; Back (the pane's first control) returns; every link in
  the view is a button in the tab order. Ctrl+K, "retire", Enter does the same from anywhere.
- **Accessibility.** The verdict is text, never colour alone; the title has the automation id `PkiPaneTitle`; the link is named "Can
  I retire this CA? Decommission readiness"; items are lists read in order; no button without a name (tested).
- **Explain mode** underlines the PKI terms of the view (CRL, AIA, CDP, NTAuth, NDES, ...) as on every page. **Copy** (the pane's
  Copy button) puts the whole view on the clipboard as text. **CSV:** the run writes decommission-readiness.csv; the view says so.
- **The 50 ms rule, measured:** building the pane and laying it out, 60 samples over three CAs on the sample: median 11 ms, worst
  34 ms (`tests/Finish1.Retire.Tests.ps1`).
- **A fault found while building it.** A pane list of more than ten links (GUI-2 A1: ten at once, the rest in later steps) showed no
  link at all, because the list reached the binding inside a PowerShell wrapper. A CA with more than ten templates therefore had an
  empty "What it serves". Fixed for both panes, with a test that fails on the old behaviour.
- **Not built:** a link from "this computer's certificates" to a view of this computer's certificates (that view is in section 14).

## 16. The screens added in GUI-7 (2026-12-07): decisions

Record of decisions only. What was built, with its tests, is in `docs/GUI-7.md`.

- **No new page.** The watch-list and this computer's certificates are two more views of "CAs and templates" ("Watch-list", "This
  computer"), beside Hierarchy, Templates, Issued certificates and Addresses. They reuse the page's details pane. The ten pages and
  their shortcuts stay as they are.
- **Watch-list.** The user's own list is kept with the window settings (`gui-settings.json` under the output folder, at most 50
  addresses). Every address is read through the engine's own reader of a watched address: a host name, `host:port`, an IP address or
  an `https://` address; an address with a user name or password is refused, the box is cleared and nothing is kept. The list goes
  to a run as `-WatchAddress`. The view also lists the watched addresses of the results on show; one that is not on the user's list
  gets "Add to my list".
- **"Check again".** One address at a time, only an address on the user's own list, never while a health check runs and never while
  "Skip network" is on. It is the engine's own watch-list stage for that one address, in the background: one TLS handshake, no
  sign-in. Its result is shown on the row as "Checked again at hh:mm" and **never changes the findings or the score on show**: those
  belong to the run.
- **What an address shows.** Subject, alternative names, issuer chain with each expiry set against its threshold (server 30 days;
  the CA certificates of the chain against the issuing-CA and root-CA thresholds of this window), trust from this computer, name
  match, and every problem in words. An address that could not be read says why there is no certificate to show.
- **This computer's certificates.** A list (the soonest to expire first) with a status in words and a details pane: who issued it,
  the template, the validity, the stores and how it got there. Validity counts from the time of the run. No private key is read.
- **One sheet for three things.** The CA certificate, the thresholds and the rights table open in the same in-window sheet (the
  pattern of the fix-script screen: the keyboard goes in and stays in, Esc closes, the keyboard goes back where it was). The CA
  certificate is shown from what the run read, not in the Windows certificate dialog, so a results file from another computer shows
  the same. A renewed CA lists every certificate, the newest first.
- **Thresholds.** Nine numbers (CA certificate warning and critical days for issuing and root CAs, CRL lifetime percentages, CRL
  publication grace). They apply to the runs of this window and are **never saved** (rule 3: no configuration); a run gets only the
  values that differ from the defaults. A wrong value is marked with its reason and nothing is taken. "Thresholds this run used" on
  the Overview shows the values of the run on show, to read.
- **Which right unlocks which check.** One block per check from the checks' own required-rights data: what it needs, who has it by
  default, a badge for who is expected to complete it (normal user or administrator) and, with a run on show, a second badge for what
  happened in that run. It says in its first lines that it is not a calculation of what the account may do.
- **A results file opened from disk (D27, D28).** One slim bar over every page: "Read-only report." and one plain line, "Fix scripts
  are off, because they are offered only for a check run in this window on this computer.", with "Run the check now" as a link at its
  right. Which run it is ("An earlier run from ..., opened from a file.") shows where the window has room for it and is always in the
  bar's tooltip and accessible name. The Overview note keeps only which run is on show; its own "Run now" button is gone (one action,
  one place). The first build of the bar was two lines with a button (52 px) and cost the Findings page two of its eight rows at the
  minimum window size (AUDIT-6A A6A-11); now it is one line there (28 px) and each page gives back 20 px of margin while it shows.
- **"Confirmed through an address you listed" (D34).** A card in the finding's details reads the finding's own words and shows the
  address, the three things the run proved (or the step that failed and what was not reached), and that a listed address never adds a
  server to the run. A link opens the Watch-list. The window never writes the SCEP request paths (rule 4: one file only).
- **Minimap.** With the bar a 1360 x 860 window leaves the map a little under 420 px high. The minimap is now shown where it takes
  less than a tenth of the view (at least 720 x 340), not only from 420 high.

## 17. Keyboard order, high contrast and scaling (GUI-7 Priority 4, 2026-12-07): decisions

- **A table is one Tab stop.** Tab enters a table (Findings, Templates, Issued certificates, Addresses) on the row the keyboard was on
  last, arrow keys move inside it, and Tab or Shift+Tab leaves it. Before, Tab walked every cell of every row before it
  reached "Export filtered view" or the details. Grouped by category, the Findings table stops on each
  group's header (Space folds it) and once in each group's rows.
- **Every panel reads top to bottom.** Filters and search, then the table or list, then the footer's actions, then the details pane.
  The footers were written before the content in the layout, so their buttons used to come first. Watch-list: the box, "Add", the
  list, the actions of the selected address, its details.
- **A sheet reads content, actions, Close.** In the shared sheet and the fix-script sheet the keyboard starts in the content, goes on
  to the actions at the foot and reaches the Close cross last; it never leaves the sheet, and Esc closes it from anywhere.
- **The title bar's buttons are not Tab stops,** as in every Windows title bar (Alt+F4, Alt+Space and Windows+arrow do their work).
  The theme button is the one that is not a system command, so the theme is also three commands of the palette (Ctrl+K, "theme").
- **The read-only bar is always one line in a low window.** Below 780 px of height the date part is left to the tooltip and the
  accessible name. A 1920 x 1080 screen at 150 % scaling gives a window 720 px high or less; with a second line of the bar the Findings
  page showed seven rows there, not eight (the A6A-11 rule).
- **High contrast.** No change was needed: with the high-contrast palette every colour the new screens draw is a Windows system colour
  (checked element by element in the window test).
- **Not changed, for the owner:** the minimum height of the window (700) is higher than the work area of a 1920 x 1080 screen at 150 %
  scaling with the taskbar on show (1280 x 672). Lowering it means proving the short-window layout again (eight findings on show).

## 18. The short window and the Quantum Readiness page (GUI-8, 2026-12-11): decisions

Decisions only; what was built and tested is in `docs/GUI-8.md`. Section 17's last item ("Not changed, for the owner: the minimum
height") is decided here (owner decision D45 gave it to GUI-8).

### 18.1 The short window and the title bar
- **The minimum window is 1080 x 600.** A 1920 x 1080 screen at 150 % scaling with the taskbar gives a work area of 1280 x 672, so the
  window now fits it. Below 740 px of height every page uses a short layout: tighter page margins, no page subtitle, the environment
  as one line in the navigation pane, the map legend behind a "Legend" button. Whatever still does not fit scrolls inside its own
  panel; nothing is cut and no button leaves the window.
- **The account badge takes its colours from the palette** (three keys per theme), never a fixed colour, so in Windows high contrast
  the word, the icon and the border are system colours on a system background.
- **The minimap never covers an object.** It stands in the corner of the map that is free at the opening view; when no corner is
  free it is not shown (the zoom buttons and "Fit" stay). The opening view never cuts a node at the top edge.
- **A line that says an account needs rights names the right and where.** "local Administrators on <host>", "the Read permission on
  the CA <CA>", "CA Administrator on <CA>": the same words as the report (D69). No line says only "needs rights" or "more rights".
- **A lookalike is called a lookalike.** A certificate that only copies a CA's subject (D59) is labelled "lookalike leftover" wherever
  the window names a CA certificate's place in its CA's life; it is never listed as a generation.

### 18.2 Quantum Readiness: place and shape
- **A page of its own, tenth in the page list, before Learn.** It has no Ctrl+digit (Ctrl+1 to Ctrl+9 are taken and Learn keeps F1):
  it is reached from the page list, from Ctrl+K ("Go to Quantum Readiness") and from a line on the Overview that states the stage.
- **One scrolling page, read top to bottom, in the order a beginner asks:** where are we and what is next (the stage), when does it
  matter (the timeline), which hierarchy is which (hierarchy cards), what exactly was seen (the inventory), what to plan (plan cards),
  what the words mean (learning cards), what the run could read (classes and coverage). No tabs inside the page.
- **Planning information, apart from health.** The page says in its subtitle, on the Overview line and at its foot that it never
  changes the PKI score. It has no fix scripts and no button that copies, saves or runs one (D53).
- **The engine's words are shown as they are.** The stage, the next step, the criteria, the hierarchy fact and the cards come from
  `Inventory.QuantumReadiness`; the window computes nothing again. Display-only tidying: "3 CA host(s)" is shown as "3 CA hosts".

### 18.3 The stage
- **A stepper of four named steps** (Know, Prepare, Pilot, Transition) with the state of each in words: "Reached", "You are here",
  "Next", "Later". The heading reads "Stage 2 of 4: Prepare".
- **One next step,** in one accented box directly under the stepper: the engine's own sentence.
- **Why this stage:** the criteria of the stage reached and of the next one, each with a pill in words: "Met", "Not met", "Could not
  check", and the evidence in muted text.
- **Partial evidence is said three times, never hidden:** "(partial)" in the heading, a "Partial evidence" pill, and a box that names
  what was not read and the exact right that unlocks it (D69). The Overview line says "(partial)" too.

### 18.4 The timeline
- **2026 to 2040, one row per CA certificate, grouped by hierarchy.** Each bar is a button: Enter, Space or a click opens the CA
  certificate sheet. The bars are one Tab stop; the arrow keys move between them.
- **Two lines cross the bars:** the end of 2030 (dashes) and the end of 2035 (solid), drawn in the text colour, with the words
  "After 2030: deprecated" and "After 2035: disallowed" over the axis and the full NIST wording in the key under it.
- **Colour is the third signal, not the first.** A quantum-vulnerable bar is pale up to 2030, stronger to 2035 and red after it; the
  same fact is also in the two lines, in the "Valid after 2030" or "Valid after 2035" pill beside the bar, and in the class written
  with its icon under the name. Every bar has an outline in the muted text colour, so its start and end never depend on a fill.
- **A bar that leaves the axis says so in words** ("valid until 10 Jan 2045 (beyond 2040)"); a certificate wholly outside the axis has
  no bar and one sentence.

### 18.5 Hierarchies
- **One card per hierarchy, side by side** (two columns from 892 px of page width, one below). The one fact is a pill in words:
  "Classical", "Mixed", "Post-quantum" or "Not classified", with one sentence that says what it means, and the weakest link by name.
- **The chain as chips, root first, indented by depth.** A chip names the CA, its role, its key and signature, and its class with an
  icon; it is a button that opens the CA certificate sheet.

### 18.6 The inventory
- **One table, one Tab stop,** with a search box (Ctrl+F) and four filters: class, algorithm family, hierarchy, found at. The line
  under it says "Showing 12 of 32 items"; "Clear filters" brings everything back; "nothing matches" is said in the table's place.
- **Sorted from the keyboard without a column heading:** a "Sort by" box and an order button in the filter row do what a click on a
  heading does, and each follows the other. The table opens sorted by class, post-quantum first.
- **Columns fit the page and the data; the table never scrolls sideways.** Key and signature get the width of their longest text (a
  post-quantum key shows its level, D51). On a narrower page the columns leave in this order: Found at, Hierarchy (each has a
  filter), Item. Without the Item column the name cell says the kind of item ("CRL"). The row's tooltip and spoken name keep
  everything.
- **A row is named by its own subject,** not by the CA it was found for. A post-quantum or composite row reads "not affected" in the
  "2030 and 2035" column, never a blank.
- **Export CSV and Export JSON write the whole inventory** (not only the rows on show) with the engine's own converters into the
  run's folder, under a new name with the time, and say where.

### 18.7 Cards and sources
- **A plan card per Quantum Readiness finding:** its id, what was found (six items at most, then "and N more"), why it matters, what
  to plan, and "Open the finding".
- **A source is copied, not opened.** The window opens no browser; selecting a source copies its address and a notice says so. The
  label above the sources says "select one to copy its address".

### 18.8 States
- **No results yet:** the page says what it will show after a run.
- **Results without the section** (an older file, or a run that stopped early): one plain title and sentence; the Overview line is
  not shown; nothing is exported.
- **A results file opened from disk** is shown as any other results (the page has nothing to switch off).
