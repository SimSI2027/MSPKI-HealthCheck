# MIG-1 (2026-12-09, session NIGHT-2): Migration Planner engine, scenario "Replace a server", CA role

**Branch:** `feature/migration-planner` (not merged into main). **Design:** `docs/MIGRATION-DESIGN.md` (owner decisions of NIGHT-2 in
its section 16; CLAUDE.md D64 to D68). **Window page:** not built (MIG-GUI). Names below are the generic lab names of `docs/NAMING.md`.

## 1. What was built

| Part | Where | What |
|---|---|---|
| CA-side reads (D66) | `src/Discovery/CAConfiguration.ps1` | Validity and CRL periods, publication addresses with their tokens, exit modules, database and log location and size, CAPolicy.inf presence, size and date. Same channel as before (CIM session over WinRM, StdRegProv read methods; the WMI file class `CIM_DataFile` for names and sizes only). CAPolicy.inf content only when the CA host is the computer the product runs on (a local file read); otherwise a checklist item. Never admin$ or C$. Kept in `Inventory.CaSettings[].Migration`; never a finding. |
| Facts and evidence states | `src/Model/MigrationPlan.ps1` | Every fact Confirmed, Inferred (names its rule), Unresolved (says what is missing), Inaccessible (names the right) or NotApplicable (says why). Subjects: each host of an Enterprise CA, and each offline root by its CA name (no host name). |
| Address classification | same | HostName, HostAddress, DirectoryHostPath (a directory CDP path whose host container is the host's short name), Alias (CNAME to the host, or the same addresses), AliasElsewhere, OtherHost, DirectoryPath, Unresolved. Latest expiry per address: Confirmed from the certificates this run read that carry it; an Inferred upper bound (the CA certificate's end) for addresses the CA prints in new certificates. |
| Rules | same | MR-01, 02, 06, 07, 13, 14, 16, 17, 18; MR-19 and MR-20 always shown (MR-19 per D68). Results: Blocker, Prerequisite, Risk, Info, NotApplicable, NotKnown. |
| Verdict and complexity | same | Per component and overall (worst, with counts); complexity Low to Very high from named, weighted drivers; drivers that could not be judged are listed as "not known". |
| Runbook | `src/Knowledge/MigrationRunbook.psd1` (data), `src/Model/MigrationRunbook.ps1` | Seven phases, 44 step templates; a step is in the plan only when its rule or subject kind applies. Each step: number, machine, account and context, the right with its least-privilege alternative, source and "verify" mark (D65), what, why, the command as documentation, expected result, how to check, rollback point. Values only from evidence; otherwise `<UNRESOLVED: ...>` or `<NEW SERVER>`. Opens with "Before you start, you'll need:" built from the steps' own rights. |
| Migration view model (D67) | `src/Model/MigrationRunbook.ps1` (`Get-MspkiMigrationView`) | Nodes with the entity graph's ids (`host:`, `ca:`, `endpoint:`, `template:`) plus `mig:` ids for target, key, database and consumers; states Now, During, After; cutover badges 1..n; blockers marked; evidence state per node and edge; steps per node; step sequence; deterministic 2D layout. Data only. |
| Exports | `src/Reporters/MigrationExport.ps1` | migration-plan.json, .md, .html (standalone, every value escaped, no script). |
| Before and after | `src/Model/MigrationCompare.ps1` | CA key and certificate, generations, host, every address of the CA (answering, fixed, stopped answering, not checked), CRL current, CDP host containers, findings that still name the old host, templates that disappeared. migration-compare.json and .md. |
| Entry | `Invoke-MspkiHealthCheck.ps1`, `src/Start-MspkiHealthCheck.ps1` | `-MigrationPlan <host or CA name>`, `-MigrationTarget`, `-MigrationTargetOS` (planned values, never verified), `-MigrationBefore <results.json>`. |

Guarantees (tests): migration results are not findings and never change the exit code; no product code runs, loads or dot-sources a runbook
command (`tests/Night2.Migration.Tests.ps1`); the runbook file is exempted in `tests/Hygiene.Tests.ps1` by full path for `certutil`, service
changes and file copies only, like the fix catalog.

## 2. Tests

- `tests/Night2.CaReads.Tests.ps1` (10): the reader with a mocked registry and file class: values read, REG_SZ exit-module fallback, no write
  method, file metadata only, no share or remote command; pass-through, periods in words, CAPolicy content only for this computer, nothing
  guessed when refused, no new finding. Red 8 of 10 on the old reader.
- `tests/Night2.Migration.Tests.ps1` (38): every MIG-1 rule with false-positive cases (offline root, separated roles, alias-only addresses,
  an AIA path whose CA name equals the host's short name), verdict and complexity, runbook (rights, order, placeholders, step references),
  view (ids, states, badges, determinism), exports, before/after, static guarantees. Red 36 of 37 without the engine.

## 3. Rights principle (D64): the product today

Every read the product makes needs at most:

| Read | Right | D64 |
|---|---|---|
| Directory (Configuration partition, templates, NTAuth, accounts) | Any authenticated user | OK |
| CA request interface (GetCAProperty, CA certificates, CRL state) | The CA's default rights (Authenticated Users may request) | OK |
| Anonymous HTTP, OCSP, SCEP GetCACaps/GetCACert; DNS; LDAP reads | Any user | OK |
| CA-side settings, service state, platform, D66 reads (WinRM, StdRegProv, Win32_Service, CIM_DataFile) | Local Administrators on the named CA host | OK |
| IIS state on a PKI web host (D31), NDES configuration | Local Administrators on that named host | OK |
| CA database (NDES requests, opt-in issued certificates) | The CA's Read permission (CA administrators, certificate managers) | OK |

No read needs Domain Admins or Enterprise Admins: no read breaks D64. Lab: the domain administrator account is refused on the second
forest's CA host (as expected: it is not an administrator there), and the plan for it would name the right.

Wording gaps (a "could not check" that names a right only loosely; listed, not changed this session, ROADMAP N2-1):
`src/Discovery/CAServiceState.ps1` (two messages: "needs rights on the CA host" / "remote management rights"),
`src/Analyzers/EndpointHealth.ps1` (Online Responder service state: "needs rights on that host"; IIS: "administrator rights on that web
server"), `src/Analyzers/QuantumReadiness.ps1` (six texts: "needs rights" / "administrator rights on the CA host"),
`src/Model/Coverage.ps1` ("needs the right to read the CA database"; "needs rights on the CA host"),
`src/Analyzers/EnrollmentServiceAccount.ps1` ("administrator rights on the CA"). The exact words would be "local Administrators on <host>"
and "the CA's Read permission". GUI texts with the same gap are left to a GUI session. `src/Knowledge/Rights.psd1` already names them exactly.

## 4. Lab proof (read-only; plans saved privately)

One administrator run of the branch build with `-MigrationPlan` on the legacy root host (exit 3, as the final runs of FIX-15); the other
plans were built from the same results. No lab server was changed.

| Subject | Verdict | Complexity | What drives it |
|---|---|---|---|
| Legacy multi-role root (`root-ca01`) | Blocked: 1 blocker, 1 prerequisite, 1 risk | High | MR-01: its directory CDP path names its host container (its addresses are directory-only, the permanent D7 fault); MR-07 CAPolicy.inf present; MR-18 two templates only here. Every fact Confirmed, D66 reads included. |
| Modern sub CA (`sub-ca02`) | Blocked: 1 blocker, 1 prerequisite, 1 risk | High | MR-01: the directory CDP path names its host container; its HTTP addresses use the `pki` alias of the web server, so they do not depend on the CA host (AliasElsewhere); MR-07; MR-18 four templates only here. |
| Pilot sub CA (`pqc-sub01`) | Ready with prerequisites: 2 prerequisites, 1 risk | Medium | MR-16: ML-DSA key, target needs Windows Server 2025 at KB5087539 or a 2028 build; MR-07; MR-18. No host-named address. |
| Pilot root (`pqc-root01`, offline root case) | Not enough evidence: 2 prerequisites, 3 not known | Medium | MR-14: finish before its CRL's next update (2027-05-28); MR-16; modules, CAPolicy.inf and database are read on the root itself (offline). MR-01, 02, 18 not applicable. Offline-root steps only (no enterprise install, no Cert Publishers). |
| Modern offline root (`root-ca02`) | Not enough evidence: 1 prerequisite, 3 not known | Medium | MR-14 (2027-05-31), as above. |

Before/after on lab data with no move between the runs (modern sub CA): 11 as expected, 0 not as expected, 2 not known (the CA answer has no
"before" value; the CRL item reads the same CRL).

Finding during the proof: the first offline-root plans named an online CA's rights (CA Administrator, source and target local
Administrators); now an offline root's steps name its own local Administrators (test added, red then green).

## 4b. DAY-3 re-run (2026-12-10; owner decisions D71 to D73, rights of design section 18)

One administrator run of the branch build with `-MigrationPlan` on the legacy root host (exit 3, 120 s, read-only; nothing in the lab
changed), and the other four plans built from the same results, as in section 4. Every change against NIGHT-2:

| Subject | NIGHT-2 | DAY-3 | Why |
|---|---|---|---|
| Legacy root (`root-ca01`) | Blocked: 1 blocker, 1 prerequisite, 1 risk | Ready with prerequisites: 2 prerequisites, 1 risk | D71: its directory CDP path (configured with flags 79, so inside its certificates) is MR-01 Directory case, a prerequisite. Runbook: S-08 lists the item, X-11 adds the publication-only entry for `CN=<old host>,CN=CDP` until 2031-06-02 (upper bound: the CA certificate's expiry), X-15 gives the target write on those objects, D-03 keeps the container until then, D-04 removes it after. The Migration view shows one coexistence item and no blocker. |
| Modern sub CA (`sub-ca02`) | Blocked: 1 blocker, 1 prerequisite, 1 risk | Ready with prerequisites: 2 prerequisites, 1 risk | The same, with 2036-11-30. Checked which case it is (owner's question): its directory CDP entry has flags 79, so it is included in its certificates (MR-01), not publication-only. Its HTTP addresses stay on the web server's alias (not MR-01, not MR-02). |
| Pilot sub CA (`pqc-sub01`) | Ready with prerequisites: 2 prerequisites, 1 risk | Ready with prerequisites: 1 prerequisite, 1 risk | D72: MR-16 now reads the planned target. The plan was given "Windows Server 2025 (build 26100.32860 or later)", which supports the ML-DSA key, so MR-16 is information ("check its build on the target itself", step S-01). With no target given it stays a prerequisite; with an older Windows it would block. |
| Pilot root and modern offline root | Not enough evidence | unchanged | Offline roots: MR-01 does not apply; MR-14's CRL dates (2027-05-28, 2027-05-31) are still in the future. |

All plans: X-01 now publishes the last CRL with a longer validity first and sets the period back before the export (Microsoft's procedure);
X-05 names Microsoft's order and why the plan keeps the documented alternative; Backup Operators appears nowhere; Cert Publishers is
"yes" (verified). The before/after comparison on lab data with no move between the runs is unchanged: 11 as expected, 0 not as expected,
2 not known.

## 5. Not tested in the lab (fixtures only)

A hardware security module key provider; a custom policy or exit module (and an exit module list stored as a single string); CAPolicy.inf
content (the CA host is never the computer the product runs on in this lab); a database of 10 GB or more; an expired offline-root CRL; a
CA certificate near its end (MR-17); an address that names the CA host by IP address; a real move compared before and after (MIG-LAB).

Normal user (checked at the end of NIGHT-2 from the standard account's final run): the modern sub CA's plan is "Blocked: 1 blocker, 1 risk,
3 not known"; modules, CAPolicy.inf and database size are Inaccessible and each names "local Administrators on <the CA host>" (D64).

## 4a. Final runs and suite

Both accounts on main and on the branch: exit 3, the same findings on both branches (the migration engine adds none). Against FIX-15's final
runs one difference on each account: the OCSP response-cache note is absent (information only, D42; it appears only when the responder
answers from a cache old enough at that moment). Full suite on the branch: 4416 run, 4403 passed, 9 failed, 4 skipped, 27 min, leftover
check clean. The 9 are the release-zip tests (section 6, N2-3). A first suite run also caught the migration files reading the clock
directly (the demo boundary test); fixed to the product clock.

## 6. For the owner

- CLAUDE.md hard rule 6 has clarifications for the fix catalog but not for `src/Knowledge/MigrationRunbook.psd1`; this session could change
  only the decisions list, so the hygiene test exempts the file (by full path, certutil and service changes and file copies only) and the
  rule text still needs its clarification. The release builder (`tools\dev\New-MspkiRelease.ps1`, outside this session's change list)
  mirrors the hygiene exceptions by hand and so refuses the file: the 9 release-zip tests fail on this branch until the owner adds the
  clarification and the builder gets the same exception. Left that way on purpose: the release gate stays strict until then.
- The CA-side reader compares StdRegProv return values as `[int]`; a type-mismatch code (0x80041005) would overflow and turn the whole read
  into an error. The new reads use 64-bit compares; the older lines are unchanged (ROADMAP N2-2).
- MIG-2 (Web Enrolment, OCSP, CEP, CES, NDES, publishing paths) was not built in NIGHT-2: the session stopped after MIG-1 to keep the
  finishing checks (full suite, both accounts on both branches) within its usage. Its reads are approved (D66); ROADMAP has it.

## 7. Sources

Microsoft Learn, checked 2026-12-09 (paraphrased, never copied): migrate the certification authority (backup, restore, registry, rights);
Install-AdcsCertificationAuthority (CA types, existing certificate and key); delegated enterprise CA installation; securing and delegating
CA roles (CA Administrator, CA Manager); DNS zone and record management (zone-level delegation). Per-step sources are in the runbook data and
in every exported plan.
