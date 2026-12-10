# MIG-2: the other roles on a server (DAY-3, 2026-12-10)

Migration Planner slice MIG-2, built on branch `feature/migration-planner` in session DAY-3 (item 9). Design: `docs/MIGRATION-DESIGN.md`
section 19. Owner decisions: D66 (reads), D69 (exact rights), D71 to D73. Generic names only (`docs/NAMING.md`); the real results are
under `private\DAY-3\` and `out\day-3\`.

## 1. What was built

| Part | Where |
|---|---|
| Role index (CA, Web Enrolment, OCSP, CEP, CES, NDES, web publishing, by server; alias to canonical; same-address names listed as AlsoKnownAs) | `src/Model/MigrationRoles.ps1` |
| Role facts (OCSP configurations, NDES account, SPNs, RA certificates, IIS_IUSRS, shares, IIS applications, addresses of other CAs that lead to the server) | `src/Model/MigrationRoles.ps1` |
| Rules MR-03, MR-04, MR-05, MR-08, MR-09, MR-10, MR-11, MR-12, MR-15 | `Test-MspkiMigrationRoleRule` |
| Role servers as candidates; role-only plans for a server with no CA; verdict drivers without double counting | `src/Model/MigrationPlan.ps1`, `src/Model/MigrationRunbook.ps1` |
| Administrator-only reads, only with `-MigrationPlan` (IIS first, then OCSP configurations, IIS_IUSRS, share permissions) | `src/Discovery/MigrationRoleReads.ps1`, call site in `src/Start-MspkiHealthCheck.ps1` |
| Runbook steps P-20 to P-23, X-20 to X-28, V-20, V-21, R-20, D-20, D-21, a `Scope` per step, `Role:` conditions | `src/Knowledge/MigrationRunbook.psd1` |
| Rights TemplateAcl, EnrollServicesInstall, NdesInstall, SpnWrite, LocalAdminShareHost, with Learn sources | `src/Knowledge/Migration.psd1` |
| Role nodes in the Migration view (`role:<role>:<host>`), touched by the role steps | `Get-MspkiMigrationView` |
| Exports name the roles of a role-only plan | `src/Reporters/MigrationExport.ps1` |
| Web Enrollment and NDES application paths classified where every path below the Web Enrollment root is named (rule 4); the first full suite caught MIG-2 naming them elsewhere | `Get-MspkiEnrollmentApplicationRole` in `src/Probes/NdesProbe.ps1` |
| Tests (26; the last three added after the lab proof and the first full suite), red 22 of 23 on the pre-MIG-2 engine, then green | `tests/Day3.Mig2.Tests.ps1` |

False-positive cases covered by tests: an OCSP address behind an alias of another server is not a role of the CA server; a CA whose only
other role is publishing its own files is one role (MR-08 Info); an offline root has every role rule Not applicable; MR-04 is information
only for both provider kinds; no share gives MR-15 Info; unread reads are checklist items naming "local Administrators on <host>".

## 2. Reads (D66), as built

- Only with `-MigrationPlan`, only for the subject server and for the hosts its CAs' (or other CAs') UNC publication addresses name, only
  names in this forest's DNS domains, never with `-SkipNetwork`. Static tests: one call site inside the `-MigrationPlan` block; no
  admin$ or C$; no file cmdlet; only the read methods EnumKey, GetStringValue, GetDWORDValue and GetSecurityDescriptor.
- The server is read by the one of its names that holds a computer account (a targeted global catalog search, as the NDES check does).
  A service name with its own A record has no account, so Kerberos to it would fail.
- IIS_IUSRS is read from the `Win32_GroupUser` references filtered on the group: following them to the accounts needs the host to ask a
  domain controller for this account (delegation), which a remote session cannot do. Found in the lab proof (it returned no members).
- IIS is read first: its applications show roles the directory does not (CEP has no directory object; an NDES application without an
  SPN account) and decide whether the OCSP and IIS_IUSRS reads are made.

## 3. Lab proof (read-only, Domain Admin account per D1, exit 3 every run, about 120 s each)

| Server (generic) | Plan | Reads |
|---|---|---|
| CEP/CES server (`cepces01`, service name `enroll`) | Role-only. Roles CES and CEP (CEP from IIS). Ready with prerequisites: 1 prerequisite (MR-08, two roles), 1 risk (MR-09, other forests unseen). | Read through the computer name (the `enroll` A record has no account). IIS: 3 CEP and 3 CES applications. |
| NDES server (`ndes01`) | Role-only. Role NDES. Ready with prerequisites: 1 prerequisite (MR-10, evidence Confirmed: group managed service account, its two HTTP SPNs, two RA certificates valid until 2028-12-01, the account in IIS_IUSRS). | IIS_IUSRS read. IIS not read: the host has no `root/WebAdministration` namespace (the IIS management scripts and tools are not installed); the existing reader's limit, shown as "not read". |
| Legacy root CA host | Roles CA, OCSP, Web Enrolment, CEP, CES, NDES. Ready with prerequisites: 5 prerequisites, 2 risks. | 3 OCSP revocation configurations (each CA and signing template); IIS applications; IIS_IUSRS. No account in the directory carries an SPN for this host's NDES application: the service account is Unresolved (checklist). |
| Web publishing server (this computer, alias `pki`) | Role-only. Web publishing. Ready with prerequisites: MR-02 (10 addresses use the alias), MR-15 (2 shares with their permissions: each publishing sub CA's computer account and Administrators). | Local session (no network). |

**Changes against DAY-3 item 8, explained:**

| Subject | Item 8 | MIG-2 | Why |
|---|---|---|---|
| Legacy root | 2 prerequisites, 1 risk | 5 prerequisites, 2 risks | MR-08 (six roles), MR-10 (NDES application), MR-11 (three revocation configurations) are prerequisites; MR-09 (CEP and CES applications) is a risk. These roles were out of scope in MIG-1. |
| Modern sub CA | 2 prerequisites, 1 risk | 3 prerequisites, 1 risk | MR-15: it publishes to a share on the web publishing server. |
| Pilot sub CA | 1 prerequisite, 1 risk | 2 prerequisites, 1 risk (same target text) | MR-15: it publishes to its own share on the web publishing server. |
| Offline roots | Not enough evidence, 3 not known | Not enough evidence, 5 not known | MR-03 and MR-04 (key provider) cannot be read from the network for an offline root. |

The before/after comparison of item 8 (the modern sub CA against the NIGHT-2 run, no move made) is unchanged on the MIG-2 run: 11 as expected, 0 not as expected, 2 not known. It compares a CA; role-only plans are not compared.

## 4. Paths that could not be tested in the lab

| Path | Status |
|---|---|
| A key in a hardware security module (MR-03 Prerequisite, verdict driver) | No HSM in the lab: fixtures only. |
| Key archival and the recovery test (MR-05, V-21) | No key recovery agent certificate in the lab: fixtures only. |
| Whether another forest uses CEP or CES (MR-09) | Cannot be seen from this forest by design: checklist P-21. |
| An Intune certificate connector pointing at the NDES server | No connector in the lab; this tool sees only the computer it runs on: checklist. |
| Folder (NTFS) permissions of the publishing folders | Not read by design (D66 approves share permissions only): checklist. |
| Share permissions on a remote host | The lab's publishing shares are on this computer: only the local path ran. The WinRM path is the same channel as the other reads (proven on three hosts). |
| "Refused" reads (Denied) | Needs a non-administrator account: the owner's normal-user run (D5). Fixtures only. |
| A share host outside this forest's DNS domains | None in the lab: the read is skipped and the share stays "not read" with the right. |
| An Online Responder or Web Enrolment on a server with no CA | None in the lab (both run on the legacy root host): fixtures only. |
| An NDES service account that is a user account (password prompt in X-25) | The lab uses a group managed service account: fixtures only. |
| Every runbook command | Never run, by design (D73, rule 1); the lab was not changed. |

## 5. Open for the owner

- The rights marked "verify" (design section 19): closed in NIGHT-3. Each now states the requirement Microsoft documents, with the source.
  Where Microsoft documents no delegated alternative (NDES configuration, CES installation, one DNS record), the plan says exactly that.
- The legacy root host carries an NDES application whose service account has no HTTP SPN for that host: the plan shows it as
  Unresolved. Lab cleanup, if wanted, is a scenario batch (D2); nothing was changed. NIGHT-3 checked what is behind it (section 6).

## 6. Teaching fault of the legacy hierarchy: a second NDES that cannot start (NIGHT-3, read-only)

On 2026-12-10 the legacy root CA host (`root-ca01`) was read, read-only, to settle whether its NDES application is a leftover. **It is not a
bare leftover: it is a configured NDES instance that cannot start.** Nothing in the lab was changed.

| Read | What it showed |
|---|---|
| Windows features | The NDES role service is installed, beside Web Enrolment, CEP, CES and the Online Responder. |
| NDES configuration (registry) | Present: its three template values are set (all name the same IPsec offline template) and its password settings exist. |
| IIS | The NDES application and its admin page run in their own pool. The pool's identity is the group managed service account of the real NDES server (`ndes01`). The CES pool runs as the same account. |
| RA certificates (computer store) | Two RA certificates (CEP encryption and the offline enrolment agent), valid until 2028-06-01. Their private key files grant only SYSTEM and Administrators (and the default read of the file for Everyone). The pool's account has no entry. |
| Application log | Since the oldest entry kept (two days), every attempt to start fails: NDES events 10 ("cannot retrieve one of its required certificates", 0x80070057) and 2 ("cannot be started"), 176 times each. |
| Directory | The service account's HTTP SPNs name only `ndes01`; none names the legacy root host. |
| Anonymous request | GetCACaps on the legacy root host answers HTTP 403. |

**Most likely cause (not proven, nothing changed):** the NDES application was configured on the legacy root host with the account that
belongs to `ndes01`. That account cannot open the RA private keys enrolled for this computer, so NDES cannot load its RA certificates
and never starts. The missing SPN for this host would also stop Kerberos sign-in to it.

**What a learner takes from it:** a role can be installed, configured and "running" in IIS and still serve nothing. A migration plan must not
count it as a working NDES to move. The plan's Unresolved service account (MR-10) is the right signal. Before a move, the owner decides
whether this instance is retired (remove the role, its application and its RA certificates) or repaired (its own account, key access and
SPN). Either is a scenario batch (D2).
