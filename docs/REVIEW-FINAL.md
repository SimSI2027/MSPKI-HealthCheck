# Final independent review: WPF app and demo site (2026-11-28)

Reviewer stance: an outside, demanding reviewer for a Fortune 500 customer about to roll this out to its admins. The builder scored its own
rounds and closed REVIEW-GX itself, so this review assumes every "Fixed" and every "PASS" was generous until a fresh frame proved it.
Scores use the upgraded rubric (`docs/GUI-DESIGN.md` §6): 1-10 per category, PASS needs every category at 8 or more and no defect a Fortune
500 customer would notice. No product code was changed; every frame and capture stays under `out\review-final\` (not committed).

**Verdict in one line:** the engine and the window are close, but **not ready for human testing yet**. Four defects tell a reader more than
the run knows (F-01, F-02, F-03, F-06), and the demo site has no way to get the tool (F-04). All are cheap to fix. Details and the gate are in §8.

## 1. What was rendered and checked

### 1.1 WPF window (fresh `-Snapshot` sets on commit c59863f; 1,157 frames)
| Set | Data | Theme | Size | Notes |
|---|---|---|---|---|
| A | Alcyone `expired-crl` (earlier run) + 3-run demo history | light | 1360 x 860 | every page and state of the snapshot tool (74 frames) |
| B | same | light | minimum (1080 x 700) | |
| C | same | light | 1920 x 1080 | |
| D | same | dark | minimum | |
| E | same | dark | 1920 x 1080 | |
| F | same, **reduced motion forced** | light | 1360 x 860 | build frames must show the final state |
| G | `off-network` (laptop away from the office, current engine) | light | 1360 x 860 | the new local-evidence-only state |
| H | `off-network` | light | minimum | |
| I | `off-network` | dark | 1920 x 1080 | |
| J | `off-network`, reduced motion | dark | minimum | |
| K | `rpc-denied` (permission denied / RPC refused) | light | 1360 x 860 | |
| L | generated LARGE estate (12 CAs, 247 objects, an unread CA) | dark | 1920 x 1080 | |
| M | LARGE estate | light | minimum | |
| N | `healthy` | light | 1360 x 860 | |
| O | no results: welcome, options, running, run ended without results, log | light | minimum | |
| P | no results | dark | 1920 x 1080 | |
| Q, R | `baseline`, `ndes-found` | light | 1360 x 860 | |

Each set includes: welcome, options, live run at 6/28/55/86 %, live motion, build frames, finished, partial (cancelled), no CA, error, Explain,
tour stops 1-4, Findings (list, grouped, no match, walkthrough, causes, a check marked), palette (open, search, no match), toasts, map (all
13 frames), Timeline (7), History (3), Learn (3), Run log, Objects (5), PKI services (3) and the high-contrast mapping frame. Executive
summaries were written for `off-network`, `healthy` and `rpc-denied` and read as text.

### 1.2 Demo site (live, https://simsi2027.github.io/MSPKI-HealthCheck/, commit c59863f)
Headless Edge captures of Home (light, dark), Healthy, Expired CRL, CA read refused, Laptop away, Findings, Map, How this demo is made, an
unknown route, and phone-width captures (540 px: Home, Laptop away, Findings, Map). Static HTML, `app.js`, `scenarios.json` and every
scenario's headline read from the live files. Asset status codes and sizes measured.

### 1.3 Limits (the same as REVIEW-GX, still not lifted)
- **Keyboard:** no frame shows a focus ring on nav, buttons, chips or pane links. Theme.xaml defines focus styles (27 setters), but WPF draws
  them only after real key input, which the off-window snapshot cannot send. The keyboard walk below follows the documented key map.
- **High contrast:** frame 90 is still this computer's normal SystemColors mapped onto the palette, not a Windows high-contrast theme.
- **Maximised** on a physical 1920 x 1080 screen and 150 %/200 % were not re-rendered (GX6/GX7 did them on the builder's side).
- **No-JS capture:** headless Edge (new mode) ignored `--disable-javascript`; the no-JS verdict rests on the static HTML, which is conclusive.
- Tooltips and hover cards are separate windows and appear in no PNG.

## 2. Scores per page (WPF)
"-" = not applicable. Scores below 8 are what keeps each page from a PASS.

| Page / state | A1 | A2 | A3 | A4 | A5 | A6 | A7 | A8 | A9 | A10 | B1 | B2 | B3 | B4 | B5 | C1 | C2 | C3 | C4 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Welcome (1360 / 1920) | 8 | 8 | 8 | 9 | 7 | 8 | 8 | 8 | - | 8 | 9 | 8 | 8 | 8 | 8 | 7 | 6 | - | 8 |
| Welcome (minimum) | 7 | 8 | 8 | 9 | 7 | 8 | 8 | 7 | - | **5** | 7 | 8 | 7 | 8 | 8 | 7 | 6 | - | 7 |
| Running (live) | 8 | 8 | 8 | 8 | 8 | 8 | 7 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 9 | 9 | 8 | 9 | 9 |
| Finished, at risk (expired CRL) | 9 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 9 | 8 |
| Finished, healthy | **5** | 8 | 8 | 8 | 6 | 8 | 8 | 7 | 7 | 7 | **5** | 8 | 8 | 8 | 8 | 7 | 6 | 8 | **5** |
| Partial (cancelled) | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 7 | 8 | 8 | 7 | 8 | 8 | 7 | 8 | 8 | 7 | 8 | 7 |
| No CA found | 6 | 8 | 8 | 8 | 7 | 8 | 8 | 6 | 7 | 8 | 6 | 8 | 7 | 7 | 8 | 7 | 6 | - | 7 |
| **Away from the office (local evidence only)** | 8 | 8 | 7 | 8 | 6 | 8 | 7 | **5** | 6 | 7 | 7 | 7 | 7 | 7 | 8 | 7 | 6 | 8 | 6 |
| Permission denied (CA read refused) | 7 | 8 | 7 | 8 | 8 | 8 | 7 | 7 | 7 | 8 | 7 | 8 | 7 | 7 | 8 | 8 | 7 | 8 | 7 |
| Run ended without results (1920) | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | - | 8 | 8 | 8 | 8 | 8 | 8 | 7 | 7 | - | 8 |
| Run ended without results (minimum) | 6 | 8 | 8 | 8 | 6 | 8 | 8 | 6 | - | 6 | 7 | 7 | 7 | 6 | 8 | 6 | 6 | - | 6 |
| Findings + walkthrough | 8 | 8 | 7 | 8 | 7 | 8 | 8 | 8 | 7 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | - | 8 |
| Findings (minimum) | 7 | 8 | 7 | 8 | 6 | 8 | 8 | 8 | 6 | 7 | 7 | 8 | 7 | 8 | 8 | 7 | 7 | - | 7 |
| Discovery map (Alcyone) | 8 | 8 | 8 | 8 | 7 | 8 | 8 | 8 | 7 | 7 | 8 | 8 | 8 | 8 | 8 | 9 | 9 | 9 | 9 |
| Discovery map (LARGE) | 6 | 7 | 7 | 8 | 6 | 8 | 8 | 8 | **5** | 6 | 7 | 7 | 7 | 8 | 8 | 7 | 6 | 8 | 6 |
| Timeline | 9 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 9 | 9 | 9 | - | 9 |
| Timeline (away from the office) | 7 | 8 | 8 | 8 | 6 | 8 | 8 | 6 | **5** | 7 | 7 | 7 | 7 | 7 | 8 | 6 | **4** | - | 6 |
| History | 9 | 8 | 7 | 8 | 8 | 8 | 8 | 8 | 7 | 7 | 8 | 8 | 9 | 8 | 9 | 8 | 9 | - | 8 |
| PKI services (away from the office) | 7 | 8 | 8 | 8 | 7 | 8 | 7 | 6 | 7 | 8 | 7 | 8 | 7 | 6 | 8 | 7 | 6 | - | 7 |
| Executive summary (expired CRL, GX10) | 8 | 8 | 8 | 8 | 8 | - | - | 8 | 8 | 8 | 8 | 8 | 8 | - | - | 7 | 8 | - | 8 |
| Executive summary (away from the office) | 6 | 8 | 7 | 8 | 6 | - | - | **4** | 6 | 7 | **5** | 8 | 7 | - | - | 6 | 5 | - | **4** |
| Explain mode, Learn, tour | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 8 | 7 | 8 | 8 | 8 | 8 | 8 | 8 |
| Dark theme (all pages) | same as light within ±0; no theme-specific defect found | | | | | | | | | | | | | | | | | | |
| Reduced motion (F, J) | every build frame shows the final state at once, nothing half-drawn: **C3 9** | | | | | | | | | | | | | | | | | | |

**Genuinely strong:** the expired-CRL Overview ("Held down by Revocation (4)", Observed only where evidence backs it), the error state at
1920 (meaning, ranked causes, read-only checks, three buttons), the walkthrough opening on the first cause with the real URL filled in, the
Timeline, History, reduced motion and the dark theme. REVIEW-GX's Blocker (D-01) is honestly fixed.

**Weak:** every state that is *not* the happy demo path. The healthy run contradicts itself, the away-from-the-office run shows zeros where
it knows nothing, and the cancelled run shows green 100s for areas it may never have reached.

## 3. Journeys J1-J6 (mouse and keyboard)
| Journey | Mouse | Keyboard (documented key map; focus visuals unproven, §1.3) | Verdict |
|---|---|---|---|
| J1 First run | Welcome names what it does and never does; one filled Run. At **minimum size the Run button is cut by the window edge** (F-10); the toolbar Run is still visible. After the run, "Held down by" explains the score. | F5 or Ctrl+K "run". | met at 1360/1920; partly met at minimum |
| J2 Is my PKI healthy? | Expired CRL: answered in 3 s. **Healthy run: the headline says "needs review" beside a green 100 "Healthy"** (F-03). Away from the office: the headline is right, but the tiles below say 0 CAs, 0 addresses "none with problems" (F-02). | Ctrl+1. | **not met** for healthy and away-from-office runs |
| J3 Why, and what do I do? | Action, then the pane opens on cause 1 with Copy beside the check: 2 clicks, no scroll, real URL in `certutil -URL`. In the error state, `<DomainDnsName>` stays a placeholder although the domain is known (F-25). | Ctrl+K, text, Enter, F6, Tab to Copy. | met |
| J4 What changed? | Ctrl+7 opens on show vs previous; Compare on another run. The change lines still show raw ISO times and "CA property BaseCRL[1]" (F-17, F-39). | Ctrl+7, Tab, Enter. | met |
| J5 Explain this | Explain underlines the area names; "Observed", "Not scored", "Discovery coverage", "domain controller", "autoenrollment", "CRL" in action titles are not explained (F-38). | F1. | partly met |
| J6 Report for my boss | Executive summary is 1 click under the ring. For the away-from-office run it states six times "No finding in this run belongs to this area" while listing 3 Directory findings (F-01); the healthy summary prints "Healthy" and "Needs review" together (F-03). | Ctrl+K "Executive summary". | met for clicks; **not met** for honesty |

## 4. REVIEW-GX "Fixed" items re-checked
Each item was looked for in the new frames. "Verified" = the frame proves it. "Partly" = fixed where the builder looked, not everywhere.
"Reopened" = a fresh frame contradicts the fix.

| ID | Re-check | Evidence |
|---|---|---|
| D-01 | **Verified** | "Hint: the finding is about a CRL" is muted; "Observed" appears only on rows with backing evidence (A-23, G-10). |
| D-02 | **Verified** | Info bar above the hero, "As of" in the headline (all sets). |
| D-03 | **Verified** | Lock + "Could not check" in chips, tiles, coverage; skip glyph E893 for true Skipped. |
| D-04 | **Verified** | Chips wrap at every size. |
| D-05 | **Partly** | No horizontal scroll and readable names, but at 1360 and minimum three different CRL copies read "Alcyone Meridian Iss…" / "Base CRL of Alcyone Meridian…" identically: the qualifier is cut off (F-16). |
| D-06 | **Verified** | Pane only with a selection; one filter row; zoom bar beside the minimap. |
| D-07 | **Verified** | `frames.csv` page per frame; partial and no-CA frames show a settled ring. |
| D-08 | **Verified at 1920** / Partly at minimum | Causes, checks and three buttons; at minimum the card starts at the bottom edge and the buttons are below the fold (F-10). |
| D-09 | **Reopened** | LARGE at 1920 (L-30): about 200 links still form a dense band between the issuing CAs and the groups; labels at 84 % are about 9 px; the last group is cut by the bottom edge (F-13). |
| D-10 | **Verified** | Zenith "Seen or named in 1 place · Named here · AD". |
| D-11 | **Partly** | Pane titles carry the qualifier; the map still shows six identical "service.svc" nodes per CA host in the healthy and baseline worlds, and the grid cuts the qualifier (F-12, F-16). |
| D-12, D-13 | **Verified** | Common names in titles; Technical id is the last property. |
| D-14 | **Partly** | Tiles are sentence case, but the headline says "2 failed" (§9: failing), the CA-certificates tile says "historical" (§9: replaced), and category tokens leak ("ADDependency", "LocalEvidence", "WebEnrollment host") (F-15). |
| D-15, D-16 | **Verified** | CRL glyph EA41; palette rows typed. |
| D-17 | **Verified** in the walkthrough | `certutil -URL "http://pki…/Alcyone Meridian Issuing CA.crl"`; placeholders remain in the error-state causes (F-25). |
| D-18 | **Verified** | Pane opens on cause 1; finding text folds with Show more. |
| D-19, D-21, D-22, D-23, D-24, D-25, D-26, D-27, D-28, D-29 | **Verified** | Seen in A/B/C/O frames. |
| D-20 | **Reopened** | Away from the office: four rows "Finding the forest and domain controller" with `System.Runtime.InteropServices.COMException 0x8007054B: …`; CA read refused: "… -> Failed 0x800706BA in 25 ms (The RPC server is unavailable.) did not work (0x800706BA)". Only 2 of 7 rows have "Why and what to do" (F-09). |
| D-30 | **Reopened** | CA card "Certificate expires 2029-03-04"; Where this exists "valid until 2028-05-19T09:51:00Z"; History change line "(2026-11-17T08:00:00Z)"; site footer "demo clock 2026-11-20T09:00:00Z" (F-17). |
| D-31 to D-45 (except D-34, D-38, D-43) | **Verified** where a frame shows them | D-36 exit code not on the Overview; D-35 no count on welcome; D-37, D-41, D-44 seen in tree/timeline/services. |
| D-34 | Not re-provable | Needs a live click path; covered by the builder's real-window test. |
| D-38 | **Partly** | The map node ring is solid; focus on nav, buttons, chips, links is still unproven (§1.3). |
| D-43 | **Verified** | Findings dot on the compact nav icon. |
| D-49 | **Verified** | "What it never does" line. |

### D-46 and D-47 (still open): recommendation
- **D-46 (link under Zenith's label): raise to Medium and fix now.** At 1920 the amber root-to-"Lodestar Root CA.crl" link leaves the CA
  column exactly at the end of "CA on issuing-ca2 · not read", so it reads as *Zenith publishes the root's CRL*. That is a false relation,
  not a cosmetic one. Cheap fix, no routing engine needed: give every node label an opaque plate in the canvas surface colour (2 px padding,
  drawn above links), and start a link that skips a column from a waypoint in the free band between that column's nodes. Add a test that no
  link segment intersects a label box other than its own ends.
- **D-47 (links coloured before their nodes are graded): keep as Polish, fix in the same pass.** Set each link's colour animation
  `BeginTime` to its target node's grading time (both are already in the replay sequence), so a link never says "failing" before the node
  does. With reduced motion nothing changes. Accept it in writing if the replay is not touched again before release.

## 5. Honesty sweep (degraded runs)
Every headline, score note, summary card, tile and empty state was read in: no AD (away from the office), no RPC / permission denied
(`rpc-denied`), partial (cancelled), no CA, healthy-with-gaps, run ended without results. What the app claims beyond what the run knows:

| # | Where | Claim | What the run knows | Defect |
|---|---|---|---|---|
| 1 | Away from office: KPI tiles | "0 Certification authorities · Enterprise CAs found in Active Directory"; "0 CA certificates · 0 current, 0 historical"; "0 Published addresses · none with problems"; "0 Certificate templates" | AD was never read; the map on the same page shows two CA certificates; an LDAP-only CDP *was* found | F-02 |
| 2 | Away from office: executive summary | Every area "No finding in this run belongs to this area" | Directory holds 3 findings (listed below it); areas are unscored because AD was not read | F-01 |
| 3 | Away from office: PKI services | "Not checked in this run · No check in this run covered it (for example network checks turned off, or a cancelled run)"; header "no service has a finding that needs attention" | The reason is that AD could not be read; nothing could have a finding | F-08 |
| 4 | Away from office: Timeline | "Runs out first: CA certificate · Meridian Issuing CA, expires in 1 year 5 months" | This computer's own certificate runs out in 11 days (the scenario's main finding); rows also say "No dates in the results" next to "Expires in 2 years 3 months" | F-07 |
| 5 | Healthy run | Headline "needs review"; band "Healthy"; ring 100; executive summary prints both | 2 checks were refused or unsupported for a standard user; nothing needs action | F-03 |
| 6 | Cancelled run: area rows | "Directory 100 ✓", "Enrollment services 100 ✓" ("All checks passed") | The run stopped; later stages of those areas may never have run. Only the overall pill says partial | F-06 |
| 7 | Any completed run with gaps and no action | "Everything checked is healthy." (headline rule ignores Partial) | some checks could not run | F-06 |
| 8 | No CA found | Headline "No Enterprise CA was found" and no score | 3 critical findings about CRLs still listed below | F-20 |
| 9 | CA read refused | Headline names an LDAP-publication warning | A whole CA could not be read; only the small "Partial score" pill says so | F-21 |
| 10 | Site, away from office | "Not scored" and "Partial: 4 checks could not run, so the score covers only what was checked" | There is no score to cover anything | F-22 |
| 11 | Site, How this demo is made | "Nothing on this site is written by hand" | Card summaries and the intro are hand-written; results are not | F-26 |
| 12 | Site, Home | "Each changes one thing in the same simulated estate" | Healthy and Mixed change many things | F-26 |

Checked and honest: the away-from-office headline and ring ("Active Directory could not be read, so the CAs were not checked"), the
earlier-run banner, "As of" everywhere, "Hint" vs "Observed", the error state, "Seen or named here … this results file did not record the
exact object", the executive summary's footer ("not a certification", "causes are probable, never proven").

## 6. Demo site

### 6.1 Scores per section (same rubric; desktop / phone where they differ)
| Section | A1 | A2 | A3 | A4 | A5 | A6 | A7 | A8 | A9 | A10 | B1 | B2 | B3 | B4 | B5 | C1 | C2 | C3 | C4 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Home (10-second impression) | 7 | 8 | 8 | 8 | 7 | 8 | 7 | 7 | - | 8 | 7 | **4** | 6 | - | 8 | 7 | 6 | 6 | 7 |
| Scenario Overview | 7 | 8 | 8 | 8 | 6 | 8 | 7 | 7 | 7 | 8 | 7 | 8 | 8 | - | 8 | 8 | 7 | 8 | 7 |
| Healthy scenario | **4** | 8 | 8 | 8 | 5 | 8 | 7 | 6 | 7 | 7 | **4** | 8 | 8 | - | 8 | 6 | 5 | 8 | **4** |
| Away-from-office scenario | 7 | 8 | 8 | 8 | 5 | 8 | 7 | 6 | 7 | 8 | 7 | 8 | 7 | - | 8 | 7 | 7 | 7 | 6 |
| Findings + walkthrough | 8 | 8 | 7 | 8 | 8 | 8 | 7 | 8 | 7 | 8 | 8 | 8 | 8 | - | 8 | 8 | 8 | - | 8 |
| Discovery map + replay | 7 | 8 | 7 | 8 | 6 | 8 | 7 | 7 | 6 | 7 | 7 | 8 | 8 | - | 8 | 8 | 7 | 8 | 7 |
| How this demo is made | 8 | 8 | 8 | 8 | 7 | 8 | - | 8 | - | 8 | 8 | 7 | 8 | - | 8 | 7 | 7 | - | 7 |
| Phone (540 px) | 8 | 8 | 8 | 8 | 7 | 8 | 7 | 7 | 7 | 8 | 7 | 6 | 7 | - | 8 | 7 | 7 | 7 | 7 |
| No JavaScript / link preview | 3 | 7 | 7 | 8 | **2** | - | - | **2** | - | 6 | **2** | **2** | **1** | 3 | - | **1** | **1** | - | **1** |
| Unknown route | 7 | 8 | 7 | 8 | - | 8 | - | 5 | - | 8 | 6 | 7 | 7 | 5 | 8 | - | - | - | - |

### 6.2 First impression (10 seconds, desktop and phone)
A visitor reads a clear headline ("See your Microsoft PKI the way the health check sees it"), four promise chips and a well-written intro, so
**what the tool does** is understood in about 5 s. **Wanting to try it** fails: there is no "Get the tool" button, no link to GitHub anywhere
on the site (the footer says "Get the tool on GitHub" as plain, unlinked grey text), and the scenario cards have no visible affordance. The
hero clip shows the whole window at about 45 % scale (labels about 6 px) on a fan of identical "service.svc" nodes, so it reads as texture,
not as "the map builds itself". On a phone the clip comes after the chips and the intro and is too small to read.

### 6.3 No JavaScript and link previews
The static `index.html` holds only the title bar, the simulated-environment banner (with "…" for version and commit) and a `<noscript>`
sentence. A crawler, a reader view, a corporate browser with scripts blocked, and every link unfurler (Teams, Slack, LinkedIn, X) see no
scenarios and no call to action. There are no Open Graph or Twitter tags, so shared links show a bare title. **Recommended fallback**
(static, generated by `Build-MspkiDemoSite.ps1` from `scenarios.json`, no inline code so the CSP stays):
1. A `<section id="static-home">` with the intro, the four promise chips, a `<picture>` of `discovery.gif` (or the poster) with real alt text,
   and the ten scenarios as plain `<a href="#/s/<id>">` cards carrying score, band and one-line summary. `app.js` replaces it on start.
2. A primary call to action in the static HTML: **"Get MSPKI Health Check on GitHub"** (to the repository's Releases page) and a secondary
   **"Explore a scenario"** (to `#/s/expired-crl`).
3. Head tags: `og:title`, `og:description`, `og:type=website`, `og:url`, `og:image` (an absolute URL to a 1200 x 630 PNG of the Overview
   with the score ring and the map, generated from the window snapshot, under 300 KB), `og:image:alt`, `twitter:card=summary_large_image`,
   `twitter:title`, `twitter:description`, `twitter:image`, plus `<link rel="canonical">`.
4. `<noscript>` keeps one sentence: "The interactive demo needs JavaScript; the scenarios above are links to it, and the tool is on GitHub."

### 6.4 Version string
Confirmed: the static HTML ships `<span id="sim-version">…</span>` and `<span id="sim-commit">…</span>`. `app.js` (`loadSite`) fills them
from `data/scenarios.json` at runtime; the live values are `0.1.0` and `c59863f`, which is the current `main`. They stay "…" with no
JavaScript, in link previews and if `scenarios.json` fails. **Recommendation:** stamp both in the build (the build already writes the
commit into `scenarios.json`): replace the two placeholders in the copied `index.html`, and add `<meta name="mspki-commit" content="…">`.
Keep the runtime fill as a cross-check, and add a site test that the built `index.html` contains no "…" and the same commit as the manifest.

### 6.5 Wording of the simulation callout
Today: "Alcyone Orbital Systems is fictional. These results were produced by MSPKI Health Check 0.1.0 (commit c59863f) running its real
analysers against a simulated directory, CAs and network." Read fast, "real analysers" next to "simulated" makes people ask which part is
real. And "analysers" is jargon for a visitor. Proposed single sentence:

> **Real tool, simulated company.** Every result here was produced by the unchanged MSPKI Health Check code (v0.1.0, commit c59863f); only
> the company, Alcyone Orbital Systems, and its network are simulated, so nothing here touched a real network.

Use the same words for the `Simulated` pill's tooltip, the Home intro ("Each scenario was produced by the real tool against a simulated
company") and the How page.

### 6.6 Honesty labels, motion hero, accessibility, links, speed
- **Honesty labels:** the banner is on every route and is a `role="note"`; the pill "Simulated" is in the title bar. Good. Two overclaims
  (F-26) and the Healthy H1 (F-03) undercut it.
- **Motion hero:** autoplay, muted, loop, with `prefers-reduced-motion` honoured (poster only). Good mechanics; the content is too small
  (F-27).
- **Accessibility:** `lang`, skip link, landmarks, `aria-live` for route changes, 44 px targets on the phone, forced-colours support, and
  Lighthouse 100 reported by the builder. Defects: the "All scenarios" and "Overview" nav items share the house icon (F-32); legend tones on
  the map are colour pills while the app adds glyphs (F-33).
- **Links:** every internal route resolves; an unknown scenario shows "This page could not load its data · data/does-not-exist/view.json:
  404" (F-30). There is **no external link at all** (F-04). `robots.txt` absent (fine for Pages) and no custom 404 page.
- **Speed:** HTML 2.7 KB, `app.js` 31.8 KB, CSS 23.8 KB, hero MP4 132 KB, poster PNG 173 KB, a scenario `view.json` up to 198 KB
  uncompressed. All served in under 130 ms from the Pages CDN. The PNG poster is the largest first-view byte cost (F-34).
- **Consistency with the app:** the site says "Healthy" where the app's chip says "Pass"; "—" where the app says "not scored"; no column
  captions on the map; legend as pills; areas without glyphs; and the off-network partial note the app does not show (F-15, F-22, F-33).

## 7. Consistency and words across app and site
| Aspect | Finding |
|---|---|
| Status words | App chips: Critical, Failing, Warning, Could not check, Information, **Pass**. Site chips: Failing, Warning, Could not check, Information, **Healthy**. Headline counts: "3 critical, **2 failed**, 4 warnings" (§9 says failing). Pick §9 everywhere: "Healthy" for Pass on chips too, "failing" in counts. |
| Internal tokens | "ADDependency · alcyone-orbital.example" (finding title), "(1 finding; LocalEvidence)" (executive summary), "IntuneConnector · scep-gateway…" (site), "WebEnrollment host" (map, both), "CA property BaseCRL[0]", "1 URL(s)", "None of the 1 CDP URLs". |
| Icons | ✕ (Failing, §8) is used for "No policy server for this computer" on PKI services and for "Unreachable" coverage rows of an expected off-network condition; the house icon means both Overview and All scenarios on the site; amber means "did not answer" during a live run and "warning" after it. |
| Empty states | Good: Findings no match, History single run, Learn no match, map no match, error state at 1920. Weak: the away-from-office map (two nodes in a large empty canvas, no sentence), the healthy "What to do next" (one line in a 600 px card on the site), the site's unknown route. |
| Error states | App: designed at 1920, buried at minimum. Coverage rows: raw exception text. Site: raw path and HTTP code. |
| Tone | Plain, active, calm in both; "needs review" as a bare lower-case fragment and "This run did not finish, so nothing can be said about the rest" (no full stop) break it. |
| Time | One formatter in most places; ISO leaks listed in F-17. |

## 8. Defects
Severity: **Blocker** = misleads the user or breaks the product's own promises; **High** = a Fortune 500 customer notices it in the first
session; **Medium** = noticed with use, weakens trust or speed; **Low** = small but visible; **Polish** = only a designer notices.
"App" = WPF window, "Site" = demo site.

### Blocker
| ID | Where | Defect | Fix |
|---|---|---|---|
| F-01 | App / executive summary, away from office (and any run with `-AdRead $false` or no CA) | Every area reads "not scored · No finding in this run belongs to this area" while the page lists "A domain controller … did not answer (3 findings; Directory)". The page meant for a manager states something false. | Use the area's own `Detail` from `Get-MspkiGuiHealthScore` ("Not scored: Active Directory was not read" / "no CA was found"), and print the headline sentence (`Get-MspkiGuiHeadline`) at the top of the summary. Test: no area line says "No finding … belongs" when the area has findings. |
| F-02 | App / Overview KPI tiles, away from office | "0 Certification authorities · Enterprise CAs found in Active Directory", "0 CA certificates", "0 Published addresses · none with problems", "0 Certificate templates", while the map shows two CA certificates and an LDAP-only CDP was found. Same class as the "No Enterprise CA was found" defect the laptop case already fixed in the headline. | When AD was not read, tiles show "—" with "Not read: Active Directory could not be reached" (and CA certificates from local stores as "2 seen on this computer"). Never print "none with problems" for a count of 0 that was not checked. Test over every tile with `AdRead = $false`. |
| F-04 | Site / everywhere | No link to the tool. "Get the tool on GitHub" is unlinked grey footer text; no header link, no button. A visitor who wants to try it has nowhere to go. | A primary "Get it on GitHub" button in the hero and the title bar (to the Releases page), a secondary "Explore a scenario", and the footer sentence as a link. In the static HTML too (§6.3). Site test: at least one link to the repository. |

### High
| ID | Where | Defect | Fix |
|---|---|---|---|
| F-03 | App Overview, executive summary; Site Healthy H1 and card data | A run with nothing to do and a standard-user permission gap shows ring 100, band "Healthy", "Partial score" and the headline **"needs review"** (the health banner's bare title, lower-cased after "As of …:"). The site's Healthy scenario opens with an H1 "Needs review". The celebration (promised on the site's Healthy scenario) can never fire, because a standard user always gets the CA-database refusal. | Headline rule: no action + score ≥ 90 → "Everything checked is healthy" with a coverage clause when partial ("; 2 checks need more rights, see Discovery coverage"). Never return the banner title as a headline. Treat expected standard-user refusals (CA database view, Intune connector UNSUPPORTED) as coverage notes that keep the band and still allow a quiet celebration ("Healthy as far as a standard user can see"). Regenerate the site. |
| F-05 | Engine grading + action ranking; Site "Expired CRL" | In the current engine an expired base CRL of the issuing CA is Fail with severity None (the older demo-history run had Critical/High). Ranking then puts "A failing URL sits before a working one" first, so the scenario called "Expired CRL" has a headline about URL order and the expired CRL is action 2. A real admin would see the outage ranked below a slowdown. | Grade OBJECT_EXPIRED on a CRL that a current CA certificate points to as Critical, severity High (as HierarchyHealth already does for the offline root). Give topics an urgency rank (outage now > will fail > slowdown > hygiene) used after status. Test: in `expired-crl` the first action is "A CRL has expired". |
| F-06 | App Overview area rows, headline rule, executive summary | On a cancelled run, areas with only passing findings show "100 ✓ All checks passed" although their later stages may never have run; only the overall pill says partial. Separately, a completed run with gaps and no action gets "Everything checked is healthy." with no mention of the gaps. | When `Completed` is false, mark every area Partial and write "Partial: the run stopped before all checks ran" in its tooltip; replace "All checks passed" with "No problem in what was checked". Headline: append the coverage clause whenever Partial (see F-03). Tests for both. |
| F-07 | App Timeline, away from office | "Runs out first" lists the CA certificates (1 year 5 months, 2 years 3 months) and omits this computer's certificate that runs out in 11 days, the scenario's main finding. Rows say "No dates in the results" beside "Expires in 2 years 3 months". | Add "Certificates on this computer" rows (from LocalEvidence, with their chain) to the Certificates view and to "Runs out first". Show the CA certificate's validity bar when Not After is known; say "No issue date in the results" only for the missing end. |
| F-09 | App Discovery coverage, executive summary "What this run did not check" (D-20 reopened) | Raw `System.Runtime.InteropServices.COMException 0x8007054B: …` four times under the same title; "… -> Failed 0x800706BA in 25 ms (The RPC server is unavailable.) did not work (0x800706BA)"; "Why and what to do" on only 2 of 7 rows; lower-case "no domain controller answered for RootDSE". This is the commonest laptop case. | One formatter for coverage reasons: method in words, cause in words, code in brackets once ("Could not reach a domain controller (0x8007054B: the domain could not be contacted)"). Merge identical method rows with a count ("4 attempts"). Every non-success row links to its finding's walkthrough. Same text in the executive summary. Test with the `off-network` and `rpc-denied` results. |
| F-10 | App welcome and error state at minimum size (1080 x 700) | The primary "Run health check" button on the welcome card is cut by the bottom edge. In the error state the red card starts at the bottom edge, so its causes and buttons are below the fold; the first screen still looks like a normal welcome. | Below 760 px height, put the error card *above* the three steps and fold the steps into one line; let the welcome card's actions stick to the card bottom inside the viewport. Add minimum-size frames to the snapshot test with "primary button fully visible". |
| F-11 | Site / static HTML and link previews | Without JavaScript and in every link unfurl, only the header and banner show; no Open Graph/Twitter tags; version "…". | §6.3 and §6.4. |

### Medium
| ID | Where | Defect | Fix |
|---|---|---|---|
| F-08 | App PKI services, away from office | "Not checked in this run · No check in this run covered it (for example network checks turned off, or a cancelled run)"; header "no service has a finding that needs attention". | With `AdRead = $false`: "Not checked: Active Directory could not be read, and these services are found there"; header "Services are listed in Active Directory, which this run could not read." |
| F-12 | App and site map (healthy, baseline, expired-crl) | Six "service.svc · CEP/CES over HTTPS · root-ca" nodes per host, identical in label and sub-line; on the site twelve. | Qualify CES/CEP addresses by their authentication path ("CES · Kerberos", "CES · user name", "CEP · certificate"), or fold the same file on one host into one node with a count, as groups already do. |
| F-13 | App map, LARGE estate (D-09 reopened) | At 1920 about 200 links still form a dense band; labels about 9 px at 84 %; the last group is cut at the bottom edge. | Above 120 links between two columns, draw one trunk per CA to a bundle point and fan out only within the last 25 % of the gap; hide links of unfocused CAs to 20 % opacity when a CA is hovered or selected; open at "Fit" when the fitted labels are ≥ 10 px, otherwise at the top of the CA columns. Frame: L-30. |
| F-14 | App map (D-46) | Root's CDP link appears to leave Zenith's label: a false relation. | §4 D-46 recommendation. |
| F-15 | App and site, words | "2 failed" (§9 failing); "historical" tile (§9 replaced); "Pass" (app) vs "Healthy" (site); internal tokens "ADDependency", "LocalEvidence", "IntuneConnector", "WebEnrollment host" in titles, summary and map. | One display-name map for categories and statuses, used by the GUI, the executive summary and `Build-MspkiDemoSite.ps1`; a test that no CamelCase category token reaches a visible string. |
| F-16 | App Findings grid at 1360 and minimum (D-05/D-11 partly) | Three different CRL copies show the same cut target and message. | In the Target column put the qualifier first when the column is narrow ("at pki (HTTP) · Meridian Issuing CA"), or ellipsize in the middle; Message starts after the common prefix ("has expired (17 Nov 2026)"). |
| F-17 | App and site, times (D-30 reopened) | "2029-03-04" (CA card), "2028-05-19T09:51:00Z" (Where this exists), "(2026-11-17T08:00:00Z)" (History change text), "demo clock 2026-11-20T09:00:00Z" (site). | Route these through `Format-MspkiGuiTime`; format ISO times inside engine messages when shown (History lines too); format the site footer in `app.js`. |
| F-18 | App map and site map, away from office | Two "Certificate only" CA nodes in an otherwise empty canvas; nothing about this computer, its certificate or the LDAP-only CDP; no sentence. | Add a "This computer" node with its certificate and the CDP it names; an empty-state line in the canvas: "Active Directory was not read, so only what this computer holds is drawn." |
| F-19 | App executive summary | "(1 finding; LocalEvidence)"; healthy summary lists 1 of the 2 gaps it counts; the technical TLS/AIA "Limits of this run" paragraph is printed for a manager. | Display names (F-15); list every not-checked finding, not only coverage methods; move the limits paragraph to the HTML report and keep one sentence ("Some checks have limits; see the full report"). |
| F-20 | App Overview, no CA | Headline "No Enterprise CA was found" and no score while 3 critical findings are listed. | "No Enterprise CA was found in Active Directory; 3 critical findings about published CRLs still need attention." |
| F-21 | App Overview and site, CA read refused | The headline names an LDAP-publication warning; that a whole CA could not be read appears only as a "Partial score" pill and in coverage. | When a CA's properties could not be read, add it to the headline: "…; Alcyone Lodestar Root CA could not be read (RPC unavailable), so its CRL was not checked." |
| F-22 | Site, away from office | "Not scored" plus "Partial: 4 checks could not run, so the score covers only what was checked." The app shows only the reason. | Do not render PartialText when `HasScore` is false (site and app share the rule; add a test). |
| F-26 | Site copy | "Nothing on this site is written by hand" (cards and intro are); "Each changes one thing in the same simulated estate" (Healthy and Mixed change many). | "No result on this site is written by hand." / "Each scenario is the same simulated company with something changed." |
| F-27 | Site hero | The clip shows the whole window at about 45 % scale; labels unreadable; the fan of identical nodes reads as noise. | Crop the clip to the Overview hero card and the map (about 900 x 500 of the window), re-encode from a run whose map has distinct labels (`expired-crl`), and add a caption: "The map builds itself as the tool finds your CAs and checks each address." |
| F-28 | Site Home | Scenario cards have no visible affordance and no order of interest. | Add "Open →" on each card, put Expired CRL first as "Start here", and group cards: "Healthy and as found", "Something broke", "Security risks", "Where the tool runs". |
| F-37 | App and site, away from office actions | Actions 1 and 4 have the same root cause (no DC); action 1 says "Most common" although the run observed it. | Merge DC-not-found into the DC-did-not-answer topic when both come from the same discovery; mark it Observed when `Inventory.AdRead` is false. |
| F-38 | App Explain mode (J5) | "Observed", "Not scored", "Discovery coverage", "domain controller", "autoenrollment", "CRL" in action titles are not explained. | Add glossary keys for them and underline them where they are the whole label or a known term in a title. |
| F-43 | Process | Keyboard focus on nav, buttons, chips, pane links and palette rows has never been seen in a frame (carried from REVIEW-GX). | One owner session with real key input and screen captures (or a UI Automation script that sends Tab), before human testing. |
| F-44 | Process | High contrast is still the mapping frame. | Render once under a real Windows high-contrast theme on a dev VM user. |

### Low
| ID | Where | Defect | Fix |
|---|---|---|---|
| F-23 | App running state | "Executive summary" link is active during a run. | Hide or disable it until results exist. |
| F-24 | App live map | Live: blue = answered, amber = did not answer; amber means warning everywhere else. | Use the Info tone with a dashed ring for "did not answer" during the run. |
| F-25 | App error state | Checks keep `<DomainDnsName>` / `<DomainController>` though the domain is known. | Fill from the run context as D-17 does for URLs. |
| F-29 | Site version | "…" in static HTML (filled at runtime, verified). | §6.4. |
| F-30 | Site unknown route | Raw "data/does-not-exist/view.json: 404". | "There is no scenario called 'does-not-exist'." with the scenario list. |
| F-31 | Site Findings intro | "90 findings from expired crl." (the id). | Use the scenario title. |
| F-32 | Site nav | House icon for both Overview and All scenarios. | Grid icon for All scenarios. |
| F-33 | Site map and areas | No column captions; legend as tone pills; area rows without glyphs. | Reuse the app's captions, line legend and area glyphs. |
| F-35 | App PKI services | ✕ (Failing) for "No policy server for this computer". | Dash (not applicable) per §8. |
| F-39 | App and site finding text | "CA property BaseCRL[0] of …", "1 URL(s)", "None of the 1 CDP URLs", a thumbprint in a title. | Plain wording in the engine messages ("at the CA (base CRL)", "only over LDAP (1 address)"); thumbprint in properties. |
| F-40 | App Overview | Two "Information" tiles (status 15, severity 0) side by side. | Drop the Information severity tile or name it "No severity". |
| F-45 | App Findings at minimum | About five rows visible. | Fold the chip and filter rows into one line below 760 px height. |

### Polish
| ID | Where | Defect | Fix |
|---|---|---|---|
| F-34 | Site | Poster PNG 173 KB, the largest first-view byte. | JPEG/WebP poster about 40 KB. |
| F-41 | App running state | "Forest: Known after a run" while the domain is already shown. | Fill the forest from the same early context or show both as known after the run. |
| F-42 | App map pane at 1920 | With an object open, the map is cut at the right edge while the left third is empty. | Centre the selected node in the visible part of the canvas. |
| D-47 | App map build | §4 recommendation. | |

## 9. Top 10 changes for perceived quality
1. **Never show a number or sentence the run cannot back (F-01, F-02, F-06, F-20, F-22).** One rule: unknown is "—" with the reason, never
   0 and never "none with problems". Trust is the product.
2. **Make "Healthy" read healthy (F-03).** One status voice in ring, band and headline; expected standard-user gaps are notes, not
   "needs review"; the celebration can fire.
3. **A link to the tool on the site (F-04, F-28).** Hero button, title-bar link, footer link, static fallback.
4. **The away-from-office run teaches what it found (F-07, F-08, F-18, F-37).** The 11-day certificate on the Timeline and the map, honest
   service reasons, one action for "no domain controller".
5. **Coverage in words (F-09).** No exception class names; one row per method; every row opens its walkthrough.
6. **Rank outages first (F-05).** The expired CRL leads the Expired CRL scenario and the admin's list.
7. **Link previews and no-JS fallback (F-11).** Open Graph image of the score ring and map; static scenario list.
8. **The map says only true things (F-12, F-14, F-13).** Distinct CES/CEP labels, labels on plates, a large estate that is not a rope.
9. **One vocabulary (F-15, F-17, F-39).** §9 words, display names for categories, one time format, in app, summary and site alike.
10. **Minimum size is a first-class size (F-10, F-45).** Primary actions and the error card always in the first screen at 1080 x 700.

## 10. Ready for human testing?
**Not yet: ready after one short fix pass.** Reasons:
- **Against:** three Blockers (F-01, F-02 mislead a manager or an admin in a state the project itself names as a target; F-04 makes the
  site a dead end) and seven Highs, three of which are about honesty (F-03, F-06, F-07). A Fortune 500 pilot group would find F-03 within minutes, because a
  standard user's healthy run always says "needs review".
- **Against:** keyboard focus and real high contrast are still unproven (F-43, F-44); accessibility is a rollout requirement there.
- **For:** the engine, the knowledge base and the main journeys are solid. J3 and J4 meet their targets; the walkthrough, Timeline,
  History, error state and reduced motion are of release quality; no crash, no clipping beyond F-10, dark theme clean.
- **Gate for human testing:** every Blocker and High fixed with a frame that proves it (the same sets as §1.1, plus the executive summary
  for `off-network` and `healthy`), F-43 done by the owner, the site regenerated and re-checked. Mediums may go into the test round as known
  issues if the owner accepts them in writing.

FINAL REVIEW DONE: run the fixes.

## 11. Fix pass (2026-11-28): status per defect
Commits on `main`: **8b27716** engine, **ac42837** Pages workflow, **d6e4915** window, **19b4e62** demo site, **aaf8f78** window (live map,
summary gaps). Proof frames were rendered fresh after the fixes (Alcyone `expired-crl` 1360 x 860 with replay frames, `off-network` at the
minimum size, `healthy` 1360 x 860; site captures desktop and Lighthouse 412 px phone; all under `out\fix\`, not committed) and checked
against §6. Lighthouse on the **live** site after deploy (19b4e62): 100 in performance, accessibility, best practices and SEO on home and a
scenario, mobile and desktop.

| ID | Status | Commit | What changed / proof |
|---|---|---|---|
| F-01 | Fixed | d6e4915 | Summary prints the headline first; unscored areas say why and how many findings they hold; test `GuiSummary` F-01 |
| F-02 | Fixed | d6e4915 | Tiles show "—, Not read: Active Directory could not be reached"; "2 seen on this computer" for CA certificates; frame `off-network` minimum |
| F-04 | Fixed | 19b4e62 | Title-bar "Get the tool", hero "Get MSPKI Health Check on GitHub" and "Explore a scenario", footer link, static HTML; site test |
| F-03 | Fixed | d6e4915 | Expected standard-user gaps keep the band green; headline "Everything checked is healthy; 2 checks need more rights …"; celebration allowed; site Healthy H1 regenerated |
| F-05 | Fixed | 8b27716 | Expired CRL signed by a discovered CA: Critical / High; "A CRL has expired" is action 1 in Expired CRL (no separate topic urgency table was needed) |
| F-06 | Fixed | d6e4915 | Stopped run: every scored area partial, "No problem in what was checked; partial: …"; coverage clause in the healthy headline |
| F-07 | Fixed | d6e4915 | "This computer" group on the Timeline (Certificates view) and first in "Runs out first"; "No issue date in the results"; frame 35a |
| F-09 | Fixed | d6e4915 | Coverage reasons in words, code once, attempts merged with a count, every problem row opens a finding; test `ReviewFinal` |
| F-10 | Fixed | d6e4915 | Run/Open buttons under the promise; error card above the steps, steps fold away; frames 00 and 04 at 1080 x 700 |
| F-11 | Fixed | 19b4e62 | Static first view with scenario links and calls to action; Open Graph/Twitter tags; 1200 x 630 preview from the real window |
| F-08 | Fixed | d6e4915 | PKI services: "Not checked: Active Directory was not read"; header says why; frame 80 |
| F-12 | Fixed | d6e4915 | CEP/CES nodes "CES · Kerberos", "CEP · user name", "… · certificate" (app and site) |
| F-13 | **Open** | | LARGE map bundling and focus dimming not done in this pass |
| F-14 / D-46 | **Open** (partly) | | Labels already sit on opaque plates; routing column-skipping links through a free band is not done |
| F-15 | Fixed | d6e4915 | One category display-name map (`Get-MspkiGuiCategoryName`); "failing" in counts; "replaced" tile; "Web enrollment host" |
| F-16 | Fixed | d6e4915 | Target column puts the qualifier first ("at pki (HTTP) · …") |
| F-17 | Fixed | d6e4915, 19b4e62 | CA card date, History lines, "Where this exists", observation details and the site's demo clock use the one format |
| F-18 | Fixed (sentence) | d6e4915, 19b4e62 | The map card says AD was not read and what is drawn; a "This computer" map node is not added (its certificate is on the Timeline) |
| F-19 | Fixed | d6e4915, aaf8f78 | Display names; every not-checked finding listed; technical limits replaced by one sentence |
| F-20 | Fixed | d6e4915 | "No Enterprise CA was found in Active Directory; 3 actions still need attention. Most urgent: …" |
| F-21 | Fixed | d6e4915 | Headline names the CA that could not be read |
| F-22 | Fixed | d6e4915 | No partial note without a score (shared rule, app and site) |
| F-26 | Fixed | 19b4e62 | "No result on this site is written by hand"; "the same simulated company with something changed" |
| F-27 | Fixed | 19b4e62 | Clip cropped to the map card of the Expired CRL run, full width, caption |
| F-28 | Fixed | 19b4e62 | Groups, Expired CRL first as "Start here", "Open →" |
| F-37 | Fixed | d6e4915 | One observed action for "no domain controller" when AD was not read |
| F-38 | Fixed | d6e4915 | Glossary: Observed, not scored, Discovery coverage, domain controller, autoenrollment (CRL existed) |
| F-43 | **Done (2026-11-29)** | | The owner's keyboard-focus session (TESTING.md checklist, example data): light theme, all 15 steps OK; dark theme repeat of steps 1, 6 and 12, all OK. No step failed, so there is nothing to fix. See Â§12 |
| F-44 | **Pending (accepted for test round 1)** | | Not yet checked. The owner accepted in writing (2026-11-29) that the real high-contrast check (Night sky) is done during test round 1. See Â§12 |
| F-23 | Fixed | d6e4915 | Executive summary link disabled while a run is busy |
| F-24 | Fixed | aaf8f78 | Live "did not answer" is Info with a dashed ring |
| F-25 | Fixed | d6e4915 | Error-state checks get the session's DNS domain |
| F-29 | Fixed | 19b4e62 | Version and commit stamped at build; site test: no placeholder, same commit as the manifest |
| F-30 | Fixed | 19b4e62 | "There is no scenario called '…'." with the scenario list |
| F-31 | Fixed | 19b4e62 | Findings intro uses the scenario title |
| F-32 | Fixed | 19b4e62 | Grid icon for All scenarios |
| F-33 | Fixed (legend) | 19b4e62 | Legend with glyphs; column captions and area glyphs on the site not added |
| F-35 | Fixed | d6e4915 | Dash for "not there" services |
| F-39 | Fixed | 8b27716 | "as the CA … holds it", "1 address", "The only CDP URL …" |
| F-40 | Fixed | d6e4915 | Information severity tile dropped (4 severity tiles) |
| F-45 | **Open** | | Findings chip and filter rows not folded below 760 px |
| F-34 | Fixed | 19b4e62 | JPEG poster, 60 KB |
| F-41, F-42 | **Open** (Polish) | | Not done |
| D-47 | **Accepted** | | Not touched: colouring links at their target's grading time needs a colour animation that a stopped storyboard would leave in the wrong colour; the replay was not changed again in this pass |
| Site supply chain | Fixed | ac42837 | Pester 5.7.1 package checked against a recorded SHA-256 and its Authenticode signature before use; the Pages run passed with it |

## 12. The owner's session (recorded 2026-11-29)
Recorded exactly as the owner confirmed it:

| Check | Theme | Steps | Result | Date |
|---|---|---|---|---|
| F-43 keyboard focus | Light | 1 to 15 | All OK | 2026-11-29 |
| F-43 keyboard focus, repeat | Dark | 1, 6, 12 | All OK | 2026-11-29 |
| F-44 real high contrast (Night sky) | High contrast | | **Pending.** The owner accepts it being checked during test round 1 | Accepted 2026-11-29 |

Findings from the session: none (every step was OK), so no fix and no commit was needed for them. F-43 done. F-44 stays pending: it is
listed in the test round (`docs/TEST-ROUND-1.md`) and must be checked there; it is not done.

**Owner's approval (2026-11-29), recorded as given:** "the owner approves all pending items, including F-44, which will be checked
during test round 1." The pending items going into the round are F-13, F-14/D-46, F-45, F-41, F-42 (this review), V-3
(`docs/AUDIT-4-VERIFY.md`) and F-44. They stay open (approved as known items for the round, not done); F-44 is checked during test round 1.
