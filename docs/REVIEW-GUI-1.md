# REVIEW-GUI-1: independent discriminator round on GUI-1 (2026-11-30)

Judge: a session that did not build the window (JUDGE-1). Scored from rendered PNGs only, before reading the builder's scores
(`docs/GUI-DESIGN.md` section 7). The rubric is the fixed one of `docs/GUI-DESIGN.md` section 6. Then the real window was driven by
keyboard, the screen was compared with results.json and the code was spot-checked. No product code, test or rubric was changed.

Names: the real lab is written with the generic names of `docs/NAMING.md` (offline root `Example-Root-CA2`, the sub CA under it
`Example-Sub-CA2`, the older hierarchy `Example-Root-CA` and `Example-Sub-CA`; templates `Example-ComputerAuth`, `Example-TLSWebServer`,
`Example-NDES-01`, ...). The two-hierarchy sample uses the fictional demo world of `docs/DEMO-WORLD.md`.

## Verdict

**Not a pass.** Seven of 19 categories score below 8. Several defects are visible at a glance, and two items on screen say more than
the data does: an unread CA is shown with a green "CRL Healthy", and expired certificates carry a green "Issued" tick. The page itself
is a real step forward. The hierarchy and the template matrix answer the first questions of a PKI review, and the honest states (an
offline root that is expected to be off, a component that is not on this computer) are among the best-written parts of the product.
What holds it back is honesty in two places, text that is cut or broken, density at the minimum size and what a screen reader hears.

## Material

| Item | Result |
|---|---|
| Full test suite (one timed run, Pester 5.7.1, Windows PowerShell 5.1) | **2455 tests: 2454 passed, 0 failed, 1 skipped; 633 s.** The tree is green (the last GUI session had not re-run it in full) |
| Results file 1 | Fresh run of the tool as the administrator account, issued-certificate option on: 165 findings, two hierarchies, four CAs (one offline root). The dev computer has no AD CS management tools, so every CA reports "component not present" for issued certificates |
| Results file 2 | Fresh normal-user run through the scheduled task (results.json says `IsAdmin: false`), issued-certificate option on: 161 findings |
| Results file 3 | The two-hierarchy estate sample from the demo-world simulator (`New-MspkiEstateSample.ps1`, defaults): 5 CAs (2 offline roots), 45 templates x 3 CAs, 1,800 issued rows (one CA refused) |
| Frames rendered with `-Snapshot` | 12 sets (3 files x light/dark x minimum size/1920 x 1080): **988 PNGs**, kept under `out\judge-1\` (the lab sets hold real names) |
| Frames opened and judged | **141 of 988**. "CAs and templates": **all 96 of 96** (every view, all three files, both themes, both sizes). Every other page: at least light and dark at both sizes (Overview, Findings, Discovery map, Timeline, Objects, PKI services, History, Run log, Learn, Welcome), plus the Overview bottom, the no-CA, error and tour frames |

## Scores (fixed rubric, section 6)

The builder's column is its round-3 self-assessment (GUI-DESIGN section 7). Mine were written down before I read it.

| # | Category | Judge | Builder | Difference explained |
|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | |
| A2 | Alignment and spacing | 8 | 8 | |
| A3 | Typography | 7 | 7 | |
| A4 | Colour and contrast | 8 | 8 | |
| A5 | Information density | **6** | 7 | Templates at the minimum size show **4 rows** (two-line notice, two-line legend, chips and filters above). The issued-certificates states leave a third of the screen saying "Nothing selected". The Learn pane at 1920 holds two sentences in a 1,150 px card |
| A6 | Control consistency | 8 | 8 | |
| A7 | Iconography | 8 | 8 | |
| A8 | Empty, loading, error, partial states | **8** | 9 | The no-match state's icon overlaps the grid header at the minimum size. After a no-match search the pane still shows a template that is not in the list. "Component not present" uses the needs-rights lock. The not-requested, capped and partial states of issued certificates appear in no rendered frame |
| A9 | Data readability | **7** | 8 | The certificate pane shows times 4 h off the data, as UTC, while the table shows the right date. Expired certificates read "✓ Issued". Host names break mid-label at the minimum size. Request ids repeat with the CA column hidden. Tile labels change wording with width |
| A10 | Polish | **6** | 8 | A status pill is clipped at full HD ("Could not chec…", normal-user run; the builder rendered no normal-user run). The empty-state icon overlaps the header. Nested double scroll bars appear in the pane. A "(s)" plural, a grammar slip on the Overview, the Overview map's top nodes cut by the card edge. Template names are cut at the minimum size on the real lab run, although the builder's round 3 says "whole template names" |
| B1 | First-run clarity | **8** | 9 | The welcome is clear. The page's own words ("AD says so", "On no CA", "Expected off", a CA status "Information") must be learned from the legend. The Overview's "Partial" explanation is eight lines in a narrow column |
| B2 | Findability | 8 | 8 | |
| B3 | Task-completion speed | 8 | 8 | |
| B4 | Error recovery | 8 | 8 | |
| B5 | Feedback and responsiveness | 8 | 8 | |
| C1 | Engagement | **7** | 8 | The hierarchy is a table, not a picture. There is no step from a hierarchy row to that CA on the map. Little invites exploring beyond the grid |
| C2 | Moments of insight | 8 | 8 | |
| C3 | Motion quality | **7** | 8 | By design the page adds no motion, so there is nothing to credit. The rest of the window is unchanged |
| C4 | Would users show it to colleagues | 7 | 7 | |

What holds each category below 9 (the full list is in the defects below):
- A1: no filled primary action outside the welcome. The offline root's pane shows three pills ("Expected to be off", "Information",
  "CRL healthy") where one would do.
- A2: CA headers wrap to two lines at the minimum size. "Authorised signatures" wraps at 1920. A serial number leaves one orphan digit.
- A3: cut key text (D4, D12, D13), "(s)", host names broken mid-label (D14).
- A4: the purple lock for a missing component, a green tick on expired rows, faint tree connectors in dark.
- A5, A8, A9, A10: see the table.
- A6: Copy stays enabled with 0 rows. A selected tile is not marked.
- A7: the lock glyph means "needs rights" elsewhere.
- B1: see the table.
- B2, B3: the palette ranks generic "Object:" entries above the page's own entry for a CA or a template. The issued tiles are not in
  the palette (six Shift+Tab presses).
- B4: the component-missing state is exemplary, but "Nothing is wrong with the CAs" over-reaches.
- B5: search stays inside the budget (C5). Clearing a 505-row search is close to 50 ms. No loading state was seen in the frames.
- C1, C3: see the table.
- C2: the expiring tiles and the AD/CA disagreement are real insights. The false "CRL Healthy" undercuts them.
- C4: a PKI owner would show the matrix, then be asked why an unread CA's CRL is green.

## Defects, ranked by how much a customer would notice

"Glance" = a customer would notice it within seconds of looking at the frame.

| # | Sev. | Page, view | Theme, size | What is wrong | Glance |
|---|---|---|---|---|---|
| D1 | **Blocker** (honesty, hard rule 8) | CAs and templates, Hierarchy; also the Overview CA card | both, both | An Enterprise CA that was **not read** (estate: Zenith Issuing CA, "Templates 2 (AD)", "Issued Not read") shows **CRL "✓ Healthy"**. results.json has no CRL finding for that CA's key: the green comes from its **root's** CRL findings, which are linked to it by entity id (the CA-card rule that the hierarchy reuses). The Overview headline of the same run says its CRLs were not checked | yes |
| D2 | High | Issued certificates, certificate pane | both, both | Valid from and to are shown **4 hours later than the data**, labelled UTC: data `2027-04-10T21:32:00Z`, pane "11 Apr 2027, 01:32 UTC (4 months left)", table "10 Apr 2027". The UTC value is taken as local time and converted again. The time left is overstated, and near midnight the date differs | yes, when the row and the pane are compared |
| D3 | High | Issued certificates, table and pane | both, both | Certificates that expired months before the run (valid to Jan and Feb 2026, run on 20 Nov 2026) carry a green **"✓ Issued"** in Status. Only the tile says "Expired 673". The row reads more reassuring than the data | yes |
| D4 | High | Hierarchy, normal-user run | both, 1920 and minimum | The Status pill of `Example-Sub-CA2` is cut: **"Could not chec"** | yes |
| D5 | High (accessibility) | Templates and Issued, UI Automation | n/a | A screen reader hears internals. The matrix's CA column headers are named `@{Index=0; Name=Example-Sub-CA2; Label=...; Tip=...}` (PowerShell hashtable text). Empty cells are named "Item: System.Data.DataRowView, Column Display Index: 3" (the design says "not published"). Issued-table rows are named "System.Data.DataRowView". The window test only asserts that the headers contain "Template", so it passes | no (yes for screen-reader users, at once) |
| D6 | Medium (accessibility) | Templates, filter chips | n/a | Toggling a chip through UI Automation's Toggle pattern does not filter (three toggles, still "Showing all 505 templates"). Space from the keyboard works. Assistive tools that toggle will not filter | no |
| D7 | Medium | Issued certificates, "component not present" state | both, both | "Nothing is wrong with the CAs." The same run has warnings on two of the three CAs. It is meant as "this is not the CAs' fault" but reads as a health statement | yes, if read |
| D8 | Medium | same | both, both | Each CA shows the purple lock "Could not check" (the needs-rights mark) for a missing component on this computer | at a glance, misleads |
| D9 | Medium | Templates | both, minimum | Only **4 template rows** on screen (5 on the lab run) | yes |
| D10 | Medium | Templates, no match | both, minimum | The empty-state icon **overlaps the grid's column header** ("Hierarchy 1" under the circle) | yes |
| D11 | Medium | Templates, no match or filtered | both, both | The pane keeps showing the template selected before, which is no longer in the list | yes |
| D12 | Medium | Templates | both | Minimum size, lab run: names are cut ("…Computer Authenticati…", "…NDES-01-ServerEnroll…"). At 1920, short names are cut ("EnrollmentAgent…", "…NDES01ServerE…") | yes |
| D13 | Medium | Issued certificates, table | both, 1920 | Template, requester, common name and serial end in "…" while the CA column spends ~180 px on the full name (the prefix the matrix drops is kept here). The design's "Valid from" column (from 960 px) is absent | yes |
| D14 | Medium | CA pane | both, minimum | Host names and DNs break inside a label (a host shown as "sub-ca0 / 1.pki.example.te / st" style, three lines) | yes |
| D15 | Medium | Hierarchy, CA pane, CA cards | both, both | A CA whose worst finding is informational shows a blue "Information" status, which says nothing. The offline root's pane shows "Expected to be off · Information · CRL healthy" | yes |
| D16 | Medium | Command palette | both | Typing a template or CA name lists two identical "Object: <name>" entries first. The page's own entry ("Template …", "<CA>: what it serves") is 2nd or 4th, and Enter on the first opens the Objects page | yes, on use |
| D17 | Medium | Issued summary pane; CA pane "What it serves" | both, 1920 | Nested lists with their own scroll bar inside the scrolling pane: two scroll bars side by side | yes |
| D18 | Low | CA pane | both | "900 issued or revoked certificate(s)" | yes |
| D19 | Low | Issued tiles | both | Labels change with width ("Unpublished template" vs "No CA now", "Certificates" vs "All"). The selected tile is not marked. "In 60 / 90 days" are cumulative without saying "within" | no |
| D20 | Low | Issued table | both, minimum | With the CA column hidden, request ids repeat (1, 1, 2, 2…) and the rows look duplicated | no |
| D21 | Low | Template and certificate panes | both | Template OID wraps inside the number. A serial number leaves one orphan digit. "Authorised signatures" wraps | no |
| D22 | Low | Template pane (estate sample) | both | Validity and minimum key size show "—" with no reason | no |
| D23 | Low | Template pane, a template on no CA | both | "That is normal for the built-in templates an organisation does not use" is also shown for a custom template that three groups may enrol on (lab) | no |
| D24 | Low | Templates, Issued | both | Copy is enabled with 0 rows on show (Export is disabled) | no |
| D25 | Low | Hierarchy | both | The issued-certificate option was on but nothing could be read: the hierarchy has no "Issued" column and no word about it (only the third view says why) | no |
| D26 | Low | Hierarchy vs Overview | both | "9 years left" on this page, "3652 days left" on the Overview card for the same certificate | no |
| D27 | Low (accessibility) | Hierarchy, UI Automation | n/a | A row's sentence leaves out its status ("Warning", "Could not check") | no |

Seen on other pages while judging (not the new page):

| # | Sev. | Page | What is wrong | Glance |
|---|---|---|---|---|
| O1 | High | Overview, lab run, 1920 (both themes) | The map card's top nodes are cut by the card edge (a CRL label half visible, a host label faded). GUI-DESIGN section 10, R4 is not fully fixed | yes |
| O2 | Medium | Overview, estate sample | The detail under the headline is a 70-word run-on sentence with a grammar slip ("Its CA certificate were checked") | yes |
| O3 | Medium | PKI services pane | The title reads "WebEnrollment on <host>" (an engine word, R11), and "Usable: Yes" is shown for an address that answers 403/401 and that the card calls "not confirmed" | yes |
| O4 | Medium | History (snapshot) | Runs of other forests, "Start time unknown", six "not scored", and "findings had a Key". The builder notes this as a snapshot property, but it is what the frame shows | yes |
| O5 | Medium | Overview, Discovery coverage | "Limits of this run" is a five-line wall that names "CertificateAuthority.View" | yes |
| O6 | Low | Discovery map | At the minimum size the zoom bar and minimap cover nodes. At 1920 the "Candidates …" label is cut | no |
| O7 | Low | Learn, 1920 | Two sentences in a very wide detail card | no |
| O8 | Low | Timeline, minimum size | About two rows of bars visible under "Runs out first" and the legend | no |

## Job walk-throughs (C2: the real window, keyboard only, answers read through UI Automation)

The real window was driven from outside its process with the developer tester harness (unchanged, dot-sourced by a judge script under
`out\judge-1\`). The lab run was used for jobs 1, 2, 3 and 5, and the estate sample for job 4.

| Job | Keys | Answer read through UI Automation | Hesitation / missing |
|---|---|---|---|
| 1. Which CA publishes `Example-TLSWebServer`? | Ctrl+3, Ctrl+K, type the name, **Down**, Enter. Or Ctrl+K "Show which CA publishes which template", Ctrl+F, type | Pane "Published on 1 CA" … `Example-Sub-CA2`. Matrix row: "Example-TLSWebServer: Example-Sub-CA2: published, the CA confirms it" | Enter on the first palette entry opens the **Objects** page. The page's own entry is second (D16) |
| 2. Which templates are published on no CA? | Ctrl+K view, Ctrl+F, **Shift+Tab ×3**, Space | "Showing 19 of 47 templates", each row "<template>: published on no CA" | Tab forward from the search box goes into the grid, not to the chips. The chips are not in the palette |
| 3. What does the new sub CA serve? | Ctrl+3, Ctrl+K, type the CA name, **Down ×3**, Enter | Pane "What it serves (3 templates)": `Example-ComputerAuth`, `Example-TLSWebServer`, `Example-UserAuth` | "<CA>: what it serves" is fourth, below three "Object:" entries. Through the list it is F6, then Down, then Enter |
| 4. What expires in the next 30 days? (sample) | Ctrl+3, Ctrl+K "Show the issued certificates", Ctrl+F, **Shift+Tab ×6**, Space | Tile "Expire in 30 days: 74", "Showing 74 of 1,800 certificates", rows read (but each row is named "System.Data.DataRowView", D5) | No palette entry or shortcut for a tile. The answer is right (32 + 42 per CA in results.json) |
| 5. Where is the offline root and why is it off? | Ctrl+3 (the Hierarchy view, offline root selected first) | "Example-Root-CA2, Offline root CA, expected to be off, valid until …, CRL healthy, no templates (not an Enterprise CA)", and the pane sentence "A standalone root is normally kept switched off and off the network; that is how it should be…" | None: the best job of the five |

UI Automation could read every answer. The hierarchy rows and the matrix rows are read as full sentences, which is very good. Column
headers, empty cells and issued rows are not readable (D5).

## Honesty check (C3: words on screen against results.json)

**Ten matrix cells:** lab `Example-ComputerAuth` × `Example-Sub-CA2` (Published = Confirmed), `Example-OCSPResponseSigning` × `Example-Sub-CA`
(Published = Confirmed), `Example-TLSWebServer` × `Example-Sub-CA2` (Published = Confirmed), `Example-NDES-01` × `Example-Sub-CA`
(Published = Confirmed), Administrator × `Example-Sub-CA` (Published = Confirmed), a custom web-server template (On no CA =
PublishedOn 0), built-in OCSP Response Signing (On no CA = 0). Sample: Aurora User × Aurora ("AD only" = AdOnly), Ground Device ×
Zenith ("AD says so" = Referenced, with the "one CA was not read" strip), Aurora TLS × Aurora (Published, "1 finding" = Risks 1).
**10 of 10 match.** No cell reads more certain than its state.

**Three hierarchy rows:**
- `Example-Root-CA2` (offline root): "Expected off", valid until 30 Nov 2046, "19 years left" (DaysLeft 7304, rounded down), "CRL
  healthy" from its own CRL findings. **Honest.**
- `Example-Sub-CA2`, normal-user run: "Could not check" = a Skipped "needs rights: CA-side settings not read". **Honest** (but clipped,
  D4). Administrator run: "Information". The worst non-pass finding is a Skipped NDES-evidence read, which the B2-02 rule leaves out of
  the headline. Defensible, but slightly kinder than the data.
- Zenith Issuing CA (sample, not read): Status "Warning" and "2 (AD)" templates are honest. **CRL "Healthy" is not** (D1).

**Issued-certificate states:**
- Read (sample): counts match (74 = 32 + 42 expiring in 30 days, 673 = 338 + 335 expired, 1,800 rows).
- Permission denied (sample, one CA): "Not read · The CA refused this account the read of its database". **Honest.**
- Component missing (both lab runs): the reason is right. "Nothing is wrong with the CAs" over-reaches (D7), and the lock icon
  suggests rights (D8).
- Not requested, capped, partial: in no rendered frame, so **not checked here** (the window tests cover them).
- Rows: expired certificates show "✓ Issued" (D3), and the pane's times are 4 h off (D2).

**Anything dishonest on screen:** yes, two places that read more reassuring than the data: D1 (a green CRL state for a CA whose CRL was
never checked) and D3 (a green tick on expired certificates). D2 is a wrong value labelled UTC.

## Persona reactions (C4; personas of `docs/TEST-ROUND-0-PERSONAS.md`)

| Persona | Reaction | Ease (1-5) | The one change that would raise it |
|---|---|---|---|
| PKI administrator | "This is the page I asked for: who signed whom, which CA offers which template, AD against the CA, in a few keys. Then I saw a green CRL on the CA the tool could not read, and a certificate pane whose expiry is four hours off the row. Now I check everything twice." | 4 | Never show a CA's CRL state from another key's CRL (D1) |
| Generalist sysadmin | "The legend taught me 'AD says so' and 'On no CA'. The offline-root sentence put me at ease. But the issued view told me 'Nothing is wrong with the CAs' while the Overview has warnings, and expired certificates have a green tick." | 3 | Say "Expired" in the Status of an expired certificate, and drop the health sentence from the component state (D3, D7) |
| Security reviewer | "Template rights and risk links are where I need them. But our accessibility review would fail it at once: the screen reader reads '@{Index=0…' and 'System.Data.DataRowView'. 'Information' as a CA status tells me nothing, and a custom template is excused as 'normal for built-in templates'." | 3 | Fix the automation names of headers, empty cells and issued rows (D5) |

Average ease: **3.3** (target 4).

## Spot-checks in code (C5)

- **Accessible names on the page (XAML):** 32 interactive controls under the page. 30 carry `AutomationProperties.Name` (both view
  switches, lists, grids, every chip, filter, search box and button). Two have none: the GridSplitter and the state ScrollViewer. At run
  time the names fail in four places: CA column headers, empty matrix cells, issued-table rows (D5) and hierarchy rows without their
  status (D27).
- **50 ms rule, repeated from outside the window** (a 505-template × 19-CA sample generated for this check, real window, values set
  through UI Automation, the status line polled from a cached element at 0.3 ms per read):
  - Narrowing search: **32 to 50 ms**, from the moment the value was set until "Showing n of 505" changed (six runs).
  - Clearing back to 505 rows: **49 to 68 ms**.
  - These include the cross-process UI Automation round trip (the set call alone took 11 to 50 ms). They agree with the builder's
    thread-time numbers (search 23 to 25 ms, clear 24 to 40 ms). Clearing is the action closest to the budget.
  - The window answered UI Automation in 28 ms afterwards and never froze.

## What is good and must not be lost

- The hierarchy view: one block per root ("Hierarchy 1 of 2 · <root> · 2 CAs under it"), connectors, type under the name, time left as
  of the run. The offline root is **neutral "Expected off"** with a sentence that explains why, and it never takes a failing colour.
- The template matrix: icon and word in every cell, a legend under the grid, chips with counts, "Showing n of m", a frozen template
  column, CA headers that say their hierarchy, the "one CA was not read" strip, and the risk finding linked from the template pane.
- The component-missing and permission-denied states: what happened, why, what to do, "this tool installs nothing", and the reason per
  CA. This is the model for every state in the product.
- Accessible sentences per hierarchy row and per matrix row. Ctrl+3, F6, arrows and Enter work as designed. The palette reaches the
  views.
- Dark theme parity on every frame of the page. One type ramp, one pill family.
- Honesty of the matrix (10 of 10 cells) and of the offline-root wording.
- Responsiveness: no frozen window, and search inside the budget on 500 templates.

## Recommended scope for the next GUI session (priority order)

1. **Honesty first** (A9, B4, C2, C4).
   - D1: a CA's CRL state only from CRL findings of that CA's own key, else "Not checked". Fix the CA card rule the hierarchy reuses.
   - D2: parse the issued rows' UTC values as UTC.
   - D3: an expired certificate says "Expired" (neutral or warning tone, never a green tick) in the table and the pane.
   - D7 and D8: the component state says "This is not a fault of the CAs" and uses a component glyph, not the lock.
   - D23: the "normal for built-in templates" sentence only for built-in templates.
   - Add a test for each that fails first.
2. **Screen readers** (A6, B2; procurement risk).
   - D5: names for CA column headers ("<CA>, hierarchy n"), empty cells ("not published"), issued rows (the row as a sentence).
   - D27: the status in each hierarchy row's sentence.
   - D6: the chips' Toggle pattern applies the filter.
   - Extend the window test: no automation name on the page may contain `System.` or `@{`.
3. **Nothing cut, nothing overlapping** (A3, A10).
   - D4: size the Status column for the longest pill.
   - D12: template names at the minimum size on real names.
   - D13: drop the shared CA prefix in the issued table and give the space to template, requester and serial; add "Valid from" as
     designed.
   - D14: wrap host names and DNs only at dots and commas.
   - D10: move the no-match state below the header.
   - D17: no nested scroll bars.
   - D18: no "(s)".
   - O1: map nodes clipped at the top of the Overview card. O2: the run-on headline detail.
4. **Density at the minimum size** (A5).
   - D9: one-line legend (or a "Legend" toggle) and a one-line notice, so that 8 or more template rows fit.
   - The issued "no rows" states: use the pane for the per-CA reasons instead of "Nothing selected".
   - Learn at 1920: a narrower reading column or the related terms beside it.
5. **Findability** (B2, B3).
   - D16: the palette ranks the page's own entry first for a CA or template name.
   - Tiles in the palette ("Certificates expiring in 30 days").
   - D11: clear the pane when its item leaves the list.
6. **Engagement** (C1, C3, C4): a hierarchy row opens that CA on the map (or a small tree diagram on the page), and the renewal calendar
   from the ROADMAP.
7. **Every judging round renders a normal-user run** and the not-requested, capped and partial issued states. D4 was only visible
   there.

What each category below 9 needs, in short: A1 one status per CA in the pane. A2 no wrapped labels or headers. A3 and A10 item 3. A4 no
green on expired, no lock for a missing component. A5 item 4. A6 Copy disabled at 0 rows and a selected-tile mark. A7 a component
glyph. A8 D10, D11 and the pane in the no-rows states. A9 items 1 and 3. B1 the Overview's partial note shortened, a word for an
informational CA. B2 and B3 item 5. B4 D7. B5 clearing below 30 ms. C1 and C3 item 6. C2 D1 fixed. C4 items 1 and 3.

## Not checked by this round

- Focus visibility, real Windows high contrast, DPI above 100 percent, a person with a screen reader (UI Automation was read, nobody
  listened).
- The maximised size (the snapshot sets were minimum size and 1920 x 1080, as asked).
- The issued-certificate states not requested, capped and partial in frames.
- A normal user on a computer with the AD CS management tools (the real permission-denied state).
- Window-thread timings from inside the process (C5 was measured from outside).

## Status after FIX-3 (2026-11-30)

Session FIX-3 fixed the exact items it was given, red then green, one commit per item; nothing changed on a lab server and no layout,
styling or design choice was made. "Fixed" means **fixed, awaiting independent verification**: the builder looked at the re-rendered
frames, but a session that did not write the code must judge them again.

| # | Status | Commit | Note |
|---|---|---|---|
| D1 | Fixed | `52ca942` | A CA's card and row use only its own findings; an unread CA's CRL cell says "CRLs not checked" (the Overview's words) |
| D2 | Fixed | `be2ccc0` | Cause: the issued table's date columns dropped the UTC kind; the pane now equals the data and the table |
| D3 | Fixed | `d1ed80c`, `fde3a9f`, `4c3b91a` | "Expired" in the table and the pane; the later commits make the glyph change too (a local value had blocked the trigger, also for "Revoked"; `fde3a9f` committed the old markup by mistake, `4c3b91a` corrects it) |
| D4 | For GUI-2 | | The Status column is too narrow for "Could not check"; widening it is a layout choice |
| D5 | Fixed | `ba44822` | CA headers by CA name; every cell by template, CA and state ("not published"); issued rows by common name, template and expiry |
| D6 | Fixed | `ba44822` | The chips answer the Toggle pattern as they answer Space |
| D7 | Fixed | `3a1516c` | "This view has no data", why and what is needed; no comment on CA health |
| D8 | Fixed | `3a1516c` | The neutral "not available" mark (also per CA: "Not read") |
| D9, D10, D12, D13, D14, D17, D18 | For GUI-2 | | Cut, overlapping, too dense or wording inside a layout: out of FIX-3's scope |
| D11, D19, D20, D21, D22, D24, D25, D26 | Open | | Not in FIX-3 |
| D15 | Partly fixed | `d2643d1` | Owner decision: "Healthy · n notes" instead of "Information". The offline root's pane still shows three pills (layout: GUI-2). New, for GUI-2: at the minimum size the Status column cuts "Healthy · 3 notes" (same column as D4); at 1920 the CRL column cuts "Not checked" |
| D16 | Fixed | `eff3274` | A CA's or template's own entry ranks first; palette entries for the issued tiles |
| D23 | Fixed | `e4afc50` | Only for schema version 1 templates (the run cannot tell built-in from custom for later versions) |
| D27 | Fixed | `ba44822` | Each hierarchy row's sentence says its status |
| O1, O2, O3 | For GUI-2 | | Out of FIX-3's scope |
| O4 to O8 | Open | | Not in FIX-3 |

Found by FIX-3's new window test over every page (B2) and fixed in `ba44822`: Objects and Learn list items named by the item object's
text ("@{Id=...}"), Findings grid cells without a name, and the two selectable text boxes of the finding pane without a name. Also: the
D14 row above quotes a generic host broken over three lines, which the hygiene scan read as a host; it is in history, so the scan has an
exact exemption for it (`3c8a71e`). Judging method (recommendation 7): `tools/dev/Render-MspkiReviewSet.ps1` renders the full set in one
call (`387d3df`), and `docs/TESTING.md` says every round renders it.

## Status after GUI-2 (2026-11-30)

Session GUI-2 worked through the layout defects, built the "Copy fix script" screen and worked on the weak categories. "Fixed" means
**fixed, awaiting the release audit**: the builder rendered the full review set (normal-user run, administrator run, simulator sample,
every issued-certificate state, both themes, both sizes) and looked at the frames of the changed pages, but a session that did not write
the code must judge them again. The builder's scores, and how many frames it opened, are in `docs/GUI-DESIGN.md` section 7 (GUI-2).

| # | Status | Commit | Note |
|---|---|---|---|
| D4 | Fixed | `7f06de2` | The Status, Valid until, CRL and Templates columns are as wide as the widest cell on show; "Could not check" is whole in the normal-user run at both sizes. Also the two cuts FIX-3 reported (the healthy pill with its notes at the minimum size, "Not checked" at 1920) |
| D9 | Fixed | `7ee22a9` | 8 template rows at the minimum size (a test counts them): rows of 30 px, a one-line notice, the legend behind a button below 700 px |
| D10 | Fixed | `7ee22a9` | The no-match state starts below the grid header |
| D11 | Fixed | `7ee22a9` | The pane clears when its template leaves the list |
| D12 | Fixed | `7ee22a9`, round 1 | A template name wraps to a second line at the minimum size; in the wide layout the name column is as wide as the longest name, and never wider than the room the CA columns leave |
| D13 | Fixed | `7ee22a9` | A column plan: names whole first, then as many columns as fit; a column chooser; the requester column drops the domain all requesters share and says it in the header |
| D14 | Fixed | `7f06de2` | Host names, distinguished names and OIDs break after dots and commas only (display only; what is copied and read aloud is the plain value) |
| D15 | Fixed | `7f06de2` | One status pill in a CA's pane; the offline root says "Expected to be off", its notes and its CRL state are facts below |
| D17 | Fixed | `7f06de2` | No list scrolls inside the scrolling pane (25 templates, then "Show all N in the Templates view") |
| D18 | Fixed | `7f06de2` | No "(s)" in any text the window can show (a test reads the code and the markup) |
| D19 | Fixed | `dd73842` | One label per tile at every width ("All", "Next 30 days", "On no CA"); the tile on show is marked and says "Selected"; tooltip and name say that 60 days include the 30 |
| D20 | Partly fixed | `7ee22a9` | With several CAs the table is sorted by CA, then request id, and the CA column is shown when it fits or when the user turns it on. At the minimum size the CA column is still hidden by default |
| D21 | Fixed | `7f06de2`, round 1 | An OID wraps after a dot, a serial number is shown in blocks of eight, the fact is called "Signatures" and stays on one line |
| D22 | Fixed | `dd73842` | "Not in this run's data" instead of a bare dash |
| D24 | Fixed | `7ee22a9` | Copy is off with 0 rows on show |
| D25 | Fixed | round 1 | The hierarchy has its Issued column whenever the option was on, also when no CA could be read ("Not read", with the reason in the tooltip and the pane) |
| D26 | Fixed | `dd73842` | The Overview's CA cards say the time left in the hierarchy's words |
| O1 | Fixed | `7ee22a9` | A node cut by the top edge of the map card is not drawn; "Open the whole map" is shown whenever the card scrolled |
| O2 | Fixed | `7ee22a9`, round 1 | Short sentences; nothing said twice; an abbreviation keeps its capitals ("CA-side") |
| O3 | Fixed | `7ee22a9` | The title says the service in words; "Usable: Yes" is not shown (the engine flag only means "not proven unusable") |
| O4 | Open | | History in the snapshot set (runs of other forests in the developer's output folder): a property of the snapshot, not changed |
| O5 | Partly fixed | `dd73842` | The limits of a run are lines of their own in a 920 px measure. The engine's wording (which names the component) is unchanged |
| O6 | Partly fixed | `7ee22a9` | The "Candidates" label says what it is and is whole at 1920. At the minimum size the zoom bar and minimap can still cover nodes |
| O7 | Partly fixed | `dd73842` | The Learn detail keeps a 760 px measure; the card is still mostly empty at 1920 |
| O8 | Open | | Timeline at the minimum size: not changed |
| A5-28 | Partly fixed | `7ee22a9` | Every stage that puts results on screen is timed and has an absolute budget in the suite. Three stages are above the 50 ms rule (Findings about 156 ms, Objects about 163 ms, the map tree about 91 ms): open, in the ROADMAP |
| A5-31 | Fixed | `7ee22a9` | The page map fills the width, opens at the top, and lays itself out again when the window is resized |

New in GUI-2, for the release audit to judge: the "Copy fix script" screen (GUI-DESIGN section 12), the hierarchy's "At a glance" cards,
PKI services in two columns, "Show on the map", the palette's page ranking (GUI-DESIGN section 13).

## Status after FIX-5 (2026-12-01)

No layout or styling work; behaviour only. "Fixed" means fixed, awaiting the release audit (a session that did not write the code).

| # | Status | Commit | Note |
|---|---|---|---|
| D20 | Fixed (behaviour); layout rest for the GUI polish session | `0c45103` | With two or more CAs the CA column is on show by default at every width, also the minimum size (the column chooser can still hide it). The name columns share the room with it, so at the minimum size names are cut more (whole text in the tooltip); how to give them more room is a layout question for the GUI polish session |
| A5-28 | Fixed (the 50 ms rule) | `05f8ef1` | After a deferred show the heavy work of the Findings rows, the discovery tree and the Objects list with the palette index runs in the background worker and is applied in short steps. Best of three on the development computer: Findings 34 ms (its longest step selects the first row and builds its pane), Objects 21 ms, Tree 4 ms (were 156 to 168, 152 to 163, 90 ms). The timed test (tag Perf) holds all six stages under 50 ms. Still open from A5-28: the freeze budget measured from outside the process |
| Engine words | Fixed in the engine's messages | `0d96d23` | Finding messages and run limits no longer name COM classes or internal classes (a static test scans them); the window's own wording was not touched |
