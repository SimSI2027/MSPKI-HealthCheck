# Audit 6: scope (everything changed since the AUDIT-5 commit)

Written in FIX-5 (2026-12-01) so that the release audit can start from one page. The AUDIT-5 commit is `509ae73` (2026-11-29); this
scope covers `509ae73..HEAD` at the end of FIX-5: 122 commits before the FIX-5 wrap-up. "Model" is the co-author line of the commits
(`git log --format='%(trailers:key=Co-Authored-By)'`); a session without such a line is marked "none recorded". Every item below is
"fixed or built, awaiting independent verification" unless the audit has already judged it (JUDGE-1 judged GUI-1 only).

## Sessions and models

| Session | Commits | Dates | Model (co-author line) | Kind |
|---|---|---|---|---|
| DESIGN-1 | `4e52010..bf1879c` (5) | 2026-11-29 | none recorded | documents: FIX-MODE, SCENARIOS, REQUIREMENTS §10 |
| FIX-1 | `6fff2eb..6712d48` (14) | 2026-11-29 | Claude Fable 5.2 | engine accuracy and honesty |
| LAB-BATCH-1A | `6799aae..da118e8` (4) | 2026-11-29 | none recorded | documents of an attended lab batch |
| NIGHT-1 | `cf32fca..e80e9b5` (15) | 2026-11-29 to 30 | Claude Opus 5.5 | matrix, issued certificates, lab scenarios |
| BUILD-2 | `b1c91ac..88888d1` (14) | 2026-11-30 | Claude Opus 5.5 | second hierarchy in the lab, OCSP request, publication labels |
| FIX-2 | `6751742..f825c7a` (13) | 2026-11-30 | Claude Opus 5.5 | CA-side settings, ESC15, CES/CEP 401, AUDIT-5 Lows |
| FIX-3 | `52ca942..5fd9319` (14) | 2026-11-30 | Claude Sonnet 5.5 | window honesty and screen readers, fix-script catalog as data |
| FIX-4 | `9551d9a..a6a4562` (17) | 2026-11-30 | Claude Opus 5.5 | "offerable" defined, every script re-proven in the lab |
| GUI-1 | `2ac59d6..358da3a` (6) | 2026-11-30 | Claude Fable 5.2 | "CAs and templates" page, hierarchy |
| JUDGE-1 | `6f3a6a4` (1) | 2026-11-30 | Claude Opus 5.5 | independent rubric round on GUI-1 (`docs/REVIEW-GUI-1.md`) |
| GUI-2 | `7f06de2..e0ed169` (10) | 2026-11-30 to 12-01 | Claude Fable 5.2 | layout, "Copy fix script" screen and report |
| FIX-5 | `695de88..HEAD` | 2026-12-01 | Claude Opus 5.5 | this session (exit codes, stale OCSP, identities, 50 ms, parity, sample) |

Totals before FIX-5's wrap-up: Opus 5.5 69 commits, Fable 5.2 30, Sonnet 5.5 14, none recorded 9.

## Areas

### 1. Engine: CA reads, service state, exit codes, correlation
- Built by: FIX-1 (Fable 5.2) `6fff2eb`, `73bdd9a`, `1a95f32`, `604e64e`; FIX-5 B1 (Opus 5.5) `695de88`.
- Files: `src/Discovery/CAProperty.ps1`, `CAServiceState.ps1`, `src/Analyzers/Correlation.ps1`, `src/Model/ExitCode.ps1`, `Coverage.ps1`.
- Claims that most need proof: a stopped CA is never called "refused" (`SERVICE_STOPPED` only with the service state read); exit code 5 only
  for a check that could not be completed; D19: admin-only refusals (CA-side settings, CA database) never give 5 or 6, a user-expected
  refusal still gives 6 (precedence 4 > 6 > 5 > 3 > 2 > 0, `tests/Fix5.ExitCode.Tests.ps1`); a normal user's lab run is now 3.
- Open: `CA_NO_ANSWER` cannot tell refused from unreachable for the service query (one error for both).

### 2. Engine: revocation and publication (CRL, OCSP, labels, retrieval order)
- Built by: BUILD-2 (Opus) OCSP request (D15) and publication labels; FIX-2 C3; FIX-4 D2 `a06c0b5`, `13522fb`; FIX-5 B2 `4388cee`,
  B3 `3dd2e2d` (F4-03 narrowed in `0d96d23`), B4 merge of identical DNS failures `4388cee` (all Opus).
- Files: `src/Analyzers/EndpointHealth.ps1`, `CrlPublication.ps1`, `HierarchyHealth.ps1`, `StaleReferences.ps1`, `src/Model/Ocsp.ps1`, `Crl.ps1`.
- Claims: the OCSP request is anonymous, GET form, capped, only to addresses from CA configuration or verified certificates; F4-05: the
  revoked-serial question uses only CRLs whose signature verifies with the very CA certificate the request is built from, and "good" from
  the response cache is a Fail with the cache first (proven live, both accounts, `docs/SCENARIOS.md` §3.5); F4-01 to F4-04 as recorded;
  one unresolvable host is one Fail with every address in its evidence.
- Open: the response signature is never verified (stated in each finding's notes); the clock-skew allowance is assumed to be 10 minutes.

### 3. Engine: CA-side settings and template security
- Built by: FIX-2 B1-B4 (Opus) `c05d007`, `606fecf`; FIX-5 B6 wording (Opus).
- Files: `src/Discovery/CAConfiguration.ps1`, `src/Analyzers/CAConfiguration.ps1`, `TemplateSecurity.ps1`, `Ndes.ps1`.
- Claims: the CA-side read is read-only (WMI StdRegProv over WinRM) and only on hosts proven by Enrollment Services (D11); ESC6, ESC7,
  ESC11, ESC15, ESC16 conditions as in REQUIREMENTS; "needs rights" is never a pass.

### 4. Model and data: matrix, issued certificates, hierarchy, finding identity, parity data
- Built by: NIGHT-1 C1/C2 (Opus); GUI-1 hierarchy (Fable); FIX-5 B4 identities `4388cee`, C1 parity data `4d931c3` (Opus).
- Files: `src/Model/TemplateMatrix.ps1`, `Hierarchy.ps1`, `FindingKey.ps1`, `EntityGraph.ps1`, `EndpointTable.ps1`, `LocalCertificateList.ps1`,
  `src/Discovery/IssuedCertificates.ps1`, `src/Reporters/OutputFolder.ps1`.
- Claims: key rules 2 (`FindingKeyVersion`): results of earlier builds open and pair in History (stored older fixture); the matrix names
  the built-in administrator groups and never an account; the issued inventory is read-only, paged, capped, with an honest status per CA;
  CA certificate files are public DER `.cer` only and only inside the run folder.

### 5. Knowledge base and the "Copy fix script" catalog
- Built by: FIX-3 Part D (Sonnet) `3c8a71e`; FIX-4 (Opus) offerable definition (FS-06) and every script re-proven; FIX-5 B2 RP-25 offered,
  `src/Knowledge/Rights.psd1` (Opus).
- Files: `src/Knowledge/FixScripts.*.psd1`, `FixCoverage.psd1`, `Diagnosis*.psd1`, `Rights.psd1`, `src/Model/FixScripts.ps1`, `FixScriptView.ps1`.
- Claims: nothing in the product runs a script text (`tests/Fix3.FixScripts.Tests.ps1`); only offerable entries attach (all 26 after FIX-5; RP-25 was the last one not offered);
  each offerable entry is backed by a recorded lab finding and five lab dates equal to the playbook's; coverage table 144 topics, 32 offerable.
- Open: RP-25's undo is "the inject again, then the script again" (a cache cannot be put back); RP-27 disproven, kept as a candidate.

### 6. Reports (report.html, CSV)
- Built by: FIX-1 coverage; FIX-4 D1 hierarchy `dd38482` (Opus); GUI-2 fix scripts in the report (Fable); FIX-5 C1 sections "Addresses
  the run found", "This computer's certificates", "Which right unlocks which check", `endpoints.csv`, `local-certificates.csv` (Opus).
- Claims: every section says when its data is missing (older results); no account name or SID in the matrix columns.

### 7. Window (GUI)
- Built by: GUI-1 (Fable) `2ac59d6..358da3a`; FIX-3 Parts A-C (Sonnet); GUI-2 (Fable) `7f06de2..e0ed169`; FIX-5 B5 `05f8ef1` (the 50 ms
  rule: background worker and short steps), B7 `0c45103` (CA column by default) (Opus).
- Files: `src/Gui/*.ps1`, `MainWindow.xaml`, `Theme.xaml`.
- Claims: no cut text whose whole text is not its tooltip and name (walk test); plain-language accessible names on every page; every
  stage of putting results on screen under 50 ms of the window's thread (best of three: Findings 34 ms, Objects 21 ms, Tree 4 ms);
  History pairs findings across key rules 1 and 2; the CA column with several CAs.
- Open (for the GUI polish session): names get less room in the issued table at the minimum size; the first-row pane step is ~34 ms warm
  (one sample 63 ms); D20 rest, O4, O6 to O8, the Findings message cut at every size; the five parity screens (GUI-DESIGN §14).

### 8. Developer tools and the simulated world
- Built by: FIX-3 C1 review-set renderer (Sonnet); FIX-5 D1 `42468d8` (Opus).
- Files: `tools/dev/demo-site/*`, `tools/dev/Render-MspkiReviewSet.ps1`.
- Claims: the two-hierarchy sample is an engine run of the simulated world (no hand-made findings); keys of the generated PKI exist in
  memory only; the public demo site is unchanged (scenario and PKI files outside `site/world`).

### 9. Documents and decisions
- DESIGN-1, LAB-BATCH-1A (none recorded), JUDGE-1, and every session's docs: REQUIREMENTS (D19, D20 texts), DATA-MODEL (key rules 2, parity
  data), SCENARIOS (§2.3 statuses, §3.5, §10 plan stub), PARITY (status per feature), FIX-MODE §11, REMEDIATION-PLAYBOOK, CLAUDE.md D19-D21.

## What could not be checked so far
- Real Windows high contrast, a screen reader on the new screens, focus visibility by a person, DPI above 100 percent.
- A normal user on a computer with the AD CS management tools installed (the CA database reader): the "permission denied" path of the
  issued inventory and the NDES database read was seen only through fakes.
- The lab's normal-user runs come from a scheduled task in the standard account's own session (`IsAdmin` false); no run from a clean,
  non-domain client; no OCSP check from a non-Windows client.
- The window was not opened by a person in FIX-5; the 50 ms numbers are from the suite's timed test on the development computer.
- FIX-1 items exercised by tests only (no stopped CA, DCOM refusal, overdue CRL or missing reverse zone in the repaired lab since).
