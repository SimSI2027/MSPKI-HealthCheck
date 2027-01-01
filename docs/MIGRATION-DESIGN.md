# Migration Planner: design

**Status:** design, approved by the owner. Built in slices (section 14). Window page in a Fable GUI session. MIG-1 built in NIGHT-2 (docs/MIG-1.md); owner decisions of NIGHT-2 in section 16.
**Applies to:** MSPKI Health Check, 0.1.x line.
**Rules this design never bends:** read-only; in-box components only; AV/EDR-safe; runs as a normal domain user; Windows PowerShell 5.1; the product never runs a command it prints.

---

## 1. Why this feature exists

Every Microsoft PKI eventually moves: the server's OS goes out of support, hardware is replaced, a preview build expires, roles that grew together need separating. A CA move is one of the riskiest jobs in Windows administration, because a CA is tied to things that outlive the server: addresses printed inside every certificate it ever issued, objects in Active Directory, a private key that must exist in exactly one place, and consumers nobody wrote down.

Most teams plan the move from memory and a generic article. This feature plans it from **their** PKI: what this server really does, what depends on it, what blocks a move, and a step-by-step runbook with every command tied to a machine and an account. Then it checks the result: run it before, run it after, see what changed.

## 2. What it is, and what it is not

**It is:** a per-server migration plan built from evidence the run already collected, a dependency picture, a blocker and risk list, an honest readiness verdict, a runbook, and a before/after comparison.

**It is not:**
- an executor. It never exports keys, backs anything up, submits requests, restarts services, publishes CRLs, or changes DNS, AD, IIS or the registry. Runbook commands are documentation, shown with the machine and account they belong to, copied by a person, run by a person;
- a forest scanner. It reads only what discovery already reads, plus targeted reads of named PKI hosts (hard rule 4 stands: no forest-wide enumeration, no DNS zone listing, no GPO sweep);
- a guess engine. A dependency without evidence is shown as Unresolved, never as fact. A runbook value without evidence is shown as `<UNRESOLVED: what is missing>`, never filled in;
- a health check. Migration findings never change the PKI score or the exit code.

## 3. What changed from the original request (and why)

| Request | Decision | Why |
|---|---|---|
| Six scenarios at once | One scenario done properly first: **Replace a server** (new OS, new name, new IP, same roles). Others follow as slices. | A runbook is only useful if every step is right. Depth beats breadth. |
| Cover Intune profiles, NPS, VPN, Wi-Fi, LDAPS, mTLS consumers | Shown as a **consumer checklist**, not discovered. | Finding every consumer would mean scanning the estate, which a read-only, AV-safe tool must not do. The tool says plainly what it cannot see and how an admin finds it. |
| Autoenrollment GPOs | Not applicable to a server replacement. | Autoenrollment follows templates, not servers. If the new CA publishes the same templates, autoenrollment keeps working. Reading every GPO would also break hard rule 4. |
| Migration Readiness Score (0 to 100) | **Readiness verdict** plus counts, and a **complexity rating** with named drivers. | A number suggests precision the evidence cannot give. "Blocked: 2 blockers, 5 prerequisites" is honest and actionable. |
| An "owner" per risk | A blank "assigned to" field in the exports. | The tool cannot know who owns what in an organisation. |
| Test restores | Never. The runbook documents the restore test; a person runs it. | Read-only is absolute. |
| Missing | **Before/after comparison** added. | The product itself becomes the validation step, which no runbook alone can do. |
| Missing | **Addresses inside issued certificates** added as the core analysis. | It is the most common way CA moves break things, and the hardest to see. |

## 4. The ideas a learner must understand (shown as learning cards)

1. **The CA's name is not the server's name.** A CA called "Contoso Issuing CA 1" can move to a server with a different host name and keep its name, its key and its database. Clients mostly care about the CA's name and its addresses, not the server.
2. **Addresses printed in certificates live until those certificates expire.** Every certificate carries AIA and CDP addresses. You cannot edit them. If an address names the old server, it must keep answering (alias or redirect) until the last certificate carrying it expires.
3. **Aliases are your friend.** Addresses built on a DNS alias move by pointing the alias at the new server. Addresses built on a host name do not.
4. **One key, one place, one active CA.** The CA's private key and database move together. The old CA must be stopped before the new one starts issuing, or the two databases split.
5. **An offline root is moved differently.** No enrolment, no AD enrolment object; its risk is the CRL window: the move must finish before its CRL expires.
6. **A server often does more than one job.** Web enrolment, OCSP, CEP, CES and NDES each move in their own way, and a move is a good moment to separate them.

## 5. Scenario 1: Replace a server

The user picks a PKI server the run discovered and the scenario "Replace this server". Optional inputs: target host name, target address, target OS (all treated as "planned", never verified). With no inputs, the plan uses `<NEW SERVER>` style placeholders and says so.

The plan covers every role the run found on that server: CA (root or subordinate, enterprise or standalone, online or offline), Web Enrolment, Online Responder, CEP, CES, NDES, PKI web publishing (CRL and CA certificate folders and their shares).

## 6. Components and evidence

For each component: what is read, which account can read it, and the evidence state. MIG-0 audits which of these the product already reads and lists the gaps.

| Component | Evidence | Account |
|---|---|---|
| CA identity | CA name, CA type, certificate generations, key provider (legacy CSP, CNG KSP, HSM KSP), algorithm, validity | normal user (AD), admin (provider) |
| CA configuration | CA registry configuration: validity periods, CRL periods, publication URLs with their tokens, policy and exit modules, edit flags, audit filter | admin |
| CA database and logs | location, size, log location (drives time estimate and disk prerequisites) | admin |
| CAPolicy.inf | present or not, and its content | admin |
| Key archival | KRA certificates, archival enabled | normal user (AD), admin (CA) |
| AD objects | Enrollment Services object (and its host name), AIA, CDP, Certification Authorities, NTAuth, KRA entries tied to this CA or host | normal user |
| Templates | which templates this CA publishes; templates published by no other CA | normal user |
| Addresses | every AIA, CDP and OCSP address in the CA's certificates, CRLs and configuration; whether each names the host or an alias; where each alias points now | normal user |
| Certificates in use | latest expiry of certificates that carry each address (upper bound from CA validity; exact with issued-certificate reading on) | normal user, or CA database rights |
| Web Enrolment, OCSP, CEP, CES | role present, IIS application and pool, binding certificate, revocation configurations (OCSP), which CA each serves, cross-forest use (CEP/CES) | admin (D31 scope) |
| NDES | service account (the one named in its configuration only), its SPN state, RA certificates, the CA it uses | admin, targeted reads only |
| Publishing paths | shares and write rights used to publish CRLs to the web folder | admin |
| Network paths | from the computer the product runs on only (D68); other client networks: checklist (run the product on a client of each network) | normal user |
| Consumers outside the PKI | not discovered: checklist (VPN, Wi-Fi/NPS, Intune connectors, LDAPS, mTLS apps, scripts that name the CA's config string) | n/a |

**Evidence states** (one per fact and per relationship): **Confirmed** (read this run), **Inferred** (derived from confirmed facts by a stated rule), **Unresolved** (expected but not found), **Inaccessible** (needs rights this account lacks; names the right), **Not applicable** (with the reason, e.g. "offline root: no enrolment object").

## 7. The dependency picture

Nodes: server, role, CA identity, key, address, alias, AD object, template, certificate population, consumer (checklist). Edges: hosts, serves, published-in, embedded-in, resolves-to, enrols-through, signs-for. Every edge carries its evidence state.

Shown as a graph in the window and as a table in exports. The cutover sequence is derived from it: nothing moves before what it depends on.

## 8. Analysis rules (prefix MR-)

Each rule has: what it checks, evidence used, result (blocker, prerequisite, risk, info), the runbook steps it adds, and a learning link. Each gets synthetic tests, lab tests, and false-positive tests (offline roots, intentionally separated roles).

| ID | Rule |
|---|---|
| MR-01 | An address that names the host appears in issued certificates: it must keep answering until the latest expiry shown. Prerequisite with a standard remedy and a coexistence item (D71, section 17); an address that is only published to is not MR-01. |
| MR-02 | An address uses an alias that points at this host: move the alias at cutover (prerequisite, low risk). |
| MR-03 | CA key in an HSM: vendor key-migration steps required (prerequisite; the runbook marks them as vendor steps). |
| MR-04 | CA key on a legacy CSP: moves as is; note that this CA can never use CNG-only algorithms (links to Quantum Readiness). Information only (MIG-2, section 19). |
| MR-05 | Key archival on: KRA certificates and archived keys travel with the database; test recovery after the move. |
| MR-06 | Non-default policy or exit module: must be installed and registered on the target first (blocker if the module's source is unknown). |
| MR-07 | CAPolicy.inf present: copy it to the target before role installation. |
| MR-08 | Several roles on one server: plan each role's move; offer the separation option. |
| MR-09 | CEP or CES serves another forest: cross-forest trust, firewall rules and selective authentication must be re-checked for the new host. |
| MR-10 | NDES: service account, its SPN, RA certificates, and any Intune connector pointing at the server. |
| MR-11 | OCSP: revocation configurations that point at this CA's config string or CRL addresses; signing certificates re-enrol on the new host. |
| MR-12 | Enrolment object host name: updates when the CA is installed on the new host; stale object of the old host must be cleaned (reuses stale-object detection). |
| MR-13 | Database and log size: time and disk prerequisites on the target. |
| MR-14 | Offline root: the move must finish inside the current CRL's validity; shows the date. An expired CRL is a prerequisite (publish a new one first; D72). |
| MR-15 | Publishing path to the web folder: shares and rights for the new host's computer account. |
| MR-16 | Target OS supports the CA's algorithms (ML-DSA needs Windows Server 2025 at the KB5087539 level or a 2028 build). Blocker only when the planned target is known not to support it (D72); unknown target: prerequisite. |
| MR-17 | CA certificate near renewal: renew before or after the move, not during. |
| MR-18 | Templates published only on this CA: enrolment for them stops during cutover (risk, with the window length). |
| MR-19 | Client network paths to the new address: an always-shown checklist item; the product tests paths only from the computer it runs on (D68). |
| MR-20 | Consumers outside the PKI: the checklist, always shown, never claimed complete. |
| MR-21 | Services on other servers that work with this CA (CES, NDES, Web Enrolment, Online Responder): each keeps the CA's server name in its own settings (section 21). |

## 9. Verdict and complexity

**Per component:** Ready, Ready with prerequisites, Blocked, or Not enough evidence.

**Overall verdict:** the worst component verdict, with counts ("Blocked: 1 blocker, 6 prerequisites, 3 risks"). Partial evidence is stated, as everywhere in the product.

**Complexity:** Low, Medium, High or Very high, from named drivers, never from component count alone. Drivers: host-name addresses in live certificates, HSM, key archival, custom modules, roles on the host, cross-forest roles, NDES with Intune, OCSP serving several CAs, database size, offline root CRL window. The page lists which drivers applied.

## 10. The runbook

Phases: **Prepare** (inventory, backups planned, prerequisites), **Pre-stage target** (build, join, install prerequisites, aliases planned), **Coexistence** (what runs where during the change), **Cutover** (stop old, move key and database, install role, restore, move aliases), **Validate** (checks, then the before/after comparison), **Rollback** (what to do at each point; the old server is kept intact and off until validation passes), **Decommission** (remove old roles and objects, reuses "Can I retire this CA?").

Every step: number, machine, account and context (elevated or not), what, why, command (documentation only), expected result, how to check, and its rollback point. Values come only from confirmed evidence; anything else stays `<UNRESOLVED: ...>`. Exports: Markdown and HTML for people, JSON for tools. A "Copy step" action like "Copy fix script"; the product never runs it.

## 11. Before and after

The user saves a "before" run, migrates, then runs again. The comparison shows: CA identity unchanged (name, key, serial continuity), every address answering from its new place, CRLs current, roles present on the new host, AD objects updated, stale objects of the old host listed, and anything that disappeared. Machine-readable, so it can also be used for regression over time.

## 12. The window page: "Plan a migration"

Built in a Fable GUI session. Pick a server, pick "Replace this server", optional target details. Then: verdict and complexity at the top; the dependency graph; components with their states; blockers and prerequisites; the runbook as phase tabs; learning cards; exports; and the before/after comparison when a "before" run exists.

## 13. Proof

- **Synthetic fixtures** for every MR rule, including false-positive cases: an offline root (no enrolment object is not a fault), separated roles, alias-only addresses.
- **Lab:** the three hierarchies give real cases: the legacy multi-role root (complex, host-based LDAP addresses), the modern hierarchy (alias-based HTTP, easy), the pilot hierarchy (offline ML-DSA root, preview OS).
- **Real migration:** the pilot sub CA must leave its preview OS before it expires. That move (new OS, new name, new address, same CA) is run in the lab **from the product's own runbook**, then checked with the before/after comparison. It proves the feature on a real job.
- **Untestable paths** are listed by name (HSM, custom modules, Intune connector) with the fixtures used instead.

## 14. Slices

| Slice | Content | Model |
|---|---|---|
| MIG-0 | Evidence audit: what the product already reads for every row of section 6, where in code, which account; gaps. No code. | Sonnet Medium |
| MIG-1 | Engine slice: scenario "Replace a server" for the CA role; addresses and aliases (MR-01, MR-02, MR-14, MR-16, MR-17, MR-18); dependency model; verdict and complexity; runbook for the CA role; JSON and Markdown export; before/after comparison. | Opus High |
| MIG-2 | The other roles on a server: Web Enrolment, OCSP, CEP, CES, NDES, publishing paths (remaining MR rules). | Opus High |
| MIG-GUI | The "Plan a migration" page. | Fable High |
| MIG-LAB | The real pilot sub CA move, from the product's runbook. | Opus High |
| Later | Scenarios: role separation, decommission (merge with "Can I retire this CA?"), parallel hierarchy (links to Quantum Readiness), consolidation, Microsoft Cloud PKI transition (guidance only). |  |

## 15. Sources (verify current wording when building)

- Microsoft Learn: AD CS migration guidance (migrating the certification authority), CA backup and restore, Online Responder, NDES, CEP and CES installation and configuration.
- Microsoft Learn: AD CS ML-DSA requirements (for MR-16).
- The product's own design documents: PQC-DESIGN.md (algorithms), FIX and LAB records (D31 IIS read scope, hard rule 4).

## 16. Owner decisions of NIGHT-2 (2026-12-09; numbered D64 to D68 in CLAUDE.md)

- **Rights principle (D64).** The product never needs Domain Admins or Enterprise Admins. Every read needs at most local Administrators on
  the named PKI host, a CA role (CA Administrator, CA Manager) or the CA's default Read permission, and every "Could not check" names the
  exact right that unlocks it. The check of the product against it is in `docs/MIG-1.md` section 3.
- **Rights per runbook step (D65).** Every step names the minimum right and its least-privilege alternative, checked against Microsoft Learn
  with the source; what no source states is marked "verify". The plan opens with "Before you start, you'll need:" listing every right and
  machine (built from the steps of the plan, so it never lists a right no step needs).
- **D11 widened (D66).** The reads of section 6 marked "admin" are approved within these limits: named PKI hosts the run discovered only;
  administrator-only; never change the exit code; read-only; only through the channels the product already uses for administrator reads
  (remote management with the in-box WMI registry and file classes); never admin$ or C$. A value that cannot be read is a checklist item.
  MIG-1 reads the CA's values (periods, publication addresses with tokens, exit modules, database and log location and size, CAPolicy.inf
  presence, size and date); CAPolicy.inf content is read only when the CA host is the computer the product runs on (WMI gives no file
  content), otherwise it is a checklist item. MIG-2 adds OCSP revocation configurations, IIS on CA hosts, the NDES service account (its SPNs
  and local group membership only) and the shares named in publication addresses (their permissions).
- **Migration view (D67).** Section 7's picture is a view of the Discovery Map, not a second map: same nodes and stable ids (the entity
  graph's ids where the node exists there; `mig:` ids for target, key, database and consumers), states Now, During cutover and After,
  numbered cutover-order badges, blockers marked, coexistence during cutover, the evidence state of every node and edge, the evidence and
  runbook steps of each node, the step sequence beside the map, deterministic 2D layout. MIG-1 builds the data model only
  (`Get-MspkiMigrationView`); the window draws it in MIG-GUI.
- **Network paths (D68, design correction).** The "PKI path check" is a developer-only tool (`tools\dev\`), never part of the product. The
  product tests addresses only from the computer it runs on. Section 6's "Network paths" row and MR-19 change accordingly: MR-19 is an
  always-shown checklist item ("run this health check on a client of each network after the move; the before/after comparison covers it").

## 17. Owner decisions of DAY-3 (2026-12-10; D71 to D73 in CLAUDE.md)

- **Old addresses in issued certificates are a prerequisite (D71, MR-01).** An address that names the source host and appears inside issued
  certificates (the CA prints it in the certificates it issues, or a certificate this run read carries it) is a **prerequisite**, not a
  blocker, because a standard remedy exists. The remedy goes into the runbook with its end date (the latest expiry of the certificates that
  carry the address: Confirmed from the certificates read, or the CA certificate's expiry as an Inferred upper bound) and the address is a
  **coexistence item** in the Migration view (node `Coexistence` with remedy, date and steps; a `coexistence...` edge to the target; the
  view's `Coexistence` list). The three cases:
  - **Directory** (a directory CDP path that names the host's container, `CN=<host>,CN=CDP`): the new CA also publishes its CRLs there,
    publication only, never included in new certificates (`Add-CACrlDistributionPoint -PublishToServer -PublishDeltaToServer`, the old
    container written literally instead of `%2`), and its computer account gets write on those objects; after the date the entry and
    the container are removed (steps X-15, X-11, D-04; D-03 keeps the container until then).
  - **Name** (an address with the host name): the old name keeps resolving to the new server, as an alias (CNAME) once the source's own
    record is removed, and the new server answers the same path; removed after the date (S-09, X-16, R-04, D-05).
  - **Address** (the host's IP address): the new server takes the address over, after the source is off; released after the date
    (X-17, R-05, D-06).
  An address that is only published to and never included in certificates is not MR-01: it is neither in the CA's certificate address
  properties nor in a certificate, so it never enters the address list. An address on an alias is MR-02 (move the alias), never a
  coexistence item. **Lab case checked:** the modern sub CA's directory CDP entry has flags 79 (1 publish + 2 include in the CDP extension
  + 4 freshest CRL + 8 IDP + 64 deltas), so it is included in its certificates: MR-01, Directory case, like the legacy root's.
- **Blocked (D72).** A plan is "Blocked" only when the move cannot start and no known in-place remedy exists. The full list of blocking
  conditions (also `BlockingConditions` in `src/Knowledge/Migration.psd1`; a test keeps the two in step):
  1. **MR-06**: a policy or exit module that is not the Microsoft default and whose installer, version and configuration are not known
     (this tool cannot see where it came from).
  2. **MR-16**: the CA key is post-quantum and the planned target Windows cannot use it (older than Windows Server 2025 at build
     26100.32860 / KB5087539, and not a Windows Server 2028 build). No planned target, or a Windows Server 2025 without its update level:
     a prerequisite.
  Nothing else blocks. An expired offline-root CRL (MR-14) is a prerequisite with its remedy (publish a new CRL on the root first);
  addresses in issued certificates (MR-01) are prerequisites; an HSM key (MR-03, MIG-2) is a prerequisite with the vendor's key-migration
  steps. Evidence that was not read is "Not enough evidence", never "Blocked".
- **Runbook knowledge is documentation data (D73, N2-3).** `src/Knowledge/MigrationRunbook.psd1` is treated like the fix catalog: never
  executed, never assembled into a script file by the product (a step is copied one at a time), and it passes the catalog's content-safety
  scans. Its commands never contain a password: they prompt (`Read-Host -AsSecureString`, `certutil -p *`). CLAUDE.md rule 6 has the
  clarification; the release builder has an exception for that one path, and a test proves the exception covers nothing else.

## 18. Rights checked against Microsoft Learn (DAY-3)

NIGHT-2 marked some rights and one order "verify". Checked on 2026-12-10 (pages paraphrased, never copied):

- **X-05, the order of removal.** Microsoft's guide removes the CA role service from the source before installing it on the target
  (removing it also deletes the CA's directory configuration). Keeping the role is not recommended, but documented: disable Certificate
  Services and shut the source down first, and then never remove the role from the source, because that would delete what the new CA needs.
  The plan keeps it, because the untouched source is the fastest rollback; X-05 says that this is the exception, how to take the
  recommended way instead, and D-02 retires the source without starting it or removing the role (corrected in FIX-4 of 2026-12-14, C4-05,
  D105: until then D-02 removed the role after validation, against the guide). The guide also publishes a CRL with an extended validity first: X-01 now does (period set back
  before the registry export in X-03). `-OverwriteExistingCAinDS` is for a reused computer name only (cmdlet reference), so X-06 does not
  use it. Sources: https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority ;
  https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority
- **Backup Operators: not offered.** No Learn page says the group can run the CA backup; the migration guide and the
  `Backup-CARoleService` reference need a CA administrator, and the group would only copy files. No step used it; it is removed from the
  rights data. Sources: https://learn.microsoft.com/en-us/powershell/module/adcsadministration/backup-caroleservice ;
  https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups
- **Cert Publishers membership: verified.** The least-privilege form is the Delegation of Control Wizard's common task "Modify the
  membership of a group", given on the Cert Publishers group of each domain. Source:
  https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegation-control-wizard
- **CDP change on the new CA (MR-01 directory remedy, X-11, D-04): CA Administrator**, verified
  (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/operate-certificate-revocation-crl-cdp); the restart of Certificate
  Services needs local Administrators of the target.
- **Closed in NIGHT-3 (checked on 2026-12-10):** a single DNS record: the record pages name the Administrators group or equivalent and
  describe delegation per zone only, so the plan says "Microsoft documents no delegated alternative" for one record
  (https://learn.microsoft.com/en-us/windows-server/networking/dns/manage-resource-records). The write on the old AIA and CDP objects for
  the target's computer account (X-15): the migration guide gives that computer account Full Control on those objects, set by a member of
  Enterprise Admins (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority).
## 19. Slice MIG-2: the other roles on a server (DAY-3)

Built in DAY-3 item 9 (record: `docs/MIG-2.md`). Pure model `src/Model/MigrationRoles.ps1`; reads `src/Discovery/MigrationRoleReads.ps1`.

**Roles found** (by the server that runs them; an alias leads to its canonical server):

| Role | Evidence |
|---|---|
| CA | AD Enrollment Services (Confirmed). |
| Web Enrolment, OCSP, CEP, CES, NDES | The run's own service entities (directory, CA properties, probes), and IIS applications read on the server (`/certsrv`, `/ocsp`, `/ADPolicyProvider_CEP_*`, `*_CES_*`, `/certsrv/mscep`). |
| Web publishing | A server behind an HTTP CDP or AIA address that a CA prints or a certificate carries (Inferred: a server that answers those addresses publishes those files). |

A name with exactly the same addresses but its own A record (not an alias) is listed as `AlsoKnownAs` and can be used to pick the server;
it is never merged silently. A server that runs no CA is a candidate of its own and gets a **role-only plan**: the address rules and the
role rules, no CA rule and no CA step.

**Reads (D66; administrator-only; only with `-MigrationPlan`; never `-SkipNetwork`; never admin$ or C$; read-only):**
the Online Responder's revocation configurations (registry, read methods of StdRegProv: CA, signing template, flags), the members of
IIS_IUSRS (`Win32_GroupUser` references filtered on that group: following them to the accounts needs delegation a remote session does
not have), the permissions of the shares named in UNC publication addresses (`Win32_LogicalShareSecuritySetting.GetSecurityDescriptor`),
and IIS through the existing reader. The server is read by the one of its names that holds a computer account (a service name with its own
A record has none, so Kerberos to it would fail). Each part that is not read becomes a checklist item naming the exact right and host (D69).

**Rules:**

| Rule | Result |
|---|---|
| MR-03 | Provider not a Microsoft software provider = Prerequisite (vendor key migration); Microsoft = Info; not read = Not known. |
| MR-04 | Always Info: a legacy CryptoAPI provider moves as it is (note on CNG-only algorithms); CNG = Info. Never a prerequisite. |
| MR-05 | Key recovery agent certificates > 0 = Prerequisite with a recovery test (V-21); none = Info. |
| MR-08 | Two or more roles = Prerequisite (separation decision P-20). On a CA server, publishing the CA's own files is part of the CA move (MR-01, MR-02) and is not counted. |
| MR-09 | CEP or CES = Risk, evidence Unresolved: another forest's use cannot be seen from here (checklist P-21). |
| MR-10 | NDES = Prerequisite: account and SPNs (directory), RA certificates, IIS_IUSRS (read), group managed service account note, Intune checklist. |
| MR-11 | OCSP = Prerequisite: configurations listed when read, otherwise a checklist naming the right. |
| MR-12 | Enterprise CA = Info (the object takes the new host name; leftovers in D-03); offline root = Not applicable. |
| MR-15 | Shares named = Prerequisite (share permissions when read; folder permissions always a checklist); a web-publishing-only server = Prerequisite (checklist); none = Info. |

The verdict counts MR-03, MR-05, MR-08, MR-09, MR-10, MR-11 and MR-15 once each (the NIGHT-2 drivers on key archival and the key
provider were replaced by MR-05 and MR-03, so nothing is counted twice). None of them is a blocker (D72).

**Runbook:** each step has a `Scope` (CA, Role, Any); a role step's `When` is `Role:<role>` or `Role:Any`. New steps: P-20 to
P-23, X-20 to X-28, V-20, V-21, R-20, D-20, D-21. Passwords are always prompted (`Read-Host -AsSecureString`; D73).

**Migration view:** one node per role (`role:<role>:<host>`, kind Role, column with the CA), with its evidence, the steps that touch it
and its Now / During / After states.

**Rights of the role steps** (checked on Microsoft Learn on 2026-12-10). DAY-3 marked four of them `verify`. NIGHT-3 replaced each with
the requirement Microsoft documents, with its source. Where Microsoft documents no delegated alternative, the text says exactly that
("Microsoft documents no delegated alternative") instead of proposing one. No right is marked `verify` any more.

| Key | Right | Least privilege | Source | Verified |
|---|---|---|---|---|
| `TemplateAcl` | Change the permissions of a certificate template (Domain Admins, or equivalent delegated permissions) | Microsoft documents "equivalent delegated permissions" as the alternative to Domain Admins for administering templates: Write on the one template object (its Security tab in the Certificate Templates console). | https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates<br>https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts | yes |
| `EnrollServicesInstall` | Enterprise Admins, and Request Certificates on the CA (CES installation) | Request Certificates on the CA is needed in any case. Microsoft documents no delegated alternative to Enterprise Admins (the Install-AdcsEnrollmentWebService reference names Domain Admins for an enterprise CA). | https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-enrollment-web-service<br>https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsenrollmentwebservice | yes |
| `NdesInstall` | Domain Admins for the NDES configuration with an enterprise CA (local Administrators on the CA with a standalone CA) | Microsoft documents no delegated alternative. The NDES service account itself needs only Request on the CA, Read and Enroll on the NDES template and membership of IIS_IUSRS on the NDES server. | https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsnetworkdeviceenrollmentservice<br>https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/create-domain-user-account-ndes-service-account | yes |
| `SpnWrite` | Write the servicePrincipalName of the NDES service account (Domain Admins or Enterprise Admins, or delegated read and write of that attribute) | Read and write of servicePrincipalName on that one account ("Validated write to service principal name"), delegated instead of Domain Admins or Enterprise Admins. | https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/how-to-configure-spn<br>https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/setspn | yes |
| `LocalAdminShareHost` | Local Administrators | None: share and folder permissions are changed by that server's administrators. | https://learn.microsoft.com/en-us/powershell/module/smbshare/grant-smbshareaccess | yes |

## 20. Corrections of FIX-4 (2026-12-14; CHECK-4 C4-05 to C4-13, D105)

- **The role stays on the retired source (C4-05).** See section 18, X-05. D-02 retires the source without starting it on the network and without
  removing the role; D-20 (remove the other roles) is only in the plan of a server without a CA. Every step that installs, removes or retires a role
  cites its Microsoft Learn page.
- **Template list (C4-06).** P-11 writes it down before the stop, X-18 sets it on the target. Enterprise CAs only.
- **Rollback and the directory (C4-07).** R-06 points `dNSHostName` of the CA's Enrollment Services object back at the source. From Microsoft's text;
  not tried live.
- **Steps of the own plan only (C4-12).** A text may hold `{if:X-06|text|other text}`: the first when the plan has that step, else the other. A server
  without a CA has its own way back, R-21.
- **Files (C4-08 to C4-11).** `docs/MIG-3.md`. The "before" file: `Compare-MspkiMigrationBeforeFile` never throws; the plan is always written and says in
  one line whether the comparison was made.

## 21. Services on other servers, and plans that fit a server without a CA (LAB-7, second half, 2026-12-23)

The planner was run on every PKI server of the lab (ten plans) and each plan was compared with the servers themselves.

- **MR-21.** A CES application keeps the CA's server name in its `web.config` (`CAConfig`), NDES in its registry (`MSCEP\CAInfo`), a revocation
  configuration of the Online Responder in `CAConfig` (all three read on the lab servers). When the CA moves to a server with another name, these
  services stop, at once (CES, NDES) or when the signing certificate runs out (OCSP). They are found from the graph's `enrollsVia` relations and
  from the OCSP addresses the CA prints. Prerequisite when there are any, Info when the run found none, Not applicable for an offline root. Never a
  blocker. Evidence is Inferred when only an OCSP address points there: the configurations of another server are not read.
- **Steps.** P-24 (write the settings down), X-29 (CES, once per address), X-34 and D-07 (delegation of the CES account), X-30 (NDES), X-31 (Online
  Responder), X-35 (Web Enrolment), R-07 (back to the old server). `Rule:MR-21/<Case>`; the machine is the service's own server.
- **A server without a CA.** The plan names the CA its services work with and the authentication type of each address; X-32 and R-08 move the name in
  the CEP and CES addresses; P-25 and X-33 carry the three NDES template names over; D-20 names only the roles that are there. Texts about a CA key,
  a CA name or CA settings are left out.
- **An older target (MR-16).** A planned target that is older than the CA's own Windows is a prerequisite: choose the same version or a newer one.
- **NDES with a group managed service account (X-25).** Such an account has no password, and the cmdlet asks for one: the step then uses the
  application pool identity and sets the account on the pool afterwards.
- **Not tried live:** the steps X-29 to X-35 themselves. No CA was moved in the lab.

## 22. Corrections of LAB-9 (2026-12-25): the runbook followed in a real move

A throw-away CA was moved, rolled back and moved again by this runbook (`docs/LAB-9.md`). What changed in the data:

- **Order.** X-04 (stop) comes before X-03 (export), because a running CA publishes a short CRL as soon as its period is set back. X-15 (rights on the old directory
  place) comes before X-11 (publish there). X-27 (web folder, site and files on the target) comes before the alias moves in X-10.
- **New steps.** X-19 sets the Windows audit policy as it was; X-27 when an alias of the server serves CRL or certificate files (MR-02, Files case).
- **X-01** publishes a longer base CRL without a delta CRL, because Windows needs both and the delta CRL would run out first.
- **X-06, `-OverwriteExistingCAinDS`:** proven not needed; the installation takes over the entry and its host name. The old server's account loses its rights on it.
- **R-06 is always needed on the way back:** without it the old CA cannot publish its templates. R-02 brings back what the new CA issued in between.
- **D-02 is proven right:** removing the role on the retired source deletes the entry of the living CA.
- **Commands.** No prose in a command. Every step that starts the CA waits until it answers. Longer command texts live in the data (`Snippets`), and directory
  changes use `Set-ADObject` and `dsacls`.

## 23. Corrections of FIX-5 (2027-01-01): a CA whose name holds the name of its server

The second real move (`docs/FIX-5.md` section 5). In the data: X-09 changes only the three values Microsoft's guide names, and stops when a name of the CA would change; X-36 saves the target's settings first; X-05 and D-02 say
that the key stays on the old server when only the role is removed; X-12 uses `net localgroup`; X-27 says what the first share brings; every step is a command that runs as copied or a step done by hand. In the engine: a short
name of the target gets the domain of the old server, and the comparison takes the names of the CAs out of a finding before it looks for the old server's name.
