# Roadmap

Statuses: **DONE**, **BLOCKER**, **DISCOVERY** (top priority), **GUI**, **HOUSEKEEPING**.
Product rule that never changes: a normal user on a clean machine with Windows PowerShell 5.1 only. Research tools (packet
capture, RSAT, PSPKI, Sysinternals) are for understanding on the lab machine; the product never depends on them (D5).

## Fix mode and lab batches (plan of record from 2026-11-29, owner decisions D1 to D6)

Design: `docs/FIX-MODE.md`. Requirements: `docs/REQUIREMENTS.md` §10 (`FX-..`). Scenarios: `docs/SCENARIOS.md`. Proven fixes:
`docs/REMEDIATION-PLAYBOOK.md`. The scan engine stays read-only; Fix mode is a separate module, off by default, Experimental until audited.
Status of every package: **TODO** unless said. A fix becomes a button only after lab proof (inject, detect, fix, verify, rollback).

| WP | Scope | Depends on | Done when |
|---|---|---|---|
| FM0 | Design approved: the owner reads `docs/FIX-MODE.md`, answers the open decisions OD-1 to OD-11 and approves REQUIREMENTS §10 | DESIGN-1 (**DONE** 2026-11-29: documents written) | Every OD has an answer recorded in FIX-MODE §9; changed requirements are edited in §10. **OD-1 to OD-11 answered 2026-11-29** (recommendations accepted for version 1; guided-only IIS and DNS fixes may become buttons later, one at a time, after lab proof). Still open: the owner's explicit approval of REQUIREMENTS §10 |
| FM1 | Module skeleton, no fix yet: `src\Remediation\` with manifest, catalog loader, eligibility, plan, life cycle, journal with hash chain, mechanism wrappers with fakes; the separation tests (FX-01 to FX-06), the catalog tests, the test guard | FM0 | The separation tests fail on a planted violation and pass on the tree; a fake fix runs precheck to rollback against a fake; the engine suite is unchanged and green |
| FM2 | The first eight fixes (FIX-MODE §7.7), one session each, red then green with fakes; each stays `Guided` until its lab proof | FM1; lab batches for the proof | Per fix: tests green, simulated-world cycle green, lab proof dated in the catalog and the playbook, then `Mode = 'Button'` |
| FM3 | GUI: the switch and its sheet, the banner, fix states on findings, review and confirm dialogs, progress, result, undo, the Changes page; new terms and glyphs in GUI-DESIGN §8 and §9 | FM1 (states), FM2 (at least fix 1) | View-model tests and frames for every state in both themes at minimum size and 1920 x 1080; keyboard replay; an **independent** rubric round with every category at 8 or more |
| FM4 | Independent audit of the Remediation module and of Fix mode in the window; then the Experimental label can go | FM2, FM3 | An audit by a session that wrote none of it: no Blocker or High; AV/EDR, read-only-engine and honesty checks hold; the owner's standard-user verification is recorded |
| FM5 (**partly done in FIX-1**: CA service state `6fff2eb`, overdue CRL publication `1a95f32`; the CA flags for ESC6 and ESC11 are TODO) | Engine evidence that fixes and diagnosis need (read-only): CA service state when the account has the rights (OD-11), overdue CRL publication (A5-WP1), CA flags for ESC6 and ESC11 on the CA host | owner's answer to OD-11 | Each is a finding with its own confidence; a normal-user run is unchanged |

**Product defects found by DESIGN-1** (`docs/SCENARIOS.md` §2.3; each fix in its own session, with a test that fails on today's output):

| WP | Scope | Defects | Done when |
|---|---|---|---|
| D1-WP1 (**FIXED in FIX-1 2026-11-29, awaiting independent verification**: `6fff2eb`, `1a95f32`) | A stopped CA service is no longer called "this account was refused": a "CA not running" cause in the refusal topic, signals from an overdue CRL and a failing dependent service, no "not a CA outage" sentence without proof; method outcome agrees | PD-1, PD-9 (with A5-04), PD-4 (with A5-WP1) | The lab-shaped fixture of a stopped CA gives an honest finding for a normal user and for an administrator |
| D1-WP2 (**FIXED in FIX-1 2026-11-29, awaiting independent verification**: `89b6879`, `73bdd9a`) | Cause lists: machine-wide COM limits before the group cause unless something separates them; NDES "its CA is not running", linked to the CA read; LDAP-only text names the start-up dependency | PD-2, PD-3, PD-5 (with A5-09) | Knowledge tests; the lab accuracy table has no wrong first cause |
| D1-WP3 (**partly FIXED in FIX-1 2026-11-29, awaiting independent verification**: `4398c94`, `53df595`, `7d1b012`; **open:** the owner's decision on the standard SCEP path on a proven CA host) | Services on a CA host that could not be tested are said so (not "not discovered"); decide whether the standard SCEP path is tried on a proven CA host; one statement for a missing reverse zone; the OCSP status question | PD-6, PD-7, PD-8 | Coverage and findings agree on the lab-shaped fixture; decisions recorded in REQUIREMENTS |
| D1-WP4 (**FIXED in FIX-1 2026-11-29, awaiting independent verification**: `19a90d2`, `604e64e`, `89b6879`) | Found by Lab Batch 1A: a leftover certificate that the CA itself does not list is one finding with the lifecycle "leftover of an earlier installation", not "Unknown" plus a second warning without advice; a check the tool can never run does not make the exit code "incomplete"; the refused-CA advice names the setup flag, the comparison with a healthy host and the flag repair | PD-10, PD-11, PD-12 | A fixture of "CA read, one extra certificate in NTAuth" gives one explained finding; the exit-code table in REQUIREMENTS is decided and tested; knowledge tests |

**Lab batches** (`docs/SCENARIOS.md` §9; each needs the owner's written approval of its private plan before anything is changed):

| WP | Batch | Content | Status |
|---|---|---|---|
| LB1 | 1 | Repair the real lab faults, safest first (S-01 to S-09); re-inject the cheap ones once | **Steps 1 to 5 DONE and verified 2026-11-29** (LAB-BATCH-1A: issuing CA service, reverse zone, alias, NTAuth leftover, root CA DCOM limits; `docs/SCENARIOS.md` §3.0; the CRL deadline is gone). **Open:** steps 6 to 8 (HTTPS binding, role decisions, HTTP AIA/CDP), not approved yet; one re-inject and rollback cycle per repaired fault (needed before any fix counts as proven) |
| LB2 | 2 | CA service, CRL and AIA publication, NTAuth and containers (S-20 to S-30): lab proof for fixes 1 to 6 | TODO, after LB1 and D1-WP1 |
| LB3 | 3 | OCSP, NDES/SCEP, Web Enrollment, CES/CEP (S-40 to S-50) | TODO, after the owner's role decisions |
| LB4 | 4 | Template and CA security on test templates (S-60 to S-72) | TODO |
| LB5 | 5 | DNS, network, time, clients (S-80 to S-88) | TODO; needs a test client |
| LB6 | 6 | Not reversible without a checkpoint (S-90 to S-94) | TODO; full checkpoints, owner present |

Order: FM0 and LB1 first (they do not depend on each other), then D1-WP1 with A5-WP1 (they decide what a stopped CA looks like), FM1,
LB2 with FM2, FM3, FM4. The AUDIT-5 packages below keep their own order.

## AUDIT-5 work package (2026-11-29): fixes from `docs/AUDIT-5.md`, each in its own session (no self-grading)

Audit 5 found no Blocker, 3 High, 12 Medium, 16 Low, and the window fails the fixed rubric (A1, A3, A5, A9, A10, B5, C4 below 8).
Status of every package: **TODO** unless its row says otherwise (session FIX-1, 2026-11-29: fix log at the top of `docs/AUDIT-5.md`; "fixed" always means awaiting independent verification). Each fix needs a test that fails on the old behaviour; the auditor of a fix is never its author. **Next:** an independent verification session against live faults (re-inject recipes in `docs/SCENARIOS.md` section 3.0), then A5-WP4 (GUI session) with the Mediums left for it: A5-13, A5-14, and A5-30.

| WP | Scope | Findings | Fix type | Done when |
|---|---|---|---|---|
| A5-WP1 (**FIXED in FIX-1 2026-11-29, awaiting independent verification**: `1a95f32`) | One truth for CRL publication: an engine finding when a CRL's next-publish time has passed and no newer CRL was seen; Timeline, CA card, score, report and summary read it | A5-02 | design, then mechanical | The lab's overdue delta CRL is a Warning in `results.json`; the four outputs agree; a test per output |
| A5-WP2 (**FIXED in FIX-1 2026-11-29, awaiting independent verification**: `6fff2eb`, `a1133b6`, `a84a343`, `9298e0c`; **open:** A5-30, a design question for the GUI session) | Every surface agrees with the finding: method outcome class, CA card state, counts from the coverage model, History scores, report.html coverage | A5-04, A5-05, A5-06, A5-07, A5-08, A5-30 | mechanical (A5-30: design) | A consistency test over the lab-shaped fixture checks each surface against `Coverage` and the findings |
| A5-WP3 (**partly FIXED in FIX-1 2026-11-29, awaiting independent verification**: A5-09 `89b6879` `19a90d2`, A5-12 `9298e0c`, A5-20 `7d1b012`; **open:** the Lows A5-16, -17, -18, -19, -26) | Wording and evidence honesty: "Observed" only when a signal separates causes; NTAuth and OCSP sentences; ESC list complete; severity on every Fail; one CRL number notation; no duplicate CRL rows; no internal words on screen | A5-09, A5-12, A5-16, A5-17, A5-18, A5-19, A5-20, A5-26 | design (A5-09), mechanical | Tests on the knowledge data and on the messages; the lab accuracy table has no unsupported statement left |
| A5-WP4 | Window quality for the rubric: no cut key text at 1920 x 1080 or minimum size, short headline, results opened off the UI thread, map links and columns, accessible names, keyboard gaps | A5-03, A5-13, A5-14, A5-21, A5-22, A5-31 | GUI | A fresh **independent** rubric round on lab and demo frames: every category 8 or more |
| A5-WP5 | Decisions for the owner: issuing CA addresses from local certificates; NDES candidates through group members; redirect to another port | A5-10, A5-24, A5-25 | design | Each decision recorded in REQUIREMENTS; code and a test follow it |
| A5-WP6 | Tests and CI: the suite in CI, a live-path Explain test, absolute freeze budget, one test through real key events | A5-15, A5-23, A5-28 | mechanical | CI runs the suite on push; the new tests fail on the current code where it is wrong |
| A5-WP7 | Public face: re-render the demo media, `.gitignore` patterns, README and PROGRESS corrections, then a new pre-release | A5-01, A5-11, A5-27, A5-29 | mechanical | A new pre-release built from the fixed commit, notes list its known issues, SHA-256 checked; the old one marked superseded |

Order: WP1 and WP2 first (they decide what testers are told), WP3, WP4, then WP6, WP5 after the owner's decisions, WP7 last.
Also still owed: a live run and an administrator run by a standard-user session (audit 5 could not make them), F-44 by a human.

## Test round 1 (2026-11-29): release conditions met

- Audit 4 passed with conditions; all four are met (`docs/AUDIT-4-VERIFY.md`): H-1, M-4, M-3 fixed and verified; the owner's keyboard-focus
  session (F-43) done on 2026-11-29; real high contrast (F-44) accepted in writing to be checked during the round (still pending).
- Verification Lows V-1, V-2, V-4, V-5, V-6 fixed with tests; V-3 (Polish) open. Memory: closed windows released, test servers end;
  the full suite runs in one process again (1974 run, 0 failed, peak 1.0 GB).
- Release v0.1.0-test1: builder `tools\dev\New-MspkiRelease.ps1` (reproducible zip, SHA256SUMS, content checks), MIT LICENSE, testers'
  plan `docs/TEST-ROUND-1.md`, feedback template. **Ready for test round 1**; the GitHub Release is published after the owner's "OK release".
- Known open items going into the round: F-13, F-14/D-46, F-45, F-41, F-42, V-3, F-44 (checked in the round), unsigned scripts.

## Parity with the old toolkit (NIGHT-1, 2026-11-30): `docs/PARITY.md`
| WP | Scope | Status |
|---|---|---|
| PW-1 | Show a CA certificate from a CA card or an object (in-box certificate dialog; save only into `out\`) | Data and report DONE in FIX-5 C1. The screen: BUILT in GUI-7 (2026-12-07) as a sheet in the window (not the Windows dialog), GUI-DESIGN section 16; awaiting independent verification |
| PW-2 | "CAs and templates" window page over `Inventory.TemplateMatrix` (grid, filters, template detail pane) | BUILT in GUI-1 (2026-11-30): page "CAs and templates", views Hierarchy and Templates; awaiting independent verification (engine, model and reports: NIGHT-1 C1) |
| PW-3 | "What this run will contact" list from the lead registry | Data and report DONE in FIX-5 C1 (results.json, CSV or report section; PARITY.md status table); the screen: GUI-DESIGN section 14; awaiting independent verification |
| PW-4 | Endpoints: check one again, copy address, `endpoints.csv` | Data and report DONE in FIX-5 C1 (results.json, CSV or report section; PARITY.md status table); the screen: GUI-DESIGN section 14; awaiting independent verification |
| PW-5 | "Issued certificates" window page (REQUIREMENTS IC-01 to IC-05) | BUILT in GUI-1 (2026-11-30): view "Issued certificates" of the same page, with the run option; awaiting independent verification (engine: NIGHT-1 C2) |
| PW-6 | "This computer" certificates that chain to a discovered CA | Data and report DONE in FIX-5 C1. The screen: BUILT in GUI-7 (2026-12-07), view "This computer" of "CAs and templates"; awaiting independent verification |
| PW-7 | Run options panel for the threshold parameters (session only) | Data and report DONE in FIX-5 C1. The screen: BUILT in GUI-7 (2026-12-07), a sheet from the run options; awaiting independent verification |
| PW-8 | Learn topic "which right unlocks which check", built from the coverage model | Data and report DONE in FIX-5 C1. The screen: BUILT in GUI-7 (2026-12-07), a sheet from the Overview and the palette; awaiting independent verification |
| PW-9 | Opt-in CEP `GetPolicies` read, compared with the matrix | OPEN (FIX-2 B6): owner decision D13 allows only an anonymous request with no credentials, but the CEP web service has no anonymous mode (Kerberos, user name or client certificate only), so an anonymous `GetPolicies` would always be refused and read nothing. Not built. **CLOSED (owner decision D16, 2026-11-30): the product keeps to anonymous web requests** |

## Work packages (plan of record)
From 2026-11-22 this section is the plan of record. Statuses: DONE, IN PROGRESS, TODO.

| WP | Scope | Status |
|---|---|---|
| WP1 | results.json read without a size limit (in-box JavaScriptSerializer) | DONE (2026-11-21) |
| WP2 | D2 endpoint identity: A/AAAA, PTR, CNAME chain, TLS names, Server header, Web Enrollment | DONE (2026-11-21) |
| WP3 | D4 NDES without the CA database view: template permissions and SPNs, RA certificates, graph links | DONE (2026-11-22) |
| WP4 | D3 local evidence: stores, template extension, Lifecycle and autoenrollment events, enrollment policy cache | DONE (2026-11-22) |
| WP5 | GUI drill-down (G1, G2, G4, G5) | DONE (2026-11-22) |
| WP6 | PKI Services page (G3) | DONE (2026-11-22) |
| WP7 | GUI adversarial polish (max 3 rounds) | DONE (2026-11-22, PASS in round 2) |
| WP8 | Ready for audit | DONE (2026-11-22) |
| WP9 (Batch H) | "Probable causes and next steps": researched knowledge base (`src/Knowledge`, `docs/KNOWLEDGE-SOURCES.md`), ranking from each finding's own evidence, in results.json, the HTML report and the details pane | DONE (2026-11-22) |

**WP9 Batch H: probable causes and next steps.** DONE (2026-11-22). Every non-passing finding explains itself:
- Researched knowledge base, data only: `src/Knowledge/Diagnosis.psd1` (42 dated sources, a default topic for every status code, ordered rules) and
  five `Diagnosis.Topics.<Area>.psd1` files (120 topics: plain explanation, causes ranked, a read-only check and a fix for each cause, sources).
  Covers RPC/DCOM, CRL/AIA/delta, LDAP versus HTTP, OCSP, CES/CEP, NDES, Intune, TLS, NTAuth, ESC1-16, CA renewal, time skew. `docs/KNOWLEDGE-SOURCES.md` lists each source with the date and how far it was read.
- Ranking (`src/Model/Diagnosis.ps1`): the knowledge order is the prior; signals from the finding's own message, evidence and layer results move causes; Notes and Remediation are never evidence. Wording is honest: "Most likely" only
  when something observed backs the cause, otherwise "Most common"; a cause is probable, never proven.
- Shown in results.json (`Diagnosis` on each finding), the HTML report (plain text, no link) and the GUI details pane; results.json from older runs get it computed when read.
- Checked against the lab as a normal user in three rounds (`docs/RESEARCH.md`). Tests: `tests/Diagnosis.Tests.ps1`.
- Next for the GUI program: a "what to do" overview (the top causes of all findings grouped), a one-click copy of the checks, and highlighting `Observed` evidence in the Findings table.

**WP5 GUI drill-down (G1, G2, G4).** DONE: Objects page, object details pane, links from every pane, tiles and cards. Scope was:
- Load the helpers in the window.
- An object details pane, and an Objects page (Ctrl+5) listing every entity with search and type filter.
- Every object and finding anywhere in the GUI opens its details: Findings, Discovery Map, Overview tiles and cards, and the
  PKI Services page once it exists.
- Clickable related-object links (certificate > issuer > CRL > endpoint > host) with breadcrumbs and Back.
- A "Where this exists" panel: every observation with confidence and time, and the expected-but-missing places clearly marked apart.
- Host identity: IPs, PTR, alias chain, TLS names, Server header.
- Plain-language "What is this and why it matters" note per object type.
- Use the existing Theme.xaml and design language. Check with -Snapshot.

**WP6 PKI Services page (G3).**
- Web Enrollment, CES, CEP, NDES/SCEP (with RA certificates and their CA), OCSP and the Intune Connector.
- Each shows status, confidence, host, evidence and security notes (e.g. the ESC8 warning), and drills down to its details.
- Clearly show "not found" versus "can't be checked from here" (e.g. Intune on other hosts).

**WP7 GUI adversarial polish (GAN loop, maximum 3 rounds).**
- Generator builds and fixes.
- Render every page and the new detail views with -Snapshot (welcome, running, finished, partial, error; minimum size,
  1920x1080, maximised).
- Discriminator judges only the PNGs against the fixed rubric in GUI-DESIGN.md; assumes it is not enterprise grade until
  proven; lists every defect by page and control; scores it.
- PASS = every category at 8 or more and no defect a Fortune 500 customer would notice. Scores are logged in GUI-DESIGN.md.

**WP8 Ready for audit.**
- A full normal-user run against the lab.
- Discriminator check against the private lab facts: false positives, false negatives, wrong confidence and unclear
  explanations; fix them, maximum 3 rounds.
- Update README.md and docs/TESTING.md (plain language, including the new pages), the statuses here and the known limitations.

Every new check or GUI helper needs tests (sanitised example.test fixtures). The full suite stays passing.

## GUI program (plan of record from 2026-11-23)
Design: `docs/GUI-EXPERIENCE.md`. Judged on the upgraded rubric (`docs/GUI-DESIGN.md` §6). Screenshots use the demo world
(`docs/DEMO-WORLD.md`). Every WP: tests for each new helper, -Snapshot frames of every new state, the full suite green.

| WP | Scope (build order) | Status |
|---|---|---|
| GX0 | Prototype: mission-control Overview + live discovery map (replay), world fixture, mid-animation snapshots, 2 discriminator rounds | DONE (2026-11-23, PASS in round 2) |
| GX1 | Engine events for the live map (`Entity`, `Relation`, `Probe` queue items) | DONE (2026-11-23) |
| GX2 | Mission-control Overview, production quality | DONE (2026-11-23, PASS in round 2) |
| GX3 | Guided troubleshooting walkthrough, Observed highlighting, copy the checks, mark as checked | DONE (2026-11-27, PASS in round 2) |
| GX4 | Ctrl+K command palette, keyboard-first paths, in-app toasts | DONE (2026-11-27, PASS in round 2) |
| GX5 | Themes: dark and light (follow Windows), high contrast, reduced motion | DONE (2026-11-27, PASS in round 2) |
| GX6 | Map page: full-page canvas, zoom and pan, clustering, hover "Where this exists" | DONE (2026-11-27, PASS in round 2) |
| GX7 | Lifecycle timeline (expiry countdowns, CRL heartbeat) and interactive chain view | DONE (2026-11-28, PASS in round 2) |
| GX8 | Run history and compare two runs | DONE (2026-11-28, PASS in round 2) |
| GX8b | Consistency pass after the independent review (`docs/REVIEW-GX.md`): D-01..D-28, terms check against GUI-DESIGN §9 | DONE (2026-11-28; every Blocker, High and Medium fixed; D-34, D-46, D-47 and part of D-09 open for GX11) |
| GX9 | "Explain it to me" mode, Learn page, glossary, first-run tour, healthy celebration | DONE (2026-11-28, PASS in round 2) |
| GX10 | Executive summary export (printable HTML) | DONE (2026-11-28, PASS in round 2) |
| GX11 | Adversarial round on the upgraded rubric (max 3 rounds; PASS gate for the program) | DONE as the builder's own round (2026-11-28, PASS in round 2); the independent discriminator session is still to be started by the owner |

**Acceptance criteria**
- **GX0** The Overview shows the score ring, per-area bars, "What to do next" and a map that builds itself (staggered Storyboards,
  pulses), from a results file in the demo world; `-Snapshot` renders start, mid-build, probing and finished frames by seeking the
  Storyboards; reduced motion sets the final state; the score helper has tests; findings in the rubric are logged in GUI-DESIGN §7.
- **GX1** With `-Control`, the engine queues one `Entity` item per new entity (id, type, name, parent ids) and one `Relation` item per
  relation, and `Probe` start/end items keyed by endpoint id; without `-Control` nothing changes (CLI byte-identical results.json). At
  least 95 % of the final graph's entities arrive before the run ends; run time grows by under 5 % on the lab; tests with a recording control.
- **GX2** Score model in `Get-MspkiGuiHealthScore` exactly as GUI-EXPERIENCE §6, with tests for every band, the cap, partial and no-CA;
  "How is this scored?" in plain words; area bars and the ring open Findings filtered; "What to do next" lists every action (Overview shows
  5, a full list one click away); headline sentence; the running state is the live mission control (no separate panel); journeys J1 and
  J2 meet their targets; Overview scores 8+ on A1-A10 and B1-B5 at minimum size, 1920 x 1080 and maximised.
- **GX3** Walkthrough in the details pane (meaning, causes ranked, Observed marks, a copy button per check and per cause, mark as checked
  kept in `out\<run>\gui-state.json`, fix with its owner, sources); J3 in 3 clicks from the Overview; no check text is ever executed
  (static test: the pane only calls the clipboard).
- **GX4** Ctrl+K opens in under 100 ms; finds pages, commands, objects by name and findings by text with a virtualised list; Esc closes and
  returns focus; every command of the command bar is reachable; toasts replace the Windows message boxes; a keyboard-only replay of J1-J6.
- **GX5** Every brush is a `DynamicResource`; dark and light palettes meet WCAG AA (checked by a contrast test over the palette pairs); the
  theme follows Windows and can be switched live; high contrast uses `SystemColors`; with reduced motion no Storyboard runs.
- **GX6** Full-page map: zoom (wheel, Ctrl +/-), pan, fit, focus a CA; clusters above 120 nodes; arrow keys between nodes; the tree stays as
  the alternative; a generated 500-entity fixture lays out in under 300 ms and never blocks the UI thread for more than 50 ms.
- **GX7** Timeline: one row per CA generation and CRL, now-line, countdowns, next-update windows and the overlap; chain view leaf → root
  with each AIA/CDP link's result; both drill into details; snapshots in the demo world's `renewal-drift` and `expired-crl` scenarios.
- **GX8** Findings carry a deterministic `Key` (category, code, rule, target; engine change with tests); History lists runs under `out\`
  (read-only) with the score sparkline; compare shows new, resolved and changed findings and objects added or gone; J4 in 2 clicks.
- **GX8b** No Blocker or High open; every Medium fixed or accepted by the owner in writing; the §9 terms are the only status words (test against the icon table).
- **GX9** Glossary in `src/Knowledge/Glossary.psd1` (data only, tested like the diagnosis files); explain mode underlines terms with hover
  definitions; concept card per object type; a 4-stop tour offered once (`out\gui-settings.json`); the celebration runs once per healthy run.
  Review changes (REVIEW-GX §7): concept cards reuse the existing "What it is" notes (no second set); glossary keys are the §9 terms; the J5
  check ("no term on the Overview unexplained") also covers AIA, CDP, LDAP, CES, OCSP and "partial score" (the exit code left the Overview,
  D-36); tour stops: the score line with "held down by", What to do next, the map, Ctrl+K, each rendered at minimum size, in dark and with
  reduced motion; the celebration is built last and kept small.
- **GX10** Executive summary reporter: one printable page (score, trend when history exists, areas, top 3 actions in plain words, what was
  not checked); written under `out\` only; J6 in 2 clicks; hygiene and report tests. Review changes: reuse the Overview helpers after D-21
  and D-12 (grouped plain actions, readable titles: done in GX8b); print the "as of" date and the earlier-run notice prominently; judge the
  HTML with print CSS in a browser frame, saved under `out\` only.
- **GX11** Discriminator on PNGs and journey click paths, all states, three sizes, both themes, reduced motion on and off: every category
  8+, no Fortune 500 defect. Rounds logged in GUI-DESIGN §7. Review changes: the snapshot method is fixed first (D-07, done: `frames.csv`
  and its test); add frames for keyboard focus on nav, buttons, chips, pane links and palette rows, the options strip open, the error state
  with its actions, History with a single run, the LARGE estate on every page, a real high-contrast theme (dev VM user only, never a lab
  server), maximised on a 1920 x 1080+ screen, 150 % and 200 %; a LARGE fixture whose findings carry real status codes; a discriminator
  that runs apart from the generator (a fresh session given only the PNGs, the rubric and REVIEW-GX); every REVIEW-GX defect ID closed with
  a frame that proves it (open: D-09 Overview card centring, D-34, D-46, D-47).

## Demo site (plan of record from 2026-11-23)
Plan: `docs/DEMO-SITE.md`. World: `docs/DEMO-WORLD.md`.

| WP | Scope (build order) | Status |
|---|---|---|
| DS1 | Simulation boundary and world fixture format (baseline scenario) | DONE (2026-11-28; engine seams for clock, run identity, computer name, HTTP request and SID lookup; boundary list with a guard; baseline runs end to end, byte-identical) |
| DS2 | World PKI material (certificates and CRLs); developer tool in `tools/dev/` (owner approved 2026-11-23, CLAUDE.md rule added) | DONE (2026-11-28; 15 certificates, 7 CRLs, verified with the engine) |
| DS3 | Generator: real engine per scenario, recorded events, manifest, guards | DONE (2026-11-28; 10 scenarios in 33 s, gaps fatal, expectations, name scan, byte-identical) |
| DS4 | Site shell, design tokens generated from Theme.xaml | DONE (2026-11-28; CSP, banner, tokens with a drift test) |
| DS5 | Scenario view: mission control, map replay, findings, details with the walkthrough | DONE (2026-11-28; view computed by the window's helpers and tested against them; motion clip) |
| DS6 | Mobile, accessibility, performance budget | DONE (2026-11-28; Lighthouse on the live site, mobile and desktop, home and four scenario pages: 100 in Performance, Accessibility and Best Practices) |
| DS7 | GitHub Pages workflow (Windows PowerShell 5.1 generate job, deploy job) | DONE (2026-11-28; first run green in 7 min; pins verified against their tags; least privilege; no secrets) |
| DS8 | Launch check on the upgraded rubric; README link | DONE (2026-11-28; phone pages at 412 px via Lighthouse, README links the live site; off-network scenario teaches from local evidence) |

**Acceptance criteria**
- **DS1** A list of boundary functions, enforced by a test against the module (every function using an I/O API is listed); fixture schema
  for directory, CA, network and local data; the baseline world runs end to end with no real network, AD or COM call (a guard throws).
- **DS2** Owner approval recorded and a CLAUDE.md clarification for the developer-only tool; keys exist only in memory; only public DER is
  committed; every certificate and CRL of the world verifies with the engine's own signature code; the `forged-aia` certificate does not.
- **DS3** Every scenario of DEMO-WORLD produces `results.json`, `events.json` and `manifest.json`; output byte-identical for the same commit;
  no unexpected Error/PermissionDenied finding; the hygiene scan over the output finds only world names.
- **DS4** Plain HTML/CSS/JS, no third-party runtime; `tokens.css` generated from Theme.xaml with a drift test; CSP `default-src 'self'`; the
  "Simulated environment" banner with version and commit on every page.
- **DS5** The scenario view matches the WPF Overview, Findings and details for the same results.json (a test compares the computed score,
  areas and actions with the GUI helpers' output); replay with play, pause, speed and scrub; deep links to findings.
- **DS6** One column below 720 px, bottom-sheet details, 44 px targets; `prefers-reduced-motion`, `prefers-color-scheme`, `forced-colors`;
  first view under 150 KB compressed; Lighthouse 95+ (performance, accessibility) on the mobile profile.
- **DS7** `.github/workflows/pages.yml` as in DEMO-SITE §5; actions pinned by SHA; least-privilege permissions; generated data not committed.
- **DS8** Desktop and phone screenshots pass the upgraded rubric; README links the site and says its data is simulated.

## DONE
- Entity graph (results.json format 2, `docs/DATA-MODEL.md`): the base for G1/G2 drill-down. GUI reads format 1 and 2.
- WP1 (2026-11-21): results.json is read with the in-box JavaScriptSerializer (no size limit; 10 MB tested).
- Engine phases A-C (discovery, endpoint and CRL health, reports, exit codes); live AD discovery.
- GUI redesign passed the rubric (round 5); cancel, progress, developer snapshots.
- Audit High and Medium findings fixed (`docs/AUDIT.md`).

## BLOCKER
- SOLVED (2026-11-21): the 0x800706BA CA read failure is a DCOM access-denied for the standard account on the Root CA host (RPC fault 5 seen
  in a capture). The tool now reports it as an Inferred PERMISSION_DENIED with owner steps (`docs/RESEARCH.md`). The CA database view is still
  not in-box on clients.
- FIXED: a CDP LDAP URL without an attribute part was graded Fail (false positive). Still open: NDES is missed when the CA
  database view is unavailable (FIXED 2026-11-22: template-ACE / SPN route); the HTTPS reset on a CA host is now reported with its meaning (FIXED).

## DISCOVERY (top priority)
- **D1 Full hierarchy health.** STATUS 2026-11-21: DONE for Enterprise hierarchies (generations, AIA/CDP design and order, NTAuth vs AIA,
  offline-root CRL lifetime, OCSP unused, TLS reset, SAN without DNS); a standalone offline root is graded only from its AD-published certificate.
  Original scope: Every root, intermediate and issuing CA; every CA certificate generation; every AIA, CDP and OCSP
  URI (HTTP, LDAP, file) actually tested; CRL freshness and publication (AD vs HTTP vs the CA's own CRL); delta CRLs;
  offline-root CRL risk; NTAuth and AIA containers. For anything not working, explain WHY (layered diagnosis).
- **D2 Endpoint identity.** STATUS 2026-11-21: DONE (WP2: A/AAAA, PTR, CNAME chain, TLS names, Server header, Web Enrollment). Original scope: For every link that responds or issues certificates: resolved IPs, reverse DNS, the CNAME/alias
  chain to the real host, the TLS certificate names and the server header.
- **D3 Local evidence.** STATUS 2026-11-22: DONE (WP4: stores, template extension, Lifecycle and autoenrollment events, policy cache). Original scope: Work out how this computer's certificates got here (stores, template extension, issuing CA,
  autoenrollment and lifecycle event logs, CEP policy) and use that as discovery.
- **D4 NDES / SCEP / Intune Certificate Connector.** STATUS 2026-11-22: DONE (WP3: template-permission / SPN route, RA certificates, graph; the connector is checked on this computer only).
- **D5 Research tools.** Allowed in the lab for understanding; the product stays in-box only.

## GUI
- **G1** STATUS 2026-11-22: DONE (WP5). Drill into any object or result (CA, certificate, CRL, endpoint, template, finding), with links between related objects
  (certificate > issuer > CRL > endpoint) and a way back.
- **G2** STATUS 2026-11-22: DONE (WP5). "Where this exists" panel: every place an object was seen (AD container, CA server, HTTP, LDAP, local store, event log)
  with confidence, plus places where it is expected but missing.
- **G3** STATUS 2026-11-22: DONE (WP6, PKI services page). NDES / SCEP / Intune section.
- **G4** STATUS 2026-11-22: DONE (WP5). Show endpoint identity (IP, host, alias).
- **G5** STATUS 2026-11-22: DONE (WP5, one note per object type). A short "what is this and why it matters" note per object type; the tool should help people understand PKI.
- **G6** Superseded by the GUI program (GX4 toasts, GX5 themes, remembered layout in GX4/GX9).

## HOUSEKEEPING
- Remaining Low audit items (L1-L4, L6-L11; L5 is fixed).
- Phase E (`-CertificateFile`, `-IncludeCertUtilVerify`, AD dependencies, CES SPN review).
- A fresh audit after major changes.

## NIGHT-1 follow-ups (2026-11-30)
| Item | Scope | Status |
|---|---|---|
| N1-V | Independent verification of C1 (matrix), C2 (issued certificates) and fixes N1-09, N1-11, N1-13, N1-15, N1-16, N1-18, N1-19 | TODO |
| N1-07 | CES/CEP found by 401 on their standard paths on a CA host: report as installed, not published | DONE in FIX-2 (`a003a62`), awaiting independent verification |
| N1-10 | CA auditing and CA-side ESC6/7/11 | DONE in FIX-2 (`c05d007`): read-only on the CA hosts, "needs rights" otherwise; awaiting independent verification |
| N1-14 | ESC15 (schema 1, enrollee-supplied subject, no client auth) | DONE in FIX-2 (`c05d007`), awaiting independent verification |
| N1-17 | NDES server kept when its RA templates are unpublished; Warning for the unpublished RA templates | DONE in FIX-2 (`606fecf`), awaiting independent verification |
| LAB-2 | `sub-ca02` under `Example-Root-CA2` (`docs/LAB-BUILD.md` section 7), then the HTTP publication-point scenarios and CA expiry scenarios | DONE in BUILD-2 (build + nine publication scenarios); CA expiry scenarios still TODO |

## FIX-2 follow-ups (2026-11-30)
| Item | Scope | Status |
|---|---|---|
| F2-V | Independent verification of FIX-2 B1-B7 and the C3 fixes (F2-01 part, F2-02) | TODO |
| F2-01 | Real OCSP health: one anonymous OCSP GET request (RFC 6960 GET form) per responder that certificates name, for a serial of a certificate the CA issued; tells a stopped responder service from a working one | DONE in BUILD-2 D3 (owner decision D15), awaiting independent verification: anonymous RFC 6960 GET with a run-unique serial, 64 KB cap, only addresses from CA configuration or verified certificates; live proof with the service-stopped scenario |
| F2-03 | `AD_CA_CERT_NOT_PUBLISHED` first cause for a subordinate whose current certificate was removed from AIA | DONE in FIX-4 (`a06c0b5`), awaiting independent verification |
| F2-LAB1 | Find why the configured responder kept answering "good" for a revoked certificate (CRL cache) | DONE in BUILD-2 D1 (cause); FIX-4: repair script RP-25 proven; detection is F4-05 |
| F2-LAB2 | Inject "OCSP signing certificate missing" (the responder's signing certificate is not in a computer store) | TODO |
| C4 | The SCENARIOS.md scenarios still not run that fit the NIGHT-1 rules (S-20 to S-30 remainder, S-47, S-48, S-50) | TODO |
| GUI | AUDIT-5 A5-17 (labels "WebEnrollment", "FreshestCRL", the switch name on screen), A5-21, A5-22, A5-23, A5-28, A5-30, A5-31 | A5-31 done and A5-28 partly done in GUI-2 (see GUI-2 follow-ups); the rest TODO (GUI session) |
| A5-19, A5-24, A5-26 | Merge one AD CRL object read through two URL forms; probing members of an RA-template group; routing by wording | TODO (design) |

## GUI-1 follow-ups (2026-11-30)
What GUI-1 built is in `docs/PROGRESS.md`; its scores are in `docs/GUI-DESIGN.md` section 7 ("awaiting independent discriminator").
Left for later, in the order a demanding PKI owner would ask for them (R numbers: GUI-DESIGN section 10):
- [x] **Independent rubric round on GUI-1** (JUDGE-1, 2026-11-30): **not a pass**; see `docs/REVIEW-GUI-1.md` and the work package
  GUI-2 below. Still open from it: a human pass for focus visibility and real Windows high contrast (R17).
- [x] **A faithful second hierarchy in the demo-world simulator.** DONE in FIX-5 D1: the simulated world holds the second hierarchy (tools/dev/demo-site/New-MspkiEstateWorld.ps1, scenario two-hierarchies outside site/world) and New-MspkiEstateSample.ps1 is an engine run by default; the window tests keep their example.test builder (naming rule); the public site is unchanged. Was: today the two-hierarchy sample is DERIVED: a real simulated run plus a
  second hierarchy, matrix rows and issued rows added by the developer tool and summarised with the product's own functions. The
  simulator should serve the second hierarchy itself so that the engine discovers it; then the public demo site can show the page.
- [x] **The hierarchy in report.html**: FIX-4 D1 (`dd38482`), a "CA hierarchy" block opens "CAs and templates"; awaiting independent verification.
- [ ] **Map link routing** (R9): a dotted link can still cross a CA label; fit-to-window at 1920 leaves the map small (A5-31 rest).
- [ ] **Remembered layout** (R12): column widths, splitter positions, last page and last view per page; a column chooser for the
  Findings grid, the matrix and the issued-certificates table.
- [ ] **Issued certificates, next steps:** a per-template and per-requester drill-down as their own sortable tables; the row cap as a
  run option on screen; a "renewal calendar" (certificates that expire per week) on the Timeline page.
- [ ] **Matrix, next steps:** freeze more than one column on request; a "differences only" export; compare the matrix of two runs
  (History page).
- [ ] **Content dialogs instead of Windows message boxes** (R13) and a collapsible filter row on the Findings page at minimum size (R15).
- [ ] **Density and print** (R16): a compact density setting; print or export of any single page, not only the executive summary.
- [ ] **A5-28 rest:** an absolute freeze budget measured through the Windows message queue from outside the process (the tester
  harness does it for a live run; the unit suite measures the window thread from inside).
- [x] **Owner decision: what a CA with only informational findings is called.** Decided: the healthy status with the number of notes (FIX-3 A7). Today its status pill says "Information" (Hierarchy,
  CA card, map). "Healthy" may be what a reader expects; the change touches every place a CA status is shown.
- [ ] **Text that still ends in an ellipsis** (partly done in GUI-2: the issued-certificates table shows names whole first and has a column chooser; every cut text has its whole text as tooltip and accessible name, which a test enforces; the Findings message column is still cut at every size). (GUI-DESIGN section 7, GUI-1 round 3): requester, common name and serial number in the
  issued-certificates table; the Findings message at the minimum size; a long detail under the Overview headline. Wrapping rows, a
  column chooser or a wider default window are the options.
- [x] **PKI services at 1920** (R14): GUI-2 Part C: two columns of cards when the list is at least 900 px wide. Was: the page now opens on a service; a two-column card layout would use the width better.
## GUI-2 work package (from JUDGE-1, 2026-11-30): what the independent round found on GUI-1
Source: `docs/REVIEW-GUI-1.md` (scores, defects D1-D27 and O1-O8, job walk-throughs, honesty check). Verdict: not a pass (A5 6, A10 6,
A3 7, A9 7, C1 7, C3 7, C4 7). One session, in this order; every item gets a test that fails first, and the round is judged again by a
session that did not write the code, with a normal-user run and every issued-certificate state among the frames.
- [x] **1. Honesty (release-blocking).** FIX-3 Part A (2026-11-30): fixed, awaiting independent verification. D1: a CA's CRL state comes only from CRL findings of that CA's own key (the CA-card rule
  counts the root's CRL findings for an unread sub CA: a green "CRL Healthy" for a CRL never checked). D2: issued rows' UTC times are
  parsed as UTC (the certificate pane is 4 h off and says UTC). D3: an expired certificate says "Expired", never a green "Issued" tick.
  D7/D8: the component-missing state drops "Nothing is wrong with the CAs" and the needs-rights lock. D23: "normal for built-in
  templates" only for built-in templates.
- [x] **2. Screen readers.** FIX-3 Part B (2026-11-30): fixed on every page, awaiting independent verification. D5: automation names for the matrix's CA column headers (today PowerShell hashtable text), empty cells
  ("not published"; today "Item: System.Data.DataRowView ...") and issued rows (today "System.Data.DataRowView"); D27: status in each
  hierarchy row's sentence; D6: chips must filter when toggled through UI Automation. The window test asserts that no automation name
  on the page contains `System.` or `@{`.
- [x] **3. Nothing cut or overlapping.** GUI-2 Part A (2026-11-30): fixed, with a window test that walks every page at both sizes; awaiting the release audit. D4 (Status pill "Could not chec" at 1920, normal-user run), D10 (empty-state icon over the
  grid header), D12 (template names at the minimum size on real names; short names at 1920), D13 (issued table: drop the CA prefix,
  add "Valid from"), D14 (wrap host names and DNs only at dots and commas), D17 (no nested scroll bars), D18 ("(s)"), O1 (Overview map
  top nodes cut), O2 (run-on headline detail, "were" for "was"), O3 ("WebEnrollment", "Usable: Yes" on a 403/401 address).
- [x] **4. Density at the minimum size.** GUI-2 Part A (2026-11-30): fixed (8 template rows, the pane in the "no rows" states, a 760 px measure on Learn); awaiting the release audit. D9: 8 or more template rows (one-line legend and notice); the issued "no rows" states use the
  pane; Learn's detail column at 1920.
- [x] **5. Findability.** GUI-2 (2026-11-30): D11, D19, D21, D22, D24, D25, D26 fixed; D20 partly (see GUI-2 follow-ups); awaiting the release audit. FIX-3 B4 did D16 and the tile entries (awaiting independent verification); D11 and D19-D26 are open. D16: the palette ranks the page's own entry first for a CA or template name; the issued tiles in the
  palette; D11: the pane clears when its item leaves the list; D19-D26 as listed.
- [x] **6. Engagement.** GUI-2 Part C (2026-11-30): "Show on the map" and the M key open the Discovery map on a CA of the hierarchy; the renewal calendar stays open (GUI-1 follow-ups). A hierarchy row opens that CA on the map (or a small tree diagram on the page); the renewal calendar above.
- [x] **Judging method (FIX-3 Part C).** One call renders the full review frame set (normal-user run, administrator run, simulator
  sample, every issued-certificate state, both themes, both sizes); `docs/TESTING.md` says every GUI round renders it.
## GUI-2 follow-ups (2026-11-30)
What GUI-2 built is in `docs/PROGRESS.md`; its scores are in `docs/GUI-DESIGN.md` section 7 ("awaiting the release audit"); the status
of every defect of the independent round is in `docs/REVIEW-GUI-1.md` ("Status after GUI-2").
- [ ] **The release audit judges GUI-2** from the full review set (a session that did not write the code), and a person checks focus
  visibility, real Windows high contrast, DPI above 100 percent and a screen reader on the new screen.
- [x] **Three stages above the 50 ms rule** (DONE in FIX-5 B5, `05f8ef1`: Findings 34 ms, Objects 21 ms, Tree 4 ms, best of three) when results are put on screen (measured in the suite since GUI-2: Findings about 156 ms,
  Objects about 163 ms, the map tree about 91 ms; budgets hold them where they are). Each needs to be split into shorter steps.
- [ ] **Fix-script screen, next steps:** type the values in the window (today a value the run cannot know is `<REPLACE-ME:Name>` and
  the user replaces it in their own editor); fill more values where the finding states them exactly (each needs a `FillFrom` rule
  and a recorded finding); a chooser with a comparison when several scripts fit one finding.
- [ ] **Issued certificates with several CAs at the minimum size** (FIX-5 B7, `0c45103`: the CA column is now on show by default with two or more CAs; left for the GUI polish session: the names get less room at the minimum size) (REVIEW-GUI-1 D20, partly fixed): the CA column joins only when
  every name stays whole; a short CA mark per row would say the CA without a column.
- [ ] **Findings rows: the message is cut at every size** (the pane has it whole). A wrapping message or a wider default split.
- [ ] **Not changed in GUI-2:** O4 (History in the snapshot set shows the developer's other runs), O6 rest (zoom bar and minimap over
  nodes at the minimum size), O7 rest (the Learn card is mostly empty at 1920), O8 (Timeline rows at the minimum size), the engine's
  wording of the run limits and of some finding messages (they name components such as the CA database reader).
- [ ] **The Findings filter row at the minimum size** takes three lines once the "Fix script" chip is there (R15: a collapsible row).
## Fix scripts (FIX-3 Part D, 2026-11-30; completed in FIX-4, 2026-12-01): the catalog is data; the screen comes next
*The counts below are those of their date. Current (LAB-7): 44 entries, 29 offerable, 14 under revision, 1 withdrawn (`docs/LAB-7.md`).*
- [x] **Catalog** `src/Knowledge/FixScripts.*.psd1`, loader and matcher in `src/Model/FixScripts.ps1`, the matching ids on each finding in
  results.json (`FixScripts`). FIX-4: 26 entries, **24 offerable** (RP-01 to RP-24 and RP-26), RP-25 proven but not offered (no finding,
  F4-05). Awaiting independent verification.
- [x] **"Offerable" defined and enforced** (FS-06, `tests/Fix4.Offerable.Tests.ps1`): every field filled, every parameter described, risk and
  restart impact in the FIX-MODE form, mapped to a finding the product really emitted in the lab, five lab dates equal to the playbook's.
- [x] **Playbook gaps filled from lab evidence**, all scripts rewritten for a stranger and proven again; the seven unmapped entries mapped.
- [x] **FS-03 and FS-05 tests** (the five dates against the playbook; numbered precheck, backup, change and verify steps and plain result lines).
- [x] **Coverage table** (FIX-MODE section 11, `tests/Fix4.Coverage.Tests.ps1`): 143 topics; 31 offerable, 70 guided, 9 nothing yet, 33 nothing to repair.
- [x] **"Copy fix script" in the window and report.html** (FS-01, FS-02): GUI-2 Part B (2026-11-30), design in GUI-DESIGN section 12; awaiting the release audit. Was: show the texts beside the script and copy it, for offerable
  entries only (the data is complete since FIX-4). A GUI session.
- [ ] **Nothing-yet rows** (FIX-MODE section 11): "publish a CRL now" for an online CA (`CRL_EXPIRED`, `CRL_EXPIRING`, overdue),
  `CRL_NUMBER_MISMATCH`, `CRL_PUBLICATION_FAIL`, `ENROLLMENT_OBJECT_CERT_MISMATCH`, `PTR_MISSING`, `PTR_OTHER_HOST`, and
  `LOCAL_STORE_MISSING` (RP-27 with `certutil -pulse` was disproven in the lab).

## FIX-4 follow-ups (2026-12-01)
| Item | Scope | Status |
|---|---|---|
| F4-V | Independent verification of FIX-4: the offerable definition, the 24 offered entries (their texts and mappings), the coverage table, D1 report hierarchy, D2 fixes (F2-03, B2-03, B2-10) | TODO |
| F4-01 | While an issuing CA is stopped, the responder it names is reported as named by nobody (`OCSP_UNUSED`) | DONE in FIX-5 B3 (`3dd2e2d`), awaiting independent verification |
| F4-02 | One stopped responder pool gives two OCSP findings that say the same 503 | DONE in FIX-5 B3 (`3dd2e2d`), awaiting independent verification |
| F4-03 | A CRL served as `text/plain` also raises `RETRIEVAL_ORDER` although Windows still reads it | DONE in FIX-5 B3 (`3dd2e2d`, narrowed in `0d96d23`), awaiting independent verification |
| F4-04 | "created its newer CRL only 10 minutes ago" counts the CA's back-dating of this-update | DONE in FIX-5 B3 (`3dd2e2d`), awaiting independent verification |
| F4-05 | A responder that answers "good" for a revoked certificate is never reported (Medium); when a finding exists, RP-25 can be offered | DONE in FIX-5 B2 (`4388cee`, owner decision D20): proven live with both accounts; RP-25 offered; awaiting independent verification |
| B2-04, B2-05, B2-07 | Matrix "may auto-enroll" names in CSV and report; one CA named one way; one missing alias gives 14 findings | DONE in FIX-5 B4 (`4388cee`) with History compatibility (DATA-MODEL), awaiting independent verification |

## Open design decisions waiting on the owner (FIX-5 E2, 2026-12-01; question, options, recommendation)
- **A5-19, one AD CRL object read through two URL forms.** Q: show one CRL read under two LDAP spellings as one finding? Options: (a) merge
  by the object read (DN + attribute) with both URLs in the evidence; (b) keep one finding per URL. Recommend (a): it is the same object; the
  key keeps the first URL, `MergedKeys` (FIX-5 B4) keeps History pairing.
- **A5-24, SCEP requests to members of an RA-template group.** Q: may up to 25 member computers of a group that can enroll on an NDES RA
  template get the two anonymous SCEP GETs? Options: (a) only members with an HTTP SPN or a second sign; (b) accept as evidence-named;
  (c) never. Recommend (a): rule 4 wants proof that a host is PKI; an HTTP SPN plus the RA template right is that proof.
- **A5-26, routing by wording.** Q: coverage and diagnosis topics match on message text, so a reworded message can move a finding. Options:
  (a) a `Rule` field set where the finding is made, matched first; (b) keep text rules plus the static test FIX-5 B6 started. Recommend (a),
  done mechanically topic by topic with a test that every finding of the lab fixtures keeps its topic.
- **Several fix scripts on one finding.** Q: when two offerable entries fit one finding (today it never happens in the catalog), what does
  the window show? Options: (a) a chooser listing each with "why this one" from its AppliesTo; (b) the first only; (c) refuse to offer.
  Recommend (a) with the most specific rule first (message match before topic match), designed in the GUI polish session.
- **A5-10, end-entity certificates as evidence for a CA's AIA/CDP design.** Q: may certificates in this computer's stores (and those seen
  in TLS) feed the publication check when the CA itself could not be read? Recommend yes, as `Referenced` (never `Confirmed`), labelled
  "from a certificate this CA issued", so an unreadable CA still gets its design judged.
- **The standard SCEP path on a proven CA host (D1-WP3).** Q: try `/certsrv/mscep/` on a host proven to be a CA? Recommend yes, the two
  anonymous GETs only (never the admin page without `-IncludeNdesAdminProbe`), since the host is already proven PKI (rule 4).
- **REQUIREMENTS §10 approval (FM0).** Q: approve the Fix-mode requirements so FM1 can start? Recommend approval as written plus FS-06
  (offerable) and the D19 exit-code rule; FM1 starts with the module skeleton and its separation tests.
- **Window tests and the engine-produced sample (FIX-5 D1).** Q: the window tests use an `example.test` sample built by hand, because the
  simulator's world uses demo-world names (rule 2). Options: (a) an `example.test` twin of the simulated world; (b) allow the demo-world
  sample in tests; (c) keep both. Recommend (c) for now and (a) when the world is next regenerated.

## FIX-5 follow-ups (2026-12-01)
| Item | Scope | Status |
|---|---|---|
| F5-V | Independent verification of FIX-5: D19 exit codes (live, both accounts), F4-05 detection (re-inject recipe in SCENARIOS §3.5), F4-01 to F4-04, key rules 2 and History across builds, the 50 ms steps, parity data and report sections, the engine-produced sample | TODO (release audit, scope in `docs/AUDIT-6-SCOPE.md`) |
| GUI polish | Issued table names at the minimum size with the CA column; the five parity screens (GUI-DESIGN §14); the fix-script chooser (decision above) | TODO (GUI polish session) |
| Owner decisions | The eight questions in "Open design decisions waiting on the owner" above | Waiting on the owner |
| Lab plan | Migration and decommission of the legacy hierarchy (SCENARIOS §10, D21) | Plan stub; needs an approved plan |

## BUILD-3 follow-ups (2026-12-02)
| Item | Scope | Status |
|---|---|---|
| B3-V | Independent verification of BUILD-3: C3-01 to C3-22 (fixed ones), RP-28 to RP-41 (each re-run on the lab's recipe in SCENARIOS §3.7 and §3.9), decommission readiness (live: every Enterprise CA "Not ready" with its real dependencies), the CES/CEP claims in AUDIT-6-SCOPE §10 | TODO (release audit) |
| Open defects | C3-07 (the matrix does not say a template allows key-based renewal), C3-10 (a published CES whose server closes every TLS handshake: weak first cause), C3-18 (a renewal-only CES caches CA settings until its pool recycles: not visible to the product) | Fixed in BUILD-4 E4 (awaiting independent verification) |
| RP-29 duplicate | `-RemoveFrom` of the SPN script is unproven: the directory refuses a duplicate SPN (needs an attended scenario with uniqueness relaxed, or stays guided) | Owner decision |
| GUI | The "Decommission readiness" screen (GUI-DESIGN §15) and the five parity screens (§14) | TODO (GUI polish session) |
| Client scenarios | Part G (autoenrolment GPO on a test OU, client-side faults) needs a Windows 11 client that answers remote management | Waiting on the owner (private owner steps) |
| Cross-forest | The second forest's side of the cross-forest enrolment (firewall, trust of the new root, the request) | Waiting on the owner (private owner steps) |
| Lab plan | Migration and decommission of the legacy hierarchy: SCENARIOS §10 stages 0 to 8, each an attended or approved batch (D21) | Needs an approved plan per stage |
| Timing test under load | `tests/Gui1.PkiWindow.Tests.ps1` "keeps every action on the matrix under 50 ms" failed twice in full suites in BUILD-3 (59.5 ms and 53.1 ms on different steps) and passes alone (about 29 ms): measure on an idle window thread or take the best of more samples | Done in BUILD-4 E5: warm-up, full GC before each sample, median of 7; budget unchanged; full suite clean |

## BUILD-4 follow-ups (2026-12-02)
| Item | Scope | Status |
|---|---|---|
| B4-V | Independent verification of BUILD-4: C3-07, C3-10, C3-18, B4-01, B4-05, B4-08, B4-09, B4-12, B4-13, B4-14 (SCENARIOS 2.3); RP-42 to RP-45 on their recipes (SCENARIOS 3.12); the claims in AUDIT-6-SCOPE area 11 | TODO (audit) |
| Open defects | B4-02, B4-03, B4-06, B4-07, B4-10, B4-11 (Low or report-only); B4-15 (templates NDES uses: NDES registry), B4-17 (member time source): remote administrator reads; B4-16 (DNS view of this computer vs the domain DNS: a raw DNS probe) | B4-15/16/17 need an owner decision (new reads or probe); the rest TODO |
| RP-45 | Member time-source fix script: proven in the lab but not offered until the product detects the fault (B4-17) | Waiting on B4-17 |
| Lab | OCSP off the legacy root server, Windows 11 clients in both domains, the second forest's router rules, a SCEP test client (private LAB-NEEDS, BUILD-4 section) | Waiting on the owner |

## RECOVER-1 follow-ups (2026-12-02): leave nothing running
| Item | Scope | Status |
|---|---|---|
| Leftover check | `tests\Invoke-MspkiTestSuite.ps1 -CheckOnly` at the start and end of every session; the full suite only through the harness (time limit, ends the process tree); `tests\zzz-NoLeftovers.Tests.ps1` ends every suite (TESTING "Leave nothing running") | Done; standing rule (CLAUDE.md) |
| Dialog seam | `Assert-MspkiGuiNoTestDialog` in front of the message box, the open-file dialog and the shell hand-off; window tests through `Invoke-TestStaWindow` | Done |
| Developer tools | `tools\dev\` renderers and the private run harness still start their own processes outside the suite harness: give each the same time limit and tree end when next touched | Open (Low) |

## AUDIT-6A work package (2026-12-02): fixes from `docs/AUDIT-6A.md`
Source: `docs/AUDIT-6A.md` (independent release audit, first half: the Fable-built and Sonnet-built groups, the whole window, the Part B
sweeps). Verdict: not ready for a test release; 37 findings (High 4, Medium 19, Low 14); rubric not a pass (A5, A9, A10 6; A3, C1, C4 7);
persona ease 3.3. Every sweep is clean. Each item gets a test that fails first and is verified by a session that did not write it.

| # | Group | Findings | Status |
|---|---|---|---|
| 1 | Mechanical, release-blocking | A6A-01 (escape U+2018 to U+201B in the script's command line, or leave the placeholder; a parse test per quote character), A6A-35 (apply the current search, CA and quick filter once the issued rows load; a window test that picks a tile before the rows arrive and checks the rows and the "Showing" line) | Fixed in FINISH-1 (2026-12-05), awaiting final verification |
| 2 | Mechanical, honesty | A6A-04 (one area table for score, coverage and summary), A6A-06 (the "Not read" reason from the CA's own finding; one word per state), A6A-07 (no repair card on Information findings), A6A-08 (verdict from the finding), A6A-13 (one rule for a CA's state), A6A-14 (count the row, or "Notes"), A6A-20 (one status for "component not on this computer") | 
| 3 | Mechanical, tooling, tests and speed | A6A-10 (review-set renderer: explicit base, an end-to-end test), A6A-19 (ship the user guide and the changelog; check every relative link), A6A-34 (Findings, Services and Objects stages under 50 ms on a real-size file; the stage test on such a file), A6A-22 (history scan only for new commits), A6A-26, A6A-32 | A6A-10 and A6A-34 (the three stages) 
| 4 | GUI polish session | A6A-03 (Overview map card: no edge without both ends), A6A-11 (eight Findings rows at the minimum size), A6A-12 (whole severity words), A6A-15 (map at the minimum size), A6A-16 (undo beside risk and restart), A6A-18 (a focus mark on read-only boxes), A6A-21 (the chosen CA's column first), A6A-29, A6A-30, A6A-31; then a fresh independent rubric round on the full review set (A6A-02) | A6A-03, 11, 12, 16, 18, 21, 30 and the first half of A6A-15 
| 5 | Engine | A6A-27 (a starting, stopping or paused service reported as read, Inferred, re-read once), A6A-33 (a severity for every Fail) | TODO |
| 6 | Owner decisions | A6A-05 (call a root "offline root" only when a CA of this forest chains to it), A6A-09 (score enrolment failures seen on this computer in "Enrollment services"), A6A-17 (fit: "confirm the cause first" on every Inferred finding; RP-03 only for a name that is published) | Decided (D22, D23) and built in FINISH-1, awaiting final verification |
| 7 | Low, mechanical | A6A-23, A6A-24, A6A-25, A6A-28, A6A-36, A6A-37 | A6A-23, 28, 36, 37 fixed in FINISH-1, awaiting final verification; A6A-24, 25 TODO |
| - | Needs a person | a screen reader on the fix-script screen and "CAs and templates"; real Windows high contrast (F-44); DPI above 100 %; the window as the normal user (E2: the scheduled task starts the command line only); a downloaded zip under RemoteSigned | Owner or testers |

## AUDIT-6B work package (2026-12-05): fixes from `docs/AUDIT-6B.md`
Source: `docs/AUDIT-6B.md` (independent release audit, second half: the fix-script catalog, the Opus-built engine work, accuracy against
the real lab, live proofs, the documents, rulings). Verdict: not ready for a test release; 54 findings (Blocker 1, High 10, Medium 24,
Low 19). Seven of seven injected faults were detected; ten offered scripts ran well on the lab; the offer itself is not safe yet. Each
item gets a test that fails first and is verified by a session that did not write it.

| # | Group | Findings | Status |
|---|---|---|---|
| 1 | Release-blocking: a running CA called a leftover, and the scripts that remove its objects | A6B-01 (Blocker), A6B-02, A6B-22: a CA is a leftover only when the directory and the domain's own DNS agree (owner decision B4-16); RP-37 to RP-41 prove it from a second place and need a switch that states "this CA is retired"; a test with a name that only the local computer cannot resolve | A6B-01 and A6B-22 
| 2 | Release-blocking: catalog entries rated High | A6B-03, A6B-04, A6B-06, A6B-07, A6B-08, A6B-09 and the rule A6B-05: fix and prove again, or withdraw the entry from the offer (data only) | Offer closed in FINISH-1 (D23, D26: the rule A6B-05 is built; RP-33 withdrawn; the other entries under revision, not offered). Fix and prove again: TODO (next session) |
| 3 | Release-blocking: the Online Responder | A6B-21, A6B-10 (HTTP 500 is not "service stopped"; RP-18 only for a stopped service; read the revocation configurations' error codes where rights allow), then A6B-28, A6B-37, A6B-46 (one request set per CA behind an address) | TODO |
| 4 | Engine accuracy | A6B-23 to A6B-27, A6B-40, A6B-41, A6B-45 (name what depends on a stopped CA), A6B-47 (count checks per CA), A6B-48, A6B-49 | TODO |
| 5 | Catalog and scripts, Medium | A6B-11 to A6B-19, A6B-50 | A6B-15 (pills), A6B-17 (security software note), A6B-19 (coverage table) fixed in FINISH-1, awaiting final verification; entries with the verdict "offer after changes" under revision, not offered; script repairs TODO |
| 6 | Documents | A6B-51 (what security software sees; requester names), A6B-52 (after groups 1 to 3), A6B-53, A6B-54 | TODO |
| 7 | Owner decisions | The rulings of Part G: G1 (thirteen, including A5-19, A5-24, A5-26, the chooser, B4-15, B4-16, B4-17), G2 (no administrator-only outcome raises the exit code; a partial score that names what was not read), G3 (the gate for "Copy fix script" and for Fix mode), G4 (the Online Responder on its own member server) | G1 to G3 decided (D22 to D27) and built in FINISH-1, awaiting final verification; the exit code part of G2 needs the engine (A6B-27, A6B-49): TODO; G4 open |
| 8 | Low | A6B-20, A6B-29 to A6B-39, A6B-42 to A6B-44 | TODO |
| - | Not checked, needs the lab or a person | The issued-certificate inventory live (the reader is not on the audit computer); the stale responder answer on the CA the product asks about; 33 offerable scripts not run by an auditor; the undo of RP-37 and RP-40; the window as the normal user | Owner or next audit |

## FINISH-1: engine gaps (2026-12-05): causes a fix script repairs that the engine cannot confirm yet
Rule (owner decision D23, `docs/FIX-MODE.md` section 12): a script is offered only when the run's own evidence confirms the cause it
repairs. The seven entries below are judged safe by the audit and stay `Offerable` in the catalog, but no finding can offer them until
the scan engine records the evidence named here (read-only, bounded, in-box). Until then their findings show the guided steps.
The same list is data in `src/Knowledge/FixCauses.psd1` (`Confirmable = $false`, with `Needs`); `tests/Finish1.FixStates.Tests.ps1`
keeps the two in step. Each is an engine session of its own, test first.

| Cause | Script | Evidence the engine must add | Status |
|---|---|---|---|
| `dns-alias-missing` | RP-03 | The domain's own DNS servers, asked directly (the helper built for CA hosts in FINISH-1 A4), say the name of a failing CDP, AIA or SAN address does not exist, and the name lies in a DNS zone of this forest. A lookup that fails on this computer is not this evidence | DONE (FIX-6: Add-MspkiDnsAliasMissingCause asks the forest's DNS servers directly through Get-MspkiForestDnsAnswer, the helper the CA host facts use; proven live with both accounts on a test certificate whose CDP names a missing name) |
| `ndes-pool-stopped` | RP-15 | The `Server` header of the HTTP 503 answer kept by the web probe (`Microsoft-HTTPAPI`: the HTTP driver answered because no application pool took the request), or the pool state read on the host with rights | DONE for a host that a published SCEP address names (FIX-6: the 503 that HTTP.sys sends itself, Server header Microsoft-HTTPAPI; Get-MspkiHttpDriverUnavailable). A host that only NDES template evidence names stays Inferred and is not stamped (the lab NDES is such a host): closing that needs the pool state read on the host with rights, an owner decision |
| `ocsp-pool-stopped` | RP-19 | As above for the Online Responder address | DONE (FIX-6: the 503 that HTTP.sys sends itself, Server header Microsoft-HTTPAPI; Get-MspkiHttpDriverUnavailable) |
| `ces-pool-stopped` | RP-28 | As above for the CES and CEP addresses; a refused connection on TCP 443 alone stays a symptom | DONE (FIX-6: the 503 that HTTP.sys sends itself, Server header Microsoft-HTTPAPI; Get-MspkiHttpDriverUnavailable) |
| `service-template-unpublished` | RP-17 | The template names the NDES server is configured to use, read from its registry (administrator, remote; ruling B4-15), so that the templates of a retired NDES are not published again | DONE (FIX-6 engine; LAB-5 stamp): Get-MspkiNdesTemplateConfig reads the three template names on a host proven to be NDES and Test-MspkiNdesTemplatePublication reports a template its CA does not publish (Fail, Confirmed). LAB-5 recorded the lab finding on the NDES's own CA (owner authorisation: one template removed from that CA's list), turned the stamp on, and RP-17 passed its live cycle (Offerable; docs/LAB-5.md). |
| `crl-file-missing-on-web` | RP-20 | Beside the HTTP 404: the same folder serves another file that the addresses of this CA lead to in this run, and the file name holds no plus sign or IIS itself answered 404.0 (the substatus read from its error page) | Done (FIX-6 C, proven live on web01) |
| `web-site-stopped` | RP-24 | Beside the refused connection on TCP 80: the same address accepts a connection on another port in this run, or the site state read on the host with rights | DONE (FIX-6: the TCP probe records a refusal; Add-MspkiWebSiteStoppedCause needs another port of the same host or address accepted in this run, as the CA host's RPC port when the CA serves its own files). Where the publication host is contacted on no other port (the lab's), it stays a symptom: closing that needs the site state read on the host with rights, an owner decision. FIX-7 (V1-22) withdrew the port rule; FIX-8 (owner decision D31): the site state is read on a host that this run saw serving a PKI address (administrator only, read-only, never changes the exit code), and the cause is stamped only when that read saw the site stopped. DONE |
| `ca-host-firewall-block` | RP-43 | A local inbound block rule on the CA host that covers this computer's address on TCP 135 or the CA's RPC ports, read on the CA host with rights. Reading the CA host's firewall rules is outside owner decision D11 (CA-side settings), so this needs an owner decision first; a timeout on TCP 135 alone stays a symptom (a network firewall gives the same) (FIX-6, A6B-09) | Owner decision |
| `ca-dcom-limits-missing-entry` | RP-05 | The machine-wide DCOM limits of the CA host (HKLM\SOFTWARE\Microsoft\Ole: MachineAccessRestriction and MachineLaunchRestriction) read on that host with rights. That read is outside owner decision D11 (CA-side settings), so this needs an owner decision first; an "access denied" from the CA alone stays a symptom (the CA's own security gives the same) (FIX-6) | Owner decision |
| `crl-share-write-denied` | RP-23 | The rights of the CA's computer account on the publication share and its folder, read on the web server with rights, or the CA's publication-failure events (65/66) read on the CA host. Neither is a CA-side setting under D11 | Owner decision |
| `local-nrpt-rule-wrong` | RP-44 | A read of this computer's local NRPT rules (`Get-DnsClientNrptRule`, in-box, read-only) beside the direct query to the domain's DNS servers, in the analyzer that reports a name this computer cannot resolve | TODO |
| `member-time-source-manual` | RP-45 | A read of the member's time service settings and current source (B4-17): locally for this computer, remotely with administrator rights | TODO |
| `ces-host-retired` | RP-33 | The proof of retirement (`Get-MspkiCaRetirementProof -Kind HostRetired`) made by the CES analyzer for the host of a published CES address that does not resolve; today it is made for CA hosts only. FIX-8 (V1-03) rebuilt the proof in RP-33 itself: the forest's DNS servers say no such name, no account of the forest holds HTTP/<host> or HOST/<host>, and a Kerberos address of that host is published; the engine would need the same three facts | TODO |
| `enrollment-web-tls-certificate-wrong` | RP-32 | A CES or CEP TLS finding graded Confirmed that names the server certificate the handshake got and the host name it does not cover (the handshake already reads both) | TODO |
| `ces-delegation-missing` | RP-30 | The identity of the CES application pools, read on the CES server with rights, and the resource-based delegation on the CA computer | Owner decision |
| `ces-account-disabled` | RP-31 | The identity of the CES application pools, read on the CES server with rights (the run infers the account from the SPN it holds) | Owner decision |

Narrower than the cause could be, on purpose (each can widen in an engine session, test first):
- `ntauth-missing-ca-certificate` (RP-10) is confirmed only when NTAuth answered with at least one other certificate: discovery does not
  record "the NTAuth object was read and is empty", and an object that gave nothing may not have been read.
- `template-broad-rights` (RP-14) is not confirmed when a Deny ACE may cancel the grant, for ESC15 (depends on the CA's update level)
  or for ESC9 (review only).
- `ca-host-retired` has no script that may use it today: RP-37 and RP-41 are withdrawn, RP-38 to RP-40 are under revision (D26).
  The engine now proves it (FINISH-1 A4: `Get-MspkiDomainDnsAnswer` and `Get-MspkiHostComputerAccount`, FIX-MODE section 12.11).
- The direct DNS question is built for CA hosts only. The same question for the host of a failing CDP, AIA or SAN address
  (`dns-alias-missing`, RP-03) is the next use of it; a CA host below a sub-zone that does not exist ends as "not proven".

## FINISH-1 follow-ups (2026-12-05): screens left, the Overview on the window's thread, the judge's open items

Screens (docs/GUI-DESIGN.md section 14.2; data ready; in this order). **GUI-7 (2026-12-07): 1 to 4 are built** (GUI-DESIGN section 16, `docs/GUI-7.md`), awaiting
independent verification; of 5, "Check again" exists for the addresses of the user's own watch-list only:
1. **This computer's certificates** (PW-6): a view over `Inventory.LocalCertificates`, soonest expiry first, with "expired" and "within
   30 days" chips; the Decommission readiness view then links its "certificates on this computer" to it.
2. **Which right unlocks which check** (PW-8): a Learn topic from `src/Knowledge/Rights.psd1` and the run's coverage.
3. **CA certificate dialog** (PW-1): "Show certificate" on a CA; needs a decision on opening the Windows certificate dialog from the
   window (a second window that the tests must be able to close; RECOVER-1 rule).
4. **Run options for the thresholds** (PW-7): session only; read-only for a loaded run.
5. **Addresses, second part** (PW-3, PW-4): "Check again" for one address, and the list filling live during a run.

Responsiveness:
- ~~**The Overview is built on the window's thread**~~ FIX-6 D5, awaiting final verification: the graph index, summary, score and
  actions run in the background worker; the end of a run is a two-step hand-over (`Complete-MspkiGuiRunShown`). Show 0 ms. Applying
  the answer is NOT within the 50 ms rule (FIX-7 V1-30, corrected): median 46 to 48 ms, worst 57 to 58 ms on the real lab files
  (VERIFY-1 E5); median 53 ms, worst 61 ms on the suite's 245 findings. It is the stated exception (REQUIREMENTS 11.11), bounded at
  150 ms in `tests/Finish1.StageTimes.Tests.ps1`. Splitting the step would bring it under the rule.
- Typing in the Findings or Objects search runs a script per row (about 0.2 ms a row); a native filter, as the Addresses view has,
  removes it.

From the AUDIT-6A judge, still open after FINISH-1 (page, why): Welcome at 1920 x 1080 (large empty area, A6A-31); History rows of
older files ("forest unknown", "not scored"); the issued-certificates table and the Timeline at the minimum size (A6A-29); the Learn
card at 1920; the zoom bar and the mini-map over the lower right corner of the map at the minimum size (second half of A6A-15); the
Addresses filters take two lines at the minimum size (six rows on show). Engine: A6A-33 and A6A-27 done in FIX-6. Tooling and
documents: A6A-22, 25, 32 and the README links of A6A-19 open (A6A-19 in part, 24 and 26 done in FIX-6; A6A-10 in FINISH-1 Part D).

From the keyboard run of Part D (real window, tester harness), still open:
- ~~**Removal script, after the name is typed:** 19 Tab presses to "Copy script".~~ FIX-6 D5: Enter in the box moves there once the
  name is right; until then the foot says why.
- **After Esc from a fix-script screen that the palette opened on the Overview,** the keyboard is on the window, not on a control
  (from the Findings page it returns to the table).
- ~~**Addresses pane:** "Status code: OK"~~ FIX-6 D5: "Result: <words> (code X)".
- ~~**Decommission readiness:** "Certificate" twice~~ FIX-6 D5: each certificate under its subject.

## VERIFY-1 work package (2026-12-06): findings of the final verification (`docs/VERIFY-1.md`)
Source: `docs/VERIFY-1.md`, an independent final verification that found and reported only. Verdict: Fix mode is not ready to release
as it stands. 31 findings: High 2 (one reachable: V1-01), Medium 8, Low 20, Info 1. Defects of the window without a V1 number are W-01
to W-33 in its Part E. The window is not a rubric pass: A10 scored 7, every other category 8 or 9. Each item gets a test that fails
first, and a session that did not write the fix verifies it.

| # | Group | Findings | Status |
|---|---|---|---|
| 1 | Trust boundary (release-blocking for Fix mode) | V1-01: a results file from elsewhere or edited by hand is trusted, and its stamped causes get scripts, removal included. A design decision first (owner): tie the confirmed causes to a run of this product, re-derive them on read, or offer nothing from a file the product cannot vouch for | Done in FIX-7 (owner decision D28: live run only; `docs/FIX-7.md`); awaits independent verification |
| 2 | Engine accuracy | V1-18 (a CA that is starting is reported as "permission" to an administrator), V1-19 (a Pass for an HTTP CRL that was not fetched while the CA was down), V1-20 (a false "DNS answered" diagnosis reason), V1-22 ("web site stopped" stamped from a fit), V1-15 (read the service state another way when the CA interface times out) | Done in FIX-7 (lab-proven where marked in `docs/FIX-7.md`; V1-22: the cause is no longer stamped; RP-24 unreachable until an owner decision on reading the site state); awaits independent verification |
| 3 | Window, Medium | V1-25 (a normal user's healthy Enterprise CAs read "Could not check"), V1-29 (Tab from the page list changes the page; WCAG 3.2.1), V1-05 (the score strip and the executive summary mix accounts) | V1-25 and V1-05 done in FIX-7; V1-29 done in GUI-7 (the page list uses manual activation), awaiting independent verification |
| 4 | Window, Low | V1-26 (cut "Show th"), V1-27 (internal ids and a session name on the fix sheet), V1-23, V1-30 (the Overview step is held to 600 ms, not 50), V1-06, and W-01 to W-33 of `docs/VERIFY-1.md` Part E | FIX-7: V1-23, V1-30, V1-06 and W-32 done; GUI-7: V1-26, V1-27 and W-01 to W-31, W-33 done (`docs/GUI-7.md` section 1; what is left is in its section 6), awaiting independent verification |
| 5 | Catalog | V1-02 (RP-37), V1-03 (RP-33), V1-04 (RP-29), V1-08 (`%TEMP%` backups in 16 entries), V1-09 (notes and gaps), V1-12 (RP-41). Entry states: see `docs/VERIFY-1.md` F3 (owner decision, D26) | FIX-7: entry states set by owner decision D29 (22 Offerable, 19 Under revision, 3 Withdrawn); RP-08's client note added. FIX-8 (D31 to D33, `docs/FIX-8.md`): V1-02, V1-03, V1-04 rebuilt (RP-37 and RP-33 stay Withdrawn, RP-29 Under revision: an independent check decides); V1-08 (D32 backups in all 42 entries), V1-09 and V1-12 done; 21 live cycles passed; states 23 Offerable, 18 Under revision, 3 Withdrawn. Open for the owner: RP-14, RP-15, RP-17, RP-02 (no passed live cycle). Done in FIX-8 |
| 6 | Wording | V1-11, V1-13, V1-16, V1-21 | Done in FIX-7 |
| 7 | Tests, tooling, documents | V1-07 (tests that prove nothing; untested paths), V1-24 and V1-28 (review set), V1-31 (tester: no chooser step; save folder), V1-10 (documents) | V1-07, V1-31, V1-10 done in FIX-7; V1-24 and V1-28 done in GUI-7, awaiting independent verification |
| 8 | Lab | V1-14: remove the IIS configuration backups left on two lab hosts (approved batch only) | Done in FIX-7 (owner authorisation; copies kept privately) |
| - | Needs a person | A screen reader on the new views; real high contrast; DPI above 100 percent; focus visibility; motion in a full live run; the normal-user check from a standard-account window (D5) | Owner |
## LAB-5 follow-ups (2026-12-06): gaps the PKI path check found (not built)
The developer tool `tools\dev\Test-LabPkiPaths.ps1` checked, from the dev VM, every address one admin run found (61 addresses: CRL, delta
CRL, CA certificate, OCSP, CEP, CES, NDES; LDAP where published) and was compared with the run's own "Addresses the run found" table
(`docs/LAB-5.md`, step 5). Every published path agreed. Gaps in the product's own reporting:
| # | Gap | Seen in the lab | Proposed |
|---|---|---|---|
| L5-G1 | The endpoint table shows the standard CEP/CES paths on a CA host as "Not checked" although the run probed them: the result is only in one summary finding per host ("Enrollment web services found answering on the CA host ...: ask for sign-in (HTTP 401)"). | The legacy root's host answers 401 on its Kerberos CEP and CES paths and 404 on the others; the table says "Not checked" for all six. | Link the candidate rows to the summary finding and show what each answered (401, 404, no TCP answer). |
| L5-G2 | An LDAP address published in two forms (with and without the `?attribute?base?filter` part) is read once, but the table shows the second form as "Not checked" (CDP) or leaves it out (delta CRL). | The legacy sub CA's CDP object, listed as CDP twice and as delta CRL twice. | Show both forms on one row, or mark the second "same object as row N". |
| L5-G3 | The watch-list (WL-01 to WL-06) reads TLS only: an address the user lists is never treated as evidence that a service is there (for example a SCEP address in use). | RP-15 stayed under revision: the lab NDES is only "probable" (RA template permissions) because no published SCEP address names it. | **Done in FIX-9** (owner decision D34, `docs/FIX-9.md`): a listed SCEP service address confirms a probable NDES host only when this live run resolves it, gets valid NDES answers whose CA certificate is an Enterprise CA found in AD, and matches the host by DNS name and AD computer object. Proven live in the lab for both accounts. |

## FIX-9 follow-ups (2026-12-07)
| # | Item | Seen in the lab | Proposed |
|---|---|---|---|
| F9-1 | RP-15 cannot be confirmed through a listed address while its own fault is present: D34 step (b) needs NDES to answer, and a stopped pool answers HTTP 503 from the HTTP driver. Only a reference that does not depend on the service answering (a published SCEP address in AD, a certificate or policy) can let the cause be stamped. | Live cycle on `ndes01`: healthy runs say "Confirmed through an address you listed"; with the pool stopped, both accounts' findings say "step (b) failed" and the host stays probable, so nothing is offered (D23 held). | Owner decision: keep RP-15 Under revision for this lab, or publish a SCEP reference in the lab (for example in the device enrolment policy) so the cycle can confirm the cause. |
| F9-2 | `Fix-NdesAppPool.ps1` (RP-15) does not handle a pool in a passing state: run while the pool is still "Stopping", it calls Start-WebAppPool, IIS refuses (0x80070425, "The service cannot accept control messages at this time") and the script stops with a raw error and exit code 1 instead of a "Result:" line. Nothing is changed but a backup folder. | The refix run right after the undo of the live cycle. Run again once the pool had stopped, it fixed and its second run said "nothing to do". | Script revision: wait (bounded) for "Starting"/"Stopping" to settle, or end with "Result: not fixed - the pool is changing state; run again in a minute". The entry then needs a passed live cycle of that build (D33). |
| F9-3 | After the release: detection and a fix script for the NDES HTTP SPN / kernel-mode authentication fault (the admin page refuses Kerberos by its host name because the service account holds the HTTP SPN while the site authenticates in kernel mode without the pool's credentials). | Found in LAB-5 step 3; kept in the lab as a teaching fault (owner decision D35). SPNs and IIS authentication are not changed until then. | Read-only detection first (SPN owner versus the site's kernel-mode setting, administrator only), then a proven script. |

## FIX-10 follow-ups (2026-12-07; record: `docs/FIX-10.md`)
| # | Item | State |
|---|---|---|
| F9-1 | How RP-15 can be confirmed. | Decided (D36): RP-15 stays Under revision this release; no SCEP reference is planted in the lab. |
| F9-2 | RP-15 and a pool or site in a passing state. | Script revised and unit-tested; awaiting independent verification and a live cycle (D33). |
| F10-1 | After the release: confirm the NDES role from the host itself (administrator read of the NDES configuration plus its IIS application), so that RP-15's cause can be confirmed while SCEP does not answer (D36). | Not built. |
| F10-2 | RP-01, 19, 24 and 28 (all Offerable) can start a service, pool or site that is in a passing state (`docs/FIX-10.md` section 2). | **Done in FIX-11** (D37): settle wait in all four, each re-proven by a live cycle of the FIX-11 build and back to Offerable (`docs/FIX-11.md`). |

## FIX-11 follow-ups (2026-12-07; record: `docs/FIX-11.md`)
| # | Item | State |
|---|---|---|
| F11-1 | RP-01 asked the CA once with `certutil -ping` the instant the service reported Running; the CA answers a second or two later, so a correct start could end as "not fixed". | Fixed in FIX-11 (asks every 2 s for up to 60 s), unit-tested and live-proven; awaiting independent verification. |
| F11-2 | **After the release: align exit codes.** Only RP-01, 15, 19, 24 and 28 follow the catalog's exit-code convention (D38: 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway). The other 39 entries set no exit code of their own (a "not fixed" is a `throw`, which gives 1 only under `powershell -File`) and give 1, not 2, when they stop after the change began (list: `docs/FIX-11.md` section 4). | Not started; each changed entry needs a passed live cycle (D33). NIGHT-3 (branch `feature/catalog-hardening`, D74): 40 of 44 entries follow the convention; RP-16, RP-20, RP-34 and RP-33 do not yet (`docs/NIGHT-3.md`). |
| F11-3 | RP-15: the exit codes are in (D38) but the entry stays Under revision (D36: its cause cannot be confirmed in the lab while SCEP does not answer; F10-1). | Waits for F10-1. |

## GUI-7 follow-ups (2026-12-07; record: `docs/GUI-7.md` section 6)
| # | Item | State |
|---|---|---|
| G7-1 | W-12: RP-03's Alias value is not filled from the finding. It needs a change of the catalog entry's fill rule (the catalog was out of scope in GUI-7), then a live cycle (D33). | Done in FIX-12 (V2-13): filled from the finding; live cycle passed. |
| G7-2 | W-21: "Issued certificates" with no rows at 1920 x 1080 is a standard centred empty state on a large empty page. | Owner to judge. |
| G7-3 | W-31 (focus after Enter in the command palette) has a guard test only: the live cause did not reproduce in-process. | Needs a person with a real keyboard. |
| G7-4 | Addresses view: "Check again" works for the addresses of the user's own watch-list only, not for addresses a run found, and the list does not fill live during a run (FINISH-1 follow-up 5). | Not built. |
| G7-5 | Discovery map, tree view at the minimum window size: scrolls sideways with a cut "contains ..." pill. | Kept (normal tree behaviour). |
| G7-6 | The window's minimum height (700) is higher than the work area of a 1920 x 1080 screen at 150 % scaling with the taskbar on show (1280 x 672). Lowering it means proving the short-window layout again (eight findings on show, A6A-11). | **Done in GUI-8 (D45):** the minimum is 1080 x 600; below 740 px of height the pages use a short layout and what does not fit scrolls; nothing is cut at 1280 x 640 or at the minimum (`Gui8.DefectsWindow`). |
| G7-7 | `docs/TESTING.md` keyboard checklist: add a step for "one more Tab leaves the table" (tables are one Tab stop since GUI-7). | Not started (file out of scope in GUI-7). |
| G7-8 | Needs a person: a screen reader on the new views and sheets; a real Windows high-contrast theme; a real display at 125 % and 150 %; focus visibility with a real keyboard. | Owner or tester. |
| G7-9 | Independent check of GUI-7: rubric scores (A10 and every other line), the frame set, the seven screens, the defect fixes. | Not started. |
| G7-10 | Two window tests of the 50 ms rule fail now and then with nothing wrong: `Finish1.Addresses` (the worst of 47 timed steps; median 13 ms, worst 30 to 54 ms) and `Gui1.PkiWindow` (one sample of the "CAs and templates" apply step; usually 34 to 41 ms, now and then 54 to 67 ms). Both behave the same on the commit before GUI-7 (measured, `docs/GUI-7.md` section 5), on an idle machine. Each cost one full suite in GUI-7. The rule and its budget were not changed. | Owner decision: keep as they are, or measure a pause apart from a slow step (the History test already takes the best of several). Done in FIX-12: `Finish1.Addresses` and `Gui1.PkiWindow` (and `Finish1.Retire`) take the median of five after a warm-up; the budget stays 50 ms. **Closed in FIX-14:** every timing test that rested on one sample or a worst case now takes that median (`docs/FIX-14.md`). |

## VERIFY-2 work package (2026-12-07; record: `docs/VERIFY-2.md`)
Verdict at `957d109`: not ready for a test release until V2-01 and V2-02 are fixed and re-proven. G7-9 (independent check of GUI-7)
is done by VERIFY-2.
| # | Severity | Item | Session | State |
|---|---|---|---|---|
| V2-01 | **High** | D28: "Open report" (button and palette) opens the `report.html` beside a results file opened from disk, and that report prints full fix-script text. Off unless the run on show is live, or open a rebuilt copy with no script text; add a window test with a report beside own, edited and foreign files. | Opus High | Done in FIX-12 (D39, D40): a fresh read-only report from the loaded data; removal-script text in no report. Live proof in the real window, 9 file states (`docs/FIX-12.md`). |
| V2-02 | **High** | W-19 not closed: map labels read `System.String[]` (`GuiMap.ps1` near 440 wraps the `, $c` return in `@()`); test the caller, not only the function. | Sonnet Medium | Done in FIX-12: the caller is fixed and tested; no type name on the map of a real run. |
| V2-03 | Medium | High contrast: the Administrator badge's word keeps a system colour on a fixed purple background (1.63:1). | GUI session | **Done in GUI-8:** the badge takes its colours from the palette; in high contrast every colour is a system colour (window test). |
| V2-04 | Medium | Watch-list findings count in the PKI score (Publication area) and in the exit code; the trend does not separate runs by watch-list. | Owner decision, then Opus High | Done in FIX-12 (D41): watch-list results keep their own status, out of the score and the exit code. The trend part is not built (FIX-12 follow-up F12-6). |
| V2-05 | Medium | RP-42: the same membership fact is Confirmed (offered) for a CA without AD-publishing templates, Inferred (not offered) for the CA that matters. Stamp the cause on the membership read; keep the impact wording. | Opus High | Done in FIX-12: Confirmed on the same read, cause stamped; the evidence says what is not known. |
| V2-06 | Medium | RP-21, RP-22 take an IIS backup but no D32 folder; FIX-8 says they take none. | Owner decision (accept IIS backup or Under revision), then Sonnet Medium plus a live cycle each (D33) | Done in FIX-12: D32 folder, no IIS-store backup; live cycle each passed; Offerable. |
| V2-07 | Low | IIS configuration backups left by FIX-8 cycles on `root-ca01` (4) and `cepces01` (4); 13 older ones on `web01`. | Owner authorisation for a clean-up | Done in FIX-12 for the 8 listed (copied privately, checked by hash, removed). Their source (RP-16, 19, 28, 32, 34) is F12-1; `web01`'s older ones are F12-2. **Done in FIX-13** (F12-1 and F12-2). |
| V2-08 | Low | D34 checks only the first listed address per host. | Opus High (engine) | Done in FIX-12 (D43): every listed address; live with a wrong address first. |
| V2-09 | Low | Map: minimap over a label at 125 %; top node of the right column under the filter bar at 150 % and minimum size. | GUI session | **Done in GUI-8:** the opening view cuts no node at the top, and the minimap stands in a corner where it covers no object (125 %, 150 %, minimum size; window test). |
| V2-10 | Low | RP-07, 08, 26, 36 restart CertSvc with no pending-state check or time limit (D37 covers starts only). | With F11-2 | Not started. NIGHT-3 (branch, D75): done for RP-05, 06, 07, 08, 09, 26, 36. |
| V2-11 to V2-18 | Low / Info | `throw` endings (F11-2), D32 parent folder, RP-03 fill (G7-1), OCSP cache note moves exit 0/2, G7-2 judgement, RP-28 over remoting, frame-set staging, D34 (b) scope. | See `docs/VERIFY-2.md` | Recorded. |
| V2-S | - | Recommended states: RP-37 and RP-41 to Under revision; RP-38 to 40 Offerable after one ghost-CA cycle each on the build that fixes V2-01; RP-21 and RP-22 per V2-06; RP-29 and RP-33 unchanged. | Owner decision | Decided (D44) and done in FIX-12: RP-37, RP-41 Under revision; RP-38 to 40 Offerable after their ghost-CA cycles; RP-21, RP-22 Offerable after live cycles; RP-29, RP-33 unchanged. |

## FIX-12 follow-ups (2026-12-08; record: `docs/FIX-12.md`)
| # | Item | State |
|---|---|---|
| F12-1 | RP-16, RP-19, RP-28, RP-32 and RP-34 take an `appcmd add backup` into IIS's own store on top of their D32 folder, so every run leaves one behind (the source of V2-07). Drop the IIS-store backup (D32 copy only, as RP-21 and RP-22 now do), then a passed live cycle each (D33). Not done in FIX-12: those entries were outside the session's scope. | **Done in FIX-13 (D56):** each backs up only to its D32 folder; a passed live cycle each (no new IIS-store backup after any run); RP-16, 19, 28, 34 Offerable again, RP-32 stays Under revision (cause not confirmable). The RP-32 cycle also found and fixed its printed undo line, which had lost ``. `docs/FIX-13.md` section 2. |
| F12-2 | `web01` still holds 8 `pki-mime-*` / `pki-escaping-*` IIS backups from RP-21/RP-22 runs of 2026-11-30, and 5 older named ones (BUILD-2, FIX-4, NIGHT-1). Outside the authorised clean-up (the listed backups of two hosts only). IIS's own `CFGHISTORY_*` snapshots on every host are IIS's configuration history and stay. | **Done in FIX-13 (D57):** the 13 copied privately, checked by hash, removed with `appcmd delete backup` by exact name; `CFGHISTORY_*` untouched. `docs/FIX-13.md` section 3. |
| F12-3 | Settle waits for CertSvc restarts (RP-07, 08, 26, 36; V2-10), as D37 did for starts (owner decision D45). | After the release. NIGHT-3 (branch, D75): done; live-proven for RP-07, 08, 09, 26, 36. |
| F12-4 | Replace `throw` endings with the D38 exit codes across the catalog, together with F11-2 (owner decision D45). RP-03 now follows D38. | After the release. NIGHT-3 (branch, D74): done except RP-16, RP-20, RP-34 (not provable in that session) and RP-33 (Withdrawn). |
| F12-5 | GUI-8 (Fable, D45): V2-03, the map overlays at scaling and minimum size (V2-09), the minimum window height (G7-6), rubric lines A4, A9, A10, C4. G7-2 stays as it is. | **Done in GUI-8** (record: `docs/GUI-8.md`). The rubric lines are not scored there: what changed per line is listed for the independent check. |
| F12-6 | The trend does not separate runs by watch-list (the rest of V2-04). | Not started. |
| F12-7 | The gate now offers a Removal entry only on a finding one of its AppliesTo rules fits (the retired-CA removals share one cause). An independent check should confirm that RP-04 is still offered on the real NTAuth leftover finding of a live run (unit-tested on the analyzer's wording; no such fault in the lab in FIX-12). | Independent check. |

## LAB-6 follow-ups (2026-12-08; record: `docs/LAB-6.md`)
| # | Item | State |
|---|---|---|
| L6-1 | Build the post-quantum pilot hierarchy (`docs/HOWTO/pqc-pilot-hierarchy.md`). Run 1 stopped at the gate; the owner then accepted the Windows Server 2028 preview (D46). | Done (LAB-6 run 2). |
| L6-2 | The PQC-1 baseline (both accounts, the product before PQC-1, compared with FIX-12's final runs), before any PQC-1 code (red then green). | Done (LAB-6 run 2, `docs/LAB-6.md` section 8). |
| L6-3 | A dedicated Online Responder server on Windows Server 2025 at the ML-DSA update level, to serve all three hierarchies (ML-DSA response signing included). | Planned; owner. |
| L6-4 | Sub CA CRL publishing for the pilot: a new share of the new web subfolder, write rights for the sub CA computer account (D47). | Done (no new firewall rule was needed). |
| L6-5 | `docs/NAMING.md` rows for the pilot's hosts, CA names and templates (D48). | Done. |
| L6-6 | Move the pilot CAs to a supported release before the preview expires (2027-10-15): a CA backup and restore lab (both pilot CAs to Windows Server 2025 at the ML-DSA update level or the released successor). | Before 2027-10-15; owner. |
| L6-7 | PQC-1 baseline defect: the product's own signature check cannot verify ML-DSA ("Unsupported signature algorithm"), so each pilot chain is "could not be checked on this computer" (UNSUPPORTED) and the run is exit 5 (incomplete) for both accounts, although Windows on the same computer verifies both chains. | PQC-1 (red first). |
| L6-8 | PQC-1 baseline defect: the CA-generation finding says "chain ... key ... and signature ... are fine" (Pass) when the signature was not checked; ML-DSA keys are named with a size of 0 ("ML-DSA-65 0"). | PQC-1. |
| L6-9 | PQC-1 baseline observation: CA setup publishes its first CRL to AD with the default LDAP setting; after the switch to HTTP only that object goes stale, and the product calls it "publication may still be in progress" although the CA no longer publishes there. The lab object was removed; the wording and the admin read of the CA's publication list are for PQC-1 or a later fix. | PQC-1 or later; owner. |

## PQC-1 follow-ups (2026-12-08; record: `docs/PQC-1.md`)
| # | Item | State |
|---|---|---|
| PQ1-1 | PQ-10 counts only the PKI hosts a run proved and this computer: hard rule 4 forbids enumerating domain computers. A forest-wide count of relying parties by operating system would need an owner decision on rule 4. | Closed by owner decision D54 (2026-12-08): no forest-wide enumeration of computer objects, ever. PQ-10, its learning card "Relying parties beyond the PKI servers" and the window model say what was covered and tell administrators to check the wider estate with their own management tools; tests guard the bound. |
| PQ1-8 | The legacy OCSP responder (on the legacy root CA host) answers HTTP 500 to every request since that host moved to a newer preview build during PQC-1 (three Fail findings; the Online Responder service runs). A lab fault, not a product defect: the product reports it correctly. Nothing in the lab was changed in PQC-1. | **Done in FIX-13 (D58):** the upgrade left the responder's three signing certificates without their private keys; the stale entries were removed and the responder enrolled new ones from the existing template. All three CAs answer again (product, both accounts; `certutil -verify -urlfetch`). `docs/FIX-13.md` section 1. |
| PQ1-2 | Issued certificates per algorithm (design section 3): the issued-certificate reader reads no algorithm column. Add the public-key algorithm column of the CA database view to the opt-in reader, counts only. | Built on `feature/quantum-readiness-2` (PQC-2, `docs/PQC-2.md`); not merged. |
| PQ1-3 | Verify the signature of an ML-DSA OCSP answer (today it is named, not verified) through the same in-box Windows verifier (D49). | Later. |
| PQ1-4 | TLS key exchange: whether an address negotiates hybrid ML-KEM (design section 12). | Later. |
| PQ1-5 | The window page "Quantum Readiness" (design section 8) from `Inventory.QuantumReadiness`. | **Done in GUI-8:** the page "Quantum Readiness" (GUI-DESIGN section 18; `docs/GUI-8.md` section 2). |
| PQ1-6 | PQ-03 cross-links to a health check only for chain signatures; a health check finding for weak template minimum key sizes and weak leaf signatures does not exist yet. | Later. |
| PQ1-7 | Composite ML-DSA with RSA-PSS (RFC 10073, `mldsa44-rsa2048-pss`) is unknown to this Windows build: such a signature is "Not checked: this Windows can't verify" (D49) until Windows knows it. | Watch. |

## FIX-13 follow-ups (2026-12-09; record: `docs/FIX-13.md`)
| # | Item | State |
|---|---|---|
| F13-1 | Low, engine, older than FIX-13. The correlation step that folds one LDAP object read through two address forms into one finding (`Correlation.ps1`, key: category, DN, attribute, status, status code) also folds two different checks of the same LDAP address once both are Pass/OK. The base-CRL health finding and the "serves the same CRL number as the CA: published correctly" finding of an LDAP CDP then become one. The second disappears and leaves an evidence line "The same object was also read through:" that names the same address. Seen in FIX-13 after a sub CA renewed its CRL (while the health finding was a Warning, both stayed). No false result: a Pass is hidden. Fix: fold only findings of the same check (for example, include the message kind or check id in the key, or skip when the addresses are equal), red test first. | **Closed in FIX-15:** only the same check is folded (`docs/FIX-15.md` section 4). |
| F13-2 | Information. RP-28 reads each pool identity's AD account to refuse a disabled or locked one. When the script runs in a remote PowerShell session (the lab's live cycles), the second hop to AD has no credential, so it prints "account not checked" and goes on. In an elevated window on the server itself, as the catalog says to run it, the check works. Consider a plainer sentence for that case ("could not check the account from this session; run the script on the server itself"). | Later (script text change, then a live cycle, D33). |
| F13-3 | Information (same kind as G7-10). `Finish1.StageTimes` A6A-34 ("no step of Findings held the window's thread for more than 50 ms") failed in FIX-13's full suite (61.6 ms, worst of 50 samples) and once alone (56.3 ms), then passed twice alone on FIX-13's HEAD and twice on the PQC-1 commit. FIX-13 changed no window or engine code; the test generates its own estate. A third 50 ms test that fails now and then with nothing wrong. | **Closed in FIX-14:** each step is judged on the median of five shows after a warm-up; the budget stays 50 ms (`docs/FIX-14.md`). |

## CHECK-3A work package (2026-12-09; record: `docs/CHECK-3A.md`)
| # | Item | State |
|---|---|---|
| C3-01 | **High, blocks the test release.** The OCSP request's issuer is the newest valid certificate with the CA's common name, not a trusted or current one (`Get-MspkiOcspIssuerCertificate`). A newer same-subject leftover in NTAuth or AIA gives a false Confirmed Fail "unauthorized" (exit 4). Pick the issuer from CA configuration or a verified chain; red test; live cycle as F12-7. | **Closed in FIX-15** (D59): the request is built only from the CA's current, time-valid certificate that chains to a trusted root; the F12-7 live cycle passed (`docs/FIX-15.md` section 1). |
| C3-02 | Low. A leftover NTAuth certificate with a live CA's subject is shown as that CA's "generation 2" with a Confirmed "issuer not found" Warning (subject-only merge in `CACertificates.ps1`). Fix with C3-01 if the owner agrees. | **Closed in FIX-15** (D59): a certificate that only copies a CA's subject is a lookalike leftover, never a generation. |
| C3-03 | Low. `Export-MspkiHtml` stops on a loaded finding whose Diagnosis has no `Causes` (edited or foreign file); build the read-only report anyway. | **Closed in FIX-15** (D61): a read-only report of everything readable, with one line naming what could not be read. |
| C3-04 | Low. RP-38 to RP-40: the undo "re-creates the object with every value it had" restores the class and byte values only (new GUID, default access list). Say so, or restore the other values. Text change: D33 applies. | **Closed in FIX-15** (D60): the undo restores every value; what cannot be restored is named before the change; ghost-CA cycle passed, Offerable again. |
| C3-05 | Low. RP-38 to RP-40 build DNs from `-CAName`/`-HostName` without RFC 4514 escaping; check which CA-name form an offer fills for a sanitised CA name. | **Closed in FIX-15** (D60): RFC 4514 escaping in the scripts and the engine; tested live with a CA name holding a comma and a plus sign. |
| C3-06 | Low. CA-side "CA auditing" is Pass while the Windows audit policy was not read (D50 edge); report the unread half as its own state. | **Closed in FIX-15** (D62): "Partly checked", naming the Windows audit policy that was not read. |
| C3-07 | Low. DSA classed "acceptable today"; FIPS 186-5 no longer approves DSA for new signatures. | **Closed in FIX-15** (D63): "Weak today: not approved for new signatures (FIPS 186-5)". |
| C3-08 to C3-18 | Information: see `docs/CHECK-3A.md` (C3-08 is D45's settle waits and `throw` endings; C3-11 is F13-1). | As listed there. |

## FIX-15 follow-ups (2026-12-09; record: `docs/FIX-15.md`)
| # | Item | State |
|---|---|---|
| F15-1 | Low, window. A lookalike leftover (D59) is named in the findings and the report, but the window's CA lifecycle text has no label for it and shows "role in the hierarchy not confirmed" (`GuiLifecycle.ps1`). FIX-15 could not change the window. | **Done in GUI-8:** labelled "lookalike leftover" in the Timeline, the chain picker, the chain card and the CA certificate sheet. |
| F15-2 | Low, catalog. RP-37's printed undo line sets the access list through `$n.ObjectSecurity`; on an ADSI object PowerShell resolves that to an attribute, so the undo likely fails as RP-38 to RP-40's did before FIX-15 (fixed there with `.psbase`). RP-37 is Under revision. | With RP-37's rebuild (D33). NIGHT-3 (branch, D76): rebuilt (every value back, `.psbase`, names escaped); one ghost-CA cycle passed, undo hash-equal; state decided by the next independent check. |
| F15-3 | Information, catalog. RP-39 removes the CDP object named after the CA (key index 0) only; CDP objects of earlier CA keys ("CA (1)") stay and are reported again. | Done (NIGHT-2): it removes every CDP object of the CA in the host container and its undo restores every one; Offerable again after a ghost-CA cycle with several CDP objects. |
| F15-4 | Information, engine. The AIA association still uses the CA's display name where the directory object uses the sanitised name; leftovers are now matched by both names (FIX-15), the association itself is unchanged. | Done (NIGHT-2): an AD object's name no longer ties a certificate to a CA; only the CA's own keys do (same public key, previous-CA-certificate hash). A certificate that only sits in an object named after a CA is a lookalike of it. |

## Migration Planner (design: `docs/MIGRATION-DESIGN.md`; evidence audit MIG-0: `docs/MIGRATION-EVIDENCE.md`)
The Migration Planner is in development on a separate branch; it is not part of main. The table below is main's view.
| Slice | Content | State |
|---|---|---|
| MIG-1 | Engine: "Replace a server" for the CA role; addresses and aliases (MR-01, 02, 14, 16, 17, 18); dependency model; verdict and complexity; CA runbook; JSON and Markdown export; before/after comparison. | Built in NIGHT-2 on branch `feature/migration-planner` (not merged): also MR-06, 07, 13; Markdown, HTML and JSON; Migration view data model (D67). Record: `docs/MIG-1.md`. |
| MIG-2 | The other roles on a server: Web Enrolment, OCSP, CEP, CES, NDES, publishing paths (remaining MR rules). | Built in DAY-3 on `feature/migration-planner` (`docs/MIG-2.md`). Not tested in the lab: HSM, key archival, cross-forest CEP/CES, Intune connector, remote shares, refused reads (owner's normal-user run). |
| MIG-GUI | The "Plan a migration" page. | **Built in MIG-GUI (2026-12-24):** the page, the Migration view of the Discovery map, the documents. Design and what was built: `docs/MIG-GUI.md` |
| MIG-LAB | The real pilot sub CA move, from the product's own runbook. | Not built; needs an approved scenario batch (D2). |

## NIGHT-2 follow-ups (2026-12-09; record: `docs/MIG-1.md` on branch `feature/migration-planner`)
| ID | Item | State |
|---|---|---|
| N2-1 | D64 wording: every "could not check" names the exact right ("local Administrators on <host>", "the CA's Read permission"). Engine texts listed in MIG-1 section 3; GUI texts in a GUI session. | Done in DAY-3 (D69) for engine, model, reports and diagnosis data: `Get-MspkiRightPhrase` (`src/Model/RightsText.ps1`); test `tests/Day3.Rights.Tests.ps1` (behaviour and a static scan of loose wording). Left for a GUI session: the window's own texts (`GuiView.ps1` service-state line, `GuiPki.ps1` database actions). |
| N2-2 | CA-side reader: compare StdRegProv return values as 64-bit everywhere (a type-mismatch code overflows `[int]`). | Done in DAY-3: the CA-side, NDES and IIS readers compare return values as unsigned 32-bit numbers (HRESULT-safe; a wrong-type answer no longer turns the read into an error); test `tests/Day3.ReturnCodes.Tests.ps1`. |
| N2-3 | CLAUDE.md rule 6: a clarification for `src/Knowledge/MigrationRunbook.psd1` like the fix catalog's (owner; only the decisions list could change in NIGHT-2), and the same exception in `tools\dev\New-MspkiRelease.ps1` (until then its 9 release-zip tests fail on the branch). | Done in DAY-3 on the branch (D73): CLAUDE.md rule 6 clarification; release-builder exception by full path for certutil and service changes only; tests `tests/Day3.RunbookData.Tests.ps1` (content safety, no password, no script file) and planted cases in `tests/Release.Tests.ps1`. |

## NIGHT-3 follow-ups (2026-12-10; record: `docs/NIGHT-3.md`; branch `feature/catalog-hardening`)
| # | Item | State |
|---|---|---|
| N3-1 | Medium, catalog (also on `main`). RP-21 accepted a folder that does not exist (`appcmd` takes any path under a site): it wrote a configuration block no address uses and ended with exit 2. Fixed on the branch (the site must exist and the test address must lie in the folder, else exit 1 before the backup). | Fixed; on `main` since the NIGHT-4 merge (D79). |
| N3-2 | Low, catalog. RP-16, RP-20, RP-34 still end with `throw` (their live proof would change IIS Windows authentication or publish a CRL on a CA). | NIGHT-4: RP-20 converted and live-proven (one CRL, D78). RP-16 and RP-34 open: see N4-1. |
| N3-3 | Information, catalog (also on `main`). Main's RP-37 stops with "invalid dn syntax" on a CA name holding a comma and still ends with exit 0. | Fixed on the branch (D76); RP-37 Under revision on both. |

## NIGHT-4 follow-ups (2026-12-10; record: `docs/NIGHT-4.md`)
| # | Item | State |
|---|---|---|
| N4-1 | Low, catalog (on `main`). RP-16 and RP-34 still end with `throw`. D78 allowed their live cycles on the dev VM's PKI web site only, which hosts neither Web Enrollment (`/CertSrv`) nor CES/CEP applications, so no fix could be proven there. When converted, RP-16 also needs a real existence check: on a server without Web Enrollment, `appcmd list config "<site>/CertSrv"` answers "None" with exit 0 and `appcmd list app "<site>/CertSrv"` returns the site's root application, so the "does not exist" refusal never fires (the same flaw class as RP-21's, N3-1; seen read-only in NIGHT-4). | **Done in FIX-4 of 2026-12-14:** F3B-8 and F3B-9 below. |
| N4-2 | Information, release. README.md shows an animation from `site/assets/media/`; the release zip never carries `site/` (pinned by a release test), so inside the zip that image shows as its alternative text. D80 covers documents; images were left out. | Done in FIX-3C (D86): the zip ships the one animation README.md shows, and the release test covers images. |

## MIG-3 follow-ups (2026-12-10; record: `docs/MIG-3.md`; branch `feature/migration-planner`, not merged)
| # | Item | State |
|---|---|---|
| M3-1 | Medium, window. The offline-root evidence file can be given only on the command line (`-MigrationOfflineRootEvidence`); the window needs a "Add evidence from the offline root" control on the Migration Planner page. | GUI session (window layout). |
| M3-2 | **Built (NIGHT-5, D84), awaiting CHECK-4.** On a standalone root, a run by a local Administrator reads that CA's settings, read-only and on that computer only; otherwise `Could not check` names the right and the host (`docs/MIG-3.md`, last section). Proven by tests only. | CHECK-4. |
| M3-4 | Medium, Migration Planner. The import (D82) does not use the settings a run on the root now records (`Inventory.CaSettings`): in the plan for that root the periods, publication addresses, database and CAPolicy.inf are still checklist items. | Small follow-up; then M3-3 proves both in the lab. |
| M3-3 | Lab. The import is proven with synthetic files only: the lab's offline roots may not be touched in NIGHT-4. | Owner, in an approved batch: run the product on an offline root and import the file. |

## GUI-8 follow-ups (2026-12-11; record: `docs/GUI-8.md`)
| # | Item | State |
|---|---|---|
| G8-1 | Documents. The page tables of README.md and `docs/TESTING.md` (and the user guide's list of pages) do not name the Quantum Readiness page; GUI-8 could not change them. `tests/Docs.Tests.ps1` holds that one page in a named list (`$script:notYetInDocs`) and fails when a row is added, so the list is emptied in the same change. | Done in FIX-3B (item 9): all five documents describe the page, and the list is gone; the test enforces it. |
| G8-2 | Owner decision. Quantum Readiness has no Ctrl+digit shortcut: Ctrl+1 to Ctrl+9 keep their pages and Ctrl+0 is the map's "Fit". It is reached by the page list, the command palette and the Overview line. | Open (owner) |
| G8-3 | Rubric. Lines A4, A9, A10 and C4 were worked on and not scored; CHECK-3B scores them from the frame set. | Scored in CHECK-3B; what is below 8 goes to GUI-9 (docs/FIX-3B.md, "For GUI-9"). |
| G8-4 | Needs a person. A look at the window with each of Windows' own high-contrast themes, on a real display at 125 % and 150 %, and with Narrator on the Quantum Readiness page (the tests check names, Tab stops and contrast in code; nobody listened to it). | Open (owner) |
| G8-5 | Low, window. The whole-window audit (`tests/Gui8.Rubric.Tests.ps1`) does not open tooltips or menus, does not measure table rows that were never created, and does not see a background drawn by a sibling of the text. | Open |
| G8-6 | Low, window. At the true minimum height (600) the Findings and Templates lists show five rows and scroll; eight rows stay the rule from 700 px. | Open (a choice of GUI-8; see `docs/GUI-8.md` section 5) |
| G8-7 | Low, wording. The headline shown when Active Directory refuses the read was left as it is, because `docs/TESTING.md` quotes it word for word; the line under it names the exact right (D69). | Open (with G8-1) |

## CHECK-3B and FIX-3B follow-ups (2026-12-12; records: `docs/CHECK-3B.md`, `docs/FIX-3B.md`)
The window findings that must be fixed before test release 2 (C3B-03, 04, 05, 06, 08 and the window parts of C3B-10 and C3B-20) are the
work of GUI-9; the list with files and places is in `docs/FIX-3B.md`, "For GUI-9". Everything below is for after the release.

| # | Item | State |
|---|---|---|
| F3B-1 | C3B-02, tests. The leftover check matches window titles, so a browser tab that shows the project page counts as a leftover (`tests/TestHelpers.ps1`). | **Done in REL-2D:** only titles of pages the product or a test opens count. |
| F3B-2 | C3B-09, developer tool. `tools/dev/Render-MspkiFixFrames.ps1` skips its five frames of the removal confirmation without a word, because its staged message no longer matches the entry. | **Done in REL-2D:** all 15 frames are drawn (the list to choose from was missing too); a frame that cannot be drawn fails the run. |
| F3B-3 | C3B-12, engine. One post-quantum certificate on a watched address sets Quantum Readiness to stage 4 although stages 2 and 3 are not met; decide whether a stage needs the ones before it. | **Built in FIX-4 of 2026-12-14** on `feature/quantum-readiness-2` (D100): a stage counts only when every earlier stage is met; what is already there stays as its own sentence. CHECK-4B confirms |
| F3B-4 | C3B-14, window. The four stage names are not explained on the Quantum Readiness page itself. | **Built in FIX-4 of 2026-12-14** on `feature/quantum-readiness-2` (D101): one plain line under each name, on the page and in the report. CHECK-4B confirms |
| F3B-5 | C3B-15, window. The Quantum Readiness page has no Ctrl+digit (also G8-2). | **Closed in MIG-GUI (D110):** Ctrl+Shift+Q opens Quantum Readiness, Ctrl+Shift+M opens Plan a migration |
| F3B-6 | C3B-16, engine. A foreign certificate with only a CA's common name is called that CA's current certificate in one warning (`src/Analyzers/HierarchyHealth.ps1` takes the name from the subject, not from the CA's identity, D59). | **Done in REL-2D:** such a certificate is called a lookalike, with its own advice (never "publish it in AIA") and no removal script. |
| F3B-7 | C3B-19, texts. Some shipped texts, script comments among them, name documents that are not in the release zip. | The advice texts: done in FIX-3C (`tests/Fix3c.Pointers.Tests.ps1`). The catalog scripts ("playbook RP-nn" in their headers, one message of RP-20): done in FIX-4 of 2026-12-14, with C3C-09 |
| F3B-8 | RP-16 (D90): a real check that `/CertSrv` exists, and the exit-code conversion, then a live cycle on the legacy root CA's Web Enrollment. | **Done in FIX-4 of 2026-12-14:** RP-16 refuses (exit 1, nothing changed) where there is no `/CertSrv`, follows the exit codes, and passed a live cycle on the legacy root CA's Web Enrollment |
| F3B-9 | RP-34: the exit-code conversion, then a live cycle on the CEP/CES server. | **Done in FIX-4 of 2026-12-14:** RP-34 follows the exit codes and passed a live cycle on the CEP/CES server. The finding itself was not seen in that cycle (the site has no HTTP binding); its detection is proven by FIX-13 |
| F3B-10 | RP-41 (NTAuth entry of a retired CA) is Under revision. Until it is decided, RP-37 can rarely finish: a retired CA usually still has its certificate in NTAuth, and RP-37 rightly refuses then. | **Done in LAB-7** (owner decisions D106, D107): RP-41 repaired and proven with RP-37 in one directory cycle; both are Offerable. |
| F3B-11 | D86: the release zip ships every file README.md links to, images and animations included. The FIX-3B prompt did not list it and did not allow a change of the release builder, so it was not built. | Done in FIX-3C |

## CHECK-3C and FIX-3C follow-ups (2026-12-12; records: `docs/CHECK-3C.md`, `docs/FIX-3C.md`)
C3C-01, 02, 03, 04 and 06 were closed in FIX-3C. Everything below is for after the release.

| # | Kind | Item | State |
|---|---|---|---|
| C3C-05 | engine, small | Quantum Readiness: three uncommon ways to "Not met" without evidence; the stage is not raised by them (`docs/CHECK-3C.md` section 2a). | **Done in REL-2D:** all three say "could not check" and why |
| C3C-07 | mechanical, small | The cut-text audit (`tests/Gui9.CutText.Tests.ps1`) covers five of nine size and theme pairs, and not the welcome page, the run options, the tour or the toasts; a name shrunk to nothing passes when it has a tooltip. | **Done in REL-2D:** all nine pairs, the welcome page, the run options, the tour and the notices; a text squeezed to less than three letters is a fault. 278 looks, 54,757 texts, nothing cut |
| C3C-08 | mechanical, small | The text-only rule for proven fix scripts accepts three kinds of change that alter what a script does; none is in the catalog (`tests/ScriptTokens.ps1`). | **Done in REL-2D:** all three are refused; today's catalog still passes |
| C3C-09 | mechanical, small | The plain-words scan does not know labels like "F12-1", decisions from D100 on or the names of project papers; script headers and one message of RP-20 still say "playbook". | **The scan: done in REL-2D** (46 places say "playbook", and five removal scripts name the Fix mode document in a comment; none elsewhere). **The script texts: done in FIX-4 of 2026-12-14** (D99): 28 entries in plain words under the text-only rule; RP-20's one message that the rule does not cover is proven by a fresh live cycle |
| C3C-10 | window, small | An open results file with the run options open at the minimum size: the read-only bar is squeezed to a strip until the options close. | **Done in REL-2D:** the bar keeps its full height at every size; the options scroll in what is left |
| C3C-11 | window, small | Windows contrast themes: the focus ring on a selected row, and on the page on show in the page list, is weak (1.4:1 to 1.9:1; 3:1 is the recommended floor). It needs a palette colour of its own. | **Done in REL-2D:** the ring has the highlight's own text colour on a selected row: 7.89, 7.00, 7.33 and 7.96:1 |
| C3C-12 | window, small | The Hierarchy list shows three CAs at the minimum window size. | **Done in REL-2D:** four CAs stand there whole, for an administrator and for a normal user, with a results file open; taller windows are unchanged |
| C3C-13 | window, small | The details pane shows the raw value "QuantumVulnerable"; one date column is 2 px too narrow. | **Done in REL-2D** |
| F3C-1 | script, lab | RP-37: a live proof that it refuses while the retired CA's certificate is still in NTAuth, made together with RP-41 (see F3B-10). | **Done in LAB-7**: RP-37 refused live (exit 1, nothing changed) while the certificate was in NTAuth, and finished after RP-41 had taken it out. |

## PQC-2 follow-ups (2026-12-10; record: `docs/PQC-2.md`; branch `feature/quantum-readiness-2`, not merged)
| # | Item | State |
|---|---|---|
| P2-1 | Low, Quantum Readiness. The window page and the HTML report show the issued counts only through the coverage line and the Stage 4 evidence; a small per-CA table (model `IssuedAlgorithms`, already in QuantumInventory.json) needs window layout, which PQC-2 could not change. | GUI session. |
| P2-2 | **Built (NIGHT-5, D83), awaiting CHECK-4.** DSA keys in CA certificates and published templates, and the hash each CA signs with, are in the weak-today health check (`docs/PQC-2.md`; `tests/Night5.WeakToday.Tests.ps1`). |
| P2-3 | Information, lab. The dev VM has no CA database reader (no AD CS tools, D14), so the issued counts were proven by running the product's own reader read-only on two CA hosts; a full product run with counts needs a computer with the AD CS management tools. | Owner, if wanted. |

## Left for CHECK-4 (2026-12-13, session NIGHT-5; branch `feature/quantum-readiness-2`, not merged)
An independent check of this branch before any merge into main:
- D83: the weak-today check on a CA that really signs with SHA-1 (the lab has none: that path is proven by tests only).
- Quantum Readiness Stage 4 after the merge of main: "met" needs a post-quantum certificate presented or issued to others; "not met" needs
  the issued certificates read; otherwise "could not check". Reading them is optional (`-IncludeIssuedCertificates`), so a normal run now
  usually says "could not check" where main says "not met". Is that the wanted default?
- P2-1 (a small per-CA table of issued counts) stays open.

## Left for CHECK-4 (2026-12-13, session NIGHT-5; branch `feature/migration-planner`, not merged)
An independent check of this branch before any merge into main:
- D84 on a real standalone root. The lab's offline roots stayed off, so the registry of such a host was faked in the tests; only the empty
  answer ("no CA on this computer") was read for real.
- The plain-words rule now accepts the runbook's own step numbers in the planner's files. The runbook also shows its rule numbers
  ("MR-01") to the user: are those wanted words, or labels to remove?
- M3-1 (import control in the window, D85) and M3-4 stay open.

## Left for CHECK-4 (2026-12-14; from sessions NIGHT-5 and REL-2D)
An independent check of both feature branches before either is merged into main. Each branch's own ROADMAP has the details.
- `feature/migration-planner`: the plain-words rule was narrowed there. It now accepts the runbook's own step numbers in the planner's files;
  judge whether the narrowing lets a real internal label through, and whether the rule numbers the runbook shows ("MR-01") are wanted.
- `feature/migration-planner`: D84 (the local CA's settings on a standalone root) is proven by tests with a faked registry only.
- `feature/quantum-readiness-2`: the first D83 tests used a data shape different from the real one, and passed while the product read
  nothing; a lab run showed it. Judge whether the tests now use the live shape everywhere.
- `feature/quantum-readiness-2`: the weak-today check on a CA that really signs with SHA-1 (the lab has none), and whether Quantum Readiness
  stage 4 should say "could not check" in a normal run.

## REL-2D follow-ups (2026-12-14)
| # | Item | State |
|---|---|---|
| R2D-2 | window, small (`docs/FIX-3C.md` section 3). The rounded corners of the card of "CAs and templates" were covered by the watch-list and by the "no results" panel; plain to see in contrast themes. | **Done in REL-2D** (measured pixel by pixel in six palettes) |
| R2D-1 | window, small. The rows of the Timeline ask for icon sizes of 16, 14 and 11 (`GlyphSize`), but the old template always showed 12. REL-2D kept 12 on purpose. Use the sizes, or remove the unused value. | **Done in FIX-4 of 2026-12-14** (D103): the unused value is removed, the page looks as it did. (Seen, not changed: two more values of a row are read by nothing, `LabelWidth` and `Entity`.) |

## CHECK-4 follow-ups (2026-12-14; record: `docs/CHECK-4.md`)
Neither feature branch was merged. Details of each finding: `docs/CHECK-4.md` sections 4, 5 and 9. The owner's decision sheet (F3B-3, F3B-4, F3B-5, F3B-8,
F3B-9, F3B-10, F3C-1, R2D-1) and the plan for C3C-09: sections 6 and 7.

| # | Class | Item | State |
|---|---|---|---|
| C4-01 | Later, window | Lists that do not show where the keyboard is (History: nothing at all) | **Done in FIX-4 of 2026-12-14:** every list, table, tree and drop-down draws a ring round the row or cell the keyboard is on; 198 rows measured on frames, 4.8 to 1 or better (`tests/Gui9.ListFocus.Tests.ps1`) |
| C4-02 | Before a merge, `feature/quantum-readiness-2` | Stage 4 "not met" after a cut-short or cancelled read of issued certificates | **Fixed in FIX-4 of 2026-12-14** (`tests/Fix4b.IssuedCutShort.Tests.ps1`); CHECK-4B confirms |
| C4-03 | Before a merge, `feature/quantum-readiness-2` (curve table also on `main`) | A CA certificate on a curve under 256 bits passes the weak-today check | **Fixed in FIX-4 of 2026-12-14** (16 real certificates, `tests/Fix4b.SmallCurves.Tests.ps1`); CHECK-4B confirms. `main` gets the curve table with the merge of this branch |
| C4-04 | Before a merge, `feature/quantum-readiness-2` | Texts and user documents behind the code | **Fixed in FIX-4 of 2026-12-14** (`tests/Fix4b.IssuedTexts.Tests.ps1` ties the texts to the reader's own column list); CHECK-4B confirms |
| C4-05 | **Merge blocker**, `feature/migration-planner` | Runbook step D-02 removes the CA role from the old server after the move | **Fixed in FIX-4 of 2026-12-14** (D105; `tests/Fix4b.RunbookOrder.Tests.ps1`): the old server is retired with its role, never started on the network again; CHECK-4B confirms |
| C4-06, C4-07, C4-12 | Before a merge, `feature/migration-planner` | Runbook: the template list, the directory entry at rollback, steps that the plan does not have | **Fixed in FIX-4 of 2026-12-14** (`tests/Fix4b.RunbookTexts.Tests.ps1`, nine kinds of plan): steps P-11, X-18, R-06 and R-21; CHECK-4B confirms. The rollback of the directory entry is from Microsoft's text, not tried live |
| C4-08 | **Merge blocker**, `feature/migration-planner` | The offline-root import refuses every genuine file | **Fixed in FIX-4 of 2026-12-14** (`tests/Fix4b.RootEvidence.Tests.ps1`, and both offline roots' real published certificates, the roots off); CHECK-4B confirms |
| C4-09, C4-10, C4-11 | Before a merge, `feature/migration-planner` | Import and comparison: damaged, oversized, missing and wrongly dated files | **Fixed in FIX-4 of 2026-12-14** (`tests/Fix4b.MigrationFiles.Tests.ps1`); CHECK-4B confirms |
| C4-13 | Before a merge, `feature/migration-planner` | "design section nn" in texts for users; a placeholder in PROGRESS | **Fixed in FIX-4 of 2026-12-14**; CHECK-4B confirms |
| C4-14, C4-15, C4-16 | Later | The HTML plan; tests with hand-made objects; the planner in the user guide | C4-14 **fixed in LAB-7** (`7d9a6bc`); C4-15 open; C4-16 **closed in MIG-GUI**: README, the user guide (section 11), TESTING and the changelog describe the page and the command-line option, held by `tests/Docs.Tests.ps1` |
| C3C-09 | Owner | The text-only rule covers the comment lines of all 28 entries, but not one message of RP-20 (`Exit-Result`) | **Done in FIX-4 of 2026-12-14** (D98: the rule is not widened; D99: plain words; RP-20 proven again) |
| F4B-1 | Later, window speed | Once a drop-down has been opened in the window, the actions on the template matrix of a large estate took 113 to 118 ms of the window's thread (measured in LAB-7; the limit of a fresh window is 50 ms). **Halved in LAB-7** (`tests/Lab7.MatrixSpeed.Tests.ps1`): searching 40 ms, scrolling 32, choosing a template 39; icons and cell words are drawn only, an empty cell builds nothing, the look is the same to the pixel. **Left:** a chip, a sort and the choice of a CA take about 63 ms, because Windows is told of every row that goes and every row that comes, one message each. Inside the window's limit (150 ms) | Partly done; the rest later |
| F4B-2 | Later, `feature/migration-planner` | In the plan of a server without a CA the alias and the old name move (X-10, X-16) before the roles are installed on the target (X-20 to X-27), so there is a gap in service. Order the steps the other way round for such a server | **Fixed in LAB-7** (`92d1803`) |
| F4B-3 | For MIG-LAB, `feature/migration-planner` | The plan keeps the role on the source, so the directory still holds the CA's entry when the CA is installed on the target. Step X-06 says `-OverwriteExistingCAinDS` is not needed; that is read from its reference page and not proven. Prove it, and R-06, in the real move | **Proven in LAB-9**: the switch is not needed, and the directory entry must always be set back by hand on the way back (R-06 has the commands) |

## CHECK-4B follow-ups (2026-12-14; record: `docs/CHECK-4B.md`)
Neither feature branch was merged. CHECK-4B confirmed C4-01 to C4-03, C4-05 to C4-07, C4-09 to C4-13, C3C-09, F3B-3, F3B-4, F3B-8, F3B-9 and R2D-1. C4-04 and C4-08 are not closed
completely (C4B-04, C4B-06).

| # | Class | Item | State |
|---|---|---|---|
| C4B-04 | Before a merge, `feature/quantum-readiness-2` | Two texts of the page "Issued certificates" leave out the key algorithm and length | **Fixed in FIX-4C** on `feature/quantum-readiness-2` (`12cdf81`; `tests/Fix4b.IssuedTexts.Tests.ps1`, the page and its pane built by the product's own view functions). Closes C4-04. CHECK-4C confirms |
| C4B-05 | Before a merge, `feature/migration-planner` | Where an offline-root import is shown, say that a consistently forged file cannot be detected | **Fixed in FIX-4C** on `feature/migration-planner` (`4b7b4e6`; `tests/Fix4c.ImportLimit.Tests.ps1`): one sentence in the import result, the plan (JSON, Markdown, HTML), both facts taken from the file, the console, the run log and the help of both entry scripts. CHECK-4C confirms |
| C4B-06 | Before a merge, `feature/migration-planner` | The import accepts the root's thumbprint written over another root's line; the test's fixture has a shape that real results never have | **Fixed in FIX-4C** on `feature/migration-planner` (`23bf9ae`; `tests/MigrationRealFiles.ps1` writes both files with the product's own functions; checked privately with both roots' real published certificates). Closes C4-08. CHECK-4C confirms |
| C4B-01 | Later (after test release 2), text | RP-30's risk text names an internal paper (not shown today) | **Fixed in LAB-7** (`3b57bad`) |
| C4B-02 | Later (after test release 2), script, live cycle | RP-16 in a window that is not elevated says Web Enrollment is not installed | **Fixed in LAB-7** (`65b446e`; live cycle passed): RP-16 and RP-34 say first when the window is not elevated |
| C4B-03 | Later (after test release 2), script, live cycle | RP-34: undo line for an IPv6 binding; `-RemoveHttpBinding` and the finding seen live with the present text (`cepces01`, IIS) | **Fixed in LAB-7** (`65b446e`, `13077a0`; live cycle passed, with an IPv6 binding, `-RemoveHttpBinding` and the finding seen by both accounts). The cycle found that the script could not even remove an IPv6 binding; it does now |
| C4B-07 | Later (after test release 2), script and text, live cycle | RP-41: its stated reason, the only certificate on the list, a renewed CA | **Fixed in LAB-7** (`65b446e`; directory cycle passed; the renewed CA and the only certificate on the list are proven by tests, not live) |
| C4B-08 | Later, engine (built now on `main`) | A CA that was uninstalled properly stays in NTAuth and the product says Pass | **Fixed in FIX-4C** on `main` (`bacf369`; `tests/Fix4c.NtAuthOwner.Tests.ps1`): a Warning for a certificate in NTAuth that no Enterprise CA of the forest has, "could not check" with the right and the domain controller when the Enterprise CAs were not all read. No fix script (RP-41's work). The lab has no such CA: no new finding there. CHECK-4C confirms |
| C4B-09 | Later (after test release 2) | Raw JSON in the facts table of the Markdown plan | **Fixed in LAB-7** (`97c7903`; `tests/Lab7.PlanWords.Tests.ps1`) |
| F4B-3 | MIG-LAB | Prove live: the installation on the target while the CA's old directory entry exists, and the rollback of that entry. The overwrite switch does not go with a certificate file | **Done in LAB-9** (`docs/LAB-9.md` section 1) |
| DIR-1 | Directory session (needs the owner's authorisation by name) | RP-41 and RP-37 in one live cycle on a planted test entry in `CN=Enrollment Services` and `CN=NTAuthCertificates` (`docs/CHECK-4B.md` section 5: plant, warn from both accounts, RP-37 refuses, RP-41 fixes and undoes, RP-37 finishes and undoes, "nothing to do", container hash equal). Settles F3B-10 (the decision on RP-41) and F3C-1 (RP-37 refuses while the certificate is in NTAuth); C4B-07 is repaired first | **Passed in LAB-7**, every step, both containers equal afterwards |

### For CHECK-4C (one line per FIX-4C item)
1. `feature/quantum-readiness-2`, C4B-04: both "Issued certificates" texts (page and details pane) name the key algorithm and length; the report and exports carry no such text.
2a. `feature/migration-planner`, C4B-06: a root's thumbprint written over another root's line is refused; the import tests' files are written by the product's own functions.
2b. `feature/migration-planner`, C4B-05: every place that shows an import says that a consistently forged file cannot be detected and what that means for trusting it.
3. `main`, C4B-08: a CA that is gone but still in NTAuth is never a Pass; the finding names the certificate, the evidence, and the right and host when not read.
4. Both branches hold the new `main` (merges `21e7dc4`, `a43f225`), both sides kept in every conflict.
5. ROADMAP and PROGRESS on all three: the later items, the directory session, F4B-3 under MIG-LAB, this list.

## CHECK-4C follow-ups (2026-12-23; record: `docs/CHECK-4C.md`)
C4B-04, C4B-05, C4B-06 and, for a CA that was uninstalled, C4B-08 are confirmed closed, and with them C4-04 and C4-08. **Both feature branches are merged into `main` and deleted**, so where an older section says "not merged"
or names one of the two branches, read `main`. `main` now holds the Migration Planner as a command-line option, so any release built from
`main` ships it, with or without its page: C4C-05, C4C-09 and C4-16 belong before that release, or the owner decides that the planner stays unannounced in it.

| # | Class | Item | State |
|---|---|---|---|
| C4C-01 | **Before the next release**, engine | NTAuth says Pass, "each belongs to an Enterprise CA of this forest", while the certificate of a lookalike is in it | **Fixed in LAB-7** (`80bcfc8`) |
| C4C-02 | **Before the next release**, text and engine | The NTAuth Warning says that the CA "seems to be gone", also for the forest's own offline root and for a CA that was never here; a cloud CA is not named as a legitimate reason | **Fixed in LAB-7** (`80bcfc8`) |
| C4C-05 | Later: before the release that ships the planner, text | A genuine offline-root file is refused without a next step when the root's certificate is not in the directory | **Fixed in LAB-7** (`dd6a118`) |
| C4C-09 | Later: before the release that ships the planner, text | The written plan and the map's data show code words ("DirectoryHostPath", "NotKnown", "mig:target") | **Fixed in LAB-7** (`bfb91c1`): one table of plain words for the plan, the comparison and the map |
| C4C-03, C4C-04 | Later, text and engine | NTAuth: three small cases of "could not check" and "gone"; a lookalike also called "a generation of" the CA | **Fixed in LAB-7** (`80bcfc8`) |
| C4C-06 | Later, text | Two refusals of the import are less exact than they could be | **Fixed in LAB-7** (`dd6a118`) |
| C4C-07 | Later, window | The window's own copy of the rights text lacks the directory kind | **Fixed in LAB-7** (`4ac083c`) |
| C4C-08 | Later, test | The history test fails after a `git fetch` while a branch of the dependency robot is open on origin | **Fixed in LAB-7** (`c22fcdd`): branches of the dependency robot are left out |

## LAB-7 second half follow-ups (2026-12-24; record: `docs/LAB-8.md`)

| # | Class | Item | State |
|---|---|---|---|
| L8-27 | Later, engine | A CA whose group "Certificate Service DCOM Access" lost Authenticated Users: a standard account is refused, and the first cause named is the machine-wide limit, not the group; an administrator's run sees nothing, because it is let in | **Fixed in LAB-9** (`43ddaf8`): the quick look at the group members now comes first and decides between the two causes. An administrator's run still sees nothing, because it is let in |
| L8-28 | Later, window speed | Results of 20 to 80 MB: the filter of Objects takes 1.0 to 4.4 s, the first look at History 5.6 to 15 s | **History fixed in LAB-9** (`c1c39d2`): the file on show is read once. Objects: 0.3 s per filter with 16,000 objects (14 MB); another way to filter was tried and was much slower. Not measured again with 80 MB |
| L8-29 | Later, planner | The role of the policy web service (CEP) is known only when its web server could be read | **Fixed in LAB-9** (`43ddaf8`): the plan says that it is not known, and which right unlocks it |
| L8-30 | Later, engine | While a CA is stopped, the addresses it writes into new certificates are tested only when a certificate at hand names them | open: the finding says that the design was not judged and what is needed; no other proven source of those addresses exists while the CA is off |
| L8-48 | Later, window | About 40 handles more per run in one window (1,340 after the first run, 2,300 after 25). Speed and memory did not change | open: the background parts are released after each run (read in the code in LAB-9); the handles come from elsewhere and had no effect in 25 runs |
| L8-49 | Later, engine | Two pairs of causes look the same from outside: a missing delta CRL file (never copied, or deleted), and CA auditing that was never turned on or was turned off. The repair is the same | open |
| L8-50 | Later, wording | A retired or unreachable CA still gives about eight findings, although the first action names it | **Partly fixed in LAB-9** (`1a869a7`): when the name of the CA's server is gone, what it left behind follows from that one finding. For a CA that does not answer for another reason nothing changed |
| L8-51 | Next design session | The "New here?" card at the smallest window size; pages that wait for results while a run is going on; very wide windows; the theme button and the Tab key | closed in GUI-10: the note is one line beside the page title; a page that waits says that the run is going on; the pages that are read keep a largest width; the theme button is a Tab stop (`tests/Gui10.WayIn.Tests.ps1`, `tests/Gui10.KeysAndWidth.Tests.ps1`) |

## MIG-GUI follow-ups (2026-12-24; design and record: `docs/MIG-GUI.md`)

| # | Class | Item | State |
|---|---|---|---|
| MG-1 | Later, runbook content | The step that removes the old server (phase Decommission) names no way back; the page says so in a plain sentence. Decide whether a way back exists or the step must say that it cannot be undone | **Closed in LAB-9** (`ec8cb09`): the way back ends when the old disks are wiped, and each step of that phase says so. The role must never be removed from the old server (proven) |
| MG-2 | Later, tests | The example.test fixture has no refused CA-side read, so the window test of the page cannot show a "needs rights" line with its right and host; the pure tests cover the words with product-made runs | **Closed in FIX-5** |
| MG-3 | Next design session | The window has no key list of its own: the keys are in the tooltips, the command palette, README and the user guide | closed in GUI-10: Shift+F1, the command palette and the Learn page show every key in one list, built from the page table and pressed by `tests/Gui10.KeysAndWidth.Tests.ps1` |
| MG-4 | Later, test timing | The dev VM slows for 1 to 6 s now and then (processor time equals wall time, no collection). Measured with and without the planner's background read: the same. The "50 ms rule" test of "CAs and templates" failed twice in single runs because of it; no limit was changed | open: a property of the test computer; no limit was changed. Seen again in LAB-9: five results in four full suites went over 50 ms (50.3 to 61.6): the fix-script screen twice, the matrix, the readiness view and the History comparison once each. The matrix also failed its repeat (94 ms) in a slow spell, and minutes later took 38 ms, the same as the code before the session. The fix-script screen takes a steady 22 to 26 ms when memory is collected before each sample, as other speed tests do; its own test does not, and single samples then reach 194 ms. **Decided and done in FIX-5 (D115):** every speed test clears memory first; the limits stay |
| MG-5 | Later, demo site | The demo site has no planner page. The demo world's estate sample is the planner's sample: `tools\dev\Render-MspkiMigrationFrames.ps1` draws the page and the view from it (`docs/img/mig-gui/`) | open |
| MG-6 | Later, demo world | The demo world has no results file made on its offline root, so no frame shows an accepted offline-root file; the window test shows it with the example.test fixture | open |

## LAB-9 follow-ups (2026-12-25; record: `docs/LAB-9.md`)

| # | Class | Item | State |
|---|---|---|---|
| L9-1 | Next catalog session | A CA that was moved and then lost cannot be finished by the removal scripts: RP-39 accepts only the CRL container of the server the directory names, and RP-37 wants the CRL objects of every container gone first. The product offers RP-39 for the old container too, and the script refuses, with nothing changed. A repair changes script text, so it needs a live directory cycle | **Closed in FIX-5** |
| L9-2 | Later, tests | Sign-in with a smart card while a CRL has run out was not tried: it needs a change on a domain controller | open, needs the owner |
| L9-3 | Later, engine | An OCSP responder whose signing certificate ran out while its CA was off keeps failing after the CA is back, until its service is restarted. The guide says so; no finding names this case by itself | **Closed in FIX-5** |

## CHECK-5 follow-ups (2026-12-26; record: `docs/CHECK-5.md`)
Verdict: ready after the listed fixes. The full text, the proof and the size of each finding are in the record. CHECK-5 repaired nothing.

| # | Class | Item | State |
|---|---|---|---|
| C5-01 | **Release blocker**, runbook | Step X-09 renames the CA when its name contains the server's name | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-02, C5-12, C5-14, C5-15, C5-16, C5-19 | **Before the next release**, engine | A root CRL that has run out, a root missing in the directory and a delta CRL at the base address count as Pass; one false confirmed cause; a refusal by the CA called a defect of the tool; a dead NDES server is only Information | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-17, C5-18, C5-22 | **Before the next release**, causes and HOWTO | A crashed CA called "stopped for maintenance"; OCSP 403 and 404 explained as a stopped service; the CRL published before the CA answers | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-03 | **Before the next release**, runbook | 18 of 86 steps hold a sentence in the command block | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-04 | **Before the next release**, fix scripts | The removal scripts do not notice that a CA was moved and still signs (see also L9-1) | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-24, C5-25, C5-26, C5-27 | **Before the next release**, window | The first action is lost right after a run; two planner pages without content at the smallest size; cut messages in Findings; notices over the actions | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-10 | **Before the next release**, documents | README names an old check and test round 2 | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |
| C5-05, C5-06, C5-07, C5-08, C5-09, C5-11, C5-13, C5-20, C5-21, C5-23, C5-28, C5-29 | Later | See the record | **Closed in FIX-5** (`docs/FIX-5.md` section 2) |

## FIX-5 follow-ups (2027-01-01; record: `docs/FIX-5.md`)

| # | Class | Item | State |
|---|---|---|---|
| F5-1 | Later, engine | OCSP is asked with the GET form only. A responder or filter that refuses POST looks healthy; the evidence line and README say so. A POST of the same anonymous request would show it | open |
| F5-2 | Later, engine | For 82 of the 145 topics with several causes no run can prove one. Choose the ones users meet most and find a read that separates them | open |
| F5-3 | Next catalog session | One sentence in RP-25 (under revision, not offered) still says that `certutil -urlcache` empties the cache of a Windows client; it empties that of the account that runs it. Its playbook text too | open |
| F5-4 | Before the next release | An independent round with new faults. Of six faults tried for the first time in this session, two got a right answer at the first try | open |

## GUI-10 follow-ups (2027-01-02; design and record: `docs/GUI-10.md`)

| # | Class | Item | State |
|---|---|---|---|
| G10-1 | Later, window | Showing a finding takes 78 to 79 ms on average on a real run (70 to 77 before the answer card). The pane's model (`Get-MspkiGuiFindingDetail`, about 30 ms) makes many short-lived objects, and a memory collection of 35 to 40 ms falls into every second display. A lighter model helps every finding | open |
| G10-2 | Later, window | On a very wide window the read-only bar and the command bar still span the whole width ("Run the check now" stands at the far right), while the page keeps its reading width | open |
| G10-3 | Later, window | A map of 44 objects fits a 1360 x 860 window only at 28 %, too small to read. "Fit" could stop at a readable size and say that the map is larger than the window | open |
| G10-4 | Later, demo | The three results files of the demo world (`demo/world`) were written before Quantum Readiness existed, so that page is empty for them. The frames of this session use the estate sample instead | open |
