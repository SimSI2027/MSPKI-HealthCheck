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
| FIX-5 | `695de88..` (to the FIX-5 wrap-up) | 2026-12-01 | Claude Opus 5.5 | this session (exit codes, stale OCSP, identities, 50 ms, parity, sample) |
| BUILD-3 | `bca8dfe..HEAD` (34 with "BUILD-3" in the subject, plus PROGRESS and wrap-up commits) | 2026-12-01 to 12-02 | Claude Opus 5.5 | enrolment web services built and broken in the lab; CES/CEP checks; fix scripts RP-28 to RP-41; decommission readiness; leftovers of a retired CA; tester docs |
| BUILD-4 | `c7b4b45..HEAD` (22 with "BUILD-4" in the subject, plus PROGRESS and wrap-up commits) | 2026-12-01 to 12-02 | Claude Opus 5.5 | a sub CA in the second tree, NDES moved, seven scenarios; Cert Publishers, NDES-to-CA, CES Read on the CA; RP-42 to RP-45 |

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

### 10. BUILD-3 (2026-12-01 to 2026-12-02, Opus 5.5): enrolment web services, decommission readiness, leftovers
- Engine: `8ca9061` (C3-06, a missing CA database reader is not "incomplete"), `d3bade5` and `bdb027d` (C3-02, C3-09: an alias is a second
  name of its host), `99809cd`, `8387bcf` (C3-01/03/04: CES auth type and CA, "sign-in required" as the expected answer, CEP found on CES
  hosts incl. the key-based-renewal path), `aca3c6c` and `5797d46` (C3-05, C3-12: the CES service account from AD, GC search for the SPN
  owner), `b4a0586` (C3-13: plain-HTTP variant asked once, after HTTPS answered), `36c2703` (C3-14), `3399055` (C3-15 regression, C3-16),
  `b9d32bb` (C3-17: renew-on-behalf-of flag), `4ca70e0` (C3-19), `a7d3eaa` and `6b18e61` (C3-08, C3-11: cause ranking), `cbd0028`
  (C3-20 to C3-22: leftovers of a CA whose host is gone; the CA-settings note for a missing host).
- New feature: `b6b55c2` decommission readiness (`src/Model/DecommissionReadiness.ps1`, `src/Knowledge/Decommission.psd1`, report
  section, `decommission-readiness.csv`, `-DecommissionCA`; the issued-certificate summary gains `Valid`/`ValidByTemplate`).
- Catalog: `b68f875` RP-28 to RP-36 (`src/Knowledge/FixScripts.Enrollment.psd1`), `cbd0028` RP-37 to RP-41 (in
  `FixScripts.Directory.psd1`): each proven by inject, detect, fix, verify, undo (SCENARIOS §3.7, §3.9). Coverage 157 topics, 43 offerable.
- Claims to prove: only anonymous requests reach CES/CEP (no credentials, D12/D16); the plain-HTTP probe is sent only after HTTPS answered
  at HTTP level; the global-catalog search reads only `servicePrincipalName` owners; decommission readiness makes no new probe and never
  says "Nothing found" without the issued-certificate inventory; the leftover findings are review only (Inferred) and appear only when the
  CA host failed at DNS/TCP/timeout, never on a permission failure; RP-37 to RP-41 refuse a CA whose host answers.
- Documents: README, `docs/USER-GUIDE.md` (new), `docs/CHANGELOG.md` (new), TEST-ROUND-1, TESTING steps 16 and 17, LAB-BUILD §9,
  SCENARIOS §2.3 (C3-01 to C3-22), §3.6 to §3.9, §10 (staged plan), REMEDIATION-PLAYBOOK "BUILD-3", FIX-MODE §11, GUI-DESIGN §15.

### 11. BUILD-4 (2026-12-01 to 2026-12-02, Opus 5.5): the bigger forest (a sub CA in the second tree), NDES moved, E3 scenarios
- Lab only (no product code): Parts A to D built a third sub CA `Example-Sub-CA3` on `sub-ca03.branch.example.test` under the offline root
  and moved NDES to it (LAB-BUILD sections 10 to 12, SCENARIOS section 10 stage 1). E1/E2 ran the product against the bigger forest from
  both domains (SCENARIOS section 3.10, 3.11); E3 ran seven scenarios on the new CA (section 3.12).
- Engine: `4cc0030` (B4-14: a CA whose host resolves but does not answer is never judged a leftover; B4-05: directory times read as UTC;
  B4-09: a refused CIM read is a permission refusal, and the local service list is an administrator-only source), `c5ee35e` (B4-08: an
  account of another domain of the forest is read from a known DC of that domain, never by chasing the referral), `d52b29f` (B4-12: new
  check, every Enterprise CA in the Cert Publishers group of each domain of the forest, graded by the templates that store certificates in
  AD), `bc1dbc3` (C3-10: a CES whose server ends every handshake before a certificate is a Fail; C3-07: key-based renewal in the template
  matrix and the renew-on-behalf-of flag in the CA-side settings evidence), `0e021eb` (C3-18: the account of a renewal-only CES needs Read
  on its CA, from the CA security and the account's token groups; the account reader no longer loses objectSid), `81506c2` (B4-01/B4-13:
  each answering NDES is tied to the CA that issued its RA certificates: named in its finding, a Warning when that CA does not answer,
  and a service in that CA's decommission readiness).
- Knowledge and catalog: `9345efd` RP-42 to RP-45 (`FixScripts.CA/Dns/Directory.psd1`); RP-43 (local firewall block on a CA host) and
  RP-44 (a computer-only DNS view: NRPT rule) offered; RP-42 (Cert Publishers) offered after the new check proved it live (`d52b29f`);
  RP-45 (member time source) not offered (B4-17). New topics `CA_NOT_CERT_PUBLISHER`, `CES_ACCOUNT_NO_CA_READ`, `NDES_CA_NO_ANSWER`;
  coverage repaired in `defeb0f` (160 topics, 45 offerable).
- Tests: `634cfae` (E5) the matrix timing tests take one warm-up, a full garbage collection before each sample and the median of 7 (the
  50 ms and 25 ms budgets are unchanged). Developer simulator: a named domain controller the world does not model answers as down. Full suite at the end of Part E: 2905/2905.
- Claims that most need independent proof: (1) the Cert Publishers check reads only `objectSid` and `member` (group found by RID 517, the
  CA computer by a global catalog search for its dNSHostName) and says "nothing is lost yet" when no published template stores
  certificates in AD; (2) a CA that answers DNS but not RPC is never a leftover, so RP-37 to RP-41 are never offered for it (their own
  safety check still tests TCP 135 only); (3) B4-08 never contacts a host named only by a referral; (4) the CA Read check of a
  renewal-only CES uses data read with the CA-side settings and reads `tokenGroups` with a base search only; without administrator rights
  it is a note, never a finding (D19); (5) the NDES-to-CA tie uses only the key identifiers of the GetCACert answer and the CA's own
  discovery finding: no new request; (6) RP-42 to RP-44 change only what their four numbered steps say, and refuse where they say.
- Documents: LAB-BUILD sections 10 to 12, NAMING (second-tree roles), SCENARIOS 2.3 (B4-01 to B4-17), 3.10 to 3.12, 10,
  REMEDIATION-PLAYBOOK "BUILD-4", FIX-MODE section 11, USER-GUIDE, CHANGELOG.

## What could not be checked so far
- Real Windows high contrast, a screen reader on the new screens, focus visibility by a person, DPI above 100 percent.
- A normal user on a computer with the AD CS management tools installed (the CA database reader): the "permission denied" path of the
  issued inventory and the NDES database read was seen only through fakes.
- The lab's normal-user runs come from a scheduled task in the standard account's own session (`IsAdmin` false); no run from a clean,
  non-domain client; no OCSP check from a non-Windows client.
- The window was not opened by a person in FIX-5; the 50 ms numbers are from the suite's timed test on the development computer.
- FIX-1 items exercised by tests only (no stopped CA, DCOM refusal, overdue CRL or missing reverse zone in the repaired lab since).
- BUILD-3: no Windows 11 client answered remote management, so client-side scenarios (Part G) were not run; the cross-forest enrolment was proven only with explicit credentials from this forest (the second forest's side is written as owner steps); a duplicate SPN could not be injected (the directory refuses it), so RP-29 `-RemoveFrom` is unproven; C3-07, C3-10 and C3-18 are open.
- BUILD-4: B4-08 and B4-09 (the run from a computer of the second domain) are unit-tested only: no client of that domain is reachable, and the E2 run was made on the CA server; the C3-18 Read check was proven live only in its passing form (the fault was not injected); C3-10 (a CES without a certificate) was not re-injected; no SCEP device has ever enrolled through NDES; the second forest's side cannot be tested (the router lets only the forest root DC reach it).
