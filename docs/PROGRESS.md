# Progress log

Oldest entry first: the newest is at the end. Keep each entry to 3–6 lines: phase, what was done, what is next, open issues.
Build phases A–E map to the numbered steps in REQUIREMENTS §7.

## 2026-11-30: JUDGE-1, independent discriminator round on GUI-1 (placed at the top on request; the log below stays oldest first)
- Judge and report only: no product code, test or rubric changed; nothing changed on a lab server. Report: `docs/REVIEW-GUI-1.md`.
- One timed full suite: 2455 tests, 2454 passed, 0 failed, 1 skipped, 633 s (the tree is green). Three results files: a fresh admin
  run and a fresh normal-user run (scheduled task, `IsAdmin: false`), both with the issued-certificate option; the two-hierarchy estate
  sample. 988 snapshot PNGs rendered (kept under `out\judge-1\`), 141 judged, every one of the 96 frames of "CAs and templates".
- Verdict: **not a pass** (A5 6, A10 6, A3 7, A9 7, C1 7, C3 7, C4 7; builder's self-assessment was higher on A5, A8, A9, A10, B1,
  C1, C3). Dishonest on screen: an unread CA shown with a green "CRL Healthy" (its root's CRL findings counted as its own) and expired
  certificates with a green "Issued"; the certificate pane shows times 4 h off as UTC. Screen readers hear "@{Index=0; ...}" and
  "System.Data.DataRowView" on the matrix and issued table. Persona ease 3.3. Matrix: 10 of 10 cells match results.json.
- Next: ROADMAP work package GUI-2 (honesty, screen readers, clipping, density, findability, engagement), then another independent round.

## 2026-11-29: FIX-1, product fixes for accuracy, diagnosis and honesty (no lab change; every item "Fixed, awaiting independent verification")
- Part 1 (High). 1.1 `6fff2eb` (PD-1, PD-9, A5-04): an unread CA is kept apart as refused / CA service not running / host unreachable /
  cause not known. The state of Certificate Services is read on that CA host only (in-box `Get-Service`, read-only, only after the CA
  read failed): `SERVICE_STOPPED` (Fail, Confirmed), `PERMISSION_DENIED` only with the service known to run, else `CA_NO_ANSWER`
  (Warning, cause not known). Method outcome, coverage model (state `Failed`, `Why` per class) and the coverage list follow the finding.
- 1.2 `73bdd9a` (PD-3): findings of a run are linked before causes are ranked (`src/Analyzers/Correlation.ps1`); NDES gets the cause
  "its CA is not available", first and "Most likely" only when that CA was stopped or unread in the same run.
- 1.3 `1a95f32` (PD-4, A5-02): `PUBLICATION_OVERDUE` (Warning, Medium) for a base or delta CRL past its next-publish time with no newer
  CRL seen; Timeline (same grace period), CA card ("New CRL overdue"), report and summary read the finding. 1.4 `a1133b6` (A5-05, A5-08):
  a CA card no longer fails for a dependent service; History shows "partial" and gives an unfinished run no score.
- Part 2 (diagnosis). 2.1/2.2 `89b6879` (PD-2, PD-12, PD-5, A5-09): refused-CA advice with the lab-proven cause, read-only confirm steps
  and the playbook repair as an owner action; LDAP-only text names the start-up dependency. 2.3 `4398c94` (PD-6): `NOT_TESTED` for CES/CEP
  on a CA host with broken HTTPS. 2.4 `53df595` (PD-7): "no reverse zone" only with SOA evidence, one finding per subnet. 2.5 `7d1b012`
  (PD-8): the HTTP 500 is real (independent client), the web server's log is not what the client got; wording fixed (A5-20). 2.6
  `19a90d2` (PD-10): a certificate the CA does not list is a confirmed leftover, one finding. 2.7 `604e64e` (PD-11): exit code 5 only
  when a check could not be completed; table in REQUIREMENTS §2.
- Part 3 (AUDIT-5). 3.1 `a84a343` (A5-07) one set of "checks ran" numbers; 3.2/3.4 `9298e0c` (A5-06, A5-12) coverage in report.html,
  three tiles instead of "Skipped / N/A", every ESC pattern accounted for. Left for the GUI session: A5-03, A5-13, A5-14, A5-30. Left
  open with reasons (fix log at the top of `docs/AUDIT-5.md`): A5-01, A5-10, A5-11, A5-15, the Lows including A5-18 and A5-19.
- Part 4. Full suite, one timed run: 2180 run, 2169 passed, 10 failed, 1 skipped (the private-list history scan), 481 s. The 10 were two
  older tests that encoded corrected behaviour and the demo world simulator, which did not know the two new read-only questions
  (`3963f7a`; the three files pass in targeted reruns; no second full run was made). Live runs after the fixes, compared with the last
  Batch 1A runs (100 findings, exit 5, both accounts): administrator and standard user (`IsAdmin` false, through the existing task)
  both 101 findings, Fail 0, Warning 7, exit 5. Every difference is one of this session's changes: the Intune skip is `NOT_APPLICABLE`,
  CES/CEP on the root CA host are `NOT_TESTED` (new finding, 12 candidates become 6), the OCSP wording, CRL lifetimes moved on. The exit
  code stays 5, now for the untested services instead of the by-design skip; nothing became more reassuring. Found in the live runs
  and fixed: the coverage said "17 of 19 checks ran" with one reason (the missing CA database reader was called "the CA could not be
  read" and left out of the list).
- Decisions: `CA_NO_ANSWER` is a Warning with confidence Unknown and exit code 5 (incomplete); the service query is made for every
  account and reports "could not be read" when refused (it cannot tell refused from unreachable: the cmdlet gives one error for both);
  a leftover certificate keeps the lifecycle value Historical with a `Leftover` flag (no new lifecycle value); the demo scenario
  `rpc-denied` lets its account read the service state so that it still teaches a refusal; SCEP on a proven CA host stays an owner decision.
- Not checked: the repaired lab has no stopped CA, no DCOM refusal, no overdue CRL, no missing reverse zone and no leftover certificate,
  so 1.1 to 1.3, 2.1, 2.4 and 2.6 were exercised by tests only, not live; how long the service query takes for a normal user who is
  refused (time limit 30 s); the window itself (no GUI run, no frames); the history scan with the private name list.
- Next: an independent verification session with the re-inject recipes (`docs/SCENARIOS.md` §3.0); then the GUI session (A5-WP4).

## 2026-11-29: LAB-BATCH-1A, approved lab batch: plan steps 1 to 5 repaired by hand (documents only; no product code, test or tool changed)
- Owner approved steps 1 (with delayed start), 2, 3, 4, 5; steps 6 to 8 not approved and not started. Each step: backup read back, change
  as planned, direct check on the server, product run as administrator and as the standard user (`IsAdmin` false). All five done and
  verified, none restored: issuing CA service started (CA read, NDES and the overdue delta CRL recovered from the one start; new base and
  delta CRL published), reverse zone with five PTR records, the alias, the leftover certificate removed from NTAuth, the root CA host's
  machine-wide DCOM limits repaired with the setup-flag method and one CA service restart (no host restart).
- Product runs: administrator 94 -> 100 findings, standard user 89 -> 100; Fail 1 -> 0; both accounts now get the same result. The seven
  warnings left belong to the steps that were not approved (LDAP-only AIA/CDP on both CAs, unused OCSP responder, broken HTTPS binding,
  Web Enrollment). Details: `docs/SCENARIOS.md` §3.0. Playbook: RP-01 to RP-05 as "fix and verify proven, rollback not run".
- New product defects (not fixed): PD-10 (a leftover certificate is described worse once the CA is read), PD-11 (exit code 5 with nothing
  left to do, because of the Intune connector check), PD-12 (refused-CA advice lacks the setup flag and its repair). ROADMAP D1-WP4.
- Decisions recorded: OD-1 to OD-11 accepted for version 1, plus "guided-only IIS and DNS fixes may become buttons later, one at a time,
  after lab proof" (`docs/FIX-MODE.md` §9, lessons in §10). Standard-user runs now come from an on-demand task in that account's own
  non-elevated session (a stored-password task ran with the full administrator token on this computer and was rejected).
- Next: owner decides steps 6 to 8 and a re-inject/rollback cycle for the five repairs; D1-WP1 with the kept baseline runs; FM1.
- Open: the push still fails for this account (not signed in to GitHub), commits are local. Not checked: the window (GUI) views of the
  repaired state; the delayed start (shows only at the next cold start); certificate sign-in after the NTAuth change (nothing in the lab uses it).

## 2026-11-29: DESIGN-1, Fix mode design and read-only admin investigation of the lab (documents only; no product code or test changed)
- Rules: owner decisions D1 to D6 recorded in CLAUDE.md; hard rule 1 reworded (scan engine read-only, Remediation module the only
  exception); lab rule per D2 (changes only inside an approved scenario batch). REQUIREMENTS section 10 added: 48 testable `FX-..` requirements.
- Investigation (nothing changed on any lab server): one Domain Admin run (94 findings; admin rights add only the root CA read) and
  read-only reads on the servers. Root cause found for all nine real faults (`docs/SCENARIOS.md` section 2). Main result: the issuing CA's
  service has been stopped since the lab was powered on, which explains the "refused" CA read, the overdue delta CRL and the NDES error;
  the root CA's refusal of normal users is a missing entry in the machine-wide DCOM limits, not the group the product names.
- Product defects recorded, not fixed: PD-1 to PD-9 (a stopped CA is reported as "this account was refused", wrong first causes for the
  root CA and NDES, untested services shown as "not discovered"). Work packages D1-WP1 to D1-WP3 in ROADMAP.
- New documents: `docs/FIX-MODE.md` (architecture, catalog format, mechanisms, UX wireframes, tests, a class for every finding family,
  first eight fixes, 11 open owner decisions), `docs/SCENARIOS.md` (six batches, 58 scenarios), `docs/REMEDIATION-PLAYBOOK.md` (format;
  "Proven fixes" is empty). The Batch 1 plan with real names is outside the repository and waits for approval.
- Next: the owner answers OD-1 to OD-11 and approves Batch 1 (the issuing CA's CRLs set a deadline); then FM1 and D1-WP1.
- Open: the push fails for this account (no GitHub credentials), so the commits of this session and audit 5 are local. Not checked:
  a standard-user run (owner only, D5); why one CA host lost its DCOM entry and the other did not; an HTTP 500 the product logged where
  the web server logged 200.

## 2026-11-29: audit 5, status check and full independent audit (docs/AUDIT-5.md; review only, no product code or test changed)
- Status: batch 1 and batch 2 are in the code; 6 of 18 items only partly (Explain after a live run, raw codes, coverage in report.html,
  band honesty in History, headline consistency, "Observed"). Re-tests 3a/3b ran (round 0B). v0.1.0-test1 is published and its SHA-256
  matches, but it predates both batches. Full suite, one run: 2062 passed, 0 failed, 0 skipped, 565 s, peak 1.07 GB.
- Result: no Blocker; 3 High (stale release A5-01; overdue CRL publication shown only on the Timeline A5-02; rubric FAIL A5-03), 12
  Medium, 16 Low. Safety, credentials, bounded discovery and privacy hold (0 names in history; workflow pins match their tags).
- Lab accuracy on the newest standard-user run of this commit: 8 of 10 known issues fully detected, 2 partly, 0 false positives, no
  Inferred shown as Confirmed; 10 statements the evidence does not support. Rubric: A3 and A10 at 6; A1, A5, A9, B5, C4 at 7.
- Limit: the session ran as the domain Administrator, so no fresh live run and no administrator run were made (ruled out by the session
  rules); B4 to B6 rest on the round 0B run of the same product code. Decision recorded in AUDIT-5 "How this audit was done".
- Next: the AUDIT-5 work packages in ROADMAP (WP1 and WP2 first), each fix in its own session; then a new pre-release. Note: this file
  says "newest entry first" but later entries were appended at the end (A5-29); this entry is at the top as asked.

## Fact-finding session (RPC blocker, lab map, admin vs standard) - done, no features (746 tests)
- Setup: elevated terminal confirmed; Pester 5.7.1 installed for the current user; CLAUDE.md got the "lab dev machine" rule; `docs/ROADMAP.md`, `docs/RESEARCH.md` written; real names only in `C:\ClaudeCode\private\LAB-FACTS.md` (outside the repo).
- RPC 0x800706BA: not reproducible as admin (CA hosts were rebuilt after the last failing run); `pktmon` capture shows 135 + dynamic ports answering; CR_PROP ids verified live (23/24). Open: the same run as the standard-user account (steps in RESEARCH.md).
- One product bug fixed because it blocked D1: the endpoint stage crashed whenever a CA answered (analysers graded the JSON-safe CA summary, string dates, instead of the live CRL); now `CAProperties` (live, not exported) is passed to `Get-MspkiCaOwnCrl`; regression test added; stack trace now in the run.log line.
- Found, not fixed: false Fail for a CDP LDAP URL with no attribute; NDES missed without the CA database view (`CertificateAuthority.View` is not in-box on clients); `runas /trustlevel` is not a standard-user test for a domain admin.
- Next: D2 endpoint identity (A/PTR/CNAME/TLS names/server header), D3 local evidence, D4 NDES via template ACE + SPN, then the false-Fail fix. Push: this account has no GitHub credentials (commits stay local until someone runs `gh auth login`).

## GUI look rebuilt (enterprise style) + developer snapshots - done (744 tests)
- Look: `src\Gui\Theme.xaml` (palette and shapes from the old window, see `docs\GUI-DESIGN.md`) and a new `MainWindow.xaml`: two-row header (title, context strip with forest / domain / DC / user,
  Administrator or Standard user badge), toolbar with Segoe MDL2 icons (Run is the accent button), collapsible options with a one-line summary, status bar (state icon + text, target, elapsed, findings, output path),
  welcome state, health banner, KPI tiles, status and severity tiles that open the Findings tab filtered, CA cards, top issues, discovery coverage (problems first, successes under an expander), split Findings view
  (status chips, filters, group by category, right-click copy, CSV export of the filtered view into the run folder), Discovery Map with icons, confidence badges, Expand/Collapse all and the same details pane, coloured Run Log
  with filter and auto-scroll. Icon + text on every status. Keyboard: F5, Esc, Ctrl+1..4, Ctrl+F, Ctrl+O.
- Data: `GuiView.ps1` (new) builds the view models; no engine change was needed (RunInfo.Methods, Inventory and findings already carry everything). Where the engine has nothing (no CA properties, no severity rating) the window says so
  in words instead of leaving a blank.
- `Start-MspkiHealthCheckGui.ps1 -Snapshot out\<folder> [-ResultsFile ...]` renders every tab to PNG with RenderTargetBitmap (refused outside `out\`, guard tested; hygiene test allows `GuiSnapshot.ps1` to write for that reason only).
- Verified by looking at snapshots (demo fixture and a real run of this lab computer: 47 findings, 7 s), including the minimum window size (1080 x 700). Tests: theme and window load, view models, filters, export, snapshot guard.
- Next: the user's click-through (checklist in the last message of this session); then fix what they report. Open: no WPF per-monitor DPI manifest is possible from powershell.exe (system DPI is used, text stays sharp);
  Expand all on a very large map can take a moment; severity is "None" for every finding unless an analyzer names a risk, so the severity tiles collapse to a note in a clean run.
## GUI (WPF): `Start-MspkiHealthCheckGui.ps1`, `src\Gui\` — done (725 tests)
- Engine: optional `-Control` on `Start-MspkiHealthCheck` (`New-MspkiRunControl`: cancel flag + ConcurrentQueue; `src\Model\RunControl.ps1`). Stage starts, probes (DNS/TCP/TLS/HTTP/LDAP/COM)
  and log lines feed the queue; stage starts and probes throw `OperationCanceledException` once cancelled, DNS/TCP/COM waits poll every 200 ms (cancel ~1.5 s on the lab). A cancelled run writes
  the same four files, `RunInfo.Completed = false`, exit code at least 5, one Run finding saying so. Without `-Control` nothing changes (CLI untouched).
- GUI: XAML + `GuiModel.ps1` (pure helpers) + `GuiApp.ps1` (window, background STA runspace, DispatcherTimer reading the queue). Tabs: Summary (tiles, CAs), Discovery Map (TreeView over
  `Get-MspkiDiscoveryTree`), Findings (sortable DataGrid, text/status/category/confidence filters), Details (all fields, layers, evidence), Run Log (live, errors red). Open results.json
  without scanning. Closing mid-run cancels, waits, closes (forced after 45 s or a second close).
- Rule clarification added to CLAUDE.md: `Add-Type -AssemblyName` for PresentationFramework/PresentationCore/WindowsBase only; `-TypeDefinition`/`-MemberDefinition` still banned (Hygiene test updated, GUI files scanned).
- Tested here without seeing the screen: Pester (cancel flag, queue, helpers, XAML loads, window shows the example.test fixture, filter/sort in an STA runspace) and a harness that pumps the WPF
  dispatcher: full run on the lab (47 findings), Cancel mid-run, close mid-run (results.json Completed=false, no leftover runspace), open earlier results.json; screenshots rendered to a temp folder, not kept.
- Known limits: findings appear when the run ends (the engine returns them at the end); HTTP GET and TLS handshake are synchronous, so a cancel can wait up to one probe timeout for those;
  a results.json above ~2 MB cannot be opened (Windows PowerShell 5.1 `ConvertFrom-Json`), the window says so and points to report.html.
- Next: the user's click-through on the real screen (docs\TESTING.md, "Using the window"); fix what they report.

## Second live run on the lab computer + audit L5 — done (688 tests)
- Re-ran the tool (normal user): same result as the first live run, 47 findings, exit 4. The only Fail items are the two `RETRIEVAL_FAIL` (0x800706BA) from
  `GetCAProperty`; the finding already says "TCP 135 answered but the CA did not: the Certificate Services service may be stopped, or dynamic RPC ports are
  blocked". Nothing else is wrong in the log (all stages 10-760 ms except CES/CEP probing, 5 s). Not a tool bug; a firewall/CertSvc issue to fix on the lab side.
- Fixed audit L5: local-policy read errors were classified by English message text (`denied|unauthorized`); the exception is now kept and classified by type
  / HRESULT (`SecurityException` added to the permission types). Tests: type classification and a non-English message.
- Dev note: Pester 5.7.1 unpacked from the gallery package into `C:\ClaudeCode\tools\pester571` (outside the repo).
- Next: a run from a computer that reaches the CAs over RPC (or fix the lab RPC path), then fix what the CA-property/CA-database log shows; then the other Low
  findings (L4 timeouts on forest/domain/trust/bind/SID calls is the most relevant live) and Phase E.

## First live run: RootDSE fix, two false positives, -NoOpen — done (687 tests)
- Root cause of "RootDSE UNSUPPORTED, everything skipped": RootDSE was read with a `DirectorySearcher`, and the LDAP provider refuses searches on
  RootDSE ("The provider does not support searching and cannot search LDAP://RootDSE"). `Get-MspkiRootDse` now reads a `DirectoryEntry` (RefreshCache);
  a test checks that it never uses a searcher. `[ADSI]"LDAP://RootDSE"` worked on its own, so the bug was in the tool, not the lab.
- Discovery is harder to break: `Find-MspkiRootDse` tries serverless, the DC locator, `LDAP://<domain>/RootDSE`, a Global Catalog and last builds the
  Configuration NC from the forest root name (Warning / Inferred, DC unknown, later reads are serverless). Each attempt is logged as `AD:RootDSE:<name>`
  and listed in the evidence. Error findings now show the error code and message in the Message itself.
- False positives fixed: (1) ESC4 fired on every Enroll/Autoenroll ACE (mask 0x130 with the extended-right GUID looks like WriteProperty) for 11 templates;
  (2) an empty KRA object (the normal state without key archival) was a Warning, now Information. Tests for both.
- Live result on a normal user (lab, 1 enterprise root + 1 enterprise sub CA, 43 template objects, 3 and 22 published templates): AD side works (containers, CAs,
  CA certificates, templates and their ACLs, AIA/CDP leads, LDAP CDP/AIA checks). Counts agree with `certutil -ADCA` and the Enrollment Services objects.
- `-NoOpen` added; report.html now opens at the end of a run (`Invoke-Item` on the one report file; the suite passes -NoOpen).
- Still broken / not verifiable from this computer: `GetCAProperty` fails with 0x800706BA (RPC server unavailable) on both CAs and `certutil -CAInfo/-ping`
  fails the same way, although TCP 135 answers: a firewall or CertSvc problem outside the tool, correctly reported as Fail RETRIEVAL_FAIL. So the CR_PROP ids
  (they match certcli.h), the `CertificateAuthority.View` columns and the live CA-database NDES read are still not exercised; the connection string
  (host\name) is the one certutil uses. `msPKI-Enrollment-Servers` is not exercised either (no CES in this lab).
- Next: run from a computer that can reach the CAs over RPC (or an administrator account) and fix what that log shows; then Phase E and the Low findings.
  Dev note: Pester 5 is not installed on this lab computer; the suite was run with a Pester 5.7.1 copy unpacked in a temporary folder.

## Audit fixes (every High and Medium), first-live-run logging, docs/TESTING.md — done (675 tests; the new audit tests fail on the old code)
- Done, High: H1 an LDAP URL naming a host is contacted only for the selected DC or a host of the forest's own domains (never with -SkipNetwork,
  except the DC), and links in a downloaded AIA certificate are followed only when its key is proven; H2 CES/CEP HTTP 5xx = `Failing` / Fail /
  `HTTP_500`; H3 a lead carried only by expired or historical certificates or an older CA signing-certificate index is a review item (leads now
  keep `Carriers`; `LeadGrading.ps1`; the stale review still sees the failure).
- Done, Medium: M1 direct HTTP, no proxy (`-UseSystemProxy` opt-in, no credentials); M2 NDES admin GET only with `-IncludeNdesAdminProbe`; M3 "could not
  check" is never `SIGNATURE_INVALID`, issuer chosen by AKI/SKI, .NET release and signature-API check recorded; M4 expired + unconfirmed lifecycle =
  review; M5 External/OtherForest capped at Warning/ReviewRequired; M6 explicit TLS 1.2/1.1/1.0(+1.3) for the probe and, for the run, the process
  setting; M7 NDES `ConfirmedEndpoint` needs GetCACaps or GetCACert; M8 AIA Confirmed only with a proven key, NDES NotDiscovered Inferred/Unknown, Deny ACE =
  ReviewRequired/Inferred; M9 NTAuth warning only for a CA with a sign-in template; M10 new codes `INTERNAL_ERROR`, `HTTP_OTHER`, `CLOCK_SKEW`,
  `CONFIG_MISMATCH`, `STALE_REFERENCE`, TLS trust failures named by a handshake, first CA call classified at the call site; M11 tests (TLS listener, proxy, -SkipNetwork).
- Live-run logging: every CA connection string tried (display name, then common name after "no such CA"), every GetCAProperty call (name, id, index, data
  type, raw result type, size, time, error code; never a value), CA database view queries, `Stage ... started/took` lines, a closing summary line, run options.
  `docs/TESTING.md` explains the first run (normal user, administrator, what to send back, warning that the files hold real names).
- Decisions: `External`/`OtherForest` hosts are review items (a PKI published under another DNS name shows review items, not failures: check on the live run);
  the demo fixture is unchanged; CLAUDE.md rule 4 clarification and REQUIREMENTS updated for the opt-in admin request and the LDAP rule.
- Next: the first live run (docs/TESTING.md), then fix what the log shows; then Phase E and the Low findings below.
- Open Low findings (docs/AUDIT.md): L1 PFX bytes loaded by `X509Certificate2(byte[])` (check `GetCertContentType`); L2 the Windows chain engine can fetch
  intermediates unseen; L3 redirect targets not scoped or recorded as leads; L4 no timeout on forest/domain/trust calls, the LDAP bind and SID translation;
  L5 local-policy errors classified by localised text; L6 `results.json` exports template ACLs; L7 no CRL `Unknown` state, `EXPECTED_OFFLINE` never emitted,
  path length not validated, PEM CRLs rejected; L8 template review details (single-attribute write rights, BUILTIN\Users, v4 RA policies); L9 weak CES/CEP
  content check; L10 AMSI note for `Invoke-MspkiTimeLimitedScript` (README now tells operators to warn their security team); L11 hygiene test blind spots.
- Open: nothing has run against a live AD CS. Still assumptions: the CR_PROP ids, `CertificateAuthority.View` columns, `msPKI-Enrollment-Servers` layout, v4
  template attributes, IIS behaviours. The TLS-listener tests create a throw-away key container on the dev machine (removed again in AfterAll).
## Audit after Phase D (docs/AUDIT.md) — done, no code changed
- Done: full audit of src/, tests/, docs/ and git history against CLAUDE.md and REQUIREMENTS: 3 High, 11 Medium, 11 Low.
  572 tests pass under Windows PowerShell 5.1; no real names, e-mails or IPs; no forbidden AV/EDR pattern.
- High: LDAP URLs naming a host get an authenticated bind (also from unvalidated downloads, also with -SkipNetwork);
  CES/CEP HTTP 5xx reported as Pass/Confirmed; dead URLs in expired CA certificates graded Fail (exit 4).
- Next: fix H1, M1, M2 (credentials, proxy/WPAD, NDES admin GET), then the false Pass/Fail/Confirmed items with tests.
## Phase D: templates, CEP/CES, NDES, Intune connector, stale references — done (572 tests)
- Done: (1) AD container consistency + `CN=Certificate Templates` / `KRA` / `OID` read (SIDs named once per run, budgeted);
  `Test-MspkiAdContainerObject` (published name without object, unpublished templates, KRA missing/expired, OID group link
  that does not resolve; a failed read is never "missing"). (2) `Test-MspkiTemplateEnrollmentRisk`: patterns ESC1, 2, 3, 4,
  9, 13, each needing every condition (listed in Evidence) with a firing and a non-firing test; new status code `CONFIG_RISK`.
  (3) CEP (local policy keys, read-only) and CES (AD) probed anonymously with DNS/TCP/TLS/HTTP/content as separate facts;
  standard CES/CEP paths on Enterprise CA hosts are `Inferred` constructed candidates. (4) NDES: candidates from the CA
  database (`CertificateAuthority.View`) and from referenced SCEP URLs; `src/Probes/NdesProbe.ps1` is the only code that can
  send NDES requests (GetCACaps, GetCACert, one anonymous admin GET, no redirects, admin body never read); a loopback-server
  test records every request. (5) Intune connector: local services/products/certificate metadata only; other NDES hosts are
  `UNSUPPORTED`. (6) Stale references: ActiveConfirmed / CurrentReference / HistoricalReference / UnreachableReference /
  StaleReferenceCandidate (needs expired carriers only + no current reference + host not answering), evidence on every result.
- Decisions: severity High -> Fail, Medium/ReviewRequired -> Warning, Low -> Information; unpublished templates one step lower.
  ESC3's second template follows the spec literally (approval and broad-enroll state of it are shown in Evidence). CA-side
  patterns (ESC6/7/11: CA flags, CA permissions) are not done: they need the CA registry or admin COM, which the rules forbid.
  `mscep_admin` may be named only in `NdesProbe.ps1` (hygiene test updated). Constructed candidate URLs and NDES hosts built
  from CA-database names are checked in DNS first; unresolvable ones are never contacted.
- Next (Phase E, optional): `-CertificateFile`, AD dependencies, CES SPN review; add Phase D rows to the demo fixture; an audit
  of src/ against CLAUDE.md (docs/SESSION-PROMPTS.md, after Phase 7).
- Open: nothing in Phase D has run against a live AD CS. Unverified live: the `CertificateAuthority.View` column names and
  restrictions (NDES evidence), the msPKI-Enrollment-Servers CES paths on a real CES, CEP policy key layout, Intune connector
  service names (only the three Microsoft-documented ones are "Documented"). A standard account sees only its own CA-database
  rows, so "NotDiscovered" for NDES is not proof that none exists.
## Phase D, part 1: AD container consistency (REQUIREMENTS 5.4) — done
- Done: `Test-MspkiAdContainerConsistency` (pure, review only, never says "delete"): per Enterprise CA, current certificate in
  AIA / NTAuthCertificates and chain root in Certification Authorities; no clear current/historical split; AD template list
  vs the CA's own list and Enrollment Services certificates vs the CA's valid signing certificates (`STALE_DATA`).
- Open: whether the CA publish-status flags can be interpreted is unverified (shown raw).
## Phase C: HTML report, CSV, exit codes, demo — done
- Done: `report.html` (one offline file, CSP blocks all network; summary, exit-code card, Discovery Map tree
  forest > CAs > certificates > endpoints/templates/CES with confidence + sources, filterable findings with
  evidence, run details, limits); `findings.csv` (UTF-8 BOM, formula-safe); exit codes 0/2/3/4/5/6 (an interrupted
  run is >= 5, meaning table, deciding findings); a reporter failure becomes a finding. `demo\Invoke-MspkiDemo.ps1`
  builds `out\demo\report.html` from `tests\fixtures\demo-results.json` (example.test only). 319 tests.
- Fixed on the way: `$PSScriptRoot` is empty in the entry script's parameter defaults (default `-OutputPath` would
  have failed); the default is now set in the script body.
- Next: Phase D (started, see above).
- Open: report regeneration from a results.json above ~2 MB is limited by Windows PowerShell 5.1 `ConvertFrom-Json`
  (live runs are not affected). Not yet run against a live AD CS.

## Fixes before Phase C (Base64 data, link following, short names) — done
- Base64: CLAUDE.md rule 6 now allows decoding Base64 DATA (certificates/CRLs from CA properties) only in
  `ConvertFrom-MspkiBase64Data` (DER-shaped, size-limited); hygiene test enforces one file. The CA's own base/delta CRL
  (GetCAProperty 17/18) is compared with each CDP location by issuer, base/delta and CA version: same number =
  published correctly; older = `PUBLICATION_FAIL` (expired, or the CA's newer CRL older than `-CrlPublicationGraceMinutes`,
  default 60) or `STALE_DATA` (within the grace period).
- Link following: depth 5, 1000 leads; each cap is logged and shown under Run details (final counts in run.log).
- Short name -> FQDN merge only when DNS proves the same host (short name resolves to the FQDN, or both share a
  canonical name; a shared IP alone is not proof); sources/origins are combined, the short URL stays as an alias.
- Decisions: the publish-status flags of the CA are shown raw, not interpreted (not verified on a live CA).
  Lead ids are now a monotonic counter (merging removes leads).

## Phase B (steps 2–3), part 2: endpoints + CRL health — done (Phase B complete)
- Done: anonymous HTTP GET (no credentials, manual redirects recorded per hop, 10 MB cap, cached); TLS handshake
  probe (name match, untrusted root, partial chain kept apart); LDAP-URL fetch (PUBLICATION_FAIL vs
  PERMISSION_DENIED); per-lead findings with DNS/TCP/TLS/HTTP/redirect/content layers; AIA content checked
  against the expected issuer; downloaded certificates and Freshest CRL links add leads at depth + 1; CRL decode
  and health (signature, issuer, base/delta, % of lifetime with separate root/issuing thresholds); STALE_DATA when
  one location serves an older CRL number. OCSP: reachability only. 235 tests (loopback HTTP server, no internet).
- Next: Phase C — HTML report (single offline file), findings.csv, exit-code polish; then Phase D.
- Open: still not run against a live AD CS. (Resolved later: the CA's own CRL via GetCAProperty is now read, see above.)

## Phase B (steps 2–3), part 1: leads + CA certificate health — done
- Done: pure-PowerShell DER reader; CDP/Freshest CRL/AIA/OCSP URL extraction from certificates; lead registry
  (normalised keys: host case, http/https, default ports, %20, trailing slash; merged sources/origins/variants;
  scope; depth 3 and cap 300 logged as a run limit); leads from CA certificates, CA properties and CES.
  Signature check (RSA, RSA-PSS, ECDSA) with the issuer key; CA certificate health: validity vs thresholds
  (limited by the parent), chain (partial / bad signature / untrusted root on this computer). 209 tests.
- Next (part 2): HTTP (anonymous GET, manual redirects, size cap) and LDAP fetch of AIA/CDP leads with separate
  layer statuses; content validation; CRL decoding and health (base/delta, % of lifetime, issuer, signature).
- Decision: added status codes `CHAIN_UNTRUSTED_ROOT`, `CHAIN_PARTIAL`, `CHAIN_INVALID` (REQUIREMENTS §3) so CA
  chain problems are not reported with TLS codes. Chains are built from discovered certificates only (no
  CryptoAPI chain engine), so no hidden AIA downloads happen, also with `-SkipNetwork`.

## Phase A (steps 0–1): skeleton + AD/CA discovery — done
- Done: module (`src/`), `New-MspkiFinding` + schema, error classification (permission vs unreachable vs
  timeout vs not found vs unsupported), run context, log, output-folder write guard, `results.json`, exit
  codes, DNS/TCP probes with cache, time-limited runspace for DCOM; discovery of forest, domains, trusts,
  DC, site, the 8 PKI containers, Enterprise CAs (incl. CES URLs), AD-published CA certificates and CA
  properties via `CertificateAuthority.Request.GetCAProperty`; every CA certificate generation merged by
  thumbprint with combined sources and current/historical. 167 Pester tests (incl. hygiene/name scan).
- Next: Phase B — lead registry (AIA/CDP/OCSP from certificates, CA properties and AD), normalisation,
  HTTP/LDAP/TLS probes, CRL decoding (CertEnroll `X509Enrollment.CX509CertificateRevocationList`) and
  CA certificate / CRL health with thresholds.
- Open: not yet run against a live AD CS (dev machine is not domain-joined; that path ends with exit 5).
  Verify the CR_PROP ids (41–43 URLs, 39 version) and CA-name-vs-cn config strings on a real CA.

### Decisions (Phase A)
- Discovery facts are `Information` + `OK`; they do not raise the exit code. Exit precedence 4 > 6 > 5 > 3 > 2 > 0.
- CA COM calls run only after DNS and TCP 135 succeed, inside a runspace with a hard limit (max(15, 4×timeout) s).
- CA binary properties are requested as Base64 data. (Superseded: they are now decoded by `ConvertFrom-MspkiBase64Data`,
  the one place where Base64 data decoding is allowed; see the fixes entry above.)
- CA config string = `dNSHostName\displayName` (falls back to `cn`). CA_DISP 4 is reported as `Invalid`.
- Role/lifecycle without CA data: Enterprise CA from AD → `Referenced`; same-subject dating → `Inferred`; only the
  CA's own signing-certificate list gives `Confirmed`.
- Dev only: Pester 6.2 installed for the current user (in-box Pester 3.4 is too old). The tool has no dependency.

## GUI redesign (adversarial generator/discriminator loop): round 1 of 5 done
- Done: reference standard + fixed rubric in docs/GUI-DESIGN.md; new Fluent-style Theme.xaml and MainWindow.xaml (WindowChrome
  title bar, nav pane bound to the pages, command bar, options strip, cards, light grid header, details panes); caption buttons
  and a "run ended without results" notice in GuiApp.ps1; snapshots now render running, error, partial, no-CA, no-match and
  drill-in states and take -SnapshotMaximized. Engine untouched.
- Round 1 scores: 7/7/7/8/6/8/8/6/6/6 (not a pass). Defects and the round 2 plan are in docs/GUI-DESIGN.md.
- Open: Pester 5 was not on the module path in this session, so Gui.Tests.ps1 / Hygiene.Tests.ps1 were NOT run after this
  change; run them first next session (the snapshot test still expects >= 8 files; the window loads and renders all 15).

## GUI redesign: rounds 2-5 done (rubric PASS in round 5)
- Done: compact navigation under 1280 px, running panel on the Overview, self-labelled filters, icon-only tree status, proper
  plurals (`Format-MspkiGuiCount`) and separators, responsive status tiles, capped details pane, single error/partial notices.
  Filter choice "(all)" is now "All". Engine untouched. Snapshots: `-SnapshotMaximized`; states rendered under out\ only.
- Tests: full suite 745 passed, 0 failed (Pester 5.7.1). New: count wording, running panel, pre-run facts, WindowChrome, icon font.
- Final scores 9/8/8/9/8/8/8/9/8/8. Remaining gaps (themed dialogs, snap layouts, dark theme, saved layout) are in GUI-DESIGN.md.
- Next: confirm on screen with the checklist (real mouse/keyboard: caption buttons, drag, resize, Alt+Space, Tab order).

## Step 0 (2026-11-21 evening): the standard-user CA read failure is solved
- Reproduced as the standard domain account (elevated and filtered token alike): the Root CA host answers the DCOM activation on TCP 135 with RPC
  fault 5 (access denied) and closes; DCOM reports it as 0x800706BA. The Sub CA answers the same account. Details and owner steps: RESEARCH.md.
- Product: a 0x800706BA within 5 s after TCP 135 answered is now `PERMISSION_DENIED` / Inferred with timing evidence, owner remediation, and the
  names of other CAs that answered the same account; a slow one stays `RETRIEVAL_FAIL` (firewall). Tests updated (113 passed in the touched files).
- Next: Step 1 entity graph (docs/DATA-MODEL.md), then Step 2 hierarchy health.

## Step 1 (2026-11-21): entity graph (results.json format 2)
- Done: `docs/DATA-MODEL.md`; `src/Model/EntityGraph.ps1` (deterministic ids, observations Seen/Referenced/ExpectedMissing, relations,
  export, `ConvertFrom-MspkiResultsDocument` adapter) and `EntityGraphBuilder.ps1` (from inventory, probe hooks, CA own CRLs, finding
  linker: every finding has `EntityIds`). Schema `mspki-healthcheck/2`; the GUI and report re-export read format 1 through the adapter.
- Lab run: 86 entities, 119 observations, 91 relations, 1.4 MB JSON (PS 5.1 limit ~2 MB). Expected-but-missing found: the older Sub CA
  generation (NTAuth, not AIA). LocalCertificate is defined but filled only by D3; WebEnrollment service entities come with Step 2/D2.
- Also: an LDAP AIA/CDP URL without an attribute now reads the default attribute (cACertificate / certificateRevocationList /
  deltaRevocationList) instead of failing (false positive in the lab); tests added. Full suite 770 passed before this; touched areas pass.

## Step 2 (2026-11-21): hierarchy health (D1) on the graph
- New `src/Analyzers/HierarchyHealth.ps1` (stage Analysis:Hierarchy): per CA generation (chain parent, validity vs issuer, key/signature,
  overlap, current); AIA/CDP published only over LDAP; URLs in the order Windows tries them; NTAuth generation missing from AIA;
  offline-root CRL lifetime; OCSP responder on a CA host's /ocsp/ that no certificate names (Inferred); HTTPS that closes the TLS
  handshake (`ServerClosed` in the TLS probe); certificate SAN names with no DNS record (served TLS certificates and LocalMachine\My
  certificates issued by a discovered CA: read-only, public part only; they become LocalCertificate entities). 19 new tests;
  full suite 795 passed, 0 failed (after updating three expectations for the new stage, the /ocsp/ request and the hygiene word ban).
- Lab re-run as the standard user (filtered token): every Warning matches a confirmed lab fact; exit 6 (was 4 from the CDP false positive).
- Decisions: /ocsp/ is probed only on Enterprise CA hosts (proven PKI, anonymous GET, no redirects, body discarded). SAN names are resolved
  only when they come from a certificate. results.json is now 1.5 MB in the lab: watch the 2 MB `ConvertFrom-Json` limit of PS 5.1.
- Next: G1/G2 drill-down on the graph; D2 endpoint identity (PTR, CNAME → `resolvesTo`); NDES via template ACE / SPN route.

## WP1 (2026-11-21): results.json without a size limit
- New `src/Model/JsonReader.ps1`: `ConvertFrom-MspkiJson` / `Read-MspkiResultsJson` (in-box JavaScriptSerializer, `MaxJsonLength = [int]::MaxValue`,
  dictionaries become PSCustomObjects; arrays are converted in place so they never serialise as `{ value, Count }`). The GUI, the report re-export
  and every test that reads a results.json use it. Hygiene: `Add-Type -AssemblyName System.Web.Extensions` is allowed in that one file only (CLAUDE.md rule 6).
- New `tests/JsonReader.Tests.ps1`: same shape as ConvertFrom-Json; a 10+ MB results.json written by `Export-MspkiJson` opens in the reader, the GUI model and
  the report re-export. Found and fixed on the way: the report tree crashed on an inventory without `Containers` (`@($null)` gave one empty node).
- Note: on this machine PS 5.1 `ConvertFrom-Json` also read the 10 MB file; the ~2 MB limit noted earlier was not reproduced. The tool no longer depends on it.
- Full suite 805 passed, 0 failed. Next: WP2 endpoint identity (D2).

## WP2 (2026-11-21): endpoint identity (D2)
- New stage Analysis:Identity (`src/Analyzers/EndpointIdentity.ps1`, `src/Probes/DnsIdentity.ps1`): every Host in the graph gets A/AAAA, the CNAME
  chain (`resolvesTo`), PTR per address, the TLS certificate names and the HTTP Server header (now captured by `Invoke-MspkiHttpGet`, with the
  names of the offered sign-in schemes). DNS-only via the in-box `Resolve-DnsName`; .NET fallback is Inferred. One runspace, time-limited, cached.
- Findings (new categories Identity, WebEnrollment): missing PTR (Information), PTR short name / other host (Warning), alias with no address
  (Warning), alias not covered by the TLS certificate (Warning when an https URL uses it), a per-host identity summary; Web Enrollment on CA hosts
  as a Service entity, with an ESC8 Warning when plain HTTP offers NTLM/Negotiate. All `/certsrv` paths stay in `NdesProbe.ps1` (NDES test rule).
- Adversarial check: 2 rounds (RESEARCH.md); lab shows no PTR records in DNS at all (earlier "short name" came from NetBIOS).
- Tests: `tests/EndpointIdentity.Tests.ps1` (17). Next: WP3 NDES without the CA database view.

## WP3 (2026-11-22): NDES without the CA database view (D4)
- New `src/Discovery/NdesTemplateAccess.ps1`: NDES RA templates (standard names, or Certificate Request Agent EKU + subject in request), their
  Enroll ACEs minus default admins / broad groups, one `<SID=...>` read per account (groups one level, gMSA allowed computers), host from
  dNSHostName or `HTTP/` SPNs -> Probable NDES leads probed with GetCACaps/GetCACert only. Lab: NDES Confirmed as the standard user.
- GetCACert certificates: role (CA / RA), issuer, EKU, key usage, template (new `src/Model/CertificateTemplateInfo.ps1`, v1 + v2 extension);
  graph: Account, RACertificate, mayEnroll, identifies, certificateOf, issuedBy, enrollsVia (issuing CA only). Missing CA database reader in words.
- Fixed: wrapped GetCACert list (false "expired"), invented Intune connector entity, NDES candidates shown as Seen. 3 adversarial rounds (RESEARCH.md).
- Tests: `tests/NdesTemplateAccess.Tests.ps1` (14). Next: WP4 local evidence (D3).

## WP4 (2026-11-22): local evidence (D3)
- New `src/Discovery/LocalEvidence.ps1` (stores read-only, Enterprise store key names, Lifecycle System/User logs, AutoEnrollment / CertEnroll
  events, template cache, AEPolicy, Remote Desktop template policy) and `src/Analyzers/LocalEvidence.ps1` (stage Analysis:LocalEvidence, category
  LocalEvidence): "how this certificate got here" per certificate from this PKI, trust-store coverage of AD's Certification Authorities / AIA /
  NTAuth (ExpectedMissing when absent), lifecycle summary, expiry warnings, enrollment policy. Graph: LocalCertificate issuedBy / references
  Template, EventLog and LocalStore observations, template-cache observations on Template entities.
- Lab (standard user): both Lifecycle logs readable; origins of both machine certificates match the lab facts. 2 adversarial rounds.
- Tests: `tests/LocalEvidence.Tests.ps1` (10). Next: WP5 GUI drill-down (G1, G2, G4).

## WP5 (2026-11-22): GUI drill-down (G1, G2, G4, G5) - DONE
- `src/Gui/GuiEntity.ps1` (pure view models): graph index, object details (what it is and why it matters per type, properties, host identity,
  "where this exists" with the expected-but-missing places in their own amber block, related objects both ways, findings, breadcrumbs, Back),
  Objects list (worst-status and missing pills, needs-attention flag), filter, type choices, trail steps, map item -> object mapping.
- Window: new Objects page (Ctrl+5, grouped by type, search, type filter, "only objects that need attention"); `EntityPane` template; every
  details pane (Findings, Discovery map, Objects) routes `ent:` / `crumb:` / finding / Back / Copy through `Invoke-MspkiGuiPaneCommand`;
  findings and map items list their objects; KPI tiles open the Objects page for their type; CA cards open their CA. A live run reads the
  graph back from results.json. Endpoint names are shown decoded (%20 -> space); ids are unchanged.
- New fixture `tests/fixtures/demo-results-v2.json` (format 2, example.test only, built from the demo fixture by the module's own graph
  builder). Lesson: the builder adds THIS computer as a host, so the generator must set `$env:COMPUTERNAME` to the fixture's name first
  (caught by the LAB-FACTS grep before any commit).
- Tests: `tests/GuiEntity.Tests.ps1` (9), a new window test in `tests/Gui.Tests.ps1` (Objects page, tiles, cards, panes, trail, Back).
  Snapshots 32-33 and 70-74 cover the new views. Pester 5.7.1 is at `C:\ClaudeCode\tools\pester571` (not on this user's module path).
- Full suite 884 passed, 0 failed. Open: one earlier full run had 10 LocalEvidence failures with empty messages that did not repeat (file
  alone, files in order, and a second full run all pass): watch for a flaky test there.
- Next: WP6 PKI Services page (G3). Then WP7 polish (minimum size of the Objects page and the details pane not yet judged).

## WP6 (2026-11-22): PKI Services page (G3) - DONE
- `Get-MspkiGuiServiceSection` (`src/Gui/GuiEntity.ps1`): one card per kind (Web Enrollment, CES, CEP, NDES/SCEP, OCSP, Intune Certificate
  Connector) with a plain-language note, every instance (answers or only named, confidence, host, evidence, worst finding), the findings of
  the kind and "what this run can see". States kept apart: N found / named, not confirmed / not found (looked, nothing there) / cannot be
  checked from here / not checked in this run. When a kind was not found where the run could look but other places could not be checked
  (Intune on the NDES host), the card says so. A service's details pane uses its kind's note.
- Window: PKI services page (Ctrl+6), services and findings open in the pane on the right (`Open-MspkiGuiServiceItem`). Snapshots 80-82.
- Found: `@($list)` on the GUI's generic row list throws "Argument types do not match" in Windows PowerShell 5.1; pass rows through the
  pipeline. A load error in snapshot mode opens a modal message box and the snapshot waits for it (pre-existing behaviour).
- Lab check (normal user via `runas /trustlevel:0x20000`): Web Enrollment on the root CA host (HTTP 403, Inferred), no CES, no CEP, NDES
  Confirmed, OCSP answers but no certificate names it (Warning), Intune not on this computer and not checkable on the NDES host: all match.
  NOTE: this Claude terminal runs at High integrity (IsAdmin true), not as a normal user; normal-user runs need the filtered token.
- Tests: services states in `tests/GuiEntity.Tests.ps1`, the page in the window test; full suite 885 passed, 0 failed. (The NDES path
  rule test caught the Web Enrollment path in a GUI note; the note now names the service, not the path.) Next: WP7 GUI adversarial polish.

## WP7 (2026-11-22): GUI adversarial polish - DONE (PASS in round 2)
- Round 1 (8/8/8/9/7/8/8/8/7/7): duplicated host facts, a tall note box, redundant/orphan breadcrumbs, a state line broken at a switch name.
  Round 2 (8/8/8/9/8/8/8/8/8/8, PASS) after also capping card prose at 880 px on ultra-wide screens. Details in `docs/GUI-DESIGN.md`.
- Breadcrumbs now show from the third object and list the objects before the current one; Back always goes one step.
- Next: WP8 ready for audit (normal-user lab run with the filtered token, discriminator check against the lab facts, README/TESTING).

## WP8 (2026-11-22): ready for audit - DONE
- Normal-user lab runs (filtered token, IsAdmin false): exit 6, 99 findings. Discriminator check against the private lab facts, 2 rounds:
  no false positive or false negative found; LDAP-only AIA/CDP, the TLS reset on the root CA host, the dead SAN alias, the OCSP responder
  that nothing names, the DCOM permission test case, NDES (Confirmed) and the Intune connector (not checkable on the NDES host) all match.
- Fixed (unclear explanation): the AD-container "current/historical split" warning said "2 CA certificates but 1 of them are current";
  it now says one is current and which one could not be placed, and its note no longer claims the CA could not be read when it was.
- README (Objects, PKI services, known limitations) and docs/TESTING.md (checks 6-8) updated. ROADMAP: every work package DONE.
- Open: this Claude terminal runs elevated (High integrity); normal-user runs were made with `runas /trustlevel:0x20000`. One full test run
  earlier today had a flaky LocalEvidence failure that never repeated.

## Audit 2 after WP1-WP8 (docs/AUDIT-2.md) - done, no code changed (886 tests pass)
- Whole-project audit at commit `50a26a2`: 2 High, 14 Medium, 19 Low, each with file and line. Two defects confirmed at runtime
  (a 3xx with redirects off is recorded as "no answer"; the retrieval-order check misses URLs spelled differently in the certificate).
- High: Freshest CRL links in unverified downloaded CRLs become leads (LDAP binds to any forest-zone name); ESC3 ignores schema
  version 1 targets. Several Medium false Pass / Confirmed results survive because unit tests compare a value with itself.
- No real names or personal details in the tree or the 39 commits (also checked against the private lab facts, counts only).
- Next: fix in the order at the end of AUDIT-2.md, each with a test that fails on today's code.

## Audit 2 Batch A, H1 (2026-11-22): CRL links and LDAP binds - DONE (901 tests)
- Freshest CRL links are followed only from CRLs whose signature verified with a discovered CA certificate; leads carry a trust
  level (Authoritative / Verified / Unverified). LDAP binds go only to the selected DC, a forest DC (new: server objects under
  CN=Sites, one subtree search) or a forest-zone host named by trusted evidence. CLAUDE.md rule 4, REQUIREMENTS 4.2, README updated.
- Red then green: `tests/Audit2.Security.Tests.ps1` (H1 blocks). Normal-user lab run: 99 findings, exit 6, no difference from the
  WP8 baseline; 2 forest DCs read; all LDAP locations still read.
- Next: M10 (PFX), M9 (redirects/TLS), H2 (ESC3), M11 (template confidence). Fix log in docs/AUDIT-2.md.

## Audit 2 Batch A, M10 (2026-11-22): no key from downloaded bytes - DONE (906 tests)
- Certificate bytes are loaded only in `src/Model/Certificate.ps1`: content type first (`GetCertContentType`), only Cert and
  PKCS #7 are loaded, PKCS #12 / PFX is refused before any object exists; `EphemeralKeySet` where available. AIA and NDES readers
  use it; Hygiene forbids key-persisting flags and certificate loading elsewhere.
- Red then green (red shown in a worktree of the H1 commit: one key file per PFX load). Lab run (normal user): 99 findings, exit 6,
  no difference from the baseline. Next: M9.

## Audit 2 Batch A, M9 (2026-11-22): redirects and TLS to undiscovered hosts - DONE
- A redirect is followed only to the request's own host or a host trusted evidence named (`Test-MspkiTrustedLeadHost`); other
  targets are recorded (`RedirectNotFollowed`, evidence) and never contacted; the separate TLS handshake obeys the same rule.
  An AIA/CDP location that redirects to such a host is a Warning naming the target, not a download failure.
- Test helper fix: an issued test certificate is clamped to its issuer's validity (the old race failed LocalEvidence.Tests in
  about half of the runs). Runner note: a loopback server runspace can keep a finished test process alive; force-exit after results.
- Red then green (M9 block in tests/Audit2.Security.Tests.ps1). Lab run (normal user): 99 findings, exit 6, no difference.

## Audit 2 Batch A, H2 (2026-11-22): ESC3 counts schema version 1 targets - DONE (921 tests)
- Schema version 1 templates (the default User template) are ESC3 targets; every condition is required on both templates
  (agent: no signatures; target: no approval, client authentication, agent principals may enroll).
- Red then green: "Audit 2 H2" block in tests/TemplateSecurity.Tests.ps1 (default-forest model, positive and negative cases).
  Lab run (normal user): 99 findings, exit 6, no difference (the lab has no broad agent template). Next: M11.

## Audit 2 Batch A, M11 (2026-11-22): template confidence - PARTIALLY DONE (927 tests)
- Template review findings are never Confirmed while effective access is not computed (now Referenced, with the reason in the
  evidence); Deny ACEs for a containing well-known group (Everyone, Authenticated Users) make a match an Inferred review item.
- Red then green: "Audit 2 M11" block in tests/TemplateSecurity.Tests.ps1. Lab run (normal user): 99 findings, exit 6, no difference.
- Open from M11: the ESC4 single-attribute WriteProperty rule (Batch B). Batch A is complete; next is Batch B (AUDIT-2.md order).

## Audit 2 Batch B, M1 (2026-11-22): AIA serving the old CA certificate - DONE (929 tests)
- Identity with a known CA certificate counts as proof of the key only when no referencing certificate is known; with a
  referencing certificate its signature must verify (KeyMismatch otherwise). Red then green: "Audit 2 M1" in tests/Audit2.Results.Tests.ps1.
- Next in Batch B: M2 (CES/CEP 401/403/3xx), M7 (GUI Inferred), M4, M5, M3, M6, M8, M12, M13, M14, fixture rename, Lows.

## Audit 2 Batch B, M2, M7, M4, M5, M3 (2026-11-22): DONE (951 tests)
- M2: CES/CEP 401/403 is AuthRequired and a 3xx is Redirected (Information, Referenced), never Confirmed. M7: the services page says
  "Something answers (not confirmed)" for Inferred services; "N found" counts only Confirmed ones. M4: retrieval order compares
  normalised URLs per scheme from per-URL outcomes (Usable/Failed/NotTested). M5: a redirect that is not followed keeps its
  status and Location. M3: CRLs up to 64 MB are read; larger ones are Information / SIZE_LIMIT, not Fail.
- Red then green for each (tests/Audit2.Results.Tests.ps1, EnrollmentServices, GuiEntity). Fix log in docs/AUDIT-2.md.
- Next: M6 (GUI crash safety), M8 (status codes), M12, M13, M14, fixture rename, then the Lows. Lab run after M8/M12.

## Audit 2 Batch B, M6, M8, M12, M13 (2026-11-22): DONE (984 tests); lab check after items 1-8
- M6: GUI catch-all (Dispatcher and AppDomain) logs, shows one message, keeps the window alive and cancels a run cleanly; a throwing timer
  tick no longer stops the timer. M8: one status code per cause (RPC_FAIL, RETRIEVAL_ORDER, CONTENT_MISMATCH, ENROLLMENT_FAIL, CHAIN_INVALID,
  SIZE_LIMIT; docs updated). M12: member accounts of NDES groups and gMSAs are entities (memberOf, mayUse) and identify the hosts they name.
  M13: both entry points detect Constrained Language Mode first and stop with exit code 5 and a plain explanation.
- Lab run as a normal (non-elevated) user after items 1-8: 99 findings, exit 6, the same set and shape as the baseline and as the lab facts
  (LDAP-only AIA/CDP warnings, unreferenced OCSP responder, filtered or reset HTTPS, NDES confirmed, 12 constructed CEP/CES candidates silent).
  No new Fail or Warning, no new false positive or negative. The services page now says "Something answers (not confirmed)" for the Web
  Enrollment path that answers 403 and "1 of 6 service types confirmed" (it said "found" before).
- Next: M14 (tests that hide bugs), the fixture rename to neutral names, then the Low items.

## Audit 2 Batch B, M3-M14 and the Low items (2026-11-22): DONE (1029 tests)
- Every Medium finding is fixed (M8 with two items explained); the last open part, M11's ESC4 attribute rule, counts only writes that can
  change what a certificate may be used for (schema IDs read from the lab schema). Fixture host names are neutral (scep-gw01...).
- Lows: L1, L12-L15 (limits recorded, runspaces disposed, cancel keeps discovery, report opens only interactively), L2-L9, L11, L19 fixed or
  decided; L10, L16, L17, L18 explained in the Fix log (docs/AUDIT-2.md, "Fix log: Low items").
- Lab run after the Lows: a regression of my first L7 change (explicit LDAP authentication type) showed only in the lab (exit 5, 18 findings).
  Fixed and covered by a live-directory regression test; the lab is back at 99 findings, exit 6, as in the baseline. Lesson recorded: after
  any change to a directory or network read, run the lab, because the unit tests mock those reads.
- A local pre-commit check against the private lab facts now exists outside the repository (an untracked git hook).
- Next: the verification audit.

## Audit 2 verification (2026-11-22): docs/AUDIT-2-VERIFY.md, no code changed
- Every Fixed item was checked in the code, and its tests were run against the parent commit's code (behavioural versus signature-only
  red recorded). Full suite at f8ed721: 1029 passed.
- Verified: H1 (CRL path), M1-M2, M4-M7, M9-M13, the Lows claimed. Partly: M8, M14. Regressed: H2 (ESC3 shared-principal check misses
  Authenticated Users / Everyone agents; a schema 2 case that matched before no longer does). M3 has a small AIA side effect.
- New: N1 (High) a forged AIA certificate with the real CA key is Pass/Confirmed and its LDAP link reaches a bind; N4-N7 Low/nit.
- Next: fix N1, then N2 (H2), then N3-N7.

## Audit 2 verification fixes, Batch D (2026-11-22)
- N1: a downloaded CA certificate is trusted (used as an issuer, links followed) only as an exact SHA-256 copy of an AD/CA certificate,
  or when its own signature verifies with a trusted CA key; a self-signed root needs both its self-signature and an exact copy. Public-key
  match alone is never enough; non-CA certificates are never issuers. Forged self-signed roots are Fail / SIGNATURE_INVALID.
  Tests: tests/Audit2.Verify.Tests.ps1 (N1). Lab: 99 findings, exit 6, unchanged. Fix log 2 in docs/AUDIT-2-VERIFY.md.
- N5: the forest DC list counts a server object only with an NTDS Settings child AND a DNS SRV record (_ldap._tcp.dc._msdcs.<domain>,
  DC locator as fallback); excluded objects are one Information / STALE_REFERENCE finding and never get a bind. -SkipNetwork skips the
  DNS lookup. Lab: 2 DCs counted, 0 excluded, 99 findings, exit 6.
- N6: every directory search sets ReferralChasing = None; a referral (0x8007202B) is a Warning with evidence, never a second bind. Disposal
  after a failed bind no longer hides the first error. Credential harness added (tests/CredentialHarness.ps1). Lab: 99 findings, exit 6.
- H2 regression (N2): ESC3 shares principals when either broad group contains the other (Everyone ⊇ BUILTIN\Users ⊇ Authenticated Users
  ⊇ Domain Users / Domain Computers), whichever template they sit on; probes A, B, D fire again, 11 negatives stay silent. Lab unchanged.
- N8 (new): the LDAP host gate got the forest domains and DC list nested in one string (a second @() around "return , @()"), so the H1 DC
  rule never applied and multi-domain forests refused every named forest host (failed closed). Lists now passed as they are. Lab unchanged.
- Item 5: tests/CredentialHarness.ps1 records binds, HTTP and TLS; tests/Credential.Behaviour.Tests.ps1 proves no bind for a forged
  certificate, an unverified CRL, a referral or a stale DC. Against 9b43bb1: 3 of 4 red on behaviour (stale DC passed by the N8 accident);
  with the two N8 lines corrected, 4 of 4. Full suite 1071 passed.
- Next (Batch E): N3 (AIA download above 10 MB), N4 (CES/CEP 200 on a word match), N7 (hygiene test gaps, one store open).

## Audit 2 verification fixes, Batch E (2026-11-22)
- M8 remainder: the Unreachable class is named by error number (DIRECTORY_UNAVAILABLE, RPC_FAIL, NETWORK_PATH_FAIL), an unclassified LDAP
  error is DIRECTORY_ERROR, a Configuration NC built from the name is DC_NOT_FOUND; RETRIEVAL_FAIL stays only where the number says nothing
  (explained in Fix log 2). N3: an AIA answer above 10 MB is Fail / SIZE_LIMIT naming the real limit. N4: a 200 from CES/CEP is Confirmed only
  for a WSDL, a SOAP envelope or enrollment XML, otherwise Inferred. N7: tighter hygiene patterns plus AST scans; every store opened
  OpenExistingOnly. M14: the history scan covers author and committer, messages, paths and the content of every commit, counts only.
  M4: a behavioural test that is red on the old result (Skipped, Skipped, false Pass), not on a missing function.
- Lab (normal user) after the M8 remainder, N3 + N4 and N7: 99 findings, exit 6, identical histograms. Full suite at the end: 1143 passed,
  0 failed, 1 skipped.
- **Open issue (owner decision):** the public repository's history still contains lab names in the content of older commits (private-list check:
  2 of 19 names, 47 of 78 commits; HEAD is clean). Removing them needs a history rewrite and a force push.
- Next: the verification of Batch E.

## Audit 3 verification (2026-11-22): docs/AUDIT-3-VERIFY.md, no code changed
- Fix log 2 items checked in the code and run against their pre-fix commits; all reproduce (behavioural red where claimed). Full suite at
  64ac786: 1143 passed, 0 failed, 1 skipped. The M14 committer self-test does not separate old from new logic (N14). History names still open.
- Credential safety end to end: verified; no bind or credentialed request can be steered by an unverified object. One plain-HTTP answer
  can stop the endpoint stage with a file:/ftp:/ldap: redirect (N9). The TLS chain engine contacts certificate-named hosts anonymously (N13).
- ESC3 on the lab's default templates: correct for every broad-agent case; any Deny ACE (even Delete) silently removes the match (N10).
- Next: fix N9, then N10, N11 (SIZE_LIMIT counted usable outside the forest), N12 (local certificate URLs garbled), then the nits.

## Batch G, steps 1-4: standing directives, naming scheme, Fix log 3 (N9-N15), local name guard - done (1186 tests)
- `CLAUDE.md`: standing directives (GUI-only users, no lab names in files or history, lab access is observation only, every non-passing finding
  explains itself, research is encouraged but never copy code). `docs/NAMING.md`: the generic naming scheme. The real-to-generic map is only in
  `C:\ClaudeCode\private\NAME-MAP.txt` (never committed); the M14 history check now accepts that file (text left of `=>`).
- Fix log 3 in `docs/AUDIT-3-VERIFY.md`: N9 (non-HTTP redirect is evidence, per-URL guard), N10 (a Deny counts only when it covers the right; the
  summary names a suppressed rule), N11, N12, N13 (documented as a limit), N14, N15 (leads Unverified by default), the leftover test key removed and
  a baseline/leftover test pair added. Each fix is red on the old behaviour, green now. Non-elevated lab run: same 99 findings, same tally, 0 stage errors.
- Local hooks (not committed): `pre-commit` and `commit-msg` call `C:\ClaudeCode\private\precommit-namemap.ps1`, which blocks a real name in staged
  content, paths, message or identity; tested with planted names in all four places.
- Step 5 (history clean-up) is paused at 5b/5c for an owner decision. Done: everything committed and pushed; a mirror backup was taken outside the
  repository. Finding: the whole reachable history, and a fresh clone from the public repository (92 commits), hold 0 names from the full private
  name map (content, paths, messages, identities). The "2 of 19 names in 47 commits" of the audits are the bare short names `ndes01` and
  `ndes01-mscep-ra` (47 of the 84 commits at the audited commit), which `docs/NAMING.md` uses as generic names. A rewrite would change nothing unless
  the owner decides those two are lab names; then NAMING.md changes and 47 commits are rewritten.
- Step 5 CLOSED (2026-11-23, owner decision): `ndes01` and `ndes01-mscep-ra` are acceptable generic names. No history rewrite, no repo recreation.
  The mirror backup stays in `C:\ClaudeCode\private\`; the local name-guard hooks stay as they are. Batch G is closed.

## Batch H, step 1: "Probable causes and next steps" for every non-passing finding (2026-11-22)
- Research: Microsoft Learn, Tech Community / AskDS, SpecterOps and Certipy pages were fetched or searched (RPC/DCOM, CRL/AIA/delta, OCSP, CES/CEP, NDES, Intune, TLS, NTAuth, ESC1-16,
  CA renewal, time skew). 42 sources with how far each was read and the date: `docs/KNOWLEDGE-SOURCES.md`. Paraphrased only; nothing copied.
- Knowledge base (data only): `src/Knowledge/Diagnosis.psd1` (sources, a default topic per status code, ordered rules) and five `Diagnosis.Topics.<Area>.psd1` files (120 topics: ranked causes, read-only
  checks, fixes marked as PKI-owner actions). It is split because `Import-PowerShellDataFile` refuses a data file above a node limit (one 170 KB file failed between 98 and 119 topics).
- Engine `src/Model/Diagnosis.ps1`: topic by rule then status code; causes ranked by the knowledge order plus signals from the finding's own text, evidence and layers; `Basis` says whether anything
  observed separated the causes ("Observed") or the order is only how common each is ("Typical"). Added to results.json (`Diagnosis` per finding), the HTML report (plain-text sources, no link) and the GUI details pane.
- Tests: `tests/Diagnosis.Tests.ps1` (322): every schema status code has an entry, every topic is complete and cited, no check is a write, ESC1-16 covered, rule routing, ranking, round trip, HTML, GUI view model.
  Hygiene: `Diagnosis*.psd1` may name certutil in advice text; public documentation hosts allowed for the source addresses. CLAUDE.md clarified.
- Next: adversarial check against the lab (normal user, max 3 rounds), then ROADMAP and the full suite. Round 1 on the saved lab result already fixed two rankings (NTAuth/AIA leftover versus renewal; a timeout is not proof of a missing role).

## Batch H, step 2: adversarial check against the lab (3 rounds) and honest wording (2026-11-22)
- Normal-user run on the lab: 99 findings, exit 6, identical tally; all 27 non-passing findings carry the section (the others are all-clear Information/Pass). Details (sanitised) in `docs/RESEARCH.md`.
- Round 1: NTAuth-versus-AIA now ranks "earlier installation" first on the tool's own evidence (lifecycle Unknown) instead of "renewal"; Web Enrollment no longer reads a timeout as proof of a missing role.
  Round 2: signals no longer see Notes/Remediation (boilerplate was shown as an observation); "Most likely" only when something observed backs that cause, otherwise "Most common"; CES Kerberos cause needs a 401.
  Round 3: every top cause matches the lab facts; no overclaim left.
- Docs: README, TESTING (step 9 of the click-through), ROADMAP (WP9), RESEARCH. Tests: `tests/Diagnosis.Tests.ps1` 325.
- Next: GUI program (a "what to do" overview over all findings, copy-the-checks, Observed highlighting). Open: the PTR, template and KRA topics are "Typical" (nothing observed separates the causes).

## GUI program, design (2026-11-23): demo world, experience design, upgraded rubric, demo site plan, work packages
- Batch G closed (Step 5: `ndes01` names accepted as generic). Demo world `docs/DEMO-WORLD.md`: **Alcyone Orbital Systems** (`alcyone-orbital.example`),
  the lab's PKI structure with invented names. "Halcyon" was dropped after a web check: a well-known security vendor uses it. CLAUDE.md, NAMING.md and the
  hygiene scan allow the world's three `.example` domains for docs, screenshots and the demo; any other `.example` name fails; tests keep `example.test`.
- `docs/GUI-EXPERIENCE.md` (personas, journeys J1-J6 with targets, pages and one drill-down pattern, features must/should/could, honest score model, motion
  tokens, feasibility in PS 5.1 WPF), `docs/GUI-DESIGN.md` §6 (fixed rubric: A1-A10 visual, B1-B5 usability, C1-C4 delight), `docs/DEMO-SITE.md`
  (generator = the real module with only the I/O boundary replaced; static site; Pages workflow), ROADMAP GX0-GX11 and DS1-DS8 with acceptance criteria.
- Open: DS2 needs an owner decision (a developer-only tool that generates throw-away keys to sign the world's certificates and CRLs). Next: GX0 prototype.

## GX0 (2026-11-23): mission-control Overview + discovery map prototype - DONE (PASS in round 2)
- `src/Gui/GuiMission.ps1` (pure: health score per docs/GUI-EXPERIENCE.md §6, "What to do next" grouped by diagnosis topic, map model, column layout,
  build timeline) and `src/Gui/GuiMapView.ps1` (WPF: score ring, area bars, map canvas, one Storyboard; reduced motion = final state at once). Loaded by
  `GuiApp.ps1`. Overview hero = ring + headline + top 3 actions + area bars; full-width map below; area bars filter Findings by area; data colours in Theme.xaml.
- Demo-world sample `demo/world/alcyone-mixed-results.json` (hand-made: the example.test demo results renamed; DEMO-WORLD says so). `-Snapshot` adds build
  frames at 300/1250/2100 ms (`05-build-*`, `06-build-map-*`) and `12-summary-map`. Two discriminator rounds logged in GUI-DESIGN §7; lessons in GUI-EXPERIENCE §11.
- Tests: `tests/GuiMission.Tests.ps1` (16); the window test also checks the names used in GuiMapView.ps1.
- Open: the map replays the finished graph (live build needs GX1 engine events); 1920 x 1080 frames need a larger screen than this session's; next is GX1.

## Owner decisions applied (2026-11-23)
- The Alcyone Orbital Systems rename is approved (the demo world stays as in `docs/DEMO-WORLD.md`). DS2 is approved as a developer-only tool: CLAUDE.md has the new
  section "Developer-only tools (`tools\dev\`)" (keys in memory only, only public certificates and CRLs committed, PowerShell 7 or OpenSSL allowed for the developer, fixed demo clock).
  `tests/Hygiene.Tests.ps1` enforces it: `src\`, the entry scripts and `demo\` never reference `tools\dev\`; no private-key file type or PEM private-key block is in the repository.
- Snapshots render off-window at a fixed size: `Set-MspkiGuiSnapshotLayout` (Measure/Arrange at exactly Width x Height, content drawn through a VisualBrush on the window background),
  `-SnapshotWidth/-SnapshotHeight` now mean the frame size (1920 x 1080 works on this 1386 x 788 VM), `-SnapshotMinimum` renders at the window minimum. Tests: exact PNG size, minimum, 3000 x 2000.
- Next: GX1 (engine events for the live map).

## GX1 (2026-11-23): engine events for the live map - DONE
- `-Control` now also queues `Entity` (id, type, name, parent ids), `Relation` (from, type, to) and `Probe` (Start/End, keyed by endpoint id or host id, with the outcome) items:
  `src/Model/RunControl.ps1` (`Send-MspkiGraphEvent`, `Send-MspkiProbeEvent`, `Send-MspkiLeadEntityEvent`), `Add-MspkiEntity -Parents`, probes in `Probes/NetworkProbes.ps1` and `WebProbes.ps1`.
  Without a control nothing is queued; a test proves the graph built with and without one is identical (the CLI results.json is unchanged). Format in `docs/DATA-MODEL.md`.
- Lab (normal user, read-only): 100 of 100 entities and 122 of 122 relations announced, none twice; all 100 before the last stage ended (first version had 88: CES/CEP endpoints are
  only in the final pass, so the lead registry's endpoints are now announced early, announce-only); 26 probe starts, 26 ends; run time 19.5 s with and 19.4 s without a control (limit 5 %).
- Tests: `tests/RunEvents.Tests.ps1` (9). Full suite: 1575 passed, 0 failed, 1 skipped, 163 s. No GUI change, so there is no new snapshot to judge (rubric pass skipped; the next package uses the events).
- Next: GX2 (mission-control Overview, production quality; the running state becomes the live map fed by these events).

## GX2 (2026-11-23): mission-control Overview, production quality - DONE (PASS in round 2)
- The running state is the live mission control (no separate panel): same hero (progress ring, what is being checked, found so far, Cancel / View live log), neutral area rows, and the map fills
  from the engine's Entity / Relation / Probe items (`Add-MspkiGuiLiveItem`, `Get-MspkiGuiLiveMapModel`, `Update-MspkiGuiLiveMap`: redraw at most twice a second; new nodes fade in 280 ms, a node pulses while its probe runs, at most 6).
  When results arrive the map is not built again; its health colours settle. Engine: events carry the few display properties; the lead registry's endpoints and who references them are announced early (announce-only).
- Finished state: headline sentence (`Get-MspkiGuiHeadline`: "N actions need attention. Most urgent: ..."), 5 actions with "All N actions" / "Show fewer" in place, the ring opens the Findings page filtered to what lowers the score,
  "How is this scored?" is a themed popup, "Top issues" removed (it repeated the actions). Score bands, cap, partial and no-CA are covered by tests.
- Snapshots: width-dependent rules (compact navigation, tile columns) follow the fixed render width and the fixed size is the content's own size, so 1080 x 700, 1360 x 860 and 1920 x 1080 frames are faithful on this 1386 x 788 VM; live frames `03a-d`, `03e-live-motion`.
- Tests: Gui 39, GuiMission 32 (+16), RunEvents 10. Round 1 found a snapshot defect of mine (frames cut at minimum size), a Windows message box, and unseen motion; all fixed (GUI-DESIGN section 7).
- Next: GX3 (guided troubleshooting walkthrough, Observed highlighting, copy the checks, mark as checked).

## GX3 (2026-11-27): guided troubleshooting walkthrough - DONE (PASS in round 2)
- Details pane: "What to do about it" right after "What was found": what it means, causes ranked (a 3 px accent strip and "Observed in this run" when the run saw evidence),
  each read-only check on its own row with a copy button and a "mark as checked" box, "Copy all checks", the fix with its owner and a copy button, sources with a copy button.
  Copy buttons answer with a check mark for 1.4 s (also the pane's main Copy). `src/Gui/GuiState.ps1`: marks kept in `<run>\gui-state.json` only when the run folder is
  inside the output folder (otherwise in memory, and the pane says so); every write goes through `Test-MspkiGuiPathInside`; hygiene allows this one writer.
- J3: Overview action -> finding with the walkthrough in view -> copy a check = 2 clicks. The pane never runs anything: `tests/GuiWalkthrough.Tests.ps1` (16) checks by AST that the
  pane handler only calls the clipboard and named window helpers. Snapshots `23-walkthrough`, `24-walkthrough-causes`, `25-walkthrough-checked`; lab run (normal user) under out\ only.
- Fixed in passing: README and TESTING had a carriage return where a backtick-r had been eaten (`results.json`, `report.html`).
- Next: GX4 (Ctrl+K command palette, keyboard-first paths, in-app toasts replacing the Windows message boxes).

## GX4 (2026-11-27): Ctrl+K command palette, keyboard-first paths, in-app toasts - DONE (PASS in round 2)
- `src/Gui/GuiPalette.ps1` (pure): pages, the command-bar commands (only those available now), objects by name and findings by text; every word must match; title starts
  first, then word starts, then anywhere; stable order. Window: an overlay with a dimmed backdrop, a search box and a virtualised list; Enter opens, Esc closes and returns
  the focus, Tab stays inside. Palette commands click the same buttons the command bar has.
- All shortcuts in `Invoke-MspkiGuiShortcut` (Ctrl+K, F5, Esc, Ctrl+1..6, Ctrl+F, Ctrl+O, new F6 / Shift+F6 regions, Alt+Left back). Toasts (`Show-MspkiGuiToast`) replace the
  Windows message boxes once the window is shown (at most 3; 5/8/12 s by tone; pause on hover; X to dismiss; screen-reader live region); "Run finished", "Run cancelled", "Export finished".
- Found and fixed: Windows PowerShell 5.1 throws "Argument types do not match" for `@($list)` of the window's row list in one binder path; the palette index takes `.ToArray()`.
  A failure while opening results before the window shows still falls back to a message box (that is how the hang showed up in the first test run).
- Tests: `tests/GuiPalette.Tests.ps1` (12), `tests/GuiKeyboard.Tests.ps1` (9: real window off-screen, keyboard-only replay, open time under 100 ms, toasts).
- Next: GX5 (themes: every brush a DynamicResource, dark and light following Windows, high contrast, reduced motion, contrast test).

## GX5 (2026-11-27): themes (dark and light following Windows, high contrast, reduced motion) - DONE (PASS in round 2)
- Colours moved to data files `src/Gui/Palette.Light.xaml` and `Palette.Dark.xaml` (66 keys each, same keys); Theme.xaml and MainWindow.xaml refer to them only as
  DynamicResource (no StaticResource B.*, no fixed colour except the header role badge, the palette backdrop and shadows). High contrast: the same keys mapped to SystemColors.
- `src/Gui/GuiTheme.ps1`: choice Auto (follow Windows: one read of AppsUseLightTheme, plus SystemParameters.HighContrast, every 2 s), Light, Dark; high contrast always wins;
  live switch from the title-bar button or Ctrl+K "theme"; `-Theme` on Start-MspkiHealthCheckGui.ps1 (also for snapshots). Reduced motion: no Storyboard, no animation, no popup fade.
- Found: WPF's own control styles (TabControl, TabItem, ListBox, DataGrid, ...) set the system text colour, which the light theme hid. Each now sets the theme colour.
- Tests: `tests/GuiTheme.Tests.ps1` (12: same keys, every key used exists, no static or fixed colours, WCAG pairs in both palettes, theme choice, high-contrast mapping,
  live switch in the window, reduced motion). Gui.Tests merges the light palette when it loads Theme.xaml alone.
- Next: GX6 (map page: full-page canvas, zoom and pan, clustering, hover "Where this exists").

## GX6 (2026-11-27): full-page Discovery map and the owner's map review - DONE (PASS in round 2)
- `src/Gui/GuiMap.ps1` (pure, moved out of GuiMission.ps1 and rewritten without pipelines): the map model with an "issuer not confirmed" link (or an "Unknown issuer" node) for
  every orphan CA, path health on links (failing red dashed + cross marker, warning amber + marker), plain-word link texts, median sweeps that order each column (crossings on
  the demo world 12 -> 0, asserted), order-keeping placement, the page views (status, type, CA focus, only problems with the path as context, search marks, groups of a host's
  addresses above 120 nodes), keyboard neighbours, zoom arithmetic, "Where this exists" hover text, and `Invoke-MspkiGuiMapJob` (the same job inline or in the worker).
- `src/Gui/GuiMapPage.ps1`: a background runspace computes model, view and layout; the window draws and builds animations in slices of about 20 ms on a new canvas (no flicker).
  The page: Map | Tree switch, search (dims), filters, CA focus, only problems, zoom (Ctrl+wheel, Ctrl +/-, Ctrl+0, slider, buttons), pan (drag, wheel, Shift+arrows), minimap,
  arrow keys between nodes + Enter, Esc clears search then filters, selection on the pane's trail (Back / Alt+Left), groups expand on click or Enter, replay, PNG export
  (`Export-MspkiGuiMapPng` in GuiState.ps1: the run folder inside out\, else out\ itself). Overview: same visuals, map capped at 560 px with "Open the whole map".
- Owner items 7-9: one icon table and a term list in GUI-DESIGN sections 8 and 9 (banner "Action needed" now the circled cross, days-left pills a clock, failure toasts the
  cross); an earlier run is "Showing an earlier run" with the info icon; the banner says when and where, with "Run now"; Open report follows report.html (or
  <name>-report.html) beside the loaded file and is re-checked when the window is activated.
- Measured (this VM): 500-object estate grouped view 91 ms and layout 67 ms (best of five, pure; acceptance < 300 ms; ordering sweeps stop when they bring no gain);
  model about 340 ms in the worker; map work on the UI thread in 15 ms slices: 74 ticks, 95th percentile 19 ms, worst 39 ms in the window test; page switch 58-69 ms
  (budget 150); pan or zoom 0.25-0.4 ms per step; palette open under 100 ms (GX4 test, unchanged). The first calls of the drawing code are compiled at start-up (warm-up).
  Ticks during which .NET ran a full garbage collection are counted apart; the window test asserts 99 % of the other ticks under 50 ms and the worst under 100 ms. Clean full
  run: 72 ticks, 95th percentile 18 ms, worst 25 ms. (Spikes of 54 and 197 ms seen earlier came while two of my finished test runs had not exited and held about 7 GB; the
  runner now exits explicitly.) Open for GX11: opening a results file parses it and fills the grids on the UI thread once (pre-existing, before GX6).
- Full suite: 1695 passed, 0 failed, 1 skipped, 183 s.
- Tests: `tests/GuiMap.Tests.ps1` (33: orphan CA, crossings, path health, link words, views, groups, keyboard, zoom, performance, export path, report path, and the real window
  on a generated 500-object estate: worker, slices, keyboard, Back, Enter on a group, Esc, palette, PNG export, tree); `tests/GuiMapFixture.ps1` generates LARGE estates (example.test).
- Next: GX7 (lifecycle timeline and interactive chain view).

## GX7 (2026-11-27/28): lifecycle timeline and chain view - DONE (PASS in round 2)
- Engine: Next CRL Publish is kept on the CRL entity (`NextPublish`; EntityGraph test). Lab run (non-elevated, under out\ only): both CRLs carry it.
- `src/Gui/GuiLifecycle.ps1` (pure, runs in the map worker): lifecycle model (countdowns from the run's time, never from today), the copy of each CRL at every address
  and at the CA, axis range, ticks and bars as star widths, each view's own CA status and "runs out first", the chain leaf -> root with each AIA/CDP/OCSP result and the
  link headings. `src/Gui/GuiTimelinePage.ps1`: Certificates / CRLs / Chain on one page (Ctrl+4; Run log moved to Ctrl+7), rows open in the details pane, Back syncs the
  selection, the axis leaves out labels that would be cut or crossed by the run's line and redraws on resize. Palette: page and tlcerts / tlcrls / tlchain.
- Details pane everywhere: property names in sentence case with acronyms (`Get-MspkiGuiPropertyLabel`), UTC times as "17 Nov 2026, 08:00 UTC", headings use the common
  name (`Get-MspkiGuiReadableName`; the DN stays in the properties).
- Demo: `tools/dev/New-MspkiDemoLifecycleSample.ps1` (developer-only, idempotent) adds CRLs to the hand-made mixed sample and writes the `expired-crl` and `renewal-drift`
  samples; snapshot frames 35-35f. Fixed: `@()` around a generic List property throws "Argument types do not match" in PS 5.1 (the job returns a plain array now).
- Measured: timeline job (model + 99 CRL rows, 300-object estate) 147-157 ms in the worker; rows on screen 9-10 ms of UI-thread work; switch to the Timeline 92-118 ms (budget 150).
- Tests: GuiTimeline 31 (model, countdowns, copies, axis, rows, per-view status, chain, link headings, budget, the real window), GuiEntity +3, GuiPalette for 7 pages.
- Full suite: 1737 passed, 1 skipped, 206 s (the one failure was a GX8 export added mid-run and removed; GX8 is not in this commit).
- Next: GX8 (finding Key, History page, compare two runs).

## GX8 (2026-11-28): run history and compare two runs - DONE (PASS in round 2)
- Engine: every finding gets a deterministic `Key` (`src/Model/FindingKey.ps1`, after the diagnosis is added): k1- + SHA-256 of category, status code, rule (knowledge
  topic), target and endpoint; the order tells duplicates apart; the status is not in it. Results written before keep working (findings paired by what they are about).
- `src/Gui/GuiHistory.ps1` (pure, runs in the map worker; the worker imports the module the first time it reads a results file): run files one and two folders down (60
  newest), run summaries (score, counts, finished, -SkipNetwork), `Compare-MspkiGuiRun` (pairs by Key, then by subject; new problems, changed worse/better, resolved or no
  longer reported, still open, objects added/gone by id, score per area, notes on what it cannot know), the comparison's view. Reading is stepped (250 ms of work per job,
  at least one file), so the list fills in while the worker stays free for the map; a worker failure is shown, never redone on the UI thread.
- `src/Gui/GuiHistoryPage.ps1` + History tab (Ctrl+7; Run log Ctrl+8): forest choice, score over time, runs newest first ("On show", "Did not finish"), Compare / Open per run,
  What changed opens on the run on show against the run before it (J4: one click, two for another run); a new problem opens its finding. Palette: page, histprev, histrefresh.
- Found and fixed: PowerShell variable names ignore case (`$root` replaced `[string]$Root`; `$new` would have replaced `$New`); two GUI files defined the same script variable
  (the Findings sort order changed) - a test now forbids it; `[bool]'False'` is true (yes/no values read as true/false or text). CRLs view glyph is now the CRL glyph (E81C is History).
- Measured: compare of two 300-object estates (read + compare, worker) 366-386 ms; switch to History 19 ms; a big comparison on screen 19 ms of UI-thread work; the real lab
  history (54 runs, under out\ only) read in the background while the window stayed usable.
- Dev: `tools/dev/New-MspkiDemoHistory.ps1` writes a three-run demo history under out\demo-history (snapshot frames 36-36b).
- Tests: `tests/FindingKey.Tests.ps1` (3) + the e2e Key check in Discovery.Tests; `tests/GuiHistory.Tests.ps1` (17: run files, summaries, stepped reading, comparison,
  notes, plain words, long sections, rows and trend, performance, the real window: J4, Compare, finding opens, palette, F6, names, UI budget; GUI script-scope guard).
- Full suite: 1770 passed, 0 failed, 1 skipped, 201 s. Next: the Opus review checkpoint (GX9 is not started).

## Independent GUI review after GX8 (2026-11-28) - DONE (review only, no product code changed)
- `docs/REVIEW-GX.md`: 14 snapshot sets (Alcyone world + LARGE estate; light, dark, reduced motion; minimum, 1360 x 860, 1920 x 1080), per-page scores, J1-J4 walk, consistency audit, 49 defects (1 Blocker, 9 High), top 10 changes, plan changes for GX9-GX11.
- Blocker D-01: the walkthrough's "Observed in this run" pill shows for any hint (GuiView `[bool]$bt`), while the engine and the Overview need support >= 10.
- Snapshot method defects (D-07): partial / no-CA frames are captured before the map worker finishes; frames 31-34 render the History page.
- Next: GX8b consistency pass (D-01..D-28), then GX9.

## GX8b (2026-11-28): consistency pass after the independent review - DONE
- Every Blocker, High and Medium of `docs/REVIEW-GX.md` is fixed, most Lows and one Polish item too; §8 of that file lists each defect with
  its commit. Open for GX11: D-09 (Overview card centring; opening focused on one CA was tried and declined), D-34, D-46, D-47.
- Honesty (D-01): the diagnosis carries a per-cause `Supported` flag; "Observed in this run" appears only for supported causes, everywhere
  (pane, copied text, Overview, HTML report). One status vocabulary (D-03/D-14): "Could not check" (lock) for permission and support skips.
- New pure helpers with tests (`tests/GuiConsistency.Tests.ps1`): status key and words, finding title and qualifier, grid column plan, time
  formatter, check placeholders, plain grouped actions, run-error view; a guard that no GUI function is defined twice (a History helper had
  silently replaced a new one).
- Snapshot method (D-07): settles after the map worker, tree frames on the map page, `frames.csv` checked by the window test.
- Next: GX9 (Explain, Learn, glossary, tour, celebration) with the review's changes in ROADMAP.

## GX9 (2026-11-28): Explain mode, Learn page, glossary, tour, celebration - DONE (PASS in round 2)
- `src/Knowledge/Glossary.psd1` (data only, 33 terms keyed on the GUI-DESIGN §9 words and the Overview's acronyms); `src/Gui/GuiLearn.ps1`
  (pure: glossary lookup, Learn items = concept cards from the existing object notes + terms, tour stops, settings read, celebration rule);
  `Save-MspkiGuiSettings` in GuiState.ps1 (out\gui-settings.json only); `src/Gui/GuiLearnPage.ps1` (window: Learn page Ctrl+9, Explain mode
  toggle in the command bar, tour layer, celebration pulse + notice). Toasts can carry one action ("Take the tour").
- The tour is offered once in a notice after the first results (never starts by itself); Ctrl+K "Take the tour" and "Explain mode on or off".
- Tests: `tests/GuiLearn.Tests.ps1` (13: data-only glossary, §9 keys, J5 term coverage, no match inside words, Learn items, tour targets,
  settings guard, celebration rule, real window: explain budget < 400 ms, Ctrl+9, tour steps, settings file). Palette tests for nine pages.
- Next: GX10 (executive summary).

## GX10 (2026-11-28): executive summary - DONE (PASS in round 2)
- `src/Gui/GuiSummary.ps1`: one printable HTML page from the Overview's own helpers (score + band + "held down by" + partial note, areas, the
  first three actions with their honest cause wording, score over time when History has two scored runs, what was not checked, limits in
  the footer); "As of" and the earlier-run notice come first. Every value HTML-encoded; no script, no link, no external resource; A4 print CSS.
- Written by `Save-MspkiGuiExecutiveSummary` (GuiState.ps1): `.html` only, inside the output folder (the run's folder when it is inside).
  J6: "Executive summary" under the score ring (one click) or Ctrl+K "Executive summary".
- Tests: `tests/GuiSummary.Tests.ps1` (7, including the real window). Printed-page check: headless Edge render and PDF under out\ only.
- Next: GX11 (adversarial round, separate discriminator session) - see the open IDs in REVIEW-GX §8.

## GX11 (2026-11-28): adversarial round, builder's own - PASS in round 2; independent session pending
- Round 1 on the LARGE estate (dark, minimum) and 150 %: address targets now "host · file (HTTP)" in the grid and titles; layer chips hide when
  nothing was tested; the Error status is "check failed" everywhere (headline counts, grouped actions). Tests in GuiConsistency.
- Not done (needs the owner or a physical setup): an independent discriminator session (single-agent rule), real high-contrast and maximised
  frames, keyboard-focus frames (WPF draws focus visuals only after real key input). Open IDs: D-09 centring, D-34, D-46, D-47.

## GX11 open items and DS2 (2026-11-28)
- D-34 (map tree follows the pane's trail) and the rest of D-09 (Overview card opens on the CA columns, captions pinned) fixed and
  tested (b3ba5f1); REVIEW-GX §8 updated. D-46 and D-47 stay open (not cheap). Hygiene: a host match that continues into ".exa" is a
  cut-off reserved name in prose (the GX11 notes quoted "pki28.corp.exa..."), not a host.
- Full suite before that commit: 1831 passed; three timing budgets failed only while the runner held 10 GB (the suite took 672 s) and
  pass alone. Watch the runner's memory (see the Pester memory note).
- DS2: `tools/dev/demo-site/New-MspkiWorldPki.ps1` writes `site/world/pki` (15 certificates, 7 CRLs, `pki.json`; demo clock 20 Nov 2026
  09:00 UTC; keys in memory only). `tests/DemoGenerator.Tests.ps1` verifies each object with the engine's signature code by key id.
- Next: DS1 (clock and run-identity seams in the engine, the boundary list, the simulated boundary, the baseline world) and DS3.

## DS1 (2026-11-28): simulation boundary and the baseline world - DONE
- Engine seams (no behaviour change; full suite 1846 passed before the last two test fixes): `src/Model/Clock.ps1` (`Get-MspkiUtcNow`,
  `New-MspkiStopwatch`; every engine "now" and recorded elapsed time; real probe deadlines keep the system clock), `Get-MspkiRunHostInfo`,
  `New-MspkiRunId`, `Get-MspkiLocalComputerName`, `Get-MspkiLocalComputerIdentity`, `ConvertTo-MspkiAccountName`, and
  `Invoke-MspkiHttpRequest` (one anonymous GET; redirects, host bounding and codes stay in `Invoke-MspkiHttpGet`).
- `tools/dev/demo-site/`: `Boundary.psd1` (36 replaced functions, exemptions with reasons, I/O patterns), `SimBoundary.ps1` (answers only
  from the world; an unknown question throws "SIMULATION: ..."; the engine's own DNS scripts run unchanged with `Resolve-DnsName`
  shadowed), `MspkiSimulation.ps1` (world loader, overlay merge, install with a check), `New-MspkiDemoWorld.ps1` (writes
  `site/world/world.json`: 89 directory objects, 41 templates, 2 CAs, DNS/TCP/TLS/HTTP, this computer), `Invoke-MspkiScenario.ps1`
  (results, events with simulated offsets, manifest; writes under out\ only).
- Baseline: 88 findings, no Error, the expected drift (LDAP-only, TLS reset, dead SAN alias, NTAuth vs AIA); two runs byte-identical.
- Tests (`tests/DemoGenerator.Tests.ps1`): AST guard (strings and comments ignored), end to end, unknown question throws. NDES static
  test follows the moved request code (`-SystemProxy $sysProxy` only). Hygiene: the world key is `Machine` (".Local" read as a host).
- Next: DS3 (all scenarios, guards over the output, events for the replay), then DS4.

## DS3 (2026-11-28): every scenario from the real engine - DONE
- `Invoke-MspkiScenario.ps1 -Scenario all` runs the 10 scenarios of DEMO-WORLD in 33 s (module re-imported per scenario) and writes
  results, events (simulated offsets; the run's own output folder in log lines becomes "<output folder>") and a manifest under out\.
- Guards: every question the world cannot answer is recorded and fails the scenario (the engine's HTTP code turns exceptions into
  ordinary "retrieval failed" results, so throwing alone was not enough); no Error finding; permission refusals only where expected.
- Scenarios: healthy (no warning), baseline, expired-crl, rpc-denied (refusal kept apart from an outage), esc8, forged-aia, ndes-found
  (GetCACaps/GetCACert from a certs-only PKCS #7 in the world PKI), renewal-drift, ldap-only (a laptop outside the domain), mixed-sample.
- Tests: all scenarios, one lesson per scenario, a name/address scan over the output (world names, 192.0.2.x, no build-machine name or
  path), byte-identical output on a second run, no time-zone-dependent values.
- Next: DS4 (site shell, tokens from Theme.xaml), DS5 (scenario view), DS6, then DS7 (needs Pages switched to GitHub Actions).

## DS4-DS6 (2026-11-28): the demo site and its motion clip
- `tools/dev/demo-site/Build-MspkiDemoSite.ps1` builds `out\site`: per scenario a view model from the window's own helpers (score, areas,
  actions, headline, findings, walkthroughs, map layout, replay), `scenarios.json`, and `tokens.css` generated from the palettes and theme.
- `site/index.html`, `site/assets/app.css`, `site/assets/app.js`: strict CSP, the simulated-environment banner with version and commit,
  Home with scenario cards, Overview (ring, areas, actions), Findings (chips, search, walkthrough with copy buttons, bottom sheet on a
  phone), Discovery map with replay (play/pause, speed, scrub), How this demo is made; deep links; light/dark; reduced motion; forced colours.
- Motion: `-SnapshotReplayFrames` (developer snapshots) + `New-MspkiDemoMotion.ps1` (ffmpeg, dev tool) -> `site/assets/media/discovery.mp4`
  (132 KB, hero), `discovery.gif` (211 KB, README), `discovery-poster.png`.
- Tests: `tests/DemoSite.Tests.ps1` (token drift, CSP and no third-party request, banner, node --check, view equals the GUI helpers for
  two scenarios, walkthrough and map present, first view < 150 KB and scenario data < 60 KB compressed).
- Open: Lighthouse not run; headless Edge cannot render below a 500 px window (540 px frames checked). Next: DS7 (needs GitHub Pages set to
  "GitHub Actions"), DS8 launch check.

## DS7-DS8 (2026-11-28): the demo site is live - DONE
- DS7 pushed after the owner switched Pages to GitHub Actions: the first run generated all scenarios on Windows PowerShell 5.1, ran the
  generator and site tests, and deployed (7 min). Checked: workflow `contents: read`, `pages: write` and `id-token: write` on the deploy
  job only, every action is GitHub's own and pinned to the commit of its tag (verified, and the action nested in upload-pages-artifact is
  pinned too), no secrets, repository token read-only by default.
- Lighthouse 12 (dev tool, user install) on the live site: home, overview, findings, a finding and the map, mobile (412 px) and desktop:
  100 in Performance, Accessibility and Best Practices everywhere. Fixed what its unscored checks found: the replay speed buttons and map
  nodes now announce the text they show (WCAG 2.5.3), duplicate CEP/CES nodes announce their full URL, and a phone hint says the map
  scrolls sideways. Remaining suggestions are GitHub Pages' 10-minute cache and a PNG poster.
- `ldap-only` became `off-network` (owner request): a domain laptop at home. New engine behaviour, tested: when no domain controller
  answered (`Inventory.AdRead`), local evidence reports this computer's Enterprise certificates (template extension) with a chain built
  and signature-checked from the local stores only, LDAP-only CDP, expiry, and one "Only this computer was checked ... connect and run
  again" finding; the window's headline and score note say the same instead of "No Enterprise CA was found". New diagnosis: an
  autoenrollment failure with 0x8007054B ranks "could not reach its domain" first; LOCAL_CERT_EXPIRING for this computer's certificates.
- Name scan: the ".exa" exception is now the one cut-off string in history (`pki28` + `.corp.exa...`), with a test that a real host
  followed by ".exa..." is still caught; the e-mail pattern skips compressed media in history (random bytes in the MP4 matched it).
- Knowledge: a cause may name its own fix owner (`FixOwner`; default the PKI owner), so "connect to the network" is an action for the
  person using the computer; sources S43 (autoenrollment by Group Policy) and S44 (DC location), both read. The window's no-CA card says
  that AD could not be read when that is the reason.
- Demo PKI regenerated with a laptop certificate (new throw-away keys; certificates are referenced by file, `tp:` gives a thumbprint).
- Next: the polish pass. Open from earlier: D-46, D-47; the GX11 independent discriminator session and focus frames (owner).

## Final review (2026-11-28): docs/REVIEW-FINAL.md - verdict: not yet ready for human testing
- Fresh snapshots (1,157 frames: light, dark, minimum, 1920, reduced motion, LARGE, healthy, rpc-denied, the new away-from-office state),
  executive summaries for three scenarios, and the live demo site on desktop and phone. No product code changed; frames under out\ only.
- Blockers: F-01 (executive summary says "no finding belongs to this area" when AD was not read), F-02 (KPI tiles show 0 CAs/"none with
  problems" when AD was not read), F-04 (the site has no link to the tool). Seven Highs, among them F-03 (healthy run headline "needs review").
- REVIEW-GX re-check: D-09, D-20 and D-30 reopened; D-05, D-11, D-14 partly fixed; D-46 raised to Medium with a cheap fix; D-47 kept as Polish.
- Next: fix pass for every Blocker and High (frames as proof), the owner's keyboard-focus session (F-43), then regenerate the site.

## Fix pass after REVIEW-FINAL (2026-11-28)
- Every Blocker and High fixed (F-01-F-07, F-09-F-11), most Mediums and Lows; status per ID with its commit in `docs/REVIEW-FINAL.md` §11.
  Commits 8b27716 (engine: expired CRL Critical/High, plain CRL/LDAP wording), ac42837 (Pages: Pester by verified SHA-256), d6e4915 and
  aaf8f78 (window), 19b4e62 (site: Get the tool, static first view, Open Graph image from the real window, stamped version, cropped clip).
- Proof: fresh frames (expired-crl with replay, off-network at minimum size, healthy) and site captures; Lighthouse 100 on all four categories,
  live, mobile and desktop. Tests: new `tests/ReviewFinal.Tests.ps1`; GUI, site, generator, engine-area and hygiene files pass.
- Open: F-13 (LARGE map bundling), F-14/D-46 link routing, F-45, F-41, F-42 (Polish); D-47 accepted. Owner: F-43 keyboard focus session,
  F-44 real high-contrast render. Next: the final audit.

## Audit 4 (2026-11-28): release audit before human testing - docs/AUDIT-4.md (review only, no product code changed)
- Verdict: ready for human testing with conditions. Safety, credentials, privacy (0 names in all history), CI and every REVIEW-FINAL
  Blocker/High hold; suite 1887/1887 twice; lab tally of HEAD equals the audit-3 commit.
- High H-1: away from the office, a forged/broken/expired-issuer certificate is reported as a Confirmed, healthy Enterprise certificate
  (the local chain is right, but status, confidence, summary and graph ignore it). No download was proven with a positive control.
- Medium: M-1 link preview lacks "simulated"; M-2 developer snapshots show the real session domain/user; M-3 executive summary of an
  opened run starts "00 UTC:" (F-01 regression); M-4 TESTING/README describe the old window; M-5 no tests for no-download and forged chains.
- Next: fix H-1, M-3, M-4 (TESTING), owner's F-43 keyboard session; then the test round. M-1, M-2 before the next media build.

## Audit 4 fix pass (2026-11-29): every finding fixed or prepared for the owner; Fix log in docs/AUDIT-4.md
- H-1/M-5 (a8a67d5): away from the office the verdict follows the signature-checked local chain (forged/wrong issuer Fail, untrusted
  root, expired issuer, not yet valid, loop, missing issuer Warning; Confirmed only when verified to a trusted root); no link from a failed
  signature; topic LOCAL_CERT_CHAIN; hygiene bans the chain engine and download APIs; a loopback test proves no request. M-3 (476a177)
  headline prefix; M-4 (431be63) TESTING.md and README rewritten for the current window, with a docs test; M-2 (6887482) snapshot mode
  shows the demo identity and masks the profile path, frames.csv counts session names; M-1 (96aea03) previews say "simulated", new image.
- Lows (59aa334, 7d6fd1c, d6b5131): odd event records kept or counted, unnamed expiry warning, unknown Lifecycle action, HKCU CEP leads
  Unverified, refused AD read keeps its reason (Inventory.AdReadIssue); relative perf budgets with the Perf tag (AST-enforced); planted-
  media self-test; DATA-MODEL/How page; Dependabot. F-43 (57edac0): the owner's 15-minute keyboard-focus checklist in TESTING.md.
- Lab (standard user, counts only): exit 6, 84 findings, 0 INTERNAL_ERROR, as in audit 4. Pages runs green; live preview tags checked.
- Full suite: run 1 1940/1943 (3 timing checks failed under memory pressure, 807 s; one missed bare budget fixed); run 2 was stopped by
  Claude Code for low memory. Open: two clean full runs on an idle machine.
- Owner: repository settings (protect main, select actions with SHA pins, Dependabot alerts), the F-43 session, F-44. Next: verification.

## Audit 4 verification (2026-11-29): docs/AUDIT-4-VERIFY.md (review only, no product code changed)
- Every Fix log item verified in code; each fix's tests fail on its parent commit's behaviour and pass at HEAD (M-2 by a behaviour probe;
  M-5 and L-5 by mutation). H-1 end to end through the engine, reports and window: forged/wrong issuer Fail Inferred, look-alike and
  expired issuer Warning Inferred, valid Confirmed; 0 downloads. Full suite 1943/1943 (379 s).
- New Lows: V-1 expired-issuer/not-yet-valid text says "a signature could not be checked" (all verified); V-2 same-named look-alike CA
  nodes; gaps V-4 (two raw paths in snapshot mode), V-5 (three "connect to the network" texts when AD refused), V-6 (three bare timing budgets).
- Release conditions: H-1, M-4, M-3 met; **F-43 not recorded as done** (F-44 no written acceptance). Next: owner's F-43 session, one more full run.

## Test round 1 preparation (2026-11-29)
- Verification Lows fixed with red-then-green tests (`4e64825`, Fix log in AUDIT-4-VERIFY.md): V-1 chain wording, V-2 "Untrusted look-alike"
  on map/details/finding (own map node, dashed amber; snapshot checked), V-4 neutral paths, V-5 one shared "refused" reason, V-6 usage-based
  timing-budget scan (three bare budgets fixed). V-3 left (Polish). Ctrl+K About (version, commit, run date; copied for reports).
- TESTING.md (`7883c70`): release zip, SHA-256 check, unblock, version, exact step-14 headlines, AllSigned/AppLocker row.
  TEST-ROUND-1.md and the tester-feedback issue template (`41139a9`). Release builder `tools\dev\New-MspkiRelease.ps1` (`224c66a`):
  reproducible zip (same SHA-256 twice), BuildInfo stamp, content checks (allowlist, name map, host scan, forbidden code, keys).
- No LICENSE file in the repository, so none in the zip (owner decision). Waiting on: the owner's F-43/F-44 results, then the release.
- Full suite at `224c66a`: stopped by Claude Code for low memory (the one runner grew to 11.6 GB, 0.8 GB free; ended by hand, nothing
  left running). Not yet rerun. The affected areas passed: GUI/docs batch 654/655 (1 skipped), Docs/Palette/Hygiene 471/472, Release 9/9.

## Memory check (2026-11-29)
- The window itself does not grow: real window off-screen, a stand-in engine replaying the demo world (no network). Managed MB after a full
  GC: start 72; runs 1-5: 113, 116, 118, 119, 120 (15 runs: 125, the last runs +0.2-0.5 each, what History keeps per run folder);
  5 opened results 119-122; 20 page switches with the palette 126-127; private bytes 214 at start, 235-290 throughout; the run runspaces
  are disposed (count constant). Same before and after the fix (the leak was not in a running window).
- The leak: two process-wide registrations were never removed, `AppDomain.CurrentDomain.UnhandledException` (crash guard) and
  `DependencyPropertyDescriptor.AddValueChanged` (map pane watch). Each kept a CLOSED window alive with its session and results. One
  window per process in normal use, so users never saw it; every window test leaked it: before 32.7 MB kept over three windows
  (about 11 MB each with results), GuiKeyboard.Tests repeated in one process +22 MB and +4 threads per repeat; 11.6 GB over a full suite.
- Fix: both removed when the window closes (`Unregister-MspkiGuiCrashGuard`, `RemoveValueChanged`), its timers stopped; window tests close
  their windows and shut their STA dispatcher down (`Close-TestStaRunspace` in TestHelpers). After: 2.8 MB over three windows, +2-3 MB per
  repeat (Pester's own result tree), threads constant. `tests/GuiMemory.Tests.ps1` (tag Memory) fails on the old code (32.7 MB; no unregister).
- Full suite in six batches (separate processes, each with the key-store baseline and leftover check): 385/385, 492/492, 104/104, 110/110,
  563/564 (1 skipped), 338/338; total 1993 run, 1992 passed, 0 failed, 1 skipped (the private-list history scan, which runs only
  when MSPKI_PRIVATE_NAMES_FILE is set; run on its own below); peaks 1.6 GB (garbage before a collection: 154 MB managed after GC), 0.4, 0.7, 0.5, 0.8, 0.4 GB.
- The 11.7 GB itself (found with a single-process run under a 3 GB watchdog, detailed log): a TEST bug, not the window. The loopback test
  servers (`Start-TestHttpServer`, the TLS listener of Audit.Probes.Tests) called `AcceptTcpClient()` outside their try: once the listener
  was stopped every call threw at once, PowerShell went on, and the loop spun for the rest of the process, adding an error record per turn
  (about 25 MB/s, growing with time, not with tests). Each batch ended its process before it mattered. Fix: the loop ends when Accept
  throws; the stop helpers wait and dispose the background PowerShell; each test file starts with one full collection (certificates and
  keys free native memory only by finalizers). Self-test in TestQuality.Tests (fails on the old helper: the loop never ends).
- Full suite in ONE process again: 1974 run, 1973 passed, 0 failed, 1 skipped, 430 s, peak private 1.0 GB (before: 11.7 GB and stopped).
  The skipped test (private-list history scan) run on its own with the private list: passed, no name in the history. The six batches
  stay a fallback (pattern in this file).
- Release conditions met; ROADMAP says "Ready for test round 1". Next: rebuild the zip at this commit, publish the GitHub Release
  v0.1.0-test1 (pre-release) after the owner's "OK release".
- Owner (2026-11-29): "OK release"; and the owner approves all pending items (F-13, F-14/D-46, F-45, F-41, F-42, V-3, F-44), F-44 to be
  checked during test round 1. Recorded in REVIEW-FINAL; the items stay open.
- Published 2026-11-29: GitHub pre-release "v0.1.0-test1 (test round 1)", tag at `8a4c36e` (the commit stamped in the zip), assets
  `MSPKI-HealthCheck-v0.1.0-test1.zip` and `SHA256SUMS` (2e00611f...1c3f). Downloaded back: same SHA-256, content check clean.
  Next: test round 1 (docs/TEST-ROUND-1.md), including F-44; then sort reports by severity against the exit criteria.

## Test round 0: automated tester on the real lab (2026-11-29): docs/TEST-ROUND-0-AUTOMATED.md
- Harness `tools\dev\tester\` (developer only): drives the real window from outside with in-box UI Automation (names), SendKeys, the
  clipboard, screenshots and the in-box Windows OCR; lab-specific expectations live in a private file. Ran TESTING.md 1-13 as a standard
  user, non-elevated (light, follow-Windows/dark, explicit dark), 13 real runs, 0 INTERNAL_ERROR; step 14 via the off-network simulation.
- Result: 12 of 15 steps pass; Start fails (blank Overview, B-2); 10 partly; 14, 15, F-44 high contrast and mouse-only parts need a human.
  Accuracy: 6/6 warnings true, 0 false positives, 1 wrong severity (NDES HTTP 500 as Information, B-3), 3 missed (B-3, issuing-CA CRLs B-4,
  Web Enrollment unusable).
- Defects (no product code changed): 2 High (A-1 page content invisible to UI Automation: TabControl template lacks
  PART_SelectedContentHost; B-3), 3 Medium (B-2, B-4, B-5 "Healthy" band), 11 Low, 2 Polish. Next session: fix A-1 and B-2 first, then
  B-3/B-4, then the Lows; rerun the harness (it then finds page controls by name). Then the persona review.

## Test round 0: persona review (2026-11-29): docs/TEST-ROUND-0-PERSONAS.md
- Four TEST-ROUND-1 personas role-played from the round-0 evidence only (screens, OCR text, findings, executive summary PDF, private
  accuracy table). Scores (looks/ease/usefulness): PKI admin 4/4/3, generalist 5/3/3, security 4/4/2, manager 4/4/2; average ease 3.75.
- New issues beyond round 0: "Enrollment security 100 / All checks passed" with both CAs unread; map shows 12 constructed CEP/CES URLs as
  "Addresses the CAs publish" and a host with no web server as "Web host"; headline says the unread CAs' CRLs and certificates were not
  checked while the window shows them checked; "Observed" evidence on the NTAuth renewal cause cites the CA although it was not read;
  NDES host absent from the map; no act/accept/owner verdict per action; raw internals (0x800706BA, ProbableCandidate) on screen.
- Exit criteria today: High open (fail), ease 3.75 (fail), F-44 (not done), false positives at risk. Next: fix ranks 1-4 (B-5, B-3,
  security coverage, map candidates), then A-1/B-2, then the rest; then rerun the harness and the persona pass.

## Test round 0 fixes, batch 1 (2026-11-29): Fix log in docs/TEST-ROUND-0-AUTOMATED.md
- A-1 (TabControl names PART_SelectedContentHost: every page's controls found by name by the harness), B-2 (opens on the Overview),
  B-3 (NDES HTTP 500 to both SCEP requests = Fail / new code SERVICE_FAILING, topic NDES_SERVER_ERROR, services card Failing, NDES node
  on the map), B-4 (CRL objects under CN=CDP checked for every known CA, even unread ones), item 4 (Web Enrollment 403 + broken HTTPS =
  Warning "not usable", topic WEB_ENROLLMENT_UNUSABLE), P9 (map search reveals its first match; round-0 report claim corrected), B-10 /
  item 6 (Explain underlines terms inside sentences; each term is a focusable inline whose tip opens on keyboard focus).
- Lows: B-9 (after a live run the Overview is built first, the other pages as background steps), B-7/B-8 (score note: Esc, no mouse
  capture), B-11 and raw internals (plain words; codes in evidence or a tooltip), B-12, B-13, B-14, B-15, B-16, B-18; persona P3, P7,
  G5, M5, M6, M7. B-17 rechecked with 10 real runs: a sawtooth (329-528 MB, falls back after collections), not a leak; no change.
- Every fix has a test that fails on the old behaviour (TestRound0.Tests, TestRound0.Window.Tests and the area files). Lab confirmed
  with CLI runs, the harness (steps 0, 1, 5, 6, 7, R1 x10) and UI Automation tree dumps of the real window.
- Decisions: an older key's CRL object in AD is graded as historical (review item when stale); objects of CAs the forest does not know
  are never fetched. The related CA is no longer drawn as failing for an NDES finding. G6 left as is (already worst first).
- Open: persona ranks 1, 3, 4 (B-5 "Healthy" on partial coverage, "Enrollment security 100" with CAs unread, constructed CEP/CES shown as
  published addresses), "Observed" on the NTAuth cause (P4), per-action verdict and owner (G2/M3), the six "not sure" labels (G4); the
  harness's Down-key scrolling on PKI services no longer moves the page (use the now-visible UI Automation names instead). Next: batch 2.
- Full suite in one process before the last commit: 2011 run, 2010 passed, 0 failed, 1 skipped (the private-list history scan). The first
  full run found two refinements (AD delta-CRL placeholder; HTTPS 403 on Web Enrollment), fixed with tests. Name grep clean. Next: batch 2.

## Test round 0 fixes, batch 2 (2026-11-29): the verdict never claims more than was checked (Fix log in docs/TEST-ROUND-0-AUTOMATED.md)
- Item 1 coverage model (b3ca498): `Get-MspkiRunCoverage` (src/Model/Coverage.ps1, pure) and results.json `Coverage` (the adapter rebuilds
  it for older files): per area the checks Ran / Partial / Refused / Not attempted, "Beyond" (never checked by this tool: CA-side
  ESC6/7/11/16, ESC5), per-CA facts. Shown under each area bar, under the ring, in the headline and the summary.
- Item 2 band (8de33af, B-5): "Partial: not enough was checked to call it healthy" when coverage is not Full; a failure is never Healthy;
  a partly checked area never shows 100 or "All checks passed". Rules in GUI-EXPERIENCE §6; every combination tested.
- Item 3 map (5d362ef): guessed CEP/CES addresses that never answered form one dashed "Candidates (not confirmed)" group at the bottom of
  the column; "Web host" only after an HTTP answer; the Published addresses tile does not count guesses.
- Item 4 (37d4324, 3146295): headline, Timeline, Findings area filter, CA cards and summary read one coverage model; a test checks every
  headline claim against it and the Timeline rows. Item 5 (e07b42d): NTAuth evidence says where the lifecycle came from and compares CA
  versions; "Observed" only on this run's evidence (both V0.0 = reinstall). Item 6 (1413148): a verdict and a one-line reason per action.
- Item 7, lab rerun (harness steps 0, 1, 5, 6, 9, standard user): headline names both CAs as refused with their CRLs and certificates
  checked where they publish them (matches LAB-FACTS), band "Needs attention" (NDES fails), no area at 100 (two "partial"), 13 of 19
  checks ran, NTAuth's observed cause is the reinstall, map shows the candidates group and no "Web host" for the issuing CA host.
  Found and fixed in the rerun: summary printed on 2 pages and repeated the CA reason 8 times (fb69642, now 1 page); hero rows grew to 3
  lines and pushed the map card down (cause moved to the row tooltip, rows back to 2 lines).
- Open: the demo world's "healthy" scenario now shows the band "Partial" (its simulated account may not read the CA database for NDES):
  honest, but the owner may want the scenario's account to have read rights; the live map during a run still shows candidates as
  addresses until the run ends; results opened from before batch 2 keep their stored "Observed" marks (verdicts are filled in).
  Harness: 9.2 notice check still covered by the browser window; 6.4 Alt+Left needs a human.
- Full suite in one process before the last commit: 2062 run, 2060 passed, 1 failed (a GUI test still expecting the old CA-card wording "CRL not read"; updated, file rerun 47/47), 1 skipped (the private-list history scan). Name grep clean. Next: test round 1 / persona re-test.

## 2026-11-29: test round 0B, automated re-test after batches 1 and 2 (docs/TEST-ROUND-0B-AUTOMATED.md)
- Same harness, lab, standard user and sessions as round 0; no product code changed. 15 of 17 rows pass (start window now passes);
  of round 0's 18 defects 16 are fixed, B-8 no longer reproduces, B-10 regressed (Explain underlines nothing on the Overview; Findings fine).
  Accuracy: 8 of 8 warnings/failures true, 0 false positives, 0 wrong severity; 15 runs, 0 INTERNAL_ERROR; memory falls back (no leak).
- New: N-1 Medium (issuing CA's delta CRL ~32 h past next publish: Timeline "overdue", findings Pass, Overview silent), N-2 unfinished
  run scored 100 in History/trend and used as default comparison, N-3 summary 2 pages from 4 runs on, N-4 late cancel saves ~3.5 s after
  Cancel turns off, N-5 "Could not che" cut in the Status column, N-6 History slow to fill with 7 runs.
- Harness (tools\dev only): `Test-TesterInPage` (focus inside pages is now a real control), UIA text for below-the-fold checks, new
  wordings (Web Enrollment, Unknown, "not scored", wrong-file notice), History Compare by button. Next: persona review of the evidence.

## 2026-11-29: test round 0B, persona review of the new evidence (docs/TEST-ROUND-0B-PERSONAS.md)
- Review only, no product code changed. The four personas replayed on the 0B evidence: averages Looks 4.25 (=), Ease 3.75 -> 4.0,
  Usefulness 2.5 -> 3.75. Every round 0 High is fixed; exit criteria 3 of 4 pass on the estimate (F-44 still needs a human).
- New from the review: PR-1 Medium (13 of 19 checks ran vs "4 checks could not run"/"4 not checked"), PR-2 Medium (History compare shows
  100 for areas the Overview calls partial), PR-3 to PR-9 Low/Polish (cut-off verdict reasons, one AD CRL shown twice, Fail with no
  severity, "0 of 6 confirmed" beside a failing NDES, NTAuth wording, NDES in the publish column, no next step for the coverage gap).
- Top remaining: N-1 (overdue CRL only on the Timeline), PR-1, PR-2 + N-2, S3 (RA enrollers not named), R-B10.
- Open: the published v0.1.0-test1 zip predates rounds 0/0B and batches 1-2; round 1 needs a new release build. Next: batch 3 on the above.

## 2026-11-30: NIGHT-1 (unattended, owner-approved), Parts A and B
- A: owner decisions D7 to D10 in CLAUDE.md (second lab hierarchy, lab secrets only in the private secrets file, 0.1.x, unattended runs
  with a write-ahead ledger); REQUIREMENTS §11: FS-01..05 (Copy fix script), CT-01..04 (CAs and templates matrix), IC-01..05 (issued
  certificates). New host and CA names and the lab password are in the private name guard; both hooks refuse them (tested, discarded).
- B: offline standalone root `Example-Root-CA2` on `root-ca02` built and published (docs/LAB-BUILD.md: every setting, why, repeat,
  verify). Publication point `/pki` on `web01` with alias `pki`. Verified: anonymous HTTP 200 with RFC 2585 types, CRL signature,
  AD objects, trusted by `web01`. Product (admin and standard user, 108 findings each, W7): root listed as standalone, chain and
  CRL Pass; two gaps recorded (offline root that issues nothing is never described as such; mixed confidence for one certificate fact).
- Next: Part C (parity inventory, CA/template matrix, issued-certificate inventory).
- NIGHT-1 Part C (awaiting independent verification): C0 `docs/PARITY.md` (17 old-tool features, PW-1..PW-9 in ROADMAP). C1 CA and
  template matrix (`Inventory.TemplateMatrix`, report section, `template-matrix.csv`, "CA publishes no template" finding + topic, CA-own
  list in the graph); live 43 templates x 2 CAs, 19 nowhere, both accounts. C2 opt-in issued-certificate inventory (paged, capped 50,000,
  cancellable, time-limited; UNSUPPORTED / PERMISSION_DENIED with their own topics); live on this client: component not present for both
  accounts; the same reader on the issuing CA host matched an independent count (15 rows). Full suite 2229 run, 2228 passed, 1 failed
  (GUI stage label, fixed, file 42/42), 11 min 36 s. Next: Part D.
- NIGHT-1 Part D (lab, owner-approved, write-ahead ledger): baseline both accounts identical. D1 five re-injects of the Batch 1A repairs:
  all detected by both accounts, FIX-1 changes PD-1, PD-2/PD-12, PD-7, PD-10 hold on live faults; RP-01..05 now proven (rollback run).
  D2 HTTPS on the root CA host repaired (kept). D3 nine CA configuration scenarios (4 missed: auditing off, CA-side ESC6/7/11 as listed);
  D4 seven template patterns on test templates (ESC15 missed); D5 NDES and Web Enrollment (ESC8 detected; pool/site stop diagnosed
  wrongly or weakly; duplicate SPN refused by the DC; new HTTP point not referenced yet); D6 four extras. 17 tested fix scripts proven
  (playbook RP-01..RP-17). New defects N1-01..N1-19 in SCENARIOS 2.3 (one High: N1-13). Every scenario restored and checked against the
  baseline; test templates, OID object, groups and the test user removed (one test group kept until wrap-up). Next: Part E.
- NIGHT-1 Part E: fixed (red then green, awaiting independent verification) N1-13 High (template list parser: one name with an empty
  OID line shifted every pair), N1-19, N1-15, N1-09, N1-16, N1-11, N1-18 (`9d53156`, `67056c2`, `524b37b`). E2 (AUDIT-5 Lows) skipped
  for budget. Full suite: 2240 run, 2240 passed, 0 failed, 11 min 51 s.
- NIGHT-1 Part F: final runs of both accounts equal the post-repair baseline (107 findings, Warning 5, exit 3); against the night's
  first baseline only the three HTTPS-repair findings are gone. No test object left in AD. Left changed on purpose: offline root
  `root-ca02` built and running, `/pki` on `web01` with alias `pki`, root published in AD, HTTPS on `root-ca01` repaired.
- Next: owner steps (offline root key backup, `sub-ca02` VM); independent verification of C1, C2 and the seven fixes; open defects
  N1-07, N1-10, N1-14, N1-17 and the Lows; PW-2 and PW-5 window pages.

## 2026-11-30: FIX-2 (unattended, owner-approved), Part A
- A: the offline root `root-ca02` is backed up (key, certificate and CA database, in-box `Backup-CARoleService`; the database part ran
  locally as SYSTEM through a temporary task because the backup interface refuses a remote logon). The copy is kept privately outside
  the repository, verified by hash and by opening the key file; deleted from the root VM, which keeps running. A private list of the lab
  machines the project still wants was written for the owner. Owner decisions D11 to D14 recorded (CLAUDE.md, ROADMAP, PARITY).
- Next: Part B (CA-side settings, ESC15, sign-in-required endpoints, NDES kept without RA templates, cause ranking, Lows).
- FIX-2 Part B (all "Fixed, awaiting independent verification"; each red then green, then proven live with the NIGHT-1 scripts):
  B1 CA-side settings (auditing, ESC6, ESC7, ESC11, ESC16) read-only on the CA hosts through WMI `StdRegProv` over WinRM
  (owner decision D11); a normal user gets a distinct "needs rights" (exit 6). Live: auditing off found on both legacy CAs; ESC6, ESC7,
  ESC11 injects detected as admin. B2 ESC15 as an Inferred condition (live, both accounts). B3 CES/CEP answering 401 reported as found
  (D12). B4 NDES kept when its RA templates are unpublished (Warning naming it); "SCEP is not reachable" for a stopped site. B5 causes
  ranked on evidence (N1-05, N1-12 live). B6 PW-9 stays open (CEP has no anonymous mode). B7 N1-01/02/04/06 and AUDIT-5 A5-16/17/18/
  25/27/29. B8 full suite 2299 run, 2291 passed, 8 failed (two causes, fixed; files rerun green), 10 min 18 s. Next: Part C (OCSP).
- FIX-2 Part C (lab, owner-approved): the Online Responder on `root-ca01` was configured for `Example-Sub-CA` (a copy of the standard
  OCSP signing template with the responder's computer account, the OCSP address in the CA's AIA list, a revocation configuration on the
  CA's LDAP CRLs; `docs/LAB-BUILD.md` section 6). A new WebServer certificate gets "good" from it; revoked, it was still "good" ten
  minutes later (open). C3: service stopped missed (F2-01, partly fixed: no false Pass); application pool stopped missed, then fixed
  (F2-02, live both accounts); signing certificate missing blocked. RP-18 and RP-19 proven. C4 skipped (budget).
- FIX-2 Part D: final runs equal the last NIGHT-1 runs plus the intended changes (OCSP configured; the new detections; "needs rights"
  for the normal user, exit 6). Nothing injected, no test object left. Next: independent verification of FIX-2; F2-01 real OCSP request.

## 2026-11-30: BUILD-2 (unattended, owner-approved), Parts A and B
- A: owner decisions D15 (a real anonymous OCSP request is approved, F2-01), D16 (PW-9 closed), D17 (root backup stays) and D18
  (learner-friendly lab names) recorded in CLAUDE.md, ROADMAP and PARITY; the private name map covers the new host, CA and template names
  (both local hooks proven to block them). Full suite after FIX-2: 2303 run, 2303 passed, 0 failed, 12 min 41 s. Baselines: administrator
  114 findings (Warning 6, exit 3), standard user 111 (Warning 4, "needs rights" 2, exit 6).
- B: the second hierarchy is complete: `Example-Sub-CA2` on `sub-ca02`, an Enterprise Subordinate CA signed by the offline
  `Example-Root-CA2` (RSA 4096, SHA-256, 10 years, path length 0), HTTP-first CDP/AIA on the `pki` alias, CRLs written by the CA to a share
  on `web01` that only its computer account may write, weekly base and daily delta CRL, auditing on, three new templates (TLS web server
  with manager approval, computer and user authentication built from AD) and one certificate from each, verified over HTTP end to end.
  Every step, setting, reason, check and undo: `docs/LAB-BUILD.md` section 7. Product: the new hierarchy is green for both accounts; five
  new defects (B2-01 Medium: two hierarchies are never shown as such; B2-02..05 Low) in SCENARIOS 2.3. OCSP for the new CA deferred.
- Next: Part C (eight fault scenarios on the new CA and the web folder), Part D (OCSP investigation, fixes, F2-01).
- BUILD-2 Part C (lab, owner-approved): nine faults on the new sub CA and its HTTP publication point, one at a time, both accounts,
  each restored and checked against the baseline (`docs/SCENARIOS.md` 3.3). Detected by both accounts: 8 of 9 (missed: a wrong
  Content-Type for CRL files). First cause right in 5, partly in 1, wrong in 2 (double escaping, NTAuth). Five new proven fix scripts
  RP-20 to RP-24 (CRL file missing, Content-Type, double escaping, share not writable, web site stopped); RP-01, RP-03, RP-10 and RP-11
  proven again on the new CA. New defects B2-06 to B2-12 (four Medium). A build error was found and corrected: the web copy of the sub
  CA certificate was Base64 text, not DER (the product did not notice: B2-11). Next: Part D.
- BUILD-2 Part D: D1 (30-minute box) the FIX-2 riddle is solved and proven: the Online Responder caches each signed answer in its IIS
  worker until the answer's next update (the base CRL's, two weeks) and keeps serving it after loading a newer CRL; a service restart
  does not clear it, an application pool recycle does (playbook RP-25). D2 fixed B2-06, B2-08, B2-09, B2-11, B2-12 (red then green,
  awaiting independent verification). D3 F2-01 built under owner decision D15: one anonymous RFC 6960 GET to responder addresses from CA
  configuration or verified certificates, 64 KB cap, time-limited, with a serial unique to each run (live, a stopped responder answered a
  fixed number from its cache); live proof with the service stopped: both accounts Fail with "service stopped" first; a working
  responder is Pass; an answer from the response cache is reported as Information.
- BUILD-2 Part E: nothing left injected; final runs equal the build baseline plus the intended changes; the offline root was shut down
  from inside Windows and the runs of both accounts did not change at all. The root must be started again before 2027-05-30 to renew
  its CRL (LAB-BUILD 7.9).
- Next: independent verification of BUILD-2 (D2, D3) and FIX-2; B2-01 (a hierarchy view per root) as a requirement; the Lows B2-02/03/
  04/05/07/10 and F2-03; CA expiry scenarios on the new hierarchy (attended).
- BUILD-2 D4: first full suite 2337 run, 2318 passed, 19 failed (11 min 21 s), all from this session: RFC citations (the standards site and RFC 5280 section numbers that look like IP addresses) tripped the hygiene scans, also in history, which is never rewritten, so both forms are allow-listed beside learn.microsoft.com; the engine clock in the OCSP check; the certificate-building rule; no warning for a missing Content-Type; the demo world now answers OCSP requests. Fixed (`4e33af6`); second full suite 2337 run, 2337 passed, 0 failed, 12 min 58 s.

## GUI-1 (2026-11-30): the "CAs and templates" page, and the rubric failures of AUDIT-5
- Part A/B: design first (GUI-DESIGN sections 10 and 11), then the page: Hierarchy (every CA under its root, an offline root "expected
  to be off", never a fault; closes B2-01), Templates (the template/CA matrix: published / AD says so / disagree, search, filters, CSV)
  and Issued certificates (opt-in run option; honest states). New model `src/Model/Hierarchy.ps1` (also written to results.json), pure
  helpers `src/Gui/GuiPki.ps1`, window side `src/Gui/GuiPkiPage.ps1`. Shortcuts now follow the navigation order (Ctrl+1..9, Learn = F1).
  Measured on the dev VM (median of 3, window thread): 500 templates x 20 CAs and 50,000 issued rows stay under 50 ms per action; the
  heavy work (1.2 to 4 s) runs in the background worker. B5: a derived two-hierarchy sample from the demo-world simulator
  (`tools/dev/demo-site/New-MspkiEstateSample.ps1`); a faithful simulated second hierarchy is on the roadmap.
- Part C: the Overview headline is one short line with the detail below it (A5-14); a green tick only when all is good (A5-30); nothing
  cut in the Findings grid or the Timeline labels at full HD; engine words no longer on screen (A5-17: category and kind in words, the
  option named instead of the switch); an earlier run is read and parsed in the background worker and the clipboard retry no longer
  sleeps on the window's thread (A5-13); value boxes named for screen readers (A5-21); Esc and number pad (A5-22); real key events in the
  window test (A5-28, partly); B2-02 (an optional database read is not a CA's headline status).
- B1/B4: the Overview's CA cards follow the hierarchy and link to it; five glossary terms, a fifth tour stop, one line in the executive
  summary; the PKI services page opens on the service that most needs a look.
- Status: fixed and built, awaiting independent verification; rubric scores are in GUI-DESIGN section 7, marked "awaiting independent
  discriminator". Next: see ROADMAP (items left from the whole-window review).
- GUI-1 Part D: three rubric rounds judged from rendered frames only (lab run and the estate sample, light and dark, minimum size and
  1920 x 1080), logged in GUI-DESIGN section 7. Scores after round 3, self-assessed: A1 8, A2 8, A3 7, A4 8, A5 7, A6 8, A7 8, A8 9,
  A9 8, A10 8; B1 9, B2 8, B3 8, B4 8, B5 8; C1 8, C2 8, C3 8, C4 7. **Not declared a pass: awaiting independent discriminator.** The
  real window was driven from outside by keyboard and read through UI Automation (`tools/dev/tester/TesterSteps5.ps1`, steps PKI and
  KEYS): 13 of 13 checks on the estate sample and on a lab run. Four frames of the estate sample are in `docs/img/gui-1/`.
- GUI-1 Part E: one timed full suite: 2455 run, 2453 passed, 1 failed, 1 skipped, 12 min 10 s. The failure was from this session (the
  action button of the "no issued certificates" state had no accessible name); fixed, with an assertion in the window test, and the
  failing file re-run green with the window tests (119 passed). The full suite was not run a second time.
- Open for a person: a screen reader, real Windows high contrast, focus visibility, DPI above 100 percent, a normal-user run on a
  computer with the AD CS management tools. Next: the independent rubric round on GUI-1, then the ROADMAP "GUI-1 follow-ups".
## FIX-3 (2026-11-30): exact fixes from the independent review REVIEW-GUI-1 (no lab change, no design work)
- Part A, honesty (each "Fixed, awaiting independent verification", red then green, `tests/Fix3.Honesty.Tests.ps1`): A1 `52ca942` a CA's
  card and row use only its own findings (unread CA: "CRLs not checked"); A2 `be2ccc0` issued times stay UTC (DataTable column mode was
  the cause); A3 `d1ed80c` + `fde3a9f` + `4c3b91a` "Expired" in table and pane, and the glyph really changes (a local Text value had blocked the
  trigger); A4/A5 `3a1516c` "component not present" says the view has no data, neutral mark; A6 `e4afc50` built-in sentence only for
  schema version 1; A7 `d2643d1` a CA with only Pass/Information shows "Healthy · n notes".
- Part B `ba44822`, `eff3274`: plain-language accessible names on every page (new walk over every page, `tests/Fix3.Accessibility.Tests.ps1`,
  also fixed Objects/Learn items, Findings cells and text boxes); chips answer UI Automation; the palette ranks the page's own CA or
  template entry first and has the issued tiles. Part C `387d3df`: `tools/dev/Render-MspkiReviewSet.ps1` renders the full review set in
  one call; TESTING.md says every GUI round renders it.
- Part D `3c8a71e`: the "Copy fix script" catalog as data (`src/Knowledge/FixScripts.*.psd1`, 23 entries: RP-01 to RP-19, RP-21 to
  RP-24), loader and matcher (`src/Model/FixScripts.ps1`), `FixScripts` ids per finding in results.json; nothing runs a script text.
  Gaps and unmapped entries: ROADMAP "Fix scripts". Hygiene: narrow exemption for the catalog data (CLAUDE.md rule 6 clarification).
- For GUI-2 (layout): D4, D9, D10, D12, D13, D14, D17, D18, O1-O3, the offline root's three pills (D15), and two cuts seen in the
  frames: "Healthy · 3 notes" at the minimum size and "Not checked" in the CRL column at 1920.
- E: frames re-rendered with the C1 tool (32 sets, under `out/review-set/fix3`): A1, A2, A4, A5, A7, B confirmed; they caught A3 still
  showing a tick (the committed markup was wrong, corrected in `4c3b91a`, re-rendered). One timed full suite: 2526 run, 2514 passed,
  11 failed, 1 skipped, 721 s; all 11 from this session (release check without the catalog exemption; a keyboard journey that expected
  the old palette order), fixed in `c74a1c3`, the two files re-run green (18 passed); no second full run. A restore step in a red check
  overwrote a Pester module file on the dev VM (restored from the identical copy). Next: GUI-2, then an independent round on FIX-3.
## FIX-4 (2026-11-30 to 2026-12-01): the "Copy fix script" catalog completed and proven (unattended, owner-approved lab batch)
- Part A: full suite green at the start (2526/2526, 15 min); catalog exemptions in the hygiene test now chosen by full path, certificate
  loading only via the constructor, the download exemption removed (scripts use HttpWebRequest); self-tests for both history exemptions.
  Baseline runs: administrator 162 findings (6 Warning, exit 3), normal user 158 (4 Warning, exit 6), equal to the BUILD-2 final runs.
- Part B: "offerable" defined and enforced (REQUIREMENTS FS-06, `tests/Fix4.Offerable.Tests.ps1`); every script rewritten for a stranger
  (safety prechecks that refuse a healthy system, backups, numbered steps, plain Result lines) and all 24 proven again in the lab with
  their final text, both accounts (SCENARIOS 3.4); every field filled from those runs; RP-10, 12, 13, 17, 18, 21, 23 mapped to real
  findings (`tests/fixtures/fix-findings.json`); RP-20's undo run for the first time; RP-25 written and proven (not offered: F4-05).
  The playbook entry blocks are generated from the catalog, so both say the same.
- Part C: coverage table (FIX-MODE section 11, test): 143 topics, 31 offerable, 70 guided (every topic has guided steps), 9 nothing yet,
  33 nothing to repair; new RP-26 (ESC16) proven and offered; RP-03 also proven for a missing publication alias; RP-27 disproven.
- Part D: report.html shows every CA under its root (`dd38482`); F2-03, B2-03, B2-10 fixed red then green; approved lab build: the second
  hierarchy's sub CA on the Online Responder (LAB-BUILD section 8), verified good then revoked. New defects F4-01 to F4-05 (SCENARIOS 2.3).
- Final runs equal the baseline apart from the intended OCSP build; nothing left injected. One timed full suite at the end: 2550 run,
  2550 passed, 0 failed, 17 min 36 s. All of it awaits independent verification.
  Next: ROADMAP "FIX-4 follow-ups" (F4-V first), then the "Copy fix script" screen.
## GUI-2 (2026-11-30 to 2026-12-01): nothing cut, "Copy fix script" in the window and the report, the weak categories. No lab change
- Part A `7f06de2`, `7ee22a9`: every open layout defect of REVIEW-GUI-1 (D4, D9 to D15, D17, D18, O1 to O3, the two FIX-3 cuts,
  A5-31; A5-28 partly). The rule has a test: `tests/Gui2.Window.Tests.ps1` walks every page at both sizes and fails on a cut text
  whose whole text is not its tooltip and name. Templates show 8 rows at the minimum size; the issued "no rows" states use the pane.
- Part B `8a98853`, `6f6af69`, `1df9c0b`: design first (GUI-DESIGN section 12), then the model (`src/Model/FixScriptView.ps1`: four
  states, values filled only from a field the catalog names, `<REPLACE-ME:Name>` counted, copy texts), the window (card in every
  finding pane, the screen, a Findings chip, the Overview, the palette, save under the run folder) and report.html with the same
  order, plus the count in the executive summary. The no-execution test covers the new paths with a catalog whose scripts would
  leave a mark, and a static check for dynamic calls. Glossary, tour and Learn say what a fix script is.
- Part C `dd73842`: one type ramp (test), "At a glance" cards under a small hierarchy, PKI services in two columns, one tile label
  and a marked tile, "Show on the map" and the M key, the palette ranks the page's own entries, the same words for time left.
- Part D `09eac8d`, `6e72696`, `38fbd74`: the full review set rendered twice (32 sets, 1,224 frames each); the builder opened 35
  frames and says so; ten defects from the frames fixed test first. The tester harness drove the real window by keyboard: the
  clipboard equals the model's text exactly; it found the Findings grid rows named by object text for a screen reader (fixed).
  Scores per category with the judge's as the start, "awaiting the release audit" (GUI-DESIGN section 7); status per defect in
  REVIEW-GUI-1. Decisions: the proven script text is never rewritten; placeholders are not editable in the window; nothing is guessed.
- One timed full suite at the end: the first run had 2 failures of 2,709, both from this session (a button named only in code, timed tests without the Perf tag), fixed; the second run is clean: 2,709 run, 2,708 passed, 0 failed, 1 skipped, 13 min 18 s. My slips: a host-like fragment in a code comment needed an exact hygiene exemption (Part B);
  one commit (`1df9c0b`) went out with a count test red, corrected in the next. Open: three stages above the 50 ms rule, D20 partly,
  O4, O6 to O8 rest. Next: the release audit judges GUI-2 (ROADMAP "GUI-2 follow-ups").
## FIX-5 Parts A and B (2026-12-01): owner decisions, correctness (unattended, owner-approved; one lab proof)
- A: ledger and saved prompt (private); owner decisions D19 to D21 in CLAUDE.md; migration plan stub `docs/SCENARIOS.md` §10. Baseline
  runs equal to the FIX-4 base: administrator 162 findings, exit 3; normal user 158, exit 6.
- B1 `695de88`: admin-only checks (CA-side settings, CA database reads) no longer decide the exit code (D19); precedence 4 > 6 > 5 > 3 >
  2 > 0 tested case by case; the normal user's live run went from 6 to 3. B2 `4388cee`: F4-05, a responder answering "good" for a
  revoked certificate is asked about and found (D20); proven live with both accounts (Fail, High, cache first), RP-25 applied, undone
  the RP-01 way, cleaned up; RP-25 offerable (coverage 144 topics, 32 offerable). B3 `3dd2e2d`, `0d96d23`: F4-01 to F4-04.
- B4 `4388cee`: B2-04, B2-05, B2-07 with key rules version 2 (older results open and pair in History; stored older fixture). B5
  `05f8ef1`: the 50 ms rule, best of three: Findings 168 -> 34 ms, Objects 152 -> 21 ms, Tree 90 -> 4 ms (worker + short steps).
  B6 `0d96d23`: no COM class or internal class name in messages and run limits. B7 `0c45103`: CA column by default with 2+ CAs.
- All "fixed, awaiting independent verification". Open: the first-row pane step is ~34 ms warm (63 ms in one sample); names in the
  issued table get less room at the minimum size (GUI polish session). Next: Part C (parity), D, E, F.
## FIX-5 Part C (2026-12-01): the old toolkit's remaining views as data and report sections
- `4d931c3`: addresses of the run with each layer's result (PW-3/4: `Inventory.EndpointTable`, `endpoints.csv`, report section), this
  computer's certificates (PW-6: `Inventory.LocalCertificates`, `local-certificates.csv`, report section), which right unlocks which check
  (PW-8: `src/Knowledge/Rights.psd1`, report section), the CA certificates as public `.cer` files in the run folder (PW-1); thresholds are
  already in `RunInfo.Parameters` (PW-7). Live administrator run: 38 addresses, 5 local certificates, 4 certificate files.
- PARITY.md: before 8 done, 8 open, 1 not carried over; after 8 done, 8 done except the screen, 0 open. The five screens are described in
  GUI-DESIGN section 14 (GUI session). Awaiting independent verification. Next: Part D (simulator sample), E, F.
## FIX-5 Part D (2026-12-01): the two-hierarchy sample from the real engine
- The simulated world now holds the second hierarchy itself: `tools/dev/demo-site/New-MspkiEstateWorld.ps1` makes an offline root and an
  issuing CA under it (keys in memory only; public DER in `tools/dev/demo-site/estate/pki`), and the scenario `two-hierarchies` (outside
  `site/world`, so the public site is unchanged) with directory objects, CA answers, HTTP publication, three templates, issued rows
  (simulated CA database pages) and two faults whose findings carry offerable scripts (RP-20, RP-12; RP-03, RP-04, RP-10 come from the
  mixed estate). `New-MspkiEstateSample.ps1` is an engine run by default; scale and state variants stay derived and say so.
- Test `tests/Fix5.EstateEngine.Tests.ps1` (7). Decision: the window tests keep their `example.test` builder (CLAUDE.md rule 2), since the
  simulator's world uses demo-world names. Awaiting independent verification. Next: Part E, F.
## FIX-5 Parts E and F (2026-12-01): ready for the release audit; wrap-up
- E1 `d0f7360`: `docs/AUDIT-6-SCOPE.md` (everything since `509ae73` by area, session and model; claims to prove; what could not be checked).
  E2: eight open owner decisions with options and recommendations at the end of ROADMAP.
- F1: nothing left injected (both test certificates deleted, files removed, the responder answers "revoked"). Final runs: administrator
  162 findings, exit 3 (as the baseline); normal user 158, exit 3 (baseline 6; D19). The differences are the intended renames, and every
  baseline finding pairs with the final run by key (0 missing, both accounts).
- F2: first full suite 2788 run, 2784 passed (three older tests expected the wording B6 replaced, fixed; one keyboard journey failed
  under load and passed alone); second full suite clean: 2788 run, 2788 passed, 0 failed, 0 skipped, 20 min 31 s.
- Next: the release audit on AUDIT-6-SCOPE (F5-V), the owner's decisions, then the GUI polish session.
## BUILD-3 Part A (2026-12-01): setup for the enrolment web services build (unattended, owner-approved)
- Ledger and saved prompt (private); generic names for the new host (`cepces01`, alias `enroll`), its service account, the cross-forest
  enrolment account, group and template (`docs/NAMING.md`); both local name hooks refuse every new real name and the lab password.
- Baseline runs: administrator 162 findings, exit 3; normal user 158, exit 3 (equal to the FIX-5 final runs). Enrolment web services
  today: CES and CEP answer "sign-in required" on the legacy root CA host (Information, not published); no CES address in AD; no CEP
  policy on this computer. Next: Part B (build CEP and CES in front of `Example-Sub-CA2`).
## BUILD-3 Part B (2026-12-01): enrolment web services built in front of the sub CA (owner-approved lab build)
- `cepces01` carries CEP and CES for `Example-Sub-CA2` behind the alias `enroll.corp.example.test`: Kerberos, user name and password, and
  client certificate with key-based renewal; both pools run as `svc-cepces` (one SPN `HTTP/enroll...`), constrained delegation to the CA's
  HOST and rpcss only; HTTPS only, Extended Protection Required, Kerberos-only providers, logs and auditing under `C:\CEP_CES\`.
- New template `Example-CrossForestAuth` (subject from the request, CA manager approval, one-member enrolment group, key-based renewal).
- Proven: Kerberos user and computer enrolment (CA requester = the client), user-name enrolment with approval, key-based renewal (requester =
  the service on behalf of the key holder); logs clean. Design, steps, hardening, proofs, verify and undo: `docs/LAB-BUILD.md` §9. The
  second forest's side is written as owner steps (private). Next: Part C (what the product makes of it).
## BUILD-3 Part C (2026-12-01): what the product makes of the new enrolment web services
- C1: both accounts see the services identically (SCENARIOS §3.6): CES addresses from AD with TLS facts; the CEP, the service account,
  its SPN and delegation were invisible; an alias got a false reverse-DNS Warning; seven defects C3-01 to C3-07 (SCENARIOS 2.3).
- C2, red then green, all "fixed, awaiting independent verification": C3-06 `8ca9061` (missing CA database reader no longer exit 5);
  C3-02 `d3bade5` (alias = second name of its host); C3-01/03/04 `99809cd`, `8387bcf` (auth type and CA in the message, "expected
  answer" topic, CEP found on CES hosts incl. the key-based-renewal path); C3-05 `aca3c6c` (SPN owner, account state, delegation to the
  CA read from AD by any user; five topics). C3-07 (key-based renewal in the matrix/CA settings) recorded only.
- Live: both accounts now show the CEP, "runs as `svc-cepces` ... may act for clients at the CA" (Pass, Inferred), exit 3 each. Only
  anonymous requests are sent. Full suite: first run 7 failures (simulator boundary, a test reading this computer's event log, one
  timing flake), fixed; second run clean, 2822/2822, 22 min 52 s. Next: Part D (break and fix the new services).
## BUILD-3 Part D (2026-12-01 to 2026-12-02): break and fix the enrolment web services (owner-approved lab scenarios)
- 13 scenarios run with the NIGHT-1 procedure (SCENARIOS §3.7), one not injectable (a duplicate SPN: the directory refuses it). Before
  the Part D fixes 8 of 13 were detected by both accounts with 10 first causes right; after them 13 of 13 and 13 of 13 (live).
- Product fixes, red then green, all "fixed, awaiting independent verification": C3-08 (503 ranks the pool, not TLS), C3-09 (alias while
  HTTPS is down), C3-11 (local CES enrolment failure), C3-12 (no SPN verdict for a retired host), C3-13 (Windows sign-in over plain HTTP on
  a published CES/CEP: was missed), C3-14 (a local certificate whose template no CA publishes: "cannot be renewed"), C3-15 (regression of
  FIX-5 B4: stopped sub CA ranked "start-up revocation" first), C3-16 (CES linked to its stopped CA), C3-17 (key-based renewal without the
  CA's renew-on-behalf-of flag: was missed). Open: C3-10, C3-18.
- Nine new offerable fix scripts RP-28 to RP-36 (catalog 26 -> 35; coverage 152 topics, 38 offerable), each proven by inject, detect,
  fix, verify and undo with its final text. Lab back to the build state (verified). Full suite: 2846/2846, 22 min 50 s. Next: Part E.
## BUILD-3 Part E (2026-12-02): the product on other machines
- E1: release-style package (131 files) into `out\` only; no tag, no version change. E2: on the sub CA server the package ran as an
  administrator with the issued-certificate option in under a minute; the inventory equals an independent count on all three CAs.
- E3: no Windows 11 client answered remote management (stale DNS, one unknown machine); owner steps written; Part G skipped.
- E4: the dev VM and CA server views differ only where expected (SCENARIOS §3.8); one defect found and fixed: C3-19 (NDES evidence missed
  copies of the RA templates), confirmed live. Next: Part F (migration readiness).
## BUILD-3 Part F (2026-12-02): migration readiness
- F1: a private inventory of what depends on the legacy hierarchy (real names, outside the repository): 3 valid certificates from the
  legacy root (one a cloud PKI issuing CA, to 2028-11), 17 from the legacy sub CA (RDP, NDES RA and HTTPS, OCSP signing, a domain
  controller, IIS, lab applications), an RDP policy naming a template only that CA publishes, 24 templates only on the legacy CAs, the
  Online Responder on `root-ca01` that also serves `Example-Sub-CA2`, NDES, Web Enrollment. F2: SCENARIOS §10 is the staged plan (0 to 8).
- F3 `b6b55c2`: decommission readiness per CA (results.json, `decommission-readiness.csv`, report section, `-DecommissionCA`, GUI backlog
  §15); live: the three Enterprise CAs are "Not ready" with their real dependencies. F4 `cbd0028`: stale-object test with a throwaway CA;
  C3-20 to C3-22 fixed red then green; RP-37 to RP-41 proven (catalog 35 -> 40; coverage 157 topics, 43 offerable); directory as before.
- Full suite: first run 2874, 2872 passed (a README doc test hit by the Part H draft already in the working tree; a matrix timing test at
  59.5 ms under load, 28.7 ms alone); second run clean, 2874/2874, 23 min 43 s. Part G skipped (no client, E3). Next: Part H.## BUILD-3 Part H (2026-12-02): documentation for the next test release (docs only)
- H1 README: requirements (normal user first), what it checks (ESC list checked in the code), new options and output, "Copy fix script",
  exit codes with the D19 rule, status. H2 `docs/USER-GUIDE.md`: every page and report section, issued certificates and what they need,
  using a fix script responsibly, "needs rights", decommission readiness. H3 `docs/CHANGELOG.md` since v0.1.0-test1 (counts checked).
- H4 TEST-ROUND-1 and TESTING: steps 16 (read a fix script, never run it in the test) and 17 (the report); new exit criteria. No
  product code changed. Next: Part I (wrap-up).## BUILD-3 Part I (2026-12-02): wrap-up
- I1: nothing left injected; no test object in AD (sweep); the legacy faults are as they were (LDAP-only AIA/CDP on both legacy CAs,
  auditing off). Final runs: administrator 180 findings, exit 3; normal user 175, exit 3. Against the A2 baseline (162 / 158) only the
  intended changes: the new template and OID, the CES/CEP/alias detections, the certificates kept as inventory (one honest SAN Warning for
  the cross-forest test certificate), and this computer's enrolment-error history from Part D.
- I2: AUDIT-6-SCOPE (BUILD-3 area), ROADMAP (BUILD-3 follow-ups), PARITY, FIX-MODE §11, SCENARIOS (B2 status columns corrected). Final
  full suite: first run 2874, 2873 passed (the matrix timing test at 53.1 ms under load; 37/37 alone); second run clean, 2874/2874, 24 min 20 s.
- Open: C3-07, C3-10, C3-18; owner steps for the second forest and a test client; independent verification of BUILD-3 (B3-V).
## BUILD-4 Part A and B (2026-12-02): setup and the ground under a CA in the second tree (owner-approved lab repairs)
- A: ledger, name guard for the second tree and the partner forest (specific strings only; ordinary words still pass), NAMING roles
  (`branch-dc01`, `sub-ca03`, `Example-Sub-CA3`). Baseline runs: administrator 183 findings, normal user 178, exit 3 both.
- B (LAB-BUILD section 10): the second tree's DNS server forwarded to a dead address (an old address of the forest root DC) -> fixed;
  every machine followed the Hyper-V host clock -> root PDC on external NTP (reliable), all others on the domain hierarchy; the new
  server's "wrong clock" was its time zone; DHCP worked (the symptom was DNS) but its pool held the CA's static address -> excluded;
  no AD subnets -> both created. The router lets only the root DC reach the partner forest (owner steps). Gate passed. Next: Part C.
## BUILD-4 Part C (2026-12-02): the third sub CA, in the second tree (owner-approved build; LAB-BUILD section 11)
- `Example-Sub-CA3` on `sub-ca03.branch.example.test` under the offline root (ceremony through `web01`, path length 0, HTTP-first CDP/AIA),
  publishing its CRLs across the router to the `PKI$` share; `CORP\Cert Publishers` membership; templates `Example-DeviceAuth` (computers
  of both domains) and `Example-SCEPDevice` (NDES) as new copies; on the Online Responder. Proven: one enrolment from each domain,
  `-urlfetch` all Verified incl. OCSP; offline root shut down again.
- Learned: `-Credential` on the setup cmdlet needs the Enterprise Admin to be a local admin too (temporary, removed); `certreq -accept`
  refuses a CA certificate (`certutil -installcert` in a task works); the responder's app pool needs one recycle (again). No code changed.
- Next: Part D (NDES onto the new CA).
## BUILD-4 Part D (2026-12-02): NDES onto the new hierarchy (migration stage 1; LAB-BUILD section 12, SCENARIOS section 10)
- `ndes01` re-pointed to `Example-Sub-CA3` (documented uninstall/install, same account and HTTPS address, new RA certificates, device
  template `Example-SCEPDevice`); 6 minutes without SCEP. Two setup traps recorded (leftover IIS metabase key; admin on the remote CA host).
- Proven: anonymous GetCACaps/GetCACert return the new chain (HTTP and HTTPS), the admin page works on the host, NDES events clean.
- Product before/after (both accounts, exit 3): sees the new chain; defects B4-01 (NDES not tied to its CA in findings or readiness),
  B4-02 (unused legacy RA templates not named), B4-03 (a service's TLS certificate is not a readiness item); B4-04 a limit. No code changed.
- Next: Part E (the product against the bigger forest; E4 fixes B4-01..03 with C3-07, C3-10, C3-18).
## BUILD-4 Part E (2026-12-02): the product against the bigger forest, seven scenarios, fixes
- E1/E2: runs from both domains (SCENARIOS 3.10, 3.11), defects B4-05..B4-11. E3: seven scenarios on `Example-Sub-CA3` (3.12): 4 detected,
  3 missed (B4-12, B4-15, B4-17), one wrong first cause (B4-16), a firewalled CA called retired (B4-14, High), NDES not tied to its CA (B4-13);
  all restored to the baseline. New proven scripts RP-42..RP-45 (RP-42, RP-43, RP-44 offered; RP-45 not, B4-17).
- E4 fixed (red then green, "awaiting independent verification"): C3-07, C3-10, C3-18, B4-01, B4-05, B4-08, B4-09, B4-12 (new Cert Publishers
  check, proven live with RP-42), B4-13 (proven live, CA stopped), B4-14. Found on the way: the CES account reader lost objectSid (fixed).
  Open with reasons: B4-02/03/06/07/10/11/15/16/17 (SCENARIOS 2.3). E5: matrix timings robust (warm-up, GC, median of 7), budgets unchanged.
- Full suite: first 2905 run, 4 failed (tests behind the intended changes: Cert Publishers count, two scripts for a DNS finding); fixed;
  second 2905/2905 in 27 min 38 s. A debug write once overwrote Pester's own Pester.ps1 (restored from the identical package copy).
- Next: Part F (LAB-NEEDS done; AUDIT-6-SCOPE, USER-GUIDE, CHANGELOG), then Part G.

## BUILD-4 Parts F and G (2026-12-02): documents, clean-up, wrap-up
- F1 lab needs (private); F2 `docs/AUDIT-6-SCOPE.md` area 11 with the BUILD-4 commits and the claims that most need independent proof;
  F3 CHANGELOG (43 offerable scripts, the new checks and fixes, 76 defects in total) and USER-GUIDE (key-based renewal, NDES in readiness,
  the CES Read check in the rights table). ROADMAP: BUILD-4 follow-ups (B4-V verification, open defects, RP-45, lab needs).
- G1: nothing injected, the test user of the second tree removed, offline root off; final runs vs the A2 baseline show only intended
  changes (SCENARIOS section 10 note). G2: full suite 2905/2905 in 27 min 12 s.
- Next: independent verification of BUILD-4 (B4-V); owner decisions for B4-15/16/17; GUI polish session; lab needs in private LAB-NEEDS.

## RECOVER-1 (2026-12-02): state check after an unplanned reboot; leave nothing running
- State (read-only, no lab change): repo in sync; dev VM PKI files current and fetchable anonymously; lab CAs, NDES and the enrolment server
  answer, offline root off, nothing injected. Admin and normal-user runs equal BUILD-4's final runs (219 / 214 findings, exit 3); only
  elapsed-time wording differs.
- Cause of the ~25 stuck windows: the shared desktop collected report tabs handed to the shell, an unbounded wait in every window test, and a
  real modal message box the GUI can show (proven red). The product's own close is clean (idle 0.5 s, mid-run 7.2 s, nothing left).
- Fixed: dialog seam `Assert-MspkiGuiNoTestDialog`; window tests through `Invoke-TestStaWindow` (time limit); `tests\Invoke-MspkiTestSuite.ps1`
  (own process, tree ended on timeout, leftover check, `-CheckOnly`); `zzz-NoLeftovers` ends every suite. TESTING + CLAUDE.md rule.
- Full suite through the harness 2919/2919 in 28 min 15 s, leftover check clean (two earlier runs: git not on PATH; then an inherited
  'Stop' preference in the harness, fixed). Next: as BUILD-4; RECOVER-1 follow-up for the `tools\dev\` process starters (ROADMAP).

## AUDIT-6A (2026-12-02): independent release audit, first half (find and report only)
- Report: `docs/AUDIT-6A.md`. Nothing in the product, tests, tools or rubric changed; nothing changed on a lab server. Verdict: not ready
  for a test release. 37 findings: High 4 (A6A-01 script command line quoting, A6A-02 rubric, A6A-03 Overview map card, A6A-35 issued
  filter shown but not applied), Medium 19, Low 14. Every Part B sweep (AV/EDR, read-only, bounded discovery, hygiene) is clean.
- Suite 2919/2919 in 28 min 0 s; 44 % of it is the hygiene history scan (A6A-22). Rubric: not a pass (A5, A9, A10 6; A3, C1, C4 7).
  Persona ease 3.3. The 50 ms rule fails on every run for three stages with real files (A6A-34); the fix-script screen meets it.
- Next: ROADMAP "AUDIT-6A work package" (mechanical Highs first, then honesty, the GUI polish session, engine, owner decisions);
  the second half of the audit (Opus-built groups). Needs a person: screen reader, real high contrast, the window as the normal user.

## AUDIT-6B (2026-12-05): independent release audit, second half (find and report only)
- Report: `docs/AUDIT-6B.md`. No product, test, tool, catalog, playbook or knowledge file changed. Verdict: not ready for a test release.
  54 findings: Blocker 1 (A6B-01: RP-37 would remove a running CA's directory object when only the computer it runs on cannot resolve
  the CA's name; the product offered it in that case, proven live, script not run), High 10, Medium 24, Low 19.
- Live proofs (Part E, private ledger): 7 of 7 injected faults detected; 10 offered scripts run as offered, 8 full cycles, all good;
  RP-18 does nothing for the fault it is offered on. Lab restored (two boot faults repaired; details in E3). Leftover check clean.
- Next: ROADMAP "AUDIT-6B work package" (groups 1 to 3 block a test release), with AUDIT-6A's; owner rulings in Part G.

## TRUST-FW (2026-12-05): router rules for the forest trust (one-time owner authorisation; documents only)
- The rules were NOT applied: the one sign-in to the router the session was allowed (default name, lab password) was refused; nothing on
  the router changed. Design (10 aliases, 10 rules), click-by-click owner steps, rollback and a read-only proof script stay private.
- Found read-only: only the root DC passes the router to the partner forest; the partner forest has a second tree; the second tree's DC
  cannot resolve the partner zones. Proof script before: 8 pass / 22 fail (expected after the owner's rules: 30 / 0).
- Docs: `LAB-BUILD.md` §13 (what a forest trust needs on the network and why, how to write and prove the rules, mistakes); `SCENARIOS.md`
  §2.3 TF-01..TF-05 (trust view; TF-04 is the root cause of "Forest mode: Unknown"); `NAMING.md` (partner's second tree, the router).
- Next: the owner applies the steps; a session diffs the two backups and runs the proof; trust AES flag and enrolment rules are owner items.

## TRUST-FW-2 (2026-12-05): same job, resumed (router changed and put back; rules NOT applied)
- Signed in (second permitted attempt), took and checked the backup, read the real rule base: the owner's boundary block rules and
  narrow root-DC trust rules already exist, so the design was corrected first (5 aliases, 6 rules; LAB-BUILD §13.8 says what and why).
- Aliases added and read back correctly; the first rule was saved below the block rule (read-back mismatch = stop rule), so everything was
  removed again; second backup equals the first per interface. Proof 8 / 22 before and after; product view unchanged, no new defect.
- Next: the owner applies OWNER-STEPS v2 by hand (first: change the router password back); then a session diffs and runs the proof.

## FINISH-1 Part A (2026-12-05): fix-script safety by design. Fixed, awaiting final verification
- A1 to A3, A5, A6 (FIX-MODE section 12, D22 to D27): a script is offered only for a cause the run confirmed on a Confirmed finding; several
  are chosen by cause; a removal script stays locked until the retired CA's name is typed, is never in report.html and never a button.
- A4 (Blocker A6B-01): a CA whose name only this computer cannot resolve is a note, never a leftover. "Host gone" needs proof: the forest's
  DNS servers, asked directly, have no record AND the directory holds no computer account (FIX-MODE 12.11; topic `CA_HOST_NOT_RESOLVED_HERE`).
- Open: seven causes the engine cannot confirm yet and 25 entries under revision (ROADMAP); no script uses `ca-host-retired` today (D26).
- Next: Part B (honest score D27, AUDIT-6A Highs and Mediums, the 50 ms rule), then the new screens.

## FINISH-1 Part B (2026-12-05): honest score and the audit's UI findings. Fixed, awaiting final verification
- B1 (D27): a score without the administrator-only checks is partial and names what was not read. B2: every High and the on-screen
  Mediums of AUDIT-6A (A6A-35, 03, 04, 08, 09, 06, 05, 13, 14, 20, 11, 12, 18, 21, 15; 16 was closed by Part A; 07 and 17 by D23).
- Decisions: missing CA database reader = `UNSUPPORTED` in both reads (exit code unchanged); a failed local enrolment scores in
  "Enrollment services" with the verdict "Plan a fix"; Findings filters go behind one "Filters" button below 520 px of panel height.
- B3: A6A-28, 30, 36, 37. B4 (A6A-34): the three slow stages hold the 50 ms rule on every one of ten shows of a 245-finding estate.
- Open, measured: the Overview itself is built on the window's thread when results appear (about 1.4 s at that size; GUI-DESIGN 13.1).
  Open from the judge's list: issued grid and Timeline at the minimum size, Welcome and Learn at 1920, History's "unknown" rows,
  zoom bar over the map corner, A6A-33 (a severity for every Fail), A6A-27; tooling A6A-10, 19, 22, 24, 25, 32; exit code A6B-27, 49.
- Next: Part C (Decommission readiness, then the section 14 views), Part D (one quality loop), Part E (wrap-up).

## FINISH-1 Part C (2026-12-05): two new views on "CAs and templates". Fixed, awaiting final verification
- "Can I retire this CA?" (Decommission readiness, GUI-DESIGN 15): from a CA's pane and the palette; verdict in words, what blocks by
  kind with links to the evidence, clean-up, what could not be checked with the one action that closes each gap; changes nothing.
- "Addresses" (GUI-DESIGN 14.1, PW-3 and PW-4): the page's fourth view; every address with what each layer saw, native filters,
  copy address, CSV export, palette entries; columns follow the width (no sideways scroll). Both views: every state, 50 ms measured.
- Found and fixed on the way: a pane list of more than ten links showed no link at all (a CA with more than ten templates had an empty
  "What it serves"). Decisions: both views live inside the existing page; one selected address copies as the address alone.
- Left, in ROADMAP "FINISH-1 follow-ups": this computer's certificates, the rights topic, the CA certificate dialog, run options,
  "Check again" for one address. Next: Part D (one quality loop), Part E (wrap-up).

## FINISH-1 Part D (2026-12-05): one quality loop. Fixed, awaiting final verification; no rubric pass declared
- Two rounds on the full review set (32 sets; 1,377 and 1,384 frames; 35 and 11 opened). The review tool was repaired first
  (A6A-10). Round 1: seven visible faults fixed test first (ring caption, one "Showing" wording, cut section title, whole sentences
  under the score, a pane showing a filtered-out address, Addresses frames for every run).
- The real window by keyboard (tester harness, new steps FIXJOBS, RETIRE, ADDR): sample 23 pass and 1 information, administrator
  lab run 21 pass and 1 information; clipboard and saved file equal the catalog text plus the header. It found two faults, fixed
  test first: a removal script asked to confirm "the CA is retired" for a CA that runs (now "the earlier installation of <CA>",
  from the cause data), and the readiness pane contradicted itself for a CA the run holds no data on.
- Scores, rounds, timings and the defects still visible: GUI-DESIGN section 7 (FINISH-1). Open items of the keyboard run: ROADMAP
  "FINISH-1 follow-ups". Next: Part E (one timed full suite, documents, summary).

## FINISH-1 Part E (2026-12-05): wrap-up. Fixed, awaiting final verification; no release, no version change
- The first full run failed 11 tests: 9 in the release-zip test because the suite was started without `git` on PATH (TESTING.md says
  to put it there), and 2 real gaps of Parts A and B that the targeted runs had missed: two new engine functions were not listed in
  the simulation boundary (now exempt, each with its reason), and the coverage test still looked for the CA-side patterns in the
  area they were moved out of (A6A-04). Both fixed. The second run failed 1 of 3,212: an older test compared two graph builds whose
  time stamps straddled a second (clock pinned in the test). The third full run is clean: 3,212 run, 3,210 passed, 0 failed, 2 skipped.
- Documents: FIX-MODE 12.12, GUI-DESIGN section 7 (FINISH-1), REQUIREMENTS 11.10, DATA-MODEL (cause registry), AUDIT-6A and
  AUDIT-6B status notes, ROADMAP statuses and follow-ups.
- Next session (script repair and engine): repair and re-prove the 25 entries under revision, close the seven engine gaps of ROADMAP
  "FINISH-1: engine gaps", the exit-code findings A6B-27 and A6B-49, a severity for every Fail (A6A-33), the Overview off the
  window's thread. Needs a person: screen reader, real high contrast, DPI above 100 percent, the window as a normal user.

## FIX-6 (2026-12-05 to 06): script repair and engine, unattended and owner-approved. Fixed, awaiting final verification; no release
- Parts A to C: 25 scripts repaired and re-proven on the lab (inject, detect, fix as offered, verify, undo; one fault at a time,
  write-ahead ledger kept privately); RP-33, RP-37, RP-41 rebuilt with a positive proof of retirement and proven on test objects (still
  withdrawn). No entry changed state (D26: owner decision). Causes confirmed live: pool stopped, web site stopped, DNS name missing.
- D1 to D3: the AUDIT-6B engine findings, AUDIT-6A A6A-17, 19 (part), 24, 26, 27, 33, TF-01, 02, 04. D4: Part G rulings G1-1, G1-2,
  G1-3 (infrastructure and six rules), G1-6, B4-15 (RP-17 offer held until a lab proof). D5: the Overview off the window's thread,
  Enter to Copy in the removal confirmation, two pane wordings. Status tables: AUDIT-6A and AUDIT-6B, "Status after FIX-6".
- E1: every test object and backup removed from the lab; PKI container equal to its snapshot; final runs exit 3 for both accounts as
  at the start. (Corrected by FIX-7, V1-14: one IIS configuration backup of FIX-6 was left on `root-ca01` and one on `cepces01`, with
  18 and 22 of earlier sessions; FIX-7 copied all of them to private storage and removed them.)
- Full suite at the end of FIX-6 (recorded by FIX-7, V1-10): one timed run through the harness, 3,400 tests: 3,398 passed, 0 failed,
  2 skipped (18 min 56 s), at commit 641c589. Open for the owner: the 25 state decisions, RP-17 lab proof, TF-03, A6B-18/24/30/31/33 to 38/44 (13/82)/48/50b/51 to 54.

## VERIFY-1 (2026-12-06): independent final verification. Found and reported only; nothing fixed, no state changed, no release
- Report: `docs/VERIFY-1.md`. Verdict: Fix mode not ready as it stands. 31 findings (High 2, Medium 8, Low 20, Info 1). Reachable
  High: V1-01, a results file from elsewhere is trusted and can get a script offered, removal included. The window is not a rubric
  pass (A10 7; defects visible at a glance, W-01 to W-33). Holds live: the Blocker fix, the gate, the chooser, the removal lock, the partial score.
- Lab: 11 changes made one at a time for the B and C proofs, each written down first with its restore command and restored (private
  ledger); final runs of both accounts equal A2 (0 differences). 1,408 frames rendered, 501 opened; the window driven by keyboard.
- Note: commit `aa1a50c` of this session has a different noreply author address than the repository's configured one; not rewritten.
- Next: ROADMAP "VERIFY-1 work package"; the owner decides V1-01's design and the entry states (VERIFY-1 F3).

## 2026-12-06: FIX-7, the engine and safety findings of VERIFY-1 (owner decisions D28 to D30; record: `docs/FIX-7.md`)
- Closed, each red then green: V1-01 (D28 live run only), V1-05, V1-06, V1-07, V1-10, V1-11, V1-13, V1-15, V1-16, V1-18, V1-19, V1-20,
  V1-21, V1-22, V1-23, V1-25, V1-30, V1-31, W-32; V1-14 (lab IIS backups removed, copies kept privately); V1-17 checked. Lab proofs for V1-15,
  V1-18, V1-19 and V1-20, each fault restored. Entry states (D29): 22 Offerable, 19 Under revision, 3 Withdrawn.
- Full suite (git on the path): 3,492 tests, 3,490 passed, 0 failed, 2 skipped, 21 min 23 s; leftover check clean. Start and final runs of
  both accounts: 216 and 211 findings, exit 3, no status or confirmed cause changed.
- Next: GUI-7 (V1-24, V1-26 to V1-29, W-01 to W-31, W-33); a script session for V1-02, 03, 04, 08, 09, 12; independent verification of FIX-7.

## 2026-12-06: FIX-8, the script work VERIFY-1 left open (owner decisions D31 to D33; record: `docs/FIX-8.md`)
- D31 IIS read (`src/Discovery/WebServerState.ps1`): site and pool state of a non-CA web server that this run saw serving a PKI address;
  RP-24 reachable again. D32 backups in all 42 entries; V1-09 and V1-12 done; V1-02, V1-03 and V1-04 rebuilt (RP-37 and RP-33 stay
  Withdrawn, RP-29 Under revision). 21 live cycles passed; RP-14 and RP-15 not passed, RP-02 and RP-17 no cycle (owner items).
- Entry states: 23 Offerable, 18 Under revision, 3 Withdrawn. Final runs of both accounts equal FIX-7's except newer CRLs.
- Final full suite: 3,751 tests, 3,746 passed, 3 failed, 2 skipped, 21 min 26 s; leftover check clean. The 3 are the 1920 x 1080 GUI
  checks (C2), which cannot pass while the shared desktop is 1366 x 768; they passed in run 1 and alone at 3840 x 1080.
- Next: independent check of FIX-8 and of the rebuilds; owner rulings on RP-14, RP-15, RP-17 and RP-02; GUI-7.
## 2026-12-06: LAB-5, router certificate, watch-list, first SCEP enrolment, live cycles, PKI path check (record: `docs/LAB-5.md`)
- Harness: `-CheckOnly` reports the desktop size; a full suite refuses to start below 1920 x 1080 (one line, exit 4). Router web interface
  now presents a certificate from `Example-Sub-CA2` (DNS name and both addresses); old self-signed kept for a one-setting rollback.
- Watch-list (`-WatchAddress`, WL-01 to WL-06): one TLS read per listed address; four guided topics. First SCEP enrolment through
  NDES succeeded (developer tool; test key removed). PKI path check tool: all published paths agree; gaps L5-G1 to L5-G3 in ROADMAP.
- Live cycles: RP-17 passed after its held cause stamp was turned on (Offerable); RP-15 not passed (NDES only probable); RP-02 skipped
  (its fault would touch the Cloud PKI client's PTR). Entry states: 24 Offerable, 17 Under revision, 3 Withdrawn.
- Final full suite (3840 x 1080): 3,809 tests, 3,807 passed, 0 failed, 2 skipped, 21 min 6 s; leftover check clean. Final runs equal FIX-8's.
- Next: owner decision L5-G3 (RP-15); GUI-7 (watch-list screen); L5-G1 and L5-G2 in the endpoint table.

## 2026-12-07: FIX-9, a listed SCEP address as an NDES reference (L5-G3) and the RP-15 live cycle (owner decisions D34, D35; record: `docs/FIX-9.md`)
- L5-G3 (D34) in the engine: a full SCEP service address in `-WatchAddress` confirms a probable NDES host only when this run resolves it,
  gets GetCACaps/GetCACert answers whose CA certificate is an Enterprise CA found in AD, and matches the host by DNS name and AD computer
  object; else the host stays probable and the finding names the step. Never adds a host. Red 18/18, then green (`tests/Fix9.ListedNdes.Tests.ps1`).
- RP-15 live cycle on `ndes01`, both accounts, old and new build: run in full, **not passed**. With the pool stopped, step (b) cannot hold
  (HTTP 503 from the HTTP driver), so no cause and no offer, as D34 requires (F9-1); the refix also failed once on a pool still "Stopping"
  (script defect F9-2). RP-15 stays Under revision. Entry states unchanged: 24 Offerable, 17 Under revision, 3 Withdrawn.
- Final runs equal LAB-5's (216 / 211 findings, exit 3) apart from the listed-address note, its watch-list row, one time-dependent OCSP
  cache note and CRL ages. D35: RP-02 stays Under revision; the NDES Kerberos fault stays as a teaching fault (ROADMAP F9-3, after release).
- Suite: partial run on a 1366 x 768 desktop (182 of 188 files): 3,743 tests, 3,731 passed, 10 failed (GUI timing budgets and the History
  page on the small screen), leftover check clean. Final full suite (3840 x 1080): 3,827 tests, 3,825 passed, 0 failed, 2 skipped,
  21 min 55 s; leftover check clean.
- Next: owner decisions F9-1 (how RP-15 can be confirmed in the lab) and D34/D35 into CLAUDE.md; F9-2 script revision; GUI-7.

## 2026-12-07: FIX-10, decisions recorded, RP-15 pending states (F9-2) and a catalog race scan (record: `docs/FIX-10.md`)
- `CLAUDE.md` lists D34, D35 and the new D36 (RP-15 stays Under revision; no SCEP reference in the lab; host-side NDES confirmation after release).
- RP-15 script: waits up to 60 s for a settled pool and site before changing anything and for Started after a start; no raw IIS error.
  `tests/Fix10.Rp15States.Tests.ps1` red 11/11, then green. State unchanged (no live cycle). Playbook script block mirrored.
- Race scan, report only: RP-01, 19, 24, 28 (all Offerable) can start something in a passing state (ROADMAP F10-2). No lab change.
- Next: owner decision on F10-2; a live cycle for RP-15 when its cause can be confirmed (F10-1, after release); GUI-7.
- Full suite through the harness (3840 x 1080): 3,838 tests, 3,836 passed, 0 failed, 2 skipped, 21 min 55 s; leftover check clean.

## 2026-12-07: FIX-11, settle wait in RP-01, 19, 24, 28 and the catalog's exit codes (owner decisions D37, D38; record: `docs/FIX-11.md`)
- No exit-code convention existed; the owner's default (0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway) is
  in RP-01, 15, 19, 24 and 28. The other 39 entries differ (listed in FIX-11.md section 4; ROADMAP F11-2, after the release).
- RP-01, 19, 24, 28 got the settle wait (D37); `tests/Fix11.SettleWait.Tests.ps1` red 69/77, then green (79). Live defect F11-1 (RP-01
  asked the CA once, too early) fixed red then green. Each of the four passed a live cycle of this build, pending state caught live,
  and is Offerable again; RP-15 stays Under revision (D36). States: 24 Offerable, 17 Under revision, 3 Withdrawn.
- Final runs vs FIX-9: 212/207 vs 216/211 (FIX-9's used `-IncludeIssuedCertificates`: one Skipped per CA) plus CRL ageing.
- Full suite through the harness (3840 x 1080 throughout): 3,917 tests, 3,913 passed, 0 failed, 4 skipped, 22 min 24 s; leftover check
  clean. Earlier attempts lost window tests to the desktop switching size mid-run (FIX-11.md section 6).
- Next: independent verification of FIX-11; F11-2 and F10-1 after the release; GUI-7.

## 2026-12-07: GUI-7, the window at release quality (record: `docs/GUI-7.md`; decisions: `docs/GUI-DESIGN.md` sections 16 and 17)
- Defects: W-03 to W-31, W-33 and V1-24, V1-26 to V1-29 changed, each with a pure or window test where the harness can say it (the page
  list uses manual activation, WCAG 3.2.1); W-01, W-02, W-05 were FIX-7's and hold. Left: RP-03's Alias fill (needs a catalog change),
  the Issued empty state at 1920 x 1080 (owner to judge), W-31 has a guard test only.
- Rubric A10: nothing is cut without a way to read it (what changed per item is in GUI-7.md section 2; not scored here).
- Screens built: watch-list (add, remove, list, "Check again" for one address), the read-only bar of a loaded results file, the D34
  card, this computer's certificates, the CA certificate sheet, threshold options (session only), the rights table. No engine check,
  catalog entry, entry state or exit-code rule changed; four existing engine functions are exported for the window.
- Accessibility in code: one Tab stop per table, sensible order on six panels and every sheet, every control reached by Tab and named,
  system colours in high contrast, layout held at 125 % and 150 % (`Gui7.Access.Tests.ps1`).
- Finish: frames in `out\review-set\gui7-20261207-214331` (48 sets, 2,234 frames, both accounts). Full suite through the harness
  (3840 x 1080): 4,070 tests, 4,066 passed, 0 failed, 4 skipped, 23 min 47 s; leftover check clean. Three earlier runs failed: once on
  three guards the new screens tripped (fixed), twice on a single-sample 50 ms window test that fails the same way before GUI-7.
- Next: independent check of GUI-7 (rubric scores, frames, screens); owner items G7-2, G7-6, G7-10 in ROADMAP "GUI-7 follow-ups".

## 2026-12-07: VERIFY-2, independent verification of FIX-7 to FIX-11, LAB-5 and GUI-7 (record: `docs/VERIFY-2.md`)
- Judge and report only: no product code, test, catalog entry or state changed. Three live cycles (RP-28, RP-35, RP-42) passed,
  for both accounts, each restored and checked. Live D28 window test and live D34 checks done. The suite through the harness
  (3840 x 1080): 4,070 run, 4,066 passed, 0 failed, 4 skipped, 24 min 12 s; leftover check clean.
- Verdict at `957d109`: **not ready for a test release.**
  - V2-01 (High): "Open report" hands out fix-script text from a file opened from disk (D28).
  - V2-02 (High): W-19 not closed, `System.String[]` on map labels.
- Four Medium findings (badge in high contrast, watch-list in the score, RP-42 gating, RP-21/22 and D32), Low/Info items, state
  recommendations and the rubric (A4 7, A9 6, A10 6, C4 7; the rest as FINISH-1) are in the record.
- Next: fix V2-01 (Opus High) and V2-02 (Sonnet Medium), then re-prove; owner decisions in ROADMAP "VERIFY-2 work package".
## 2026-12-08: FIX-12, VERIFY-2's blockers, removal scripts, RP-03, RP-21, RP-22, RP-38 to RP-40 (record: `docs/FIX-12.md`)
- Owner decisions D39 to D45 recorded. V2-01 closed: a loaded file's "Open report" builds a fresh read-only report, and no report holds
  removal-script text (D39, D40), proven in the real window. V2-02: map labels (live: no type name on 44 nodes).
- V2-04 and the OCSP cache note (D41, D42); D34 for every listed address (D43); V2-05: RP-42's cause is Confirmed on the same read.
- RP-21 and RP-22: D32 backups, no IIS-store backup; live cycles passed. The 8 listed IIS backups were moved to private storage. Their
  source, RP-16/19/28/32/34, was not changed: ROADMAP F12-1.
- RP-03: alias filled from the finding, no doubled zone, D38 exit codes; live cycle passed. RP-38 to RP-40: one ghost-CA cycle each passed.
  The cycle found a gate defect: removal entries were matched by cause alone. Fixed: AppliesTo now narrows Removal entries.
- States: 27 Offerable, 16 Under revision, 1 Withdrawn. The 50 ms window tests (G7-10) take the median of five after a warm-up.
- Suite (3840 x 1080): 4,156 run, 4,152 passed, 0 failed, 4 skipped, 25 min 15 s; clean. Next: an independent check (F12-7), then the test release with the owner.

## 2026-12-08: DOCS-1, public documents made true for the build at HEAD (record: `docs/DOCS-1.md`)
- Documents only: AUDIT-6B 51 to 54; catalog statements to 27 Offerable, 16 Under revision, 1 Withdrawn; trust router rules recorded as applied
  and proven (LAB-BUILD 13.9); user rules since D27 in README and USER-GUIDE; CHANGELOG "Unreleased" draft; playbook index; links.
- Full suite (3840 x 1080): 4,156 run, 4,152 passed, 0 failed, 4 skipped, 23 min 50 s; clean. Two earlier runs had one failure each: a README
  statement a test requires (restored), and one 50 ms-family window timing spike (431 ms against 150; passed alone and on the next run).
- Next: independent check of FIX-12 (F12-7), then release preparation with the owner.

## 2026-12-08: LAB-6, post-quantum pilot hierarchy: stopped at the prerequisite gate (record: `docs/LAB-6.md`)
- Microsoft Learn's ML-DSA pages checked first. Both new servers run a pre-release Windows Server 2028 build (29706), not Windows Server
  2025 with KB5087539 or later; Windows knows the ML-DSA OIDs there, but that is not the documented AD CS platform. Build stopped as the
  prompt requires; nothing created on them, root time source not changed. Only lab change: one WinRM TrustedHosts entry on the dev VM.
- Written: `docs/HOWTO/pqc-pilot-hierarchy.md` (prepared, not yet run), `docs/LAB-6.md`; `docs/PQC-DESIGN.md` committed as it was;
  ROADMAP L6-1 to L6-5. No product code changed, so no suite; leftover check clean.
- Next: the owner's platform decision (L6-1), then the build and the PQC-1 baseline (L6-2).

## 2026-12-08: LAB-6 run 2, post-quantum pilot hierarchy built; PQC-1 baseline (record: `docs/LAB-6.md`)
- Owner decisions D46 to D48 recorded (preview platform, CRL share, naming rows). Gate passed: in-box AD CS on the Windows Server 2028
  preview (build 29706, expires 2027-10-15) installs ML-DSA-87 with the Microsoft Software Key Storage Provider.
- Built: ML-DSA-87 offline root (CRL to 2027-05-28; shut down), ML-DSA-65 enterprise sub CA publishing its CRLs itself through a new share
  (no firewall rule needed), two ML-DSA-65 templates; one certificate each for the dev VM; both chains verify with `certutil -verify -urlfetch`.
- PQC-1 baseline (both accounts): the pilot is found and named, but the product cannot verify ML-DSA signatures, so the run becomes exit 5
  (incomplete); a Pass overstates an unchecked signature; key size shown as 0 (ROADMAP L6-7 to L6-9). HOWTO now describes the real build.
- Needs the owner: the second tree's CA stopped answering RPC reliably (exit 4 in later runs; not the pilot); L6-6 before the preview
  expires. No product code changed, so no suite.

## 2026-12-08: PQC-1, Quantum Readiness engine and the three ML-DSA defects (record: `docs/PQC-1.md`)
- Fixed L6-7 to L6-9: ML-DSA signatures are verified by Windows' in-box enrollment verifier (D49), the generation finding no longer passes
  an unchecked signature (D50), post-quantum keys show their NIST level (D51). Red 11 of 11, then green.
- Built the Quantum Readiness engine (all of `docs/PQC-DESIGN.md` except the window page): inventory from every touchpoint, D52 platform
  verdicts, hierarchy facts, Stage 1 to 4 with next step, PQ-01 to PQ-12, report section and executive line, QuantumInventory.csv/.json.
  Exit-neutral (D53). Lab: Stage 3 Pilot for both accounts; pilot Post-quantum, the other two hierarchies Classical.
- Open: the legacy OCSP responder answers HTTP 500 since the legacy root CA host updated during the session (lab fault, owner); the window
  page (ROADMAP PQ1-5); gaps PQ1-1 to PQ1-7.
- Finish: owner decisions D54 (PQ1-1 closed: no forest-wide computer enumeration, ever; PQ-10, a "Relying parties beyond the PKI servers"
  learning card and the window model send administrators to their own management tools; red 5, then 9 of 9 green) and D55 (legacy OCSP
  HTTP 500 is a lab fault, ROADMAP PQ1-8). A Part 3 doc line that the name scan flagged was corrected inside its unpushed commit.
- Full suite (3840 x 1080): first run 10 failures from before PQC-1's engine work (the release did not ship the watch-list how-to the user
  guide links since DOCS-1; the demo-world check did not allow the NIST source host); both fixed. Second run 4,241 run, 4,237 passed,
  0 failed, 4 skipped, 23 min 51 s; leftover check clean. Peak memory of the harness tree 2.0 GB (Pester process 1.9 GB, falls back to
  1.4 GB; 1.0 GB at about 2,000 tests on 2026-11-29): grows with the test count, no leak found. Windows saw 6.1 to 6.6 GB, not 16 GB.

## 2026-12-09: FIX-13, legacy OCSP fixed, IIS-store backups gone, older IIS backups removed (record: `docs/FIX-13.md`)
- PQ1-8 (D58): the preview upgrade had left the legacy responder's three signing certificates without keys (HTTP 500). The stale entries
  were removed and the responder enrolled new ones from the existing template. OCSP Pass for all three CAs (product, both accounts; certutil).
- F12-1 (D56): RP-16, 19, 28, 32 and 34 back up only to their D32 folder. Red, then green (`Fix13.IisBackups`, 27). A passed live cycle each,
  with no IIS-store backup after any run. RP-16, 19, 28 and 34 are Offerable again; RP-32 stays Under revision. The RP-32 cycle also found
  and fixed its printed undo line, which had lost `$_`. The first RP-28 cycle was cut off when its host was powered off from outside the
  guest (event 41, no bugcheck; the script never ran there): not counted as a script failure; restore check passed and the cycle was re-run.
- F12-2 (D57): the 13 older IIS backups on `web01` were copied privately, checked by hash and removed. Final runs exit 3 for both
  accounts (PQC-1: 4); every difference is explained; Quantum Readiness unchanged.
- Full suite 4,268 run, 4,263 passed, 1 failed (the A6A-34 50 ms timing test; it passed twice alone afterwards), 4 skipped, 26 min;
  leftover check clean. Next: ROADMAP F13-1 (correlation folds two checks of one LDAP address), F13-2, F13-3.

## 2026-12-09: FIX-14, no timing test fails on one noisy sample (record: `docs/FIX-14.md`)
- One shared helper (`tests\TestTiming.ps1`: median of five after a warm-up, with its own test) now serves every timed test that rested on
  one sample or a worst case (18 rows in 11 files, F13-3's included). No budget value, product code or lab change.
- The 12 changed or new test files passed five times in a row (283 of 283). Full suite 4,273 run, 4,269 passed, 0 failed, 4 skipped,
  27 min 47 s; leftover check clean. ROADMAP G7-10 and F13-3 closed. Next: ROADMAP F13-1, F13-2.


## 2026-12-09: CHECK-3A, independent check before a test release, except the window's look (record: `docs/CHECK-3A.md`)
- Verdict: not ready yet. One High finding blocks it: C3-01, a false Confirmed OCSP Fail (exit 4). It happens when a newer certificate
  with a CA's subject sits in NTAuth or AIA, because the OCSP request uses the newest certificate with the CA's name, unverified. The
  live F12-7 item proved it. Plus six Low and eleven Information items.
- Held: V2-01 and D39/D40 on every route (own-saved, foreign and edited files, both accounts); the D23 and removal gates; D41, D42, D49,
  D53, D54; all 77 algorithm identifiers. Live cycles passed for RP-04 (NTAuth test certificate), RP-40 (ghost CA) and RP-19 (in place of
  RP-34, which would change IIS authentication; D37 proven live). All lab changes restored, with hashes equal to before.
- Full suite 4,273 run, 4,269 passed, 0 failed, 4 skipped, 28 min; leftover check clean. No code, test, catalog or entry state changed.
- Next: an engine fix session for C3-01 (ROADMAP "CHECK-3A work package"), then CHECK-3B after the next GUI session.

## 2026-12-09: FIX-15, CA identity by keys, damaged results files, removal undo, auditing, DSA (record: `docs/FIX-15.md`)
- D59 (C3-01 High, C3-02): a CA's certificates are tied to it only by keys. A certificate that only copies its subject is a lookalike
  leftover. OCSP requests are built only from the current, time-valid certificate that chains to a trusted root. F12-7 repeated live:
  exit 3 (was 4).
- D61 (C3-03): an edited or partly unreadable results file gets a read-only report of everything readable, plus one line naming what was
  not read. D60 (C3-04, C3-05): the RP-38 to RP-40 undo restores every value and the security descriptor, and names what it cannot
  restore before any change. CA names are escaped (RFC 4514). One ghost-CA cycle each, with a comma and a plus sign in the name, undo
  hash-equal: Offerable again.
- D62 (C3-06): "Partly checked: CA auditing". D63 (C3-07): DSA is weak today. F13-1: only the same check is folded.
- Final runs: exit 3 for both accounts, every difference explained. Full suite 4,329 run, 4,325 passed, 0 failed, 4 skipped, 28 min; leftover check clean. Every lab change was removed and checked by
  hash.
- Next: ROADMAP F15-1 to F15-4 and the rest of CHECK-3A (C3-08 to C3-18), then CHECK-3B.

## 2026-12-09: MIG-0, evidence audit for the Migration Planner (no code, no lab change)
- New `docs/MIGRATION-EVIDENCE.md`; `docs/MIGRATION-DESIGN.md` committed as approved. Components: 5 Yes, 5 Partly, 4 No. Rules: 9, 6, 5.
- Cannot be filled within the rules (checklist): network paths from other subnets (MR-19) and consumers outside the PKI (MR-20). The
  "PKI path check" the design names is a developer tool, not part of the product.
- Next: owner decision on extra CA-side reads (widens D11), then MIG-1 (ROADMAP).

## 2026-12-09: NIGHT-2 Part 0, RP-39 and CA identity by key (records: ROADMAP F15-3, F15-4; ledger private)
- F15-3: RP-39 went Under revision, then removes every CDP object of the retired CA in its host container (the earlier keys' "CA(n)" too),
  never one of another host container, and its undo restores every object (and the container when it removed it). One ghost-CA cycle
  with three CDP objects and a decoy, both accounts, undo hash-equal, lab restored and checked by hash: Offerable again (26 offerable).
- F15-4: a CA certificate in an AD object (AIA, Certification Authorities, NTAuth) is tied to a CA by key or previous-CA hash only, never
  by the object's name; an untied certificate in an object named after a CA is a lookalike of it ("in the AD object of", D59).
- Owner decisions D64 to D68 recorded (rights principle, rights per runbook step, D11 widened, Migration view, network paths from this
  computer only). Full suite 4,344 run, 4,340 passed, 0 failed, 4 skipped, 29 min; leftover check clean.
- Next: MIG-1 on branch `feature/migration-planner` (not merged into main).

## 2026-12-09: NIGHT-2 Part 1, MIG-1 Migration Planner engine (branch `feature/migration-planner`; record: `docs/MIG-1.md`)
- D66 reads in the CA-side reader (periods, publication addresses with tokens, exit modules, database and log size, CAPolicy.inf presence);
  same WinRM channel, file metadata only, never a finding or the exit code. Lab: read on every CA host the admin may read.
- Engine: facts with evidence states, address classification, offline roots as subjects, MR-01/02/06/07/13/14/16/17/18 (+19, 20), verdict
  and complexity, seven-phase CA runbook with rights per step (D65), Migration view data model (D67), exports, before/after; `-MigrationPlan`.
- Lab proof read-only: legacy root and modern sub CA Blocked (directory CDP path names the host container), pilot sub CA Ready with
  prerequisites, offline roots "Not enough evidence" (read on the root). D64 check: no read needs Domain or Enterprise Admins; wording gaps N2-1.
- MIG-2 not built (usage). Next: MIG-2, MIG-GUI, N2-1 to N2-3.
- Finish: final runs of both accounts on main and the branch exit 3 with the same findings (only the OCSP cache note differs from FIX-15,
  D42). Branch suite 4416/4403/9 failed (release-zip: builder refuses the runbook data file until N2-3)/4 skipped; clean.

## 2026-12-10: DAY-3 Part 0 on main, rights wording, return codes, commit guard (ledger private)
- N2-1 (D69): every "needs rights" text of the engine, reports and diagnosis data names the exact right and the host or CA
  (`Get-MspkiRightPhrase`: "local Administrators on <host>", "the Read permission on the CA <CA>"); window texts left for a GUI session.
- N2-2: the CA-side, NDES and IIS readers compare WMI return values as unsigned 32-bit numbers; a wrong-type answer no longer breaks the read.
- D70: `tools\dev\Test-MspkiCommitMessage.ps1` (local commit-msg hook) refuses invisible characters in a subject; the three pushed subjects
  with a byte-order mark stay (no rewrite). Tests: Day3.Rights, Day3.ReturnCodes, Day3.CommitGuard (red then green).
- Full suite on main: 4,373 run, 4,369 passed, 0 failed, 4 skipped, 27 min 36 s; leftover check clean. Next: Parts 1 and 2 on the branch.

## 2026-12-10: DAY-3 Part 1 on the branch, MR-01 and "Blocked", runbook data rule, rights (record: `docs/MIG-1.md` 4b, design 17 and 18)
- D71: an old address inside issued certificates is a prerequisite with a dated standard remedy (directory: publication-only entry for the
  old container; name: alias; IP: address takeover), shown as a coexistence item; publication-only and alias addresses are not MR-01.
- D72: "Blocked" only for MR-06 (unknown custom module) and MR-16 (planned target cannot use the key); an expired root CRL is a prerequisite.
- D73: runbook data rule in CLAUDE.md rule 6, release-builder exception by full path; X-05 and the "verify" rights checked on Microsoft Learn.
- Lab (read-only): legacy root and modern sub CA "Ready with prerequisites". Next: Part 2 (MIG-2, the other roles on a server).
## 2026-12-10: DAY-3 Part 2 on the branch, MIG-2: the other roles on a server (record: `docs/MIG-2.md`, design section 19)
- Role index (Web Enrolment, OCSP, CEP, CES, NDES, web publishing; alias to canonical; same-address names kept apart), role servers as
  candidates with role-only plans, rules MR-03 to 05, 08 to 12 and 15, verdict drivers without double counting, role runbook steps
  (Scope, `Role:` conditions, rights with Learn sources), role nodes in the Migration view. 24 tests, red then green.
- Reads only with `-MigrationPlan` (D66): IIS first, then OCSP configurations, IIS_IUSRS (group references: remote sessions cannot follow
  them), share permissions; read methods only, never admin$ or C$. Lab proof read-only on the CEP/CES, NDES, legacy root and web servers.
- Untested in the lab: HSM, key archival, cross-forest CEP/CES, Intune connector, NTFS permissions, remote shares, refused reads. Next: FINISH.
## 2026-12-10: DAY-3 FINISH
- Branch full suite (harness, desktop 3840 x 1080, release-zip tests included): 4,511 run, 4,507 passed, 0 failed, 4 skipped, 30 min 30 s;
  leftover check clean. The first full run (overlapped by a second launch for about 70 s) found MigrationRoles.ps1 naming paths below the
  Web Enrollment root (rule 4): fixed in `35b8c77` (classifier in NdesProbe.ps1); its other failure was 3 test keys left by the stopped launch.
- Final runs, both accounts, main and branch: exit 3; the only difference from NIGHT-2 is the information-only OCSP response-cache note (D42).

## 2026-12-10: DOCS-2, public documents made true for test release 2 (documents only; record: `docs/DOCS-2.md`)
- CHANGELOG "Unreleased" covers everything since DOCS-1; README and user guide gained Quantum Readiness and the rights principle (worded
  for the health check: some repair scripts the user runs need Enterprise Admins). Catalog statements match main (27 / 16 / 1).
- Next: release preparation (packaging). Open: the release zip does not ship `docs/HOWTO/quantum-readiness.md`, which the README links.

## 2026-12-10: NIGHT-3, catalog hardening (branch `feature/catalog-hardening`; record `docs/NIGHT-3.md`)
- Owner decisions D74 to D77 (CLAUDE.md on this branch): exit-code convention for every entry (F11-2), CA restarts wait for the CA to
  answer (D45), RP-37's undo restores every value (F15-2), entry states on this branch only. 40 of 44 entries now follow the convention.
- 23 Offerable entries revised and live-proven again (old and new build, both accounts, refusals, fix, undo, fix again, second run,
  restore check, final runs equal); RP-21 got a folder check after its first cycle found that a mistyped folder was accepted. RP-16, 20,
  34 left unconverted (their proof would change IIS authentication or publish a CRL). 14 Under revision entries converted, states unchanged.
- RP-37 rebuilt on RP-38 to RP-40's D60 pattern (red on main's text, also live: crash and exit 0); one ghost-CA cycle passed (undo
  hash-equal); stays Under revision for the next independent check. States: 27 Offerable, 16 Under revision, 1 Withdrawn (as main).
- Full suite 4596 / 4592 passed / 0 failed / 4 skipped, 29.5 min, clean. Final runs equal to DAY-3's main runs except the legacy root
  CRL passing 75% of its lifetime (time). Next: independent check of this branch and of RP-37; convert RP-16, 20, 34 when they can be proven.

## 2026-12-10: NIGHT-4 Part A, last catalog cycles, merge into main, release zip (record `docs/NIGHT-4.md`; ledger private)
- Owner decisions D78 to D82 recorded in CLAUDE.md (live-cycle authorisation, merge, release zip, weak-today health check, offline-root evidence).
- RP-20 follows the exit-code convention and asks the CA to answer before it publishes; live cycle passed on the branch (one authorised
  CRL), Offerable. RP-16 and RP-34 not converted: their targets (Web Enrollment, CES/CEP applications) are not on the dev VM's PKI web
  site, the only place D78 allows; they keep main's proven text. 41 of 44 entries follow the convention.
- Item 2: main merged into the branch (nothing new); full suite 4604 / 4600 passed / 0 failed / 4 skipped, 30.5 min, clean.
- Item 3: merged into main ("Merge catalog hardening (NIGHT-3, NIGHT-4)"). Release zip (D80): the eight documents README.md links now ship,
  and the link check covers every shipped page, README included (red 2, then green). Main suite 4607 / 4603 passed / 0 failed /
  4 skipped, 30 min, clean. Final runs of both accounts equal to NIGHT-3's by signature (exit 3); message differences are time and
  RP-20's CRL. Main: 27 Offerable, 16 Under revision, 1 Withdrawn. Next: Part B branches; RP-16 and RP-34 need an authorisation (N4-1).
- Part B (branches, not merged): PQC-2 on feature/quantum-readiness-2 (PQ1-2, Stage 4 from issued counts, D81 weak-today health check);
  MIG-3 on feature/migration-planner (main merged in; D82 offline-root evidence import). The history hygiene scan reads every branch:
  `cabforum.org` (a PQC-2 source) added to its allow-list here too. Records: `docs/NIGHT-4.md`, and PQC-2.md / MIG-3.md on the branches.

## 2026-12-10: MIG-3 on feature/migration-planner (NIGHT-4 Part B item 5; record `docs/MIG-3.md`; not merged)
- The new main (NIGHT-4) merged into the branch; four add/add conflicts kept both sides; release 15/15 on the merged branch.
- D82: `-MigrationOfflineRootEvidence` imports a results file made on the offline root: accepted only when its machine store holds the
  root's certificate; labelled with computer and date; stale past 30 days (facts Inferred); for that root only; read-only, nothing from the
  file becomes a finding, fix or command. Foreign and edited files refused with one plain line. Red 18, then green 18.
- The history hygiene scan reads every branch: `cabforum.org` (PQC-2 source) added to its allow-list. Next: M3-1 (window), M3-2 (owner).

## 2026-12-11: GUI-8, group 1 of 3: window defects (main)
- V2-03: the Administrator badge has its own palette keys and takes system colours in high contrast. G7-6: the window's minimum height
  is 600 (was 700); below 740 px of height the pages go to a short layout (tight margins, no page subtitle, the environment as one line,
  the map legend behind a "Legend" button) and anything that still overflows scrolls. V2-09: the map's opening view never cuts a node at
  the top, and the minimap moves to the free corner instead of covering nodes (125 %, 150 %, minimum size).
- F15-1: a certificate that only copies a CA's subject is labelled "lookalike leftover" in the Timeline, the chain picker, the chain card
  and the CA certificate sheet. D69 in the window: every line that says an account needs rights names the right and the host or CA
  (CA card, Objects, coverage, issued certificates, retire pane, score lines, verdict, welcome line), from the finding's own words;
  `Get-MspkiRightPhrase` is exported for it (read-only accessor). The refused-AD headline is unchanged (TESTING.md quotes it).
- Tests: `Gui8.Defects` (30, pure) and `Gui8.DefectsWindow` (18, window), each red on the old code first; seven older tests that pinned
  the vague words now expect the exact right. A batch of 85 GUI test files: 2028 run, 9 failed (all pinned old wording), fixed and re-run green.
- Next: group 2 (the Quantum Readiness page), group 3 (rubric lines A4, A9, A10, C4), then the frame set and the one timed full suite.

## 2026-12-11: GUI-8, group 2 of 3: the Quantum Readiness page (main)
- New page "Quantum Readiness" (tenth in the page list, before Learn; Ctrl+K and a line on the Overview open it), built on
  `Inventory.QuantumReadiness` as PQC-1 makes it: the stage stepper with the one next step and the criteria in words; the 2026 to 2040
  timeline with the 2030 and 2035 lines and one bar per CA certificate (a bar opens the CA certificate sheet); hierarchy cards with
  chips and the Classical / Mixed / Post-quantum fact; the inventory (search, four filters, one Tab stop, sorted from the keyboard,
  columns fitted to the page and the data); plan cards; learning cards with sources; CSV and JSON export through the engine's own
  converters into the run's folder. Partial evidence is said in the heading, a pill and a box that names the exact right (D69).
- Files: `src/Gui/GuiQuantum.ps1` (pure view model), `src/Gui/GuiQuantumPage.ps1` (window side), the page in `MainWindow.xaml`, hooks in
  `GuiApp.ps1`, the page row in `GuiPalette.ps1`, frames 38 to 38i, 95 and 96 in `GuiSnapshot.ps1`. Decisions: GUI-DESIGN section 18.
- Tests: `Gui8.Quantum` (pure) and `Gui8.QuantumWindow` (the real window: both accounts, results without the section, the minimum size,
  125 %, 150 %, three palettes). `Docs` and `GuiPalette` now count eleven pages.
- Open for the owner: README.md and docs/TESTING.md do not name the new page in their page tables (GUI-8 may not change them);
  `Docs.Tests` lists that one page by name and fails when the row is added, so the list is emptied then.
- Next: group 3 (rubric lines A4, A9, A10, C4), then the frame set and the one timed full suite.

## 2026-12-11: GUI-8, group 3 of 3: rubric lines A4, A9, A10 and C4 (main)
- New test `Gui8.Rubric`: the real window, off-screen, on 20 places (eleven pages, five more views of "CAs and templates", the command
  palette, three sheets) in the light, dark and high-contrast palettes. A4: every text of an enabled element is measured against what
  is behind it (4.5:1; 3:1 for large text and icons). A9 / A10: no text is a type name or a format placeholder (the V2-02 kind).
- Found and fixed with it: after a theme switch the full-page Discovery map kept the node icons of the other theme (dark icons on the
  dark map, 1.5:1 to 2.4:1) until a filter changed. `Set-MspkiGuiTheme` now draws that map again (same filters, zoom, selection).
- Nothing else was found: about 14,700 texts measured, none below its floor, none raw. The lines are not scored here (CHECK-3B does).
- Next: the full frame set, the one timed full suite, docs/GUI-8.md.

## 2026-12-11: GUI-8 finished (main)
- Last window change: on a narrow window the Quantum inventory writes the kind of item under the name, so real CA names stay whole
  (seen in the review frames of a lab run; tested red, then green).
- Frames for CHECK-3B: 52 sets, 2,769 frames, none failed (both accounts, light, dark, high contrast, the minimum size, 1920 x 1080,
  125 %, 150 % and a maximised window at 150 %), 266 of them of the Quantum Readiness page; under `out\review-set\`, never committed.
- The one timed full suite through the harness: 4775 run, 4771 passed, 0 failed, 4 skipped, 29 min 51 s; leftover check clean.
- Record: `docs/GUI-8.md`. Open items: ROADMAP "GUI-8 follow-ups" (G8-1 to G8-7): README and TESTING page rows, a shortcut for the
  new page, things that need a person. The rubric lines were not scored.
- Next: CHECK-3B (independent check of the frames and the rubric).

## 2026-12-11: CHECK-3B, independent release check of main (findings only)
- Window, Quantum Readiness page, catalog and release zip at `1618893`. Verdict: ready after the listed fixes; no release blocker, ten
  findings "Fix before release". Seven rubric lines at 6 or 7. Owner decisions D83 to D87. Nothing was fixed. Record: `docs/CHECK-3B.md`.
- Next: FIX-3B (engine, texts, tests), then GUI-9 (window).

## 2026-12-12: FIX-3B, the CHECK-3B findings outside the window's layout (main)
- Closed: C3B-01, 07, 11, 13, 17, 18 and the non-window parts of C3B-10 and C3B-20, each red first. Owner decisions D88 to D92. No lab change.
- Text-only rule for proven fix scripts (D89) enforced by a test: 28 entries hold (27 Offerable and RP-37). RP-37 is recommended Offerable;
  its state is unchanged.
- The one timed full suite: 4886 run, 4882 passed, 0 failed, 4 skipped, 30 min 24 s. Final runs of both accounts equal CHECK-3B's apart from wording.
- Record: `docs/FIX-3B.md`. Open items: ROADMAP F3B-1 to F3B-11. Next: GUI-9 (the window list in that record).

## 2026-12-12: GUI-9, the window findings of CHECK-3B (main)
- Closed: C3B-03, 04, 05, 06, 08 and the window parts of C3B-10 and C3B-20, each red first. New whole-window audit for cut text
  (`Gui9.CutText`): 39 texts cut without an ellipsis before, none after. No redesign, no lab change.
- The one timed full suite on `974e6f7`: 5062 run, 5058 passed, 0 failed, 4 skipped, 33 min 43 s, clean. 52 frame sets, 3,073 frames.
- Final runs: exit 3 for both accounts; 274 findings as a normal user, 281 as an administrator. Record: `docs/GUI-9.md`. Next: CHECK-3C.

## 2026-12-12: CHECK-3C, targeted check of the CHECK-3B fixes (findings only)
- Verdict: ready after the listed fixes; no release blocker. C3C-01 to C3C-04 before release preparation, C3C-05 to C3C-13 after the
  release. Four rubric lines stay at 7 until C3C-01 and C3C-02 are fixed. Owner decision D93. Record: `docs/CHECK-3C.md`. Next: FIX-3C.

## 2026-12-12: FIX-3C, the last fixes before test release 2 (main)
- Closed, each red first: C3C-01 (the Overview's CA cards show the CA's name, with a short badge and a line for the missing right), C3C-02
  (the lists of certificates follow the width of the window; the watch-list had the same fault), C3C-03 (PQ-06 and PQ-07 give the real
  reason), C3C-04 (advice points only to what the user has), C3C-06 (the contrast audit holds its theme: 120 places, none under its
  floor), D86 (the release zip ships the animation README.md shows). No lab change, no entry state or score rule changed.
- The one timed full suite on `13ca78c`: 5118 run, 5114 passed, 0 failed, 4 skipped, 35 min 3 s, clean. Final runs of both accounts equal
  GUI-9's (exit 3; 274 and 281 findings). 45 frames of the two window repairs.
- Open items: ROADMAP "CHECK-3C and FIX-3C follow-ups". Record: `docs/FIX-3C.md`.
- Next: a check of two window places and two texts (as CHECK-3C proposes), then release preparation by the owner.

- REL-2A (2026-12-13): test release 2 prepared, not published (no tag, no release). Version v0.1.0-test2, CHANGELOG section, `docs/RELEASE-NOTES-0.1.0-test2.md`; zip built from `8038755` (164 files, check clean); normal-user run from the unzipped folder equals FIX-3C's (exit 3, 274 findings, score 89). Harness areas 713 run, 712 passed, 1 skipped. Next: owner publishes.

## 2026-12-10: PQC-2 on feature/quantum-readiness-2 (NIGHT-4 Part B item 4; record `docs/PQC-2.md`; not merged)
- PQ1-2: the opt-in issued-certificate reader also reads each key's algorithm identifier and length; each CA's summary counts per
  algorithm family and level; Quantum Readiness coverage, model and QuantumInventory.json carry them. Stage 4 now also counts valid
  post-quantum certificates issued to requesters other than this computer and the running account (those two are pilot evidence).
- D81: new weak-today health check (CA certificates and published templates; Warning when confirmed; no double report with the generation
  check; topic WEAK_TODAY_CRYPTO). PQ-03 links to it. Red 30, then green 31. Lab: one new real finding (SHA-1 request hash on the OCSP
  signing template); exit 3 unchanged. Next: GUI table for the counts (P2-1); owner on DSA and the CA hash setting (P2-2).

## 2026-12-13: NIGHT-5 B2 on `feature/quantum-readiness-2` (not merged)
- Test release 2 was not published: the full suite on the build commit (main `0c17536`) failed two window time budgets. The after-release
  items for main were skipped, as the session's plan says.
- Main merged in (`604291d`, both sides kept). D83 built: DSA keys, and the hash each CA signs with (`docs/PQC-2.md`). Lab runs, read-only,
  one per account: exit code 3 as before, seven CAs sound, no new real finding.
- Doubt recorded: Quantum Readiness Stage 4 now usually reads "could not check" (ROADMAP, "Left for CHECK-4"). Next: CHECK-4.

## 2026-12-13: NIGHT-5 B3 on `feature/migration-planner` (not merged)
- Test release 2 was not published: the full suite on the build commit (main `0c17536`) failed two window time budgets. The after-release
  items for main were skipped, as the session's plan says.
- Main merged in (both sides of two documents kept). Main's plain-words rule caught internal labels in the planner's texts: reworded.
- D84 built: a run on a standalone root by a local Administrator reads that CA's settings there, read-only; otherwise "Could not check"
  names the right and the host (`docs/MIG-3.md`). Tests only: the offline roots stayed off.
- Next: CHECK-4 (ROADMAP, "Left for CHECK-4"), M3-4 (use those settings in the import).

## 2026-12-13: NIGHT-5, test release 2 not published; both feature branches brought up to main (recorded here by REL-2D)
- Main: reports, result files, exports and the run log name the full version (D96); tester documents for round 2; D94 to D96. The full
  suite on the build commit `0c17536`: 5138 run, 5132 passed, 2 failed, 4 skipped. Both failures were page-switch times (map 163 ms,
  Timeline 160 ms, limit 150), so nothing was published and the after-release items for main were left.
- `feature/quantum-readiness-2` (`db18019`, not merged): main merged in; D83 built (DSA keys, the hash each CA signs with); one lab run per
  account, exit 3 as before. `feature/migration-planner` (`45e2765`, not merged): main merged in; D84 built, proven by tests only. Their
  suites ended with only page-switch times over the limit. What an independent check must judge: ROADMAP, "Left for CHECK-4".

## 2026-12-14: REL-2D, the Timeline and the Discovery map are shown faster (main; owner decision D97; no lab change)
- Cause: the first list, menu or tooltip that opens connects Windows' accessibility service. From then on WPF reports every text, button and
  scroll bar of each page it shows, hidden and empty ones too (about 0.2 ms each). Every user is in that state within seconds; in the suite
  a GUI-9 test opened a list before the two timings ran. The commits since FIX-3C were not slower.
- Fix, with fewer and lighter parts: icons of rows, badges, panes and the map are drawn only; a map label is one text; parts a row does not
  show are not made; the hidden tree is not rebuilt; the Timeline axis is drawn once, not twice; selectable values have no scroll viewer.
- Medians in a used window: Timeline 149 to 90 ms, map 145 to 70 ms. Alone (five runs each, `13ca78c` / `0c17536` / fix): Timeline
  70 / 71 / 58 ms, map 49 / 50 / 46 ms. New checks at 120 ms, red first: `tests/Rel2d.PageSpeed.Tests.ps1`. The 150 ms tests are unchanged.
- Proof of no visible change: 90 frames before and after (both accounts, three palettes, minimum size, 150 %, standard size). All 36 of the
  Timeline and the map are identical pixel for pixel; 14 of other pages differ by 1 of 255 in a few pixels.
- Found on the way and fixed, red first: on History, when the runs were read in more than one step, the forest of the first run read was
  kept as if the user had chosen it, and the forest box could not go back to the first forest.
- Seen, not changed: the Timeline's rows ask for icon sizes of 16, 14 and 11, but always showed 12 (a whole number does not bind there).

- **Released (2026-12-14): v0.1.0-test2, test release 2, a pre-release on GitHub.** Tag on `8d3552f`; 165 files; full suite on that commit 5148 run, 5144 passed, 0 failed, 4 skipped, 36 min 29 s; normal-user run from the unpacked zip: exit 3, 273 findings, score 89 (one information note fewer than before: the OCSP answer was fresh).

## 2026-12-14: REL-2D part 3, after-release items on main (no lab change; every item red then green, one commit each)
- Closed: F3B-1 `d0a7a3b`, F3B-2 `ba96dba`, F3B-6 `12168f3`, C3C-05 `b8098cd`, C3C-08 `f8483e2`, C3C-09 the scan `a415550`, C3C-10
  `a18cfbc`, C3C-11 `f5c47c0`, the card corners (R2D-2) `289315e`, C3C-12 `dceb005`, C3C-13 `8cffb9d`, C3C-07 `8dd7338`. The window
  items were measured in frames of the released window and of the new one; details per item in `docs/ROADMAP.md`.
- Doubt, smaller change taken (C3C-09): the words "playbook" and "FIX-MODE.md" inside fix scripts stay. The text-only rule allows the
  change, but it writes a new text hash into 28 proof records, which this session may not change. The scan pins the 51 known places.
- Not done, with the reason in ROADMAP: F3B-3, F3B-5, F3B-10 (owner), F3B-4 and R2D-1 (a visible design choice), F3B-8, F3B-9 and F3C-1
  (lab authorisation).
- Limit of C3C-11's test: WPF draws a focus ring only after a real key stroke, which a test cannot send. The ring's own template is
  measured on the row in another in-box adorner instead; a look with a real keyboard in a contrast theme is still worth a minute.

## 2026-12-14: REL-2D part 4 on `feature/quantum-readiness-2` (not merged into main)
- Main merged in (`d7bcf38`: v0.1.0-test2 and its after-release items), both sides kept. Quantum Readiness stage 4 now has the branch's
  rule (issued certificates) and main's (a watched address that gave no certificate). One of main's tests now gives the issued
  certificates, because "not met" needs them read on this branch.
- Lab proof repeated on the merged code, read-only, one run per account: exit 3 for both, 276 and 283 findings, scores 88 and 85, stage 3;
  no difference from NIGHT-5's runs and no new real finding.
- Full suite on the merge (run in REL-2D): 5268 run, 5264 passed, 0 failed; leftover check clean. Next: CHECK-4.

## 2026-12-14: REL-2D part 4 on `feature/migration-planner` (not merged into main)
- Main merged in (`9c0fcd9`: v0.1.0-test2 and its after-release items). Only PROGRESS and ROADMAP conflicted; both sides kept. The runbook's own
  step numbers still pass main's stricter plain-words scan.
- Full suite on the merge: 5397 run, 5393 passed, 0 failed; leftover check clean. No branch feature was changed. Next: CHECK-4.

## 2026-12-14: REL-2D finished (main; both feature branches brought up to main, neither merged into it)
- Main, full suite on `3aa3b10`: 5210 run, 5206 passed, 0 failed, 4 skipped, 36 min 40 s, leftover check clean. (The first try does not
  count: it was started without git on the path, so 14 release-zip tests could not build a zip.)
- Final runs: normal user exit 3, 274 findings, score 89 (the release's run had 273: the OCSP response-cache note is back, information
  only); administrator exit 3, 281 findings, score 86, as after FIX-3C.
- `feature/quantum-readiness-2` (`5968857`): main merged in, lab proof repeated, suite 5264 of 5268, 0 failed.
  `feature/migration-planner` (`a91794b`): main merged in, suite 5393 of 5397, 0 failed. No timing failure in any of the three.
- Next: CHECK-4 on both branches; the owner's decision on the script texts (C3C-09).

## 2026-12-14: CHECK-4, independent check (nothing fixed, nothing merged; record: `docs/CHECK-4.md`)
- Focus ring with real keys in the Night sky theme: `main` 7.96:1 (passes), the published release 1.78:1 (known). The theme is off again.
- `main`'s after-release work: sound, one finding for later (C4-01). `feature/quantum-readiness-2`: ready after three small fixes (C4-02 to C4-04).
  `feature/migration-planner`: not ready; two merge blockers (C4-05 a runbook step against Microsoft's guide, C4-08 the import refuses genuine files) and
  seven small fixes (C4-06, C4-07, C4-09 to C4-13).
- Lab proof, one read-only run per account and branch: the quantum branch adds exactly its two new findings, the migration branch adds none.
- `feature/catalog-hardening` deleted (every commit is in `main`). Next: the owner's decision sheet, then a fix session per branch.

## 2026-12-14: FIX-4 (second session of that name), part 1 on `main` (decisions D98 to D105; every item red first, one commit each)
- Closed: C3C-09 `7a74881` (51 places in 28 scripts; plain words), F3B-8 and F3B-9 `73202b1` (RP-16, RP-34), their proofs and RP-20's `4b72be3`,
  C4-01 and R2D-1 `2082bfa`, the count of the exit-code convention `ccd0f65`: 43 of 44 entries, all but RP-33 (withdrawn).
  Entry states unchanged: 27 Offerable, 16 Under revision, 1 Withdrawn.
- Three live cycles, each restored and checked (IIS configuration hash-equal, runs of both accounts equal to the baseline): RP-16 on the legacy
  root CA, RP-34 on the CEP/CES server, RP-20 on the modern sub CA (one CRL publication). The proof records name this session FIX-4B, because
  FIX-4 in a record means the session of 2026-12-01.
- RP-34's finding was not seen in its cycle: the site has no HTTP binding and adding one was outside the authorisation. Detection is proven by
  FIX-13. Its `-RemoveHttpBinding` path and the "stopped partway" endings run against stand-ins only (`tests/Fix4b.Rp34.Tests.ps1`).
- C4-01: a test can send WPF a real key stroke after all (its own message path), so the rings are measured as WPF draws them:
  198 rows in six palettes, 4.8 to 1 or better, red first in 12 places. The page list and the Timeline give CHECK-4's numbers again (7.96 to 1).
- Seen, not changed: a Timeline row carries two more values that nothing reads (`LabelWidth`, `Entity`).
- First full suite (`d5aefad`): 13 of 5242 failed. Twelve were one GUI-9 test that still asked for RP-16's removed warning (test corrected). One
  was a 50 ms timing of the template matrix: the new C4-01 test ran before it and opens a drop-down, after which the window is slower
  (29 to 58 ms; the same before and after this session's change). The test now stands after that timing; the limit is unchanged; ROADMAP F4B-1.
- Second full suite (`a1fde08`): 5242 run, 5238 passed, 0 failed, 4 skipped, 39 min 14 s, leftover check clean. Only documents changed on `main` after it.
- Final runs: normal user exit 3, 274 findings; administrator exit 3, 281 findings. Both equal to REL-2D's; no difference to explain.

## 2026-12-14: FIX-4 (second session of that name), part 2 on `feature/quantum-readiness-2` (not merged into main)
- Main merged in (`c9d73dd`), both sides kept; then one commit per item, each red first with real data through the product's own functions.
- C4-02 `3976f6c`: twelve certificates read with a limit of 5, and a cancelled read: stage 4 says "could not check" with the CA, the number and
  the reason, the coverage says "partly read". A certificate seen in the part that was read is still proof.
- C4-03 `f0fc687`: real certificates on nine small curves (P-192, P-224, Brainpool, secp192k1 and two that no table names) give the Warning; seven
  curves of 256 bits or more do not. A curve that the table does not know takes its size from the public key.
- D100 and D101 `81dd282`: a stage counts only when every stage before it is met; the fact stays as its own sentence; a stage that could not be
  checked holds the PKI at the highest proven one and the next step asks for that stage. One line under each stage name, whole at every size.
- C4-04 `4fd935c`, `b5f7b4e`: the option text, the help, IC-01 and the user documents match the code; weak today is in README, user guide and changelog.
- Doubt, recorded: "issued certificates" that are not read at all keep stage 4 at "could not check" as before; nothing new was decided there.
- Lab proof, read-only, one run per account on the final code: exit 3 for both; 276 findings (normal user) and 283 (administrator). Against
  main's final runs (274 and 281) exactly the two findings of this branch are new: the published OCSP signing template asks for SHA-1 request
  signatures (Warning, true in the lab), and no CA signs with SHA-1 or MD5 (Pass). Stage 3 with the new rule, as before.
- CHECK-4B, on this branch: C4-02 (cap, cancel, coverage); C4-03 (small curves, also an unnamed one); C4-04 (texts); D100 (no jump, the fact kept,
  the stage that holds); D101 (the four lines at the minimum size, in the report, read by a screen reader).
- Full suite on `c7906c7`: 5343 run, 5339 passed, 0 failed, 4 skipped, 39 min 22 s; no timing failure; leftover check clean.

## 2026-12-14: FIX-4 (second session of that name), part 3 on `feature/migration-planner` (not merged into main)
- Main merged in (`4718aa0`), both sides kept; then every item red first, with plans and files made by the product's own functions.
- C4-05 `a794229`: the old server is retired with its CA role, off the network, and wiped; nothing after the installation on the target removes the role.
  X-05 says what Microsoft recommends and how to take that way instead. Every step that installs, removes or retires a role cites its page.
- C4-08 `d0e1a11`: a genuine file from an offline root is accepted (both offline roots' real published certificates, the roots off). Still refused: foreign,
  edited, cut, oversized, and a thumbprint written over another certificate's line. A consistently forged file cannot be detected (D28).
- C4-09, C4-10, C4-11 `725a996`, `891e27c`: plain refusals, a 100 MB limit checked before reading, the plan is written whatever the "before" file is, a date
  in the future is stale. C4-06, C4-07, C4-12, C4-13 `ba4183f`: template list, directory entry at a rollback, own steps only, no internal paper named.
- Lab proof, read-only, one run per account on the code of `ba4183f`: exit 3 for both, 274 findings (normal user) and 281 (administrator), no difference
  from main's final runs. From these runs all ten plans per account were built and compared with main's runs: no unknown step, no role removal.
  (`891e27c` after it changes only two texts and a state word in the plan of a server without a CA.)
- Not proven live, recorded (ROADMAP F4B-2, F4B-3): the rollback of the enrolment entry, and the installation while the directory still holds the CA's entry.
- CHECK-4B, on this branch: C4-05 (order, citations); C4-06 (P-11, X-18); C4-07 (R-06); C4-08 (genuine and refused files); C4-09 (reasons, size);
  C4-10 (bad "before" file); C4-11 (future date); C4-12 (step names in every kind of plan); C4-13 (texts).
- Full suite: first on `ad9af75`, 5470 run, 2 failed, both this session's own new test (a bare time limit, which the rules for tests forbid; removed); then on
  `3d6df9c`, 5470 run, 5466 passed, 0 failed, 4 skipped, 40 min 47 s; no timing failure; leftover check clean.

## 2026-12-14: FIX-4 (second session of that name) finished (neither branch merged into `main`)
- `feature/quantum-readiness-2`: C4-02 to C4-04, D100 and D101 done. Suite on `c7906c7`: 5343 run, 5339 passed, 0 failed, 39 min 22 s. Runs: 276 and
  283 findings, exit 3 (main's and the branch's two new ones).
- `feature/migration-planner`: C4-05 to C4-13 done. First suite (`ad9af75`): 5470 run, 2 failed, both this session's own new test (a bare time limit);
  second (`3d6df9c`): 5470 run, 5466 passed, 0 failed, 40 min 47 s. Runs: 274 and 281 findings, exit 3, as on `main`.
- **What CHECK-4B must confirm:**
  - C4-01 (`main`): the ring round the keyboard's row in every list, table, tree and drop-down; F4B-1 is only a timing note.
  - C3C-09, F3B-8, F3B-9 (`main`): plain words in the scripts; RP-16 stops where `/CertSrv` is missing; RP-34 ends with 0, 1 or 2; the three proof records.
  - C4-02 (quantum): a cut-short or cancelled read says "could not check", never "not met".
  - C4-03 (quantum): a CA certificate on any curve under 256 bits gets the Warning.
  - C4-04 (quantum): option text, help and user documents match what the code reads.
  - D100 and D101 (quantum): no stage counts before the ones under it; each stage name has its line.
  - C4-05 (migration): nothing removes the CA role from the old server after the move; each role step cites its page.
  - C4-06 (migration): the template list is written down before the stop and set on the target.
  - C4-07 (migration): the rollback puts the CA's enrolment entry back (from Microsoft's text, not tried live).
  - C4-08 (migration): a genuine offline-root file is accepted; foreign, edited, cut and oversized ones are refused.
  - C4-09 (migration): a refused file gives one plain sentence, and a file over 100 MB is not read.
  - C4-10 (migration): a bad "before" file never costs the plan and is never compared.
  - C4-11 (migration): evidence dated in the future is stale.
  - C4-12 (migration): every kind of plan names only its own steps.
  - C4-13 (migration): no text names an internal paper; the suite number in PROGRESS is filled in.
- Waiting: F3B-5 (a key for the tenth page: session MIG-GUI); RP-41 (the owner's decision), then F3B-10 and F3C-1 in a directory session of their
  own. Later: C4-14 to C4-16, F4B-1, and on the migration branch F4B-2 and F4B-3.
- Next: CHECK-4B on both branches, then the owner decides on the merges.

## 2026-12-14: CHECK-4B, independent check of FIX-4 (report: `docs/CHECK-4B.md`; nothing fixed, nothing changed in the lab)
- 11 of CHECK-4's 13 findings are closed, both merge blockers repaired: the runbook follows Microsoft's page, and genuine files of both real roots are accepted.
- **Neither branch was merged**: C4B-04 (quantum) and C4B-05, C4B-06 (migration) stand before a merge; all three are small. No full suite was run (the order asks for one after a merge).
- Six findings for later: C4B-01 to 03, C4B-07 to 09. RP-41: decision paper in section 5; recommended: two repairs, then one directory cycle together with RP-37.
- Next: one short builder session for C4B-04 to C4B-06, a check of those three, then the merges (quantum first). The owner decides on RP-41.

## 2026-12-14: FIX-4C, the last fixes before the merges, plus one false Pass on `main` (neither branch merged into `main`)
- C4B-04 (`feature/quantum-readiness-2`, `12cdf81`): the page "Issued certificates" and its details pane name the key algorithm and length; the
  report and exports carry no such text. `tests/Fix4b.IssuedTexts.Tests.ps1`: failed first 2 of 2. Closes C4-04.
- C4B-06 (`feature/migration-planner`, `23bf9ae`): a root's thumbprint written over another root's line is refused, naming that root; a file whose root
  this run cannot name is refused. The import tests' files are now written by the product's own functions (`tests/MigrationRealFiles.ps1`): failed first
  5. Checked privately with both offline roots' real published certificates (4 of 4). Closes C4-08.
- C4B-05 (`feature/migration-planner`, `4b7b4e6`): one sentence, wherever an import is shown (import result, plan JSON, Markdown and HTML, both facts
  taken from the file, console, run log, help of both entry scripts): a file forged consistently cannot be told from a genuine one, so the plan is only
  as trustworthy as the file. `tests/Fix4c.ImportLimit.Tests.ps1`: failed first 10 of 11. Lab run (read-only): the sentence in every output.
- C4B-08 (`main`, `bacf369`): a certificate in NTAuth that has not expired and that no Enterprise CA of the forest has is a Warning, never a Pass;
  "could not check" with the right and the domain controller when the Enterprise CAs were not all read. No fix script. `tests/Fix4c.NtAuthOwner.Tests.ps1`:
  failed first 7 of 8. Lab: all five NTAuth certificates belong to Enterprise CAs, so no new finding, only the Pass sentence changes; a private proof
  with the real certificates and one CA left out gives exactly one Warning naming it.
- Merges of `main` into both branches (`21e7dc4`, `a43f225`): conflicts in documents only, both sides kept.
- Doubts, recorded: the window's own copy of the rights phrase knows three kinds and not the new directory one (the finding's text comes from the
  engine, so the window shows it whole); README and the user guide do not describe the Migration Planner, so the import sentence is not there (C4-16).
- Full suites, machine quiet, each ending clean: `main` (`6890283`) 5252 run, 5248 passed, 0 failed, 4 skipped, 40 min 22 s; `feature/quantum-readiness-2`
  (`c78b0dc`) 5355 run, 5351 passed, 0 failed, 40 min 17 s; `feature/migration-planner` (`4d84a2a`) 5497 run, 5493 passed, 0 failed, 45 min 16 s. No timing failure.
- Final runs on `main`, read-only: normal user exit 3, 274 findings; administrator exit 3, 281 findings. The same findings as FIX-4's runs (274 and 281);
  the only change is the NTAuth Pass sentence, which now also says that each certificate belongs to an Enterprise CA. Only documents changed after the suites.
- Next: CHECK-4C on the list in ROADMAP, then the owner decides on the merges (quantum first) and on the directory session.

## 2026-12-23: CHECK-4C, an independent check of FIX-4C, then both merges (record `docs/CHECK-4C.md`)
- C4B-04, C4B-05, C4B-06 closed, and with them C4-04 and C4-08; C4B-08 closed for a CA that was uninstalled. Import simulation: 27 of 27 files as wanted.
- `feature/quantum-readiness-2` (`3abf68a`) and `feature/migration-planner` (`c249c18`) are merged into `main` and deleted. Full suites, machine quiet: 5355 run, 5351 passed, 0 failed (42 min 3 s; a
  first one had one failure that the merge did not cause, C4C-08); 5600 run, 5596 passed, 0 failed (49 min 6 s). No timing failure.
- Lab, read-only: `root-ca01` has been off since about 2026-12-17, so its CRLs ran out and Certificate Services on `sub-ca01` stopped. Exit 4 for both accounts: 256 and 262 findings before the merges,
  258 and 264 after; the two new ones are the weak-today findings.
- New: C4C-01 to C4C-09, no merge blocker. Before the next release: C4C-01 (a Pass with a lookalike in NTAuth) and C4C-02 (the Warning says more than was seen).
- Next: a short builder session for C4C-01 and C4C-02; session MIG-GUI starts from `main`; the owner decides on switching `root-ca01` on again and on RP-41.

## 2026-12-23: LAB-7, first half: the repairs of CHECK-4C, the legacy PKI awake, the last directory scripts (record `docs/LAB-7.md`)
- One server that is off is now the first action on the Overview, and what follows from it says so (made red with the two real outage runs first).
- Legacy PKI: CRLs published, Certificate Services on `sub-ca01` started, the OCSP responder restarted once. Baseline: administrator 282 findings, standard account 275, exit 3.
- Closed: C4C-01 to C4C-09, C4B-01, C4B-02, C4B-03, C4B-07, C4B-09, C4-14, F4B-2, F3B-10, F3C-1. Partly: F4B-1 (the matrix is about twice as quick in a used window; chip,
  sort and CA choice still take about 64 ms).
- DIR-1 passed: RP-41 and RP-37 are Offerable (D107). RP-34 and RP-16 passed a live cycle each; the one of RP-34 found that it could not remove an IPv6 binding (fixed, run again).
  States: 29 Offerable, 14 Under revision, 1 Withdrawn. Every lab change restored, hash-equal.
- A mistake: a red test run added one binding to the dev VM's own IIS; removed, hash-equal; `Assert-TestStandIn` now stops any test that would run such a text.
- Next: the grand lab test (`docs/LAB-8.md`).

## 2026-12-24: LAB-7, second half: the grand lab test (record: `docs/LAB-8.md`)
- 55 faults planted one at a time and together, both accounts, every restore proven. First pass, before any repair: administrator 54 of 55 seen, first cause true in 32;
  standard account 48 of 49 seen, first cause true in 26. Every miss is named in the record; all but X-16, X-41 and X-45 were repaired (red then green) and seen again.
- 140 test certificates on three CAs; counts equal `certutil` after the time-zone repair. Eight fix scripts repaired nine faults live; three times a script said that it could not, and why.
- "The root CA is off when the sub CA starts": measured step by step, a new check for both kinds of root, and the lasting repair proven (a long base CRL, no delta CRL).
- The lab is back as before (state and directory container equal); the final runs equal the first ones apart from CRL numbers and the new root check.
- Full suite on the last code: 5906 run, 5902 passed, 0 failed, 4 skipped; leftover check clean.
- Next: MIG-GUI (the planner's page) and the next window session; open points: ROADMAP, "LAB-7 second half follow-ups".

## 2026-12-24: MIG-GUI, the "Plan a migration" page and the Migration view of the map (design and record: `docs/MIG-GUI.md`)
- New page, the eleventh working page (Ctrl+Shift+M; Quantum Readiness got Ctrl+Shift+Q): five steps on one rail: choose a server, the answer (verdict in words,
  complexity with its drivers, "Before you start, you'll need", what was not read with the exact right and host), what depends on it, the runbook (seven phases, one
  step at a time, the reader's own ticks, marked placeholders), before and after. Offline-root file import, exports, empty states, command palette, learning cards.
- The Discovery map has a third view, Migration: the engine's own objects in fixed places, three states (Now, During cutover, After), order badges, blockers and
  coexistence marked by shape and words, evidence on every object, the steps beside it. Nothing moves when Windows animations are off.
- A results file opened from disk gives a plan for reading only (no copy, no export), the same boundary as fix scripts. The page plans and never acts; score and exit code
  are untouched. Engine rules, verdict logic, runbook content, catalog and score were not changed.
- Decisions recorded: the servers are read in the background when results are shown and the page builds its cards when it is opened (first opening on a new result
  91 ms, limit 120; about 6 ms after that; the first show of a result is not held longer than before); the planner's answers carry their own request numbers; "fit" shows a tall plan at the width and scrolls down (whole only at 80 % or more); a selected object's order badge is outlined.
- Tests: `tests/MigGui.View.Tests.ps1` (49), `tests/MigGui.Window.Tests.ps1` (68), the planner's places in the rubric, cut-text, selection and speed audits, the frame tool
  in `tests/Fix3.ReviewSet.Tests.ps1`, the documents in `tests/Docs.Tests.ps1`. Defects the tests found first are listed in `docs/MIG-GUI.md` section 4.
- Found by reading the frames and repaired, red then green: "Make the plan" was two screens below the fold with ten servers (now a bar under the list); every
  card of a server was as tall as the tallest (now each row by itself). The release zip ships README's new image (`docs/img/mig-gui/answer.png`).
- The history check got one exact, case-sensitive exception: four bytes of compressed pixel data in a demo-world frame read like a host name (not a name; the file is
  in pushed history, which is never rewritten).
- Full suites: the first (`2d61cd3`) had 23 failures of 6042: 17 release tests because the suite was started without git on the path (the session's own slip), and
  six real defects of this session (listed in `docs/MIG-GUI.md` section 4), each repaired and green. The second, on the last code commit (`388c2e0`), git on the path:
  6043 run, 6039 passed, 0 failed, 4 skipped, 47 min 24 s; leftover check clean. Only documents and two redrawn demo-world frames follow it.
- Final runs (read-only, both accounts): exit 3 each, 277 findings (standard account) and 284 (administrator), every finding equal to this session's baseline runs by
  key, status, status code, severity and confidence. Nothing in the lab was changed. Review frames: 374 in 22 sets, none failed, drawn from `388c2e0` (not committed).
- Next: an independent check of the page; open points: ROADMAP, "MIG-GUI follow-ups" (MG-1 to MG-6).

## 2026-12-25: LAB-9, a real CA move by the runbook, and CRLs while a CA is off (record: `docs/LAB-9.md`)

- Decisions D112 and D113 recorded. A throw-away CA was moved from one server to another by the product's own runbook, rolled back and moved again; then it was
  retired and removed. The runbook was wrong or unclear in about half of its steps; all of them are corrected in the data (`docs/MIGRATION-DESIGN.md` section 22).
- What happens to a CRL while a CA is off was measured case by case; the guide for beginners is `docs/HOWTO/crl-when-a-ca-is-off.md`. The findings and the
  Timeline name the day by which a root must sign its next CRL.
- Repairs with their tests: `docs/LAB-9.md` section 3. The lab is back: its state is equal to the start in all 924 values compared.
- Full suites: three before this record (`f9880de`: 3 failures of 6088, two of them real; `c4a779d`: 3, of which one was a fault of a test; `6897908`: 2, one of them real);
  every other failure was a time limit in a slow spell of the test computer (ROADMAP MG-4).
- The fourth and last suite, on `b152a37` (all code and records; only this note and one ROADMAP line follow it): 6094 run, 6089 passed, 1 failed, 4 skipped, 53 min 10 s; leftover
  check clean. **So no suite of this session was fully clean.** The one failure is the time of the fix-script screen, 50.4 ms against 50; measured alone it takes 17 to 26 ms. The test was not changed.
- Final runs, both accounts: exit 3 each, 284 findings (administrator) and 277 (standard account). Against the first runs of the day: the two offline roots now say when to sign the next CRL,
  one CRL number moved on, and one note about an OCSP answer from its cache is new.
- Next: ROADMAP, "LAB-9 follow-ups" (L9-1 to L9-3).

## 2026-12-26: CHECK-5, the independent check before test release 3 (record: `docs/CHECK-5.md`)

- Verdict: **ready after the listed fixes**; main as it is now must not be released. 29 findings: 1 Release blocker (C5-01, the runbook can rename a CA), 16 before release, 12 later. Nothing was repaired.
- Blind round with both accounts: 10 of 16 new faults seen, the first cause true in 1 of 16 (and in part in 3 as administrator, in 2 as standard account); 6 of 6 old faults seen with the true first cause.
- Window: 14 of 19 lines at 8; A3, A5, B1 and B5 at 7, A10 at 6. The three people worked with real keys as the standard account.
- The lab is back (0 of 924 values differ). Full suite on `5965b0b`: 6094 run, 0 failed, 4 skipped, 48 min 42 s. Final runs, both accounts: explained, no status differs.
- Next: a repair session for ROADMAP, "CHECK-5 follow-ups", with C5-01 first.

## 2027-01-01: FIX-5, the findings of CHECK-5, and a product that can say "I cannot tell yet" (record: `docs/FIX-5.md`)

- Decisions D114 to D118 recorded. All 29 findings of CHECK-5 are closed, each with tests; also L9-1, L9-3, MG-2 and MG-4. A cause is called the cause only when the run proves it (`src/Knowledge/Diagnosis.Evidence.psd1`):
  of 145 topics with several causes a run can prove one for 63; the other 82 always say "Several causes fit".
- Lab proof: 15 of the 16 faults of CHECK-5 planted again, nothing wrong after the repairs. Six new faults: five seen, two answered rightly at the first try; three wrong or misleading answers were repaired and planted again.
- A throw-away CA whose name holds its server's name was moved by the runbook and retired; five faults of the plan were found and repaired. The directory cycle of RP-37 to RP-41 passed. No entry changed its state.
- The lab is back: 924 of 924 values equal to the start; directory equal; no test certificate is valid or in a store.
- Full suite on `f6c5341` (all code; only this note follows): 6291 run, 6287 passed, 0 failed, 4 skipped, 56 min 53 s; leftover check clean.
- Final runs, both accounts: exit 3 each, 284 findings (administrator) and 277 (standard account). Against the first runs of the day: a new CRL of the legacy root (two warnings gone), a note about its OCSP cache, new CRL numbers of `sub-ca01`.
- Next: an independent round with new faults (ROADMAP, "FIX-5 follow-ups", F5-4).

## 2027-01-02: GUI-10, the way in (design and record: `docs/GUI-10.md`)

- Decision D119 recorded (the learning path is part of the product). Eight moments of hesitation, found as three people (an administrator with a problem, a manager, a student), each with one change; words and layout only, no engine rule, finding, score, catalog entry or planner logic.
- Built: the answer card of "What to do about it" (Not decided yet / Cause found, told apart without colour; the report says the same); **How sure** and **Not checked** under the headline; pages that wait say why; the learning path (seven stops, 17 public sources); all keys in one list (Shift+F1); the theme button as a Tab stop; a largest reading width on very wide windows; one wording for the states every page has (`docs/GUI-DESIGN.md` section 9).
- Tests: `tests/Gui10.*.Tests.ps1`, 113 test blocks in seven files, each red before its change except the quality file. The test harness now finds git in its usual places or refuses a full suite within seconds.
- Full suite on `26f3b0f`: 6416 run, 6412 passed, 0 failed, 4 skipped, 58 min 11 s; leftover check clean. The suite before it had four failures: one older test pinned a sentence that this session changed on purpose (expectation corrected), and three timing tests that pass alone or measure equal to the build before the session.
- Final runs, both accounts: exit 3 each, 284 findings (administrator) and 277 (standard account), no status differs from the runs at the start; 36 texts differ only in the hours a CRL has left.
- Open: ROADMAP, "GUI-10 follow-ups" (G10-1: showing a finding takes 2 to 9 ms longer with the card; a lighter pane model helps every finding). Next: the independent round with new faults (F5-4).
