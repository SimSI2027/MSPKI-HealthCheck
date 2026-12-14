# CHECK-4: real-key focus ring, and independent check of main's after-release work and both feature branches (2026-12-14)

This check judges three bodies of work: what `main` gained after test release 2 (`8d3552f..87ea892`), `feature/quantum-readiness-2` (`5968857`)
and `feature/migration-planner` (`a91794b`). First it presses real keys in a Windows contrast theme, which no test can do. Nothing was fixed:
no product code, test, catalog text, entry state, window file, version or tag was changed, and nothing in the lab was touched. The builders'
claims were treated as claims to test, and their private folders were not opened. Names are generic (`docs/NAMING.md`); "the standard
account" is the dev VM's standard account.

## Verdicts

| Body of work | Verdict | Merged |
|---|---|---|
| `main`'s after-release work (`8d3552f..87ea892`) | **Sound.** One finding, for later | - |
| `feature/quantum-readiness-2` (`5968857`) | **Ready after fixes:** three small findings before a merge | No |
| `feature/migration-planner` (`a91794b`) | **Not ready:** two merge blockers and seven small findings before a merge | No |

Focus ring with real keys: `main` passes (7.96:1), the published release does not (1.78:1; known, in its release notes). Findings: section 9. Decisions for
the owner: section 6.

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

## 4. `feature/quantum-readiness-2` (`5968857`)

**Verdict: Ready after fixes. Not merged.** The design is followed, the lab proof is exact, and nothing is broken that worked before. Three
findings stand before a merge, all small: C4-02, C4-03 and C4-04. C4-02 and C4-03 are the same kind of fault: the product says it knows something
it did not read.

| Asked | Judgement |
|---|---|
| Issued certificates per algorithm, Stage 4 | The counts are right, keys are named by level and never by a guessed size, and the split between pilot and other requesters is right. A cut-short read is the gap: C4-02 |
| Weak-today check: DSA | Right. A DSS provider counts only with a minimum key size of 1024 bits or less, which matches what those providers can make |
| Weak-today check: the hash a CA signs with | Right, and strict: only objects whose signature verifies with the CA's current certificate count, the newest decides, watched addresses never count |
| Weak-today check: template key size | Right for RSA, DSA, curves and post-quantum levels |
| Weak-today check: CA certificates | RSA and SHA-1 right, proven here on real certificates made in memory. Small curves are missed: C4-03 |
| "Not met" only with evidence | Right in every case but the cut-short read (C4-02). That Stage 4 now says "could not check" in a normal run is **right**: without the issued certificates nobody can know that none is in use. On `main` the same lab run still says "not met" |
| Rights principle | Kept. "Could not check" names the Read permission on that CA when the CA refused, and only then |
| Score and exit code | Quantum Readiness changes neither. The weak-today check is a health check of its own and counts |
| `main`'s test adapted to the stricter rule (`tests/Fix3b.QuantumCriteria.Tests.ps1`) | **The adaptation is right; the test is not weaker.** It now says the issued certificates were read, so "could not check" can only come from the silent address it is about. Without that line it would pass for the wrong reason |
| Sources S59, S60, S61 | All three pages were opened. The CA/Browser Forum text has the key sizes of section 6.1.5 and the SHA-1 end date of 2026-09-15; SP 800-131A Rev. 2 and FIPS 186-5 say what is claimed about SHA-1, short keys and DSA |

**C4-02, shown with the branch's own reader and a made-up CA of 12 certificates.** With the row cap at 5, the one post-quantum certificate (the last)
was never read. The result was Stage 4 "not met" with "0 valid post-quantum certificate(s) issued to other requesters", and the coverage line said
"Read". With the cap at 50 the same CA gave "met". The reader returns the lowest request numbers first, so a large CA loses its newest
certificates, which are the ones that matter here. A cancelled read behaves the same. `src/Analyzers/QuantumReadiness.ps1` counts any CA with a
summary as read; the rest of the product (decommission readiness, the window's counts) already tells "capped" apart.

**C4-03, shown with real certificates.** A CA certificate on P-192 or brainpoolP224r1 gives "Pass: No weak-today cryptography (..., elliptic
curves under 256 bits, ...) in 1 CA certificate(s) checked". The product names only P-256, P-384 and P-521, so the size of any other curve is
empty, the check finds nothing to compare and still counts the certificate as checked. The branch's test passes because its certificate
is a hand-made object with a size of 192 that the product's reader never produces. (`main` shows the same certificate as quantum-vulnerable
instead of weak today on the Quantum page; the same table is the cause.)

**Tests without the real data shape.** `tests/Pqc2.QuantumReadiness.Tests.ps1`: the helper `FakeCa` (four tests: small curve, no double report,
expired, Pass), `Tpl` (hand-made templates without their key purpose), `Row` (issued rows) and `Estate` (its CA entries still carry the live
certificate, which the real export removes). `tests/Night5.WeakToday.Tests.ps1`: CA certificates go through the product's own export, as they
should; its templates (`Tpl`) and CA properties are hand-made. `tests/Fix3b.QuantumCriteria.Tests.ps1`: the issued counts are a hand-made object of
four numbers, with no room for "capped". The field names of all of them were compared with a real run and exist there. Only `FakeCa` and the
four numbers hide a fault.

**Lab proof** (read-only, one run per account on the branch HEAD, against `main`'s final runs):

| Account | `main` | Branch | Difference |
|---|---|---|---|
| Standard account | exit 3, 274 findings, score 89 | exit 3, 276 findings, score 88 | The two lines below, nothing else |
| Administrator | exit 3, 281 findings, score 86 | exit 3, 283 findings, score 85 | The same two lines, nothing else |

- New Warning: the published OCSP signing template asks for SHA-1 request signatures. True: the template's hash setting in AD is SHA1. It costs one
  point.
- New Pass: none of the seven CAs signs with SHA-1 or MD5, each with the CRL it was read from.
- Not proven in the lab, because the lab has neither: a CA that really signs with SHA-1, and a full run with issued certificates (the dev VM
  has no CA database reader by owner decision).

## 5. `feature/migration-planner` (`a91794b`)

**Verdict: Not ready. Not merged.** The engine is careful: evidence states, rights, verdicts and the read-only promise hold. Two findings block a
merge: the runbook tells the reader to do what Microsoft says never to do (C4-05), and the offline-root import refuses every genuine file
(C4-08). Seven smaller ones stand before a merge (C4-06, C4-07, C4-09 to C4-13). None of them needs a new design.

| Asked | Judgement |
|---|---|
| "Blocked" only for MR-06 and MR-16; MR-01 a prerequisite | Right, in the data and in the rules. In ten plans built from this session's lab runs nothing is "Blocked", and MR-01 is a prerequisite with a dated remedy |
| Complexity drivers | Right: each one is named and weighted, and one that could not be judged is listed as not known instead of counted as zero |
| Seven-phase runbook, the right per step | Every step of every plan built here names its right, a least-privilege alternative and a source. The content has faults: C4-05, C4-06, C4-07, C4-12 |
| Never changes score or exit code | Right. The plan is not a finding; the lab proof below shows it |
| No script it shows is ever run | Right. The runbook is read as data, and no code path runs, loads or calls a command text |
| Before and after comparison | Right on a good file. A bad "before" file destroys the plan: C4-10 |
| Exports | JSON, Markdown and HTML agree on verdict, rules and steps; every value in the HTML is escaped. The HTML says less than the Markdown: C4-14 |
| Import: no types created, no code run | Right. The file is read as plain data; a file with type hints is refused and nothing is created. Files nested 1,000 and 200,000 deep are refused in milliseconds |
| Import: foreign, edited, truncated, oversized files | Foreign and broken files are refused, but so is every genuine one (C4-08). The reason is not always plain, and there is no size limit (C4-09) |
| Import: stale after 30 days, read-only, labelled | Label and read-only right: nothing from the file reaches a finding, a script or a command. 31 days is stale. A date in the future counts as fresh: C4-11 |
| D84: the settings of a standalone root | Right by reading: registry opened for reading only, only for a standalone root, only as local Administrator, otherwise "Could not check" with that right and that host. Proven with a made-up registry only, because the roots stay off |
| Narrowed plain-words rule | **It still catches internal labels everywhere else.** 25 labels were planted in five file names: a runbook step number passes only in the planner's own files and only when the runbook defines it. Two gaps, both older than this branch: "design section 11" and a paper's name without its file ending |

### 5a. The two that block a merge

**C4-05, removing the old CA role after the move.** Step D-02 runs `Uninstall-AdcsCertificationAuthority` on the source after validation. The
Microsoft page that the runbook itself cites says the opposite: "Don't remove the CA role service from the source server after completing the
migration to the destination server", because that removes configuration data the new CA needs. Either the role is removed **before** the
installation on the target, or the source stays off for good and is wiped. Step X-05 and section 18 of the design repeat the plan, and
`tests/Day3.RunbookRights.Tests.ps1` holds it in place. D-02 and D-20 also start the old server again after X-16 or X-17 gave its name or
address to the new one, without a word about keeping it off the network.

**C4-08, a genuine file is refused.** The import accepts a file when its list of the computer's certificates shows the root's own certificate.
On a root there is no directory, and then that list holds only certificates with a template extension (`src/Analyzers/LocalEvidence.ps1:415`). The
certificates of both offline roots of the lab have none. With the branch's own functions and those real public certificates the list came
out empty, and the import answered "it was not made on that root and was not used". As a control, the legacy root's certificate, which has the
extension, did get its line. The branch's tests pass because their list is typed by hand. It fails on the safe side, but it never works.

### 5b. The others before a merge

- **C4-06.** No step writes down the CA's template list and sets it again on the new server. Microsoft asks for both on an enterprise CA, because
  the list is in no backup. P-03 shows the list only when a template is published by this CA alone, and then only to agree the pause.
- **C4-07.** Rollback R-02 starts the old CA again but says nothing about the CA's enrolment entry in the directory, which the installation on
  the target has pointed at the new server. Clients would keep asking a server that is switched off. (From Microsoft's text; not tried live.)
- **C4-09.** For a damaged file the "reason" holds the file itself. A real results file cut in half gave a reason of 1.9 million
  characters, which went into both the Markdown and the HTML plan. Other reasons show raw .NET wording. A file of 620 MB was read whole before it was
  refused: 61 seconds and 3.5 GB of memory.
- **C4-10.** A "before" file that is missing or empty throws away the finished plan: no plan file is written, only an error. A JSON file that is
  no results file is compared without a word.
- **C4-11.** A root whose clock was wrong: a file dated ten years ahead is accepted as "-3653 days old" and not stale.
- **C4-12.** Texts name steps that are not in the plan. S-04 and C-01 send the reader of an enterprise CA's plan to X-07, which only an offline
  root's plan has (it should be X-06). An offline root's plan names D-02 and P-02; a web, CES or NDES server's plan names R-02, R-03 or X-16.
- **C4-13.** Three runbook texts say "design section 10" or "design section 11", a paper no user has. The branch's PROGRESS still holds the
  placeholder "Full suite on the merge: S".

### 5c. Tests without the real data shape

`tests/Mig3.OfflineRootEvidence.Tests.ps1` (`RootFile`: the certificate list is typed by hand; it hides C4-08). `tests/MigrationFixture.ps1`, used by
all `Night2.Migration`, `Day3.*` and `Night3.*` planner tests: a whole hand-made run. `tests/Night5.LocalRoot.Tests.ps1`: a made-up registry. The field
names and types were compared with a real run and match; only `RootFile` hides a fault.

### 5d. Lab proof and area tests

Read-only, one run per account on the branch HEAD, default settings, both offline roots off:

| Account | `main` | Branch | Difference |
|---|---|---|---|
| Standard account | exit 3, 274 findings | exit 3, 274 findings | None: same count in every status, confidence and category |
| Administrator | exit 3, 281 findings | exit 3, 281 findings | None |

- From these two runs a plan was built for each of the ten servers and roots the planner offers. Administrator: seven "Ready" or "Ready with
  prerequisites", three "Not enough evidence" (both offline roots and the second forest's CA, whose host refuses this account). Standard account:
  every CA is "Not enough evidence", never a pass.
- Not repeated here, because it takes a run with `-MigrationPlan` beyond the one run per account: the extra reads for other roles. They were judged by
  reading.
- Area tests of the branch (19 files), from an exported copy: 1144 run, 1140 passed, 2 skipped, 2 failed, 2 min 3 s, leftover check clean. The two
  failures were this check's own doing: `tests/Hygiene.Tests.ps1` skips every folder named `out`, where the copy lay. From a copy elsewhere the
  same file gave 672 passed, 0 failed, 2 skipped (they need the git history).

## 6. Decision sheet

Eight open items for the owner. Each says what it is, what a tester or user would notice, the choices, a recommendation, and whether the lab must be
changed for it.

**F3B-3. One certificate can jump the Quantum Readiness stage to 4.** The page has four stages: Know, Prepare, Pilot, Transition. Each is judged
on its own, and the highest one that is met wins. One post-quantum certificate on a watched address is enough for "Stage 4 of 4", even when no CA
can issue such certificates yet. A tester would see Prepare and Pilot marked "Reached" although nothing shows that they are. Choices: (a) leave it;
(b) a stage counts only when the ones before it are met. *Recommendation:* (b), and keep the fact as a sentence of its own ("1 post-quantum
certificate is already in use"). When an earlier stage could not be checked, stay at the highest proven stage and say so. **Lab: no.**

**F3B-4. The stage names are not explained on the page.** "Know" and "Transition" stand there alone; what they mean can only be
guessed from the criteria and the "Next" line. Choices: (a) leave it; (b) one short line under each name; (c) a tooltip only. *Recommendation:* (b),
for example "Know: every CA key and signature has a name we recognise". A tooltip alone does not reach keyboard users. **Lab: no.**

**F3B-5. Quantum Readiness has no Ctrl+number key.** The first nine pages have Ctrl+1 to Ctrl+9, Ctrl+0 fits the map and Learn is F1. A user
notices only that the tenth page has no key in its tooltip; the command palette and the arrow keys reach it. Choices: (a) leave it; (b) renumber
the pages; (c) give it a letter. *Recommendation:* (a) now, and decide once for all pages when the Migration Planner page is built, because
that is one more page without a digit. Renumbering would break what testers have learned. **Lab: no.**

**F3B-8. RP-16 does not check that the Web Enrollment folder exists.** The script makes `/CertSrv` safe against relayed sign-ins. Run on the wrong server it
would write settings for a folder that is not there; today a warning at the top says where to run it. It also ends with an error block where the
other scripts say one plain sentence. Choices: (a) keep the warning; (b) add the real check and the plain endings, then prove it live. *Recommendation:*
(b), in one attended lab session together with F3B-9. **Lab: yes:** `root-ca01`, IIS, the `/CertSrv` application only (its HTTPS and Extended
Protection settings, copied first and equal by hash afterwards).

**F3B-9. RP-34 ends with error blocks.** The same repair for the enrolment web services. The fix works; a user who stops it halfway sees a red block
instead of "not fixed, nothing changed". Choices: (a) leave it; (b) convert the endings and prove it live. *Recommendation:* (b), with F3B-8.
**Lab: yes:** `cepces01`, IIS, the CEP and CES applications only (the same settings, copied first).

**F3B-10. RP-41, taking a retired CA's certificate out of NTAuth, is not offered.** NTAuth is the list of CAs whose certificates may be used to sign in. A
tester with a retired CA gets guided steps instead of a script, and RP-37 (remove that CA's main entry) then refuses as well, because the certificate is
still in NTAuth. So the clean-up of a retired CA rarely finishes. Choices: (a) keep both as guided steps; (b) an independent reading of RP-41, then one live
cycle, then offer it. *Recommendation:* (b). It is the most dangerous of the removal scripts (the wrong certificate ends sign-in for everything that CA
issued), so the typed confirmation stays and it never becomes a one-click fix. **Lab: yes:** no server; the forest's directory (Configuration partition),
one test certificate of an invented CA in the `NTAuthCertificates` object, taken out again.

**F3C-1. Live proof that RP-37 refuses while the certificate is in NTAuth.** The refusal is in the script and in the tests, but was never seen live for
NTAuth. A user would notice nothing. Choices: (a) trust the tests; (b) see it once. *Recommendation:* (b), in the same cycle as F3B-10: plant an invented
CA, watch RP-37 refuse, run RP-41, watch RP-37 finish, undo everything. **Lab: yes:** the same directory object, plus one test entry in the `Enrollment
Services` container.

**R2D-1. Timeline rows ask for icon sizes that were never used.** The code asks for 16, 14, 12 and 11; the window has always drawn 12. Nobody notices. Choices:
(a) use the sizes, which changes how the Timeline looks; (b) remove the unused value. *Recommendation:* (b). The page is tested and liked as it is.
**Lab: no.**

## 7. Plan for C3C-09: "playbook" and internal paper names in the fix scripts

The owner has ruled that this wording changes under the text-only rule. Every entry was tried: the new wording was put into a copy in memory and
compared with the proven text at its commit, with the project's own comparison (`tests/ScriptTokens.ps1`).

**The 28 entries whose proof record gets a new text hash:** RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, 22, 24, 26, 28, 34, 35, 36, 37, 38, 39,
40 and 42 (27 Offerable, and RP-37, Under revision).

**Result: the text-only test covers the comment lines of all 28. It does not cover one message in RP-20.** When the CA publishes to no folder, RP-20 ends
with "... add the location (see the playbook). Nothing was changed." That text is handed to the script's own `Exit-Result` function, and the rule
knows only Write-Host, Write-Warning and Write-Output. The test refuses the change, as it is built to do. Three ways:

1. *Recommended:* the owner widens the rule by one case: the literal text of `Exit-Result`, while its number stays code, and only where that
   function does nothing but write its text (and the undo line) and exit. That holds in all 41 scripts that have it (checked). It needs a red test first.
2. Change that message at RP-20's next live cycle (one CRL published on the online CA of its earlier proof; lab: yes).
3. Change only the comment lines now and leave the message.

**Steps:**

1. Comment lines: "(playbook RP-nn)" becomes "(fix script RP-nn)" in all 44 entries. The comment "(docs/FIX-MODE.md 12.6)" goes from RP-37 to RP-41.
2. The same texts in `docs/REMEDIATION-PLAYBOOK.md`: a test compares the two word for word (`tests/Fix3.FixScripts.Tests.ps1`).
3. A new `TextHash` in the 28 records. `Commit`, `ProvenHash` and every state stay as they are.
4. The other 16 entries (RP-02, 05, 06, 14, 15, 23, 25, 29, 30, 31, 32, 33, 41, 43, 44, 45) have no proven text to protect; the wording changes freely.
5. The plain-words test allows 51 known places today. Lower that to 0 (or to 1 with way 2 or 3).
6. The history notes of 13 entries also name the Fix mode document. The window and the reports never show them; they can stay.

## 8. Merges and branches

- **Neither branch was merged.** Both have findings that must be fixed first, so no merge, no suite after a merge and no final runs after a merge took
  place. `main`'s product files are the same as at `87ea892`; its final runs (274 and 281 findings) stay the reference.
- `feature/catalog-hardening` was deleted, locally and on origin, after checking twice that no commit of it is outside `main` (its tip was `9f1f490`).
- Proposed order: fix C4-02 to C4-04, check them, merge the quantum branch; then fix C4-05 to C4-13, check them, merge the migration branch. C4-03
  can be repaired on `main` in the same step, because the curve table is the cause in both places.

## 9. Findings

| # | Class | Kind, size | Where | What |
|---|---|---|---|---|
| C4-01 | Later | window, small | `main` | Some lists do not show where the keyboard is. History shows nothing at all; Hierarchy, Objects, Learn, Run log and This computer show only which row is selected |
| C4-02 | Fix before merge | engine, small | quantum | A cut-short or cancelled read of issued certificates gives stage 4 "not met" and coverage "Read" |
| C4-03 | Fix before merge | engine, small | quantum (and the table on `main`) | A CA certificate on a curve under 256 bits passes the weak-today check |
| C4-04 | Fix before merge | mechanical, small | quantum | Texts behind the code. The run option in the window, REQUIREMENTS IC-01, the user guide and the entry script's help do not say that the key algorithm and length of issued certificates are now read too. The weak-today check is in no user document and not in the changelog. PROGRESS holds the placeholder "Full suite on the merge: S" |
| C4-05 | **Merge blocker** | script text, small | migration | The runbook removes the CA role from the old server after the move; Microsoft says never to |
| C4-06 | Fix before merge | script text, small | migration | No step records the CA's template list and sets it again |
| C4-07 | Fix before merge | script text, small | migration | The rollback leaves the directory pointing at the new server |
| C4-08 | **Merge blocker** | engine, small to medium | migration | The offline-root import refuses every genuine file |
| C4-09 | Fix before merge | engine, small | migration | A refused file's whole text becomes the "reason" in the plan; raw .NET wording; no size limit |
| C4-10 | Fix before merge | engine, small | migration | A bad "before" file throws away the finished plan |
| C4-11 | Fix before merge | engine, small | migration | Evidence dated in the future counts as fresh |
| C4-12 | Fix before merge | script text, small | migration | Steps are named that the plan does not have |
| C4-13 | Fix before merge | mechanical, small | migration | "design section 10/11" in texts for users; the same placeholder in PROGRESS |
| C4-14 | Later | engine, small | migration | The HTML plan leaves out each step's least-privilege right, the facts table and the step sequence, although its help says it holds the same content. The Markdown plan passes marks such as `<` from a file's computer name through, and a CA name with a quote or a dollar sign goes into a command as it is |
| C4-15 | Later | mechanical, small | both branches | Tests with hand-made objects (sections 4 and 5c). C4-03 and C4-08 were hidden that way: build the object with the product's own export. The plain-words scan does not know "design section nn" |
| C4-16 | Later | mechanical, small | migration | No user document names the planner. It can be started from the command line only; write the guide together with its page |

The rule numbers in the plan ("MR-01") are fine in this check's view: they name a row of the plan's own table, as "PQ-03" does on the Quantum page.
The owner may prefer otherwise.

## 10. Numbers

| What | Result |
|---|---|
| Frames and screen pictures opened | 17 of 60 allowed |
| Area runs, `main` | 31 files: 619 run, 618 passed, 1 timing failure, which passed alone (section 3d) |
| Area runs, migration branch | 19 files: 1144 run, 1140 passed, 2 skipped, 2 caused by where the copy lay and passed elsewhere (section 5d) |
| Lab runs, read-only, `-NoOpen` | 4: each branch once per account; plus the release once in its window as the standard account |
| Full suites | None: they belong to a merge |
| Contrast theme of the standard account | Off; confirmed again at the end (100 %, 3840 x 1080) |

Not proven here: the import with a file really made on an offline root, the settings read on a real standalone root, and any runbook step (nothing in the
lab may be changed for this check).
