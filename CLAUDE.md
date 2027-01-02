# MSPKI Health Check: rules for Claude Code

## What this project is
A read-only health check for Microsoft AD CS that discovers everything itself. It runs on any
domain-joined Windows computer with Windows PowerShell 5.1. It needs no config file, no install and no hardcoded
environment data. Requirements and phases: `docs/REQUIREMENTS.md`. Current state: `docs/PROGRESS.md`.
An optional Fix mode (remediation, off by default, a separate module) is being designed: `docs/FIX-MODE.md`.
**The repository is public on GitHub: treat everything written here as visible to the world.**

## Standing directives (they apply to every session)
- **Users only ever use the GUI.** Once the backend is solid, the GUI gets major investment and must be outstanding: polished,
  engaging, even enjoyable. Backend work is judged by what the window can show.
- **GitHub never contains lab host or domain names**, in current files or in history. IP addresses are allowed. Replace names with the
  generic ones in `docs/NAMING.md`. The real-to-generic map lives only in `C:\ClaudeCode\private\NAME-MAP.txt` (never committed).
- **Lab servers are changed only inside an approved scenario batch (D2).** The lab is isolated and exists to be broken and fixed. A
  lab server may be changed ONLY inside a scenario batch (`docs/SCENARIOS.md`) whose written plan the owner has approved for that
  session. Outside an approved batch, lab infrastructure access is for OBSERVATION ONLY: collecting information and understanding
  how things work, and nothing on a lab server is changed. A session that does not name an approved batch has none.
- **Every non-passing finding must explain itself:** likely causes (ranked), how to confirm each one, how to fix it, and sources.
- **Online research is encouraged** (Microsoft Learn, GitHub, other reputable sources). Learn from it and cite it, but never copy code
  from other projects (licences).

### Owner decisions of 2026-11-29 (standing; authorised by the owner)
- **D1. Session account.** Claude Code sessions run as Domain Admin on the dev VM. This is intended; do not ask about it.
- **D2. Lab changes.** As the lab directive above says: only inside a scenario batch whose written plan the owner approved; otherwise
  observation only.
- **D3. Fix mode.** The product gets a Fix mode (remediation). The scan engine stays read-only (hard rule 1).
- **D4. Base rules never change,** in the scan engine or in Fix mode: Windows PowerShell 5.1 and in-box components only; no installs,
  no external modules; AV/EDR-safe; nothing that could be considered malicious; nothing obfuscated. If a fix seems to need anything
  that is not in-box, do NOT adopt it: list it as an open owner decision (`docs/FIX-MODE.md`).
- **D5. Normal user first.** The product must still work for a normal domain user. Admin rights unlock more; they are never required.
  Normal-user verification runs are done by the owner from a separate non-elevated standard-account window; never simulate them from
  the Domain Admin account.
- **D6. Enterprise grade.** This is an enterprise, Fortune 500 grade product. UI, UX and accuracy are top priorities.
- **D7. Second lab hierarchy.** The lab gets a second, clean hierarchy under a new offline standalone root (`root-ca02`, see
  `docs/LAB-BUILD.md`). The legacy hierarchy stays as it is, and its LDAP-only AIA/CDP stays as a permanent real fault for the product
  to find. Converting the legacy root to an offline root is a later, attended scenario.
- **D8. Lab secrets** live only in `C:\ClaudeCode\private\LAB-SECRETS.md`: never in the repository, a log, a commit or a saved command line.
- **D9. Versions** stay on 0.1.x and move in small steps. No release without the owner.
- **D10. Unattended scenario runs** are allowed when the session prompt says the owner approved them, and only with a write-ahead
  ledger (each lab change written down with its exact restore commands before it is made). D2 still applies: the prompt is the plan.

### Owner decisions of 2026-11-30 (standing; authorised by the owner in session FIX-2)
- **D11. CA-side settings (N1-10).** When the running account has the rights, the scan engine may read CA-side settings (auditing,
  policy and interface flags, CA security) **read-only**, and only on CA hosts proven by authoritative evidence (AD Enrollment
  Services). Without the rights it says so with a distinct status ("needs rights"): never a pass, never silence. Rules 1, 4, 5, 6 apply.
- **D12. Sign-in required (N1-07).** An enrollment endpoint that answers "sign-in required" (HTTP 401) is reported as found and
  answering, and is not tested further. The product never sends credentials to it.
- **D13. CEP policy request (PW-9).** Approved only if the request is anonymous and sends no credentials; otherwise it stays open.
- **D14. Lab state kept.** The HTTPS repair on the legacy root CA host and the WinRM TrustedHosts entry on the dev VM stay.
  No AD CS management tools on the dev VM.

### Owner decisions of 2026-11-30, evening (standing; authorised by the owner for session BUILD-2)
- **D15. Real OCSP request (F2-01).** The scan engine may send one anonymous, read-only OCSP request (RFC 6960) to a responder address
  taken from a verified certificate or from CA configuration, built with in-box .NET only, with a timeout and a size cap. No credentials,
  no nonce-driven state on the responder, nothing compiled.
- **D16. PW-9 closed.** The product keeps to anonymous web requests; no CEP policy request with the user's credentials.
- **D17. Offline root backup.** The offline root CA's key and database backup stays where FIX-2 put it (private, outside the repository).
- **D18. Learner-friendly lab names.** Lab names must make sense to a learner (offline root CA, sub CA). The offline root keeps its CA
  name; the new CA under it is a "sub CA" (generic `sub-ca02` / `Example-Sub-CA2`).

### Owner decisions of 2026-12-01 (standing; authorised by the owner for session FIX-5)
- **D19. Exit codes and admin-only checks.** A check that only an administrator can complete (the CA-side settings; also the CA
  database reads) is reported as "needs rights" in the findings, the coverage and the report, but it does not by itself make the run
  "incomplete" (5) or "permissions" (6). Those codes are for checks a normal domain user is expected to complete and could not. The
  full precedence is in REQUIREMENTS §2.
- **D20. Stale OCSP answer (F4-05).** Approved as an anonymous, read-only check: the product may ask a responder (the existing
  anonymous request, D15) about one serial number that a verified CRL of that CA lists as revoked.
- **D21. Lab plan (not acted on yet).** The legacy hierarchy will be migrated to the new one and decommissioned as a recorded scenario;
  a second sub CA in the child domain will serve devices and NDES; the old CA virtual machines will be exported, not destroyed. Plan
  stub: `docs/SCENARIOS.md` §10.

### Owner and chief-of-staff decisions of 2026-12-05 (standing; given for session FINISH-1; design in `docs/FIX-MODE.md` section 12)
- **D22. Audit rulings accepted.** The rulings in `docs/AUDIT-6B.md` Part G are accepted as written, including its rulings on the
  AUDIT-6A decisions.
- **D23. Confirmed cause only.** A fix script is offered on a finding only when the run's own evidence confirms the specific cause that
  the script repairs. Matching by status code or topic alone is never enough.
- **D24. The user chooses.** When more than one script fits a finding, the user chooses from a list that names the cause each one
  repairs. The product never picks for them.
- **D25. Removal scripts.** A script that deletes or removes directory objects, NTAuth entries, published addresses or the like is
  offered only when the product has positive proof that the CA or service is retired. "This computer could not resolve or reach it" is
  never such proof. On screen the user must also confirm in words that the CA is retired before Copy or Save work. Removal scripts
  will never be eligible for a one-click Fix.
- **D26. Catalog states.** RP-37, RP-41 and RP-33 are withdrawn: not offerable until rebuilt and proven again. The entries the audit
  marked "offer after changes" are under revision: not offered until a later session fixes and re-proves each. Only the entries the
  audit judged safe as they are stay offerable, and only where D23 holds. A state changes only with an owner decision.
- **D27. Honest score.** No administrator-only check changes the exit code. A score computed without those checks is shown as partial
  and names what was not read, so the same PKI never looks healthier to the account that saw less.

### Owner decisions of 2026-12-06 (standing; given for session FIX-7, whose prompt numbered them D27 to D29)
- **D28. Live run only (V1-01).** Fix scripts are offered only for causes confirmed by a check run live in this window on this
  computer. Any results file opened from disk (edited, foreign, or the app's own earlier save) is a read-only report: every "Copy fix
  script" path is off, the removal sheet included, and the page says in one plain line why and offers "Run the check now". No signing,
  keys or hashes: the boundary is "live run or not".
- **D29. Entry states after VERIFY-1.** RP-07, 08, 09, 11, 16, 18, 22, 26, 34, 35, 36 become Offerable only where VERIFY-1's condition
  for each is met in code; RP-04 is Under revision until D28 is in and tested; RP-38 to RP-41 stay withdrawn until an independent
  check of D28; RP-29, RP-33, RP-37 unchanged. The states reached are in `docs/FIX-7.md`.
- **D30. A Cloud PKI client in the lab** (real name private, generic `cloudpki01`): never touched by a session unless a prompt says so.

### Owner decisions of 2026-12-06, later (standing; given for session FIX-8; record in `docs/FIX-8.md`)
- **D31. IIS read.** The scan engine may read IIS site and application-pool state on a host that is not a CA, only when this run's own
  evidence shows that host serving a PKI address (CRL, CA certificate, OCSP, CEP, CES, NDES). In-box methods only; read-only; an
  administrator-only check that never changes the exit code; "Could not check" when it cannot read. "Web site stopped" is stamped as a
  confirmed cause only when this read saw the site stopped (RP-24 is reachable again).
- **D32. Fix-script backups.** Every catalog script that takes a backup writes it to
  `%ProgramData%\MSPKI-HealthCheck\Backups\<RP-id>-<yyyyMMdd-HHmmss>\` by default, with a `-BackupPath` parameter to override. On creation
  the folder grants access to Administrators and SYSTEM only. The script prints the path and stops before changing anything if the backup
  fails.
- **D33. Entry states after a script change.** An entry whose script text changes goes Under revision and returns to Offerable only after
  a passed live cycle of the same build in the same session. RP-26 and RP-36 become Offerable after a passed live cycle. Rebuilds
  (RP-29, RP-33, RP-37) keep their state whatever the result; an independent check decides them.

### Owner decisions of 2026-12-07 (standing; given for sessions FIX-9 and FIX-10; records in `docs/FIX-9.md` and `docs/FIX-10.md`)
- **D34. Listed address as an NDES reference.** A listed SCEP URL confirms a probable NDES host only when this live run resolves it, gets valid NDES answers chaining to a found Enterprise CA, and matches the host by DNS name and AD computer object; else the finding names the failed step.
- **D35. RP-02 and the NDES Kerberos fault.** RP-02 stays Under revision this release; the fault stays in the lab as a teaching fault (SPNs and IIS authentication unchanged); its detection and fix script go on the ROADMAP for after the release.
- **D36. RP-15.** Stays Under revision this release and no SCEP reference is planted in the lab; after the release, confirm the NDES role from the host itself (administrator read of the NDES configuration and its IIS application).

### Owner decisions of 2026-12-07, later (standing; given for session FIX-11; record in `docs/FIX-11.md`)
- **D37. Settle wait (F10-2).** RP-01, RP-19, RP-24 and RP-28 get RP-15's settle-wait pattern: before any change, wait up to 60 s (a read every 2 s) for a settled state; still pending = one plain sentence and an exit having changed nothing; after a start, wait up to 60 s for the final state and report it. Each went Under revision and returns to Offerable only after a passed live cycle of the FIX-11 build in FIX-11.
- **D38. Fix-script exit codes.** The catalog had no exit-code convention, so the owner's default applies: 0 = fixed or nothing to do; 1 = not fixed, nothing changed; 2 = stopped partway, use the printed backup. Applied in FIX-11 to RP-01, 15, 19, 24 and 28 only; the other entries differ (listed in `docs/FIX-11.md`) and "align exit codes" is on the ROADMAP for after the release.

### Owner decisions of 2026-12-08 (standing; given for session FIX-12; record in `docs/FIX-12.md`)
- **D39. Loaded-file report.** For a results file opened from disk, "Open report" (button and palette) builds a fresh read-only report
  from the loaded data with no fix-script text and the read-only line; it never opens a report file found beside the loaded file.
- **D40. Removal scripts never in a report.** No report from any run, live or loaded, contains removal-script text. Removal scripts
  appear only in the typed-confirmation sheet.
- **D41. Watch-list apart.** Watch-list results never change the PKI score or the exit code; they keep their own status.
- **D42. OCSP cache note.** The OCSP response-cache note is information only and never changes the exit code.
- **D43. D34, every address.** D34 checks every address listed for a host; the host is confirmed if any one address passes (a), (b) and (c).
- **D44. Entry states for FIX-12.** RP-29 stays Under revision; RP-33 stays Withdrawn; RP-37 and RP-41 move to Under revision; RP-38,
  RP-39, RP-40 become Offerable only after one passed ghost-CA cycle each on FIX-12's build, run after V2-01 is closed; RP-03, RP-21 and
  RP-22 go Under revision and return to Offerable only after a passed live cycle of FIX-12's build.
- **D45. After the release (ROADMAP).** Settle waits for CertSvc restarts; replace "throw" endings with D38's exit-code convention across
  the catalog (together with F11-2). V2-03, the map overlays at scaling and minimum size, the minimum window height and rubric lines A4,
  A9, A10, C4 go to GUI-8. G7-2 stays as it is.

### Owner decisions of 2026-12-08, late (standing; given for LAB-6 run 2; record in `docs/LAB-6.md`)
- **D46. Pilot platform.** The post-quantum pilot hierarchy (`pqc-root01`, `pqc-sub01`) runs on the Windows Server 2028 Datacenter preview
  (build 29706 or later) instead of Windows Server 2025. The guide says plainly that production uses Windows Server 2025 with the May 2026
  update (KB5087539) or later.
- **D47. Pilot CRL publishing.** Mirror the modern sub CA: one new share limited to the pilot's web subfolder, Modify for the pilot sub CA's
  computer account and Administrators only; a dev VM firewall rule only if existing rules do not already allow it, scoped to the pilot sub
  CA's address only.
- **D48. Pilot names.** `docs/NAMING.md` may carry rows for the pilot's generic names.

### Owner decisions of 2026-12-08, evening (standing; given for session PQC-1; record in `docs/PQC-1.md`)
- **D49. Signatures the product cannot check.** Where the product cannot verify an algorithm itself, it asks Windows' own in-box verifier.
  If Windows cannot verify it either, the result is "Not checked: this Windows can't verify <algorithm>" with a learning note; that never
  changes the exit code and never makes the run "incomplete". (Built with the in-box certificate enrollment verifier, not the chain
  engine, which Audit 4 M-5 bans because it fetches addresses by itself; see `docs/PQC-1.md`.)
- **D50. Truthfulness, product-wide.** No check reports Pass unless it actually performed the check.
- **D51. Post-quantum key level.** A post-quantum key shows its level (for example "ML-DSA-65 · NIST category 3"), never a bit size of 0.
- **D52. PQ-06 platform.** Ready means Windows Server 2025 at build 26100.32860 or later (KB5087539) or a Windows Server 2028 build
  (labelled "preview" while it is one). Anything else, or unreadable, says so plainly.
- **D53. Quantum Readiness apart.** Quantum Readiness never changes the PKI score or the exit code. No fix scripts for it.

### Owner decisions of 2026-12-08, late (standing; given for PQC-1 FINISH; record in `docs/PQC-1.md`)
- **D54. No forest-wide computer enumeration, ever (PQ1-1).** Hard rule 4 stands with no opt-in. PQ-10 covers only the PKI servers the run
  already reads and this computer; its learning card tells administrators to check the wider estate with their own management tools.
- **D55. Legacy OCSP HTTP 500.** A lab fault, to be fixed in a later session (ROADMAP PQ1-8); nothing in the lab is changed for it now.

### Owner decisions of 2026-12-09 (standing; given for session FIX-13; record in `docs/FIX-13.md`)
- **D56. No IIS-store backups (F12-1).** RP-16, RP-19, RP-28, RP-32 and RP-34 stop creating backups in IIS's own store; each backs up only
  to its D32 folder and says so. Each goes Under revision and returns to Offerable only after a passed live cycle of the FIX-13 build in FIX-13.
- **D57. Older IIS backups on `web01` (F12-2).** The older IIS configuration backups FIX-12 listed on `web01` are copied privately, checked by
  hash, then removed. Nothing else in IIS.
- **D58. Legacy OCSP fix (PQ1-8).** On the legacy root CA host only: the Online Responder's own configuration, its revocation configurations,
  its IIS application and pool, and a new OCSP signing certificate from the existing OCSP response signing template when the current one is
  missing or expired. Never the CA on that host, its templates or another role.

### Owner decisions of 2026-12-09 (standing; given for session FIX-15; record in `docs/FIX-15.md`)
- **D59. CA identity (C3-01, C3-02).** A CA's certificate generations are identified from the CA's own published certificates and keys
  (Enrollment Services object, CA configuration where readable, key identifiers), never by subject name alone. A certificate that only
  copies a CA's subject is shown as a lookalike leftover, never as a generation. The OCSP check builds its request only from the CA's
  current certificate that is time-valid and chains to a trusted root.
- **D60. Removal undo (C3-04, C3-05).** A removal script's undo restores every value the script removed. Where a value truly cannot be
  restored, the script names it and says why, before the removal is confirmed. CA names are escaped in every AD path (RFC 4514).
- **D61. Partly unreadable results file (C3-03).** A results file that is edited or partly unreadable still gets a read-only report of
  everything readable, with one plain line naming what could not be read. Never a crash or a blank report.
- **D62. CA auditing (C3-06).** "CA auditing" shows Pass only when the Windows audit policy for Certification Services was also read;
  otherwise "Partly checked", naming what was not read.
- **D63. DSA (C3-07).** DSA is classed "Weak today: not approved for new signatures (FIPS 186-5)".

### Owner decisions of 2026-12-09, night (standing; given for session NIGHT-2; design in `docs/MIGRATION-DESIGN.md`, record in `docs/MIG-1.md`)
- **D64. Rights principle.** The product never needs Domain Admins or Enterprise Admins. Every read needs at most local Administrators on
  the named PKI host, a CA role (CA Administrator, CA Manager) or the CA's default Read permission. Every "Could not check" names the exact
  right that unlocks it. A read that breaks this is listed as a finding of the session that finds it.
- **D65. Rights per runbook step.** Every Migration Planner runbook step names the minimum right it needs and the least-privilege
  alternative, checked against Microsoft Learn with the source; what no source states is marked "verify". The plan opens with
  "Before you start, you'll need:" listing every right and machine.
- **D66. D11 widened for the Migration Planner (MIG-2 reads approved).** Also read: CA validity and CRL periods, publication URLs with
  their tokens, policy and exit modules, database and log location and size, CAPolicy.inf presence and content, OCSP revocation
  configurations, IIS on CA hosts, the NDES service account named in the NDES configuration (its SPNs and local group membership only),
  and the shares named in publication URLs (their permissions). Limits: only named PKI hosts the run discovered; administrator-only; never
  changes the exit code; read-only; only through the channels the product already uses for administrator reads; never admin$ or C$.
  A value that cannot be read becomes a checklist item.
- **D67. Migration view.** The Discovery Map gets a Migration view: the same nodes and stable ids; states Now, During cutover and After;
  numbered cutover-order badges; blockers marked; coexistence during cutover; the evidence state of every node and edge; clicking a node
  lists its evidence and the runbook steps that touch it; the step sequence beside the map; deterministic layout; 2D only.
- **D68. Network paths from this computer only.** The PKI path check is a developer-only tool. The product tests addresses only from the
  computer it runs on; reachability from other client networks is a checklist item (run the product on a client of each network).

### Owner decisions of 2026-12-10 (standing; given for session DAY-3)
- **D69. Exact rights (N2-1).** Every "needs rights" message names the exact right and the host or CA it applies to ("local
  Administrators on <host>", "the Read permission on the CA <CA>", "CA Administrator on <CA>"); built with `Get-MspkiRightPhrase`.
- **D70. Commit guard.** A commit message whose subject holds a byte-order mark, a zero-width or another invisible character is rejected.
  History that is already pushed is not rewritten.

### Owner decisions of 2026-12-10, Migration Planner (standing; given for session DAY-3; design in `docs/MIGRATION-DESIGN.md` section 17)
- **D71. Old addresses in issued certificates (MR-01).** An old address inside issued certificates is a prerequisite, not a blocker, when a
  standard remedy exists: LDAP = the new CA also publishes to the old directory location (publication only, never in new certificates);
  host name = the old name keeps resolving to the new server (alias or CNAME); each until the latest expiry of the certificates that carry
  it. The remedy is in the runbook with dates and the address is a coexistence item in the Migration view. An address that is only
  published to is not MR-01.
- **D72. "Blocked".** Only when the move cannot start and no known in-place remedy exists: MR-06 (custom module of unknown source) and MR-16
  (planned target Windows cannot use the CA's key algorithm). The list is in the design and in `src/Knowledge/Migration.psd1`.
- **D73. Runbook data (N2-3).** `src/Knowledge/MigrationRunbook.psd1` is documentation data like the fix catalog: never executed, never
  assembled into a script file by the product (copied one step at a time), same content-safety scans; its commands never contain a
  password (they prompt, for example `certutil -p *`). Rule 6 has the clarification; the release builder has an exception for that one path.

### Owner decisions of 2026-12-10, night (standing; given for session NIGHT-3 on feature/catalog-hardening, on main since the NIGHT-4 merge, D79; record in `docs/NIGHT-3.md`)
(Numbered from D74: feature/migration-planner already holds D71 to D73.)
- **D74. Exit codes everywhere (F11-2).** Every catalog entry follows the exit-code convention: 0 = fixed or nothing to do; 1 = not fixed,
  nothing changed; 2 = stopped partway, use the printed backup. No entry ends by throwing an error block; every failure prints one plain
  sentence and ends with the right code.
- **D75. Wait for the CA (D45).** Every entry that restarts Certificate Services waits for the CA to answer (a read every 2 s, up to 60 s,
  as RP-01 does), and so does its printed undo line.
- **D76. RP-37's undo (F15-2).** RP-37's undo restores every value it removed (D60). RP-37's state is decided by the next independent
  check, whatever this session's result.
- **D77. Entry states on this branch.** An Offerable entry whose script text changes goes Under revision and returns to Offerable only
  after a passed live cycle of this branch's build in the same session. Main's states never change.

### Owner decisions of 2026-12-10, late night (standing; given for session NIGHT-4; record in `docs/NIGHT-4.md`)
(Numbered from D78: D71 to D73 are on feature/migration-planner, D74 to D77 on feature/catalog-hardening.)
- **D78. Live-cycle authorisation (NIGHT-4).** RP-16 and RP-34 may change and restore IIS authentication settings on the dev VM's PKI web
  site only, with the IIS configuration copied first and hash-equal after restore. RP-20 may publish one CRL on the online CA its earlier
  proof used; never on an offline root.
- **D79. Merge.** feature/catalog-hardening is merged into main in NIGHT-4, after its checks pass; main then carries the hardened catalog
  and RP-21's fix.
- **D80. Release zip.** Every document that README.md or the user guide links to is inside the release zip, enforced by a test.
- **D81. Weak-today cryptography.** SHA-1 or MD5 signatures, RSA under 2048 bits and curves under 256 bits in a CA certificate or a
  published template become a health check (Warning when confirmed), built on feature/quantum-readiness-2. Quantum Readiness links to it
  and still never changes the score itself (D53).
- **D82. Offline-root evidence.** The Migration Planner may import a results file produced by running the product on the offline root
  itself, as additional evidence for that root only: labelled with its source computer and date, read-only, never offering scripts;
  older than 30 days shown as stale.

### Owner decisions of 2026-12-11 (standing; given for session CHECK-3B; record in `docs/CHECK-3B.md`)
- **D83. Weak-today check widened (D81).** The weak-today check also covers DSA keys in CA certificates and templates, and the CA's own
  signing hash, read from the signature algorithm of the CA's current CRL and of certificates it issues (no CA registry read). Built on
  feature/quantum-readiness-2 after test release 2.
- **D84. Local CA settings on a standalone root.** On a standalone root the product may read the local CA's settings, read-only, when it
  runs there as a local Administrator; otherwise "Could not check" names that right and that host. Migration branch, after test release 2.
- **D85. Offline-root import control.** The import control on the Migration Planner page (D82) is built in the MIG-GUI session, not before.
- **D86. Release zip, every linked file (extends D80).** The release zip ships every file README.md links to, images and animations
  included. Built in the CHECK-3B fix session.
- **D87. RP-16 and RP-34.** Both keep main's proven text for test release 2 unless CHECK-3B shows that unsafe. Their conversion and their
  live cycles on the legacy root and the CEP/CES server wait for a separate owner authorisation after the release.

### Owner decisions of 2026-12-12 (standing; given for session FIX-3B; record in `docs/FIX-3B.md`)
- **D88. Release bar.** Every window rubric line is at 8 or above before test release 2. C3B-10 and C3B-20 move to "Fix before release":
  their window parts go to session GUI-9, the rest to FIX-3B.
- **D89. Text-only changes to proven fix scripts (narrows D33 and D77).** An entry's live proof stays valid when the only differences from
  its proven text (the entry's text at the commit its proof record names) are comments and the literal text of message statements
  (Write-Host, Write-Warning, Write-Output with literal strings), added or changed. Any other token difference needs a new live cycle. A
  test enforces this for every Offerable entry by comparing tokens; the proof record names the hash of the proven and of the current text.
- **D90. RP-16 for test release 2.** Stays Offerable with one plain warning sentence, under D89, saying to run it only on the server the
  health check named, because it does not yet check that `/CertSrv` exists. The real check comes after the release, with the owner's lab
  authorisation.
- **D91. RP-37 for test release 2.** Recommended Offerable only if its current text is proven: either D89 holds against its proven cycle,
  or one fresh live cycle passes within the owner's authorisation for FIX-3B. Otherwise it stays Under revision. FIX-3B writes the
  recommendation and changes no entry state.
- **D92. User-facing words.** No decision numbers, rule numbers or other internal labels (session names, finding numbers, "ROADMAP") in the
  window, the reports, the exports or the copied scripts: say the rule in plain words. A test scans every user-facing string and all
  catalog text.

### Owner decision of 2026-12-12, later (standing; given for session CHECK-3C; record in `docs/CHECK-3C.md`)
- **D93. Who may change the window.** Fable sessions are used only for new pages, new views and redesigns. Window defects that tests can
  measure (contrast, cut text, fit, overlap, timing, keyboard order, focus) may be fixed by any session the Chief of Staff assigns, red
  then green, with measured frames as evidence. This replaces the rule that kept all window layout and styling to Fable sessions.

### Owner decisions of 2026-12-13 (standing; given for session NIGHT-5)
- **D94. Tag and hash of a release.** A release is tagged on the commit its zip was built from. Later commits before publishing may touch
  only files that do not ship. The zip's SHA-256 is published in the release text and in an attached `SHA256SUMS.txt`, never inside a
  shipped file.
- **D95. Normal-user run for a release.** It is the product run as the standard account of the dev VM, not elevated, through the existing
  scheduled task. A true standard-account test (an account with no local administrator rights anywhere) is a later lab item.
- **D96. Full version everywhere.** Reports, result files and exports name the full build version (for example 0.1.0-test2), from the same
  source the window uses.

### Owner decision of 2026-12-13, later (standing; given for session REL-2D)
- **D97. Timing limits stay.** The window's timing limits stay as they are (150 ms, median of 5 after a warm-up). When a page is near its
  limit, the page is made faster; a limit is never raised to pass. Target for the Timeline and the map: a median of 120 ms or less on the
  dev VM, so normal variation stays under the limit.

### Owner decisions of 2026-12-14 (standing; given for session FIX-4 of that day; record in `docs/PROGRESS.md`)
- **D98. The text-only rule is not widened (D89).** A change it does not cover, however small, needs a fresh live cycle of that entry.
- **D99. Plain words in fix scripts (C3C-09).** Fix scripts name no internal document: "playbook" and the Fix mode paper become plain words or a
  shipped document, under D89. RP-20's one message that D89 does not cover is proven by a fresh live cycle.
- **D100. Quantum stages in order (F3B-3).** A Quantum Readiness stage counts as reached only when every earlier stage is met.
- **D101. Stage names explained (F3B-4).** One short plain line under each stage name explains it on the page.
- **D102. No key for the tenth page yet (F3B-5).** It waits for the Migration Planner page (session MIG-GUI).
- **D103. Timeline icon size (R2D-1).** The unused value is removed; the page looks as it did.
- **D104. RP-16 and RP-34 (F3B-8, F3B-9).** RP-16 checks that `/CertSrv` exists, RP-34 follows the exit-code convention; both proven by a live cycle
  in that session. F3B-10 (RP-41) and F3C-1 (RP-37) wait for a directory session of their own, after RP-41 is decided.
- **D105. Migration steps that remove or change a role** follow Microsoft's published AD CS migration guidance; each such step cites the
  Microsoft Learn page it follows.

### Owner decisions of 2026-12-23 (standing; given for session LAB-7; record in `docs/LAB-7.md`)
- **D106. RP-41, option (b).** RP-41 is repaired and proven, not withdrawn (decision paper: `docs/CHECK-4B.md` section 5). The directory cycle DIR-1 is
  authorised by name: one test entry of an invented CA in `CN=Enrollment Services` and one test certificate in `CN=NTAuthCertificates`.
- **D107. States of RP-41 and RP-37.** Both become Offerable if, and only if, every step of DIR-1 passes with their final text; otherwise they stay
  Under revision. The typed name stays, and neither ever becomes a one-click fix (D25).
- **D108. RP-34 and RP-16.** One more live cycle each on the hosts their proofs name (IIS only), with their final text.
- **D109. The Migration Planner ships in the next test release, with its page.** Everything marked "before the release that ships the planner" is due now.

### Owner decisions of 2026-12-24 (standing; given for session MIG-GUI; design in `docs/MIG-GUI.md`)
- **D110. Place and keys of the planner's page (closes D102, F3B-5).** "Plan a migration" is the eleventh working page, before Learn. Ctrl+0
  stays "fit" on the map, in its Migration view too. The two planning pages have a letter key: Ctrl+Shift+Q opens Quantum Readiness and
  Ctrl+Shift+M opens Plan a migration; Ctrl+1 to Ctrl+9 stay the first nine places and Learn stays F1. Each key is shown in the tooltip,
  the help, the command palette and the README table.
- **D111. The planner stays apart from the health check.** It never changes the score or the exit code, and every page of it says that it
  plans and never acts.

### Owner decisions of 2026-12-25 (standing; given for session LAB-9; record in `docs/LAB-9.md`)
- **D112. The real move uses a throw-away CA.** The Migration Planner's runbook is proven with a test CA made for it, never with an existing CA. Roles may
  be installed and removed for that test CA; in the end nothing of it is left.
- **D113. No machine is renamed for the proof.** A new name breaks certificates, service names and web services, and would prove nothing that is needed.

### Owner decisions of 2026-12-26 (standing; given for session FIX-5 of that day; record in `docs/FIX-5.md`)
- **D114. The first cause.** The product calls a cause THE cause only when evidence of this run separates it from the others. Otherwise it says in plain
  words that several causes fit, lists them, and gives the one quick look that decides between them. A fix script is offered only for a cause that this
  run confirmed by evidence no other listed cause would also produce. "Not known yet" is a good answer; a wrong first cause is a fault.
- **D115. Speed tests measure one way (completes D97).** All of them measure the same way and may clear memory before each sample. The limits stay.
- **D116. A runbook step is one of two things:** a command that runs as copied, or a manual step that says so and has no "Copy command".
- **D117. Second real move.** Authorised with a new throw-away CA whose name contains the name of its server, on the two hosts of the first move and under
  the same rules (no default templates, empty template list, exports before and after, nothing left). No existing CA is moved.
- **D118. DIR-2.** A live directory cycle for the removal scripts whose text changes (RP-37 to RP-41), with test objects only, exported before and equal after.

### Owner decision of 2027-01-01 (standing; given for session GUI-10; design in `docs/GUI-10.md`)
- **D119. The learning path is part of the product** (education beside enterprise quality). It never changes the score or the exit code,
  and it teaches only what a public source confirms.

## Hard rules (never break these)
1. **The scan engine is read-only. The only exception is the Remediation module, which acts only when the user has turned on Fix
   mode and confirmed one specific fix.** The scan engine never installs, enrolls, requests, revokes, publishes, restarts, repairs or
   configures anything, and never writes to AD, the registry, a CA or any remote system; its only writes are files under `out/`.
   The Remediation module lives in `src\Remediation\` only, is never loaded or called by the scan engine, and follows
   REQUIREMENTS §10 and `docs/FIX-MODE.md`. Every other rule below applies to it unchanged (D4).
2. **No environment data in the project.** No real domain, forest, host, server, URL, IP, OU, account or
   organisation name may appear in code, comments, tests, fixtures, docs or commit messages. Use the reserved
   names `example.test`, `corp.example.test` and `pki.example.test` in examples and fixtures.
   *Clarification:* documentation examples, screenshots, `demo/` and the demo site may instead use the fictional demo world in
   `docs/DEMO-WORLD.md` (`alcyone-orbital.example`, reserved `.example` TLD). Tests and `tests/fixtures/` keep `example.test`.
3. **No configuration.** Everything comes from discovery. The only optional inputs are parameters with
   defaults (thresholds, timeouts, output path, opt-in switches).
4. **Bounded discovery.** Only probe hosts and URLs that came from an authoritative source: the AD
   Configuration partition, CA properties, certificates, CRLs or local policy. No subnet scans, no port scans,
   no enumerating domain computers. Standard Microsoft PKI web paths may be tried only on hosts already proven
   to be PKI. Web probes are anonymous GETs; never send credentials to `/certsrv/mscep_admin/`.
   *Clarification:* the SCEP request paths (including `/certsrv/mscep_admin/`) are named in one file only,
   `src/Probes/NdesProbe.ps1`. By default it sends two anonymous GETs (GetCACaps, GetCACert). The third, one anonymous request to
   the admin page whose body is never read, is sent only when the run was started with `-IncludeNdesAdminProbe` (an open admin
   page creates a challenge password when requested, which would be a write to a remote system, rule 1). It never follows a
   redirect and never sends credentials. `tests/Ndes.Tests.ps1` enforces this with static checks and a loopback server that
   records every request.
   *Clarification:* an LDAP URL that names a host is contacted only when the host is the selected domain controller, a domain
   controller of the forest (server objects in the Configuration partition), or a host in this forest's own DNS domains named by
   trusted evidence (AD, CA properties, or a downloaded certificate or CRL whose signature was verified with a discovered CA
   certificate); never with `-SkipNetwork` unless it is the selected domain controller, because a directory bind sends the running
   user's Windows credentials. A DNS name in the forest zone alone is not proof. Links inside a downloaded CRL are followed only
   when its signature verified. HTTP probes connect directly with no proxy unless `-UseSystemProxy` is given.
   *Clarification (a limit, not an exception):* during a TLS handshake the Windows chain engine may itself contact an `ldap://` or `http://`
   host named in the **server's certificate** (its AIA), which can be any host. Measured: anonymous searches only, never a bind, so no
   credentials go out. The tool cannot bound it; it is listed in the run limits and in `docs/RESEARCH.md`. With `-SkipNetwork` no handshake is made.
5. **Windows PowerShell 5.1 and .NET Framework 4.x only.** No PS7-only syntax (`? :`, `??`, `&&`, `||`,
   `-Parallel`). No external runtime modules (no RSAT ActiveDirectory module, no PSPKI, no ImportExcel).
   Use `System.DirectoryServices`, `System.Security.Cryptography.X509Certificates`, `System.Net` and
   in-box COM (`CertificateAuthority.Request`, `CertificateAuthority.View`, `X509Enrollment.*`).
6. **AV/EDR-safe.** Never use `Invoke-Expression`/`iex`, encoded commands, Base64 payloads, `Add-Type`, private
   reflection, downloaded code, hidden windows or `-ExecutionPolicy Bypass`. Keep `certutil` to the few
   opt-in uses listed in REQUIREMENTS. Use defensive names (`Test-MspkiTemplateEnrollmentRisk`, not
   `Find-Vulnerable*` / `Invoke-ESC*`).
   *Clarification:* the ban is on encoded commands and Base64 **code**. Decoding Base64 **data** (certificates
   and CRLs returned by CA COM properties such as `GetCAProperty`) with `[Convert]::FromBase64String` is
   allowed. Do it only in `ConvertFrom-MspkiBase64Data` (`src/Model/BinaryData.ps1`), which accepts only
   certificate/CRL-shaped DER data. Never decode and then run, load, dot-source or write anything.
   *Clarification:* `Add-Type -AssemblyName` to load the in-box WPF assemblies (`PresentationFramework`, `PresentationCore`,
   `WindowsBase`) is allowed, for the GUI only (`Start-MspkiHealthCheckGui.ps1`, `src/Gui/`). `Add-Type -AssemblyName System.Web.Extensions`
   is allowed in `src/Model/JsonReader.ps1` only (the in-box JavaScriptSerializer reads results.json above PS 5.1's ~2 MB
   `ConvertFrom-Json` limit; data only). `Add-Type` with `-TypeDefinition` or
   `-MemberDefinition`, which compiles code, stays banned. Everything else in this rule still applies. `tests/Hygiene.Tests.ps1`
   enforces it.
   *Clarification:* `src/Knowledge/Diagnosis*.psd1` is DATA that is shown to the user ("Probable causes and next steps"). It is read only
   with `Import-PowerShellDataFile`, never run, and its advice text may name `certutil` and other commands as read-only checks or as
   actions for the PKI owner (the hygiene test exempts those files from the `certutil` pattern only). `tests/Diagnosis.Tests.ps1`
   checks that the file holds only literals and that no "how to confirm" step is a change.
   *Clarification (FIX-3, REQUIREMENTS FS-01 to FS-05):* `src/Knowledge/FixScripts.*.psd1` is DATA: the proven repair scripts of
   `docs/REMEDIATION-PLAYBOOK.md`, copied unchanged, shown and copied by the product and never run, loaded or dot-sourced by it (rule 1
   holds). Only there (by full path, `src\Knowledge\FixScripts.<Area>.psd1`; FIX-4 A2) may text name changes (services, registry, AD,
   certutil, backups) and load a certificate with the `X509Certificate2` constructor; every AV/EDR pattern of this rule stays banned.
   `tests/Fix3.FixScripts.Tests.ps1` proves that no product code runs a script text; `tests/Hygiene.Tests.ps1` holds the narrow exemption.
   *Clarification (DAY-3, D73):* `src/Knowledge/MigrationRunbook.psd1` is DATA like the fix catalog: the Migration Planner's runbook steps,
   read only with `Import-PowerShellDataFile`, shown and copied one step at a time, never run, loaded, dot-sourced or assembled into a script
   file by the product (rule 1 holds). Only there (by full path) may the step text name `certutil`, service changes and file copies; every
   other pattern of this rule stays banned, it passes the catalog's content-safety scans, and its commands never hold a password (they prompt:
   `Read-Host -AsSecureString`, `certutil -p *`). The release builder has the same exception for that one path only.
   `tests/Day3.RunbookData.Tests.ps1` and `tests/Release.Tests.ps1` enforce it.
7. **No secrets.** Never read, log or export private keys, passwords, tokens, challenge passwords or
   protected configuration values.
8. **Honest results.** Every finding carries its sources, evidence and confidence. Never present an Inferred
   result as Confirmed, and never claim a remote file exists without evidence.

## Lab dev machine
On the lab dev machine, admin rights and research tools (Wireshark/Npcap, RSAT, PSPKI, Sysinternals and so on) are allowed for
investigation only. The product must never depend on them: a normal user on a clean machine with Windows PowerShell 5.1 only.
Lab servers are changed only inside a scenario batch whose written plan the owner approved (D2; plans with real names live in
`C:\ClaudeCode\private\lab-batch-<n>\`); outside an approved batch change nothing on a lab server and write exact steps for the owner
instead. Captures, logs, `out\`, `C:\ClaudeCode\private\LAB-FACTS.md` and the batch plans hold real names: keep them outside the repo
and never commit them.

## Developer-only tools (`tools\dev\`)
(Owner decision, 2026-11-23, for the demo site, DS2.) `tools\dev\` holds developer-only generators that never ship and that the product
never references.
- The demo-certificate generator may create throw-away signing keys IN MEMORY ONLY. Never write a key to disk or to any key store, and commit
  only public certificates and CRLs, clearly fictional.
- It may use PowerShell 7 or OpenSSL installed for this user (lab dev-tool rule).
- The demo uses a fixed demo-clock date so CRLs and certificates never appear expired.
`tests/Hygiene.Tests.ps1` enforces it: `src\`, the entry scripts and `demo\` never reference `tools\dev\`, and no private-key file (by type
or by content) is anywhere in the repository.

## The `ref/` folder
- `ref/` holds the previous toolkit (v2.5.0). Use it for **ideas only**.
- Never edit, move, rename, run or dot-source anything in `ref/`. Do not copy code blocks from it.
- `ref/` may contain real environment names. **Never carry a hostname, domain, URL or organisation name
  from `ref/` into this project**, and that includes `docs/REF-INVENTORY.md`.
- Read `docs/REF-INVENTORY.md` instead of `ref/`. If you must look at `ref/`, `grep` first and read only the
  line range you need.

## Layout
```
Invoke-MspkiHealthCheck.ps1   # thin entry point: parameters, exit code
Start-MspkiHealthCheckGui.ps1 # Windows GUI entry point (WPF, STA); engine runs in a background runspace
src/MspkiHealthCheck.psd1/.psm1
src/Model/       # New-MspkiFinding, lead registry, URL/host normalisation
src/Discovery/   # AD Configuration partition, CA COM properties, local policy and services
src/Probes/      # DNS, TCP, HTTP, TLS, LDAP: cached and time-limited
src/Analyzers/   # CA/hierarchy, CRL, endpoints, AD containers, templates, CEP/CES, NDES, stale refs
src/Reporters/   # JSON, CSV, HTML, log
src/Remediation/ # PLANNED (Fix mode, docs/FIX-MODE.md): the only code that may change anything; never loaded by the scan engine
src/Knowledge/   # Diagnosis.psd1 (sources, status-code defaults, rules) + Diagnosis.Topics.<Area>.psd1 (causes, checks, fixes): data only; loader and ranking in src/Model/Diagnosis.ps1;
                 # Diagnosis.Evidence.psd1: per cause, what proves it, what rules it out and the quick look that decides (D114)
                 # sources with dates in docs/KNOWLEDGE-SOURCES.md
src/Gui/         # GUI only: MainWindow.xaml + Theme.xaml (look: see docs/GUI-DESIGN.md), GuiModel.ps1 / GuiView.ps1 (pure data helpers and view models),
                 # GuiApp.ps1 (window, runspace, events), GuiSnapshot.ps1 (developer PNG snapshots; writes only inside out\)
demo/            # demo script: runs the reporters on the example.test fixture, writes out/demo
tools/dev/       # developer-only generators (demo world PKI, demo site data); never shipped, never referenced by the product
site/            # the demo site: world/ (simulated world as data: world.json, scenarios/, pki/ public DER); generated data is not committed
tests/fixtures/  # sanitised recorded samples (example.test only)
tests/*.Tests.ps1
out/             # run output (git-ignored)
ref/             # old toolkit (git-ignored, read-only)
```

## Code conventions
- Function prefix `Mspki`. Use approved verbs, `[CmdletBinding()]` and comment-based help on public functions.
- Engine functions return objects only (no `Write-Host`). Every result is built with `New-MspkiFinding`.
- Every network call takes a timeout and goes through the Probes cache.
- Wrap each discovery method in its own try/catch. A failure becomes a Finding (Error,
  PermissionDenied or Unsupported) and the run continues.
- Keep permission failures separate from infrastructure failures.

## Before calling a change done
1. Syntax-check every changed file:
   `[System.Management.Automation.Language.Parser]::ParseFile($p,[ref]$null,[ref]$e)` must give no errors.
2. Run the Pester tests for the area you touched (Pester 5 on the dev machine only. The tool itself has no
   dependency.)
3. Run `grep -rniE` over `src tests docs` for anything that looks like a real hostname or domain.
4. Add 3–6 lines to `docs/PROGRESS.md`: what was done, what is next, any open issues.

## Git
- Commit author is `ED` with the GitHub noreply address. Never put a real name or personal email in any
  file or commit.
- Never commit `ref/` or `out/`.
- Before every commit, grep for anything that looks like a real hostname, domain, IP or email and remove it.
- After each working step: syntax-check, run tests, run the name grep, commit, push.

## Working style (usage limits matter)
- Single agent only: never use subagents or parallel agents.
- Work autonomously: make sensible decisions and record them in `docs/PROGRESS.md`. Stop to ask only if a
  safety rule would have to bend.
- One phase per session: plan, then implement, then test, then update PROGRESS, then stop.
- Use `grep` and line ranges instead of reading whole large files. Don't re-read files you just wrote.
- **Leave nothing running** (RECOVER-1, 2026-12-02; the owner shares this desktop). Run the full suite only through
  `tests\Invoke-MspkiTestSuite.ps1` (own process, time limit, ends the tree on timeout or interruption). Never hand a file to the shell
  (`Invoke-Item`, a browser) or open a window outside a test that closes it. Verify with
  `powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1 -CheckOnly` at the start and at the end of every session; a session
  is not finished until it says "clean". Closing leftovers by hand: `docs/TESTING.md`, "Leave nothing running".
- Keep replies short. Don't recap; finish with what changed and what's next.
