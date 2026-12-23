# Data model: entity graph (results.json format 2)

The findings say *what is wrong*. The entity graph says *what exists, where each object was seen (or should have been and was not),
and how objects relate*. It is the base for drill-down (G1), the "where this exists" panel (G2) and for hierarchy analysis that can
explain **why** something fails. Code: `src/Model/EntityGraph.ps1` (store, ids, export, results adapter) and
`src/Model/EntityGraphBuilder.ps1` (built from the inventory, the probes and the findings). Tests: `tests/EntityGraph.Tests.ps1`.

## Ids
Every entity has a deterministic id `<prefix>:<normalised natural key>`. The same object gets the same id in every run on every
computer, so two runs can be compared by id. Keys are trimmed and lower-cased.

| Type | Prefix | Natural key | Notes |
|---|---|---|---|
| Forest | `forest` | forest DNS name | |
| Domain | `domain` | domain DNS name | `InForest`, `Trusted` properties |
| CA | `ca` | CA config string `host\name` (else the CA name) | Enterprise CAs from Enrollment Services |
| CACertificate | `cacert` | SHA-1 thumbprint (no spaces) | one entity per **generation** |
| CRL | `crl` | `<AKI hex>:base` or `<AKI hex>:delta` | one per CA **key** and kind; AKI = SKI of the signing CA certificate. Without an AKI: `name=<issuer>;v=<CA version>` |
| Endpoint | `endpoint` | the lead registry's normalised URL key | http and https of one path, case, default ports and `%20` give one endpoint |
| Host | `host` | DNS name without trailing dot | `Roles`, `Addresses`; D2 identity (stage Analysis:Identity): `A`, `AAAA`, `Ptr` (`{Address, Names, Lookup}`), `AliasChain` + `CanonicalName` (CNAME chain), `QueryName`, `DnsMethod` (DnsClient = DNS only, DotNet = Inferred), `DnsLookup`, `TlsCertificates` (`{Port, Subject, Issuer, DnsNames, Thumbprint, NotAfter, Result}` or `{Port, Result, Detail}`), `HttpServer` |
| Service | `service` | `<kind>:<endpoint id or host>` | kinds: WebEnrollment, CES, CEP, NDES, OCSP, IntuneConnector |
| Template | `template` | template `cn` | |
| LocalCertificate | `localcert` | thumbprint | a certificate in `CurrentUser\My` or `LocalMachine\My` (public part only). With AD read: one issued by a discovered CA or from a template that exists in AD. Away from the office (`Inventory.AdRead` false, DS8): one that carries a certificate template extension, with `Template`, `Stores` and its local chain; the CA certificates of that chain, read from `LocalMachine\Root` and `LocalMachine\CA`, become CACertificate entities |
| ADObject | `adobject` | distinguished name | PKI containers and objects |
| Account | `account` | SID | an account named in the Enroll permissions of an NDES RA template (WP3), or a member of such a group / a computer allowed to use such a gMSA (audit 2 M12; keyed by SID, or by DN when AD returned none): `SamAccountName`, `AccountClass` (user / computer / group / gmsa / msa), `Spns`, `DnsHostName`, `Lookup` (Found / NotFound / Error) |
| RACertificate | `racert` | SHA-1 thumbprint | an NDES RA certificate returned by GetCACert: `Subject`, `Issuer`, `Eku`, `KeyUsage`, `Template`, validity |

## Observations: where an entity exists
`{ EntityId, Kind, Source, Location, Confidence, Detail, Timestamp }`

- **Kind**: `Seen` (the object itself was read there), `Referenced` (something names it there, e.g. a URL inside a certificate or a
  CA property), `ExpectedMissing` (it should be there and was looked for, but is not).
- **Source**: `AD`, `CA` (GetCAProperty), `HTTP`, `LDAP`, `File`, `Certificate`, `CRL`, `DNS`, `LocalStore`, `LocalPolicy`, `EventLog`,
  `Constructed` (a standard path tried on a proven PKI host).
- **Location**: the exact place: a DN, a URI, a CA config string, a store path, a thumbprint, an event log name.
- **Confidence**: same scale as findings. A constructed candidate is `Inferred` until it answers; never `Confirmed`.
- Duplicates (same entity, kind, source, location) are merged.

ExpectedMissing is recorded only when the place was really checked:
- an Enterprise CA certificate generation that is not expired and not in AIA (detail says when it *is* in NTAuth), or not in NTAuth;
  an Enterprise root not in Certification Authorities;
- a standard PKI container that was looked for and not found;
- a template published on a CA with no template object;
- an AIA URL that returned no proven issuer certificate: on every CA certificate whose SKI is the AKI of the referencing certificate;
- a CDP / Freshest CRL URL that returned no CRL: on the CRL entity of the key that should sign it (for a URL from the CA's own
  `CertCdpUrls`, the CA's current key);
- nothing is recorded as missing when a URL was not tested (for example with `-SkipNetwork`).

## Relations
`{ From, Type, To, Sources[], Confidence }`, directed:

| Type | From → To | Meaning |
|---|---|---|
| `issuedBy` | CACertificate → CACertificate; LocalCertificate → CACertificate | chain, by AKI = SKI (Confirmed); by issuer name only when there is no AKI (Inferred). Away from the office the local chain: Source `LocalStore:SignatureVerified` (Confirmed, the signature verified with the issuer's key) or `LocalStore:SignatureUnchecked` (Inferred, an algorithm this computer cannot check); never from a signature that failed (audit 4 H-1) |
| `signedBy` | CRL → CACertificate | the CA key that signs the CRL (CRL AKI) |
| `publishedAt` | CACertificate/CRL → Endpoint or ADObject | the object was read at that place |
| `references` | CACertificate/CA → Endpoint | a URL in the certificate's AIA/CDP, or in the CA's URL properties |
| `hostedOn` | CA/Endpoint/Service → Host | |
| `servedBy` | Endpoint → Service | e.g. an OCSP URL and its responder |
| `resolvesTo` | Host → Host | DNS alias (CNAME) chain to the real host, one step per CNAME (Source `DNS:CNAME`); a single-label name that the DNS suffix completes to a host already in the graph (Source `DNS:SuffixSearch`) |
| `aliasOf` | Host → Host | a name in the SAN of a certificate served by (or installed on) that host; ExpectedMissing DNS when it does not resolve |
| `enrollsVia` | Template/Service → CA | the template is published on the CA (Source `AD:EnrollmentServices:certificateTemplates` for the AD list; NIGHT-1 C1 adds `CA:GetCAProperty` when the CA's own list names it, also for a name AD does not list); CES enrolls through the CA; NDES enrolls through the CA that issued its RA certificates (GetCACert, Confirmed) |
| `supersedes` | CACertificate → CACertificate | the newer generation of the same CA (by NotBefore; Inferred) |
| `certificateOf` | CACertificate → CA; RACertificate → Service | the generation belongs to that CA; the RA certificate belongs to that NDES service |
| `partOf` | Domain/CA/ADObject → Forest | (added) |
| `mayEnroll` | Account → Template | the account holds Enroll on the template (ACL read from AD; Confirmed) |
| `identifies` | Account → Host | the host named by the account itself (dNSHostName or an HTTP/ SPN; Inferred). A host named only by a member account is linked from that member, never from the group or gMSA |
| `memberOf` | Account → Account | the member is in the group's `member` attribute (one level, up to 25 members; Confirmed) |
| `mayUse` | Account → Account | the computer is allowed to use the group managed service account (msDS-GroupMSAMembership; Confirmed) |

## Findings
A finding may have `Rule` (string, FIX-6, AUDIT-6B ruling G1-3): the name of the rule that made it. The diagnosis picks the topic from
`RuleTopics` in `src/Knowledge/Diagnosis.psd1` first and from the text rules only when there is no name (findings of earlier builds have none).

A finding may have `FollowsFrom` (string, LAB-7): the `Id` of the finding of the same run that explains it (a CRL that ran out because its
CA is down, a CA that stopped because its issuer's CRL ran out, an address on a server that answers on no port). Written only by
`Add-MspkiFindingCorrelation`, only when the run's own evidence shows the link, and absent otherwise. The finding keeps its status, score and
exit code; the Overview uses the link to put the one thing to repair first and to mark what follows from it.

Every finding has `EntityIds` (string[]): the entities it is about. Ids set when the finding is created are kept; the linker adds ids
from RelatedCA, Endpoint (URL → endpoint and host; config string → CA), thumbprints in Target/Message, the template, container, host
or domain named in Target, and for CRL findings the CRL served at that URL. A finding about the run itself links to the forest (or to
this computer when there is no forest), so the list is never empty.

`ConfirmedCauses` (FINISH-1; optional, `[object[]]` of `{ Cause; Evidence }`): the causes this run confirmed for the finding. `Cause`
is an id of `src/Knowledge/FixCauses.psd1`; `Evidence` is the sentence that says what the run observed. Written only by
`Add-MspkiConfirmedCause`, at the analyzer that reads the fact, and only on a finding whose Confidence is "Confirmed"; a cause of
class Retirement also needs the proof of `Get-MspkiCaRetirementProof`. Read only through `Get-MspkiFindingConfirmedCause`. A fix
script is offered only when a catalog entry in state `Offerable` names one of these causes in `Repairs` (docs/FIX-MODE.md section 12).
`FixScripts` (the ids of the offered entries) is written for information; readers never trust it and match again against the catalog
they ship. A results file without `ConfirmedCauses` (written before FINISH-1) offers no script.
The cause registry itself is not part of results.json. Per cause it holds `Statement`, `Evidence`, `Class`, for a cause the engine
cannot confirm yet `Confirmable = $false` and `Needs`, and for a Retirement cause `Retired` (what the user confirms as retired; `{0}`
is the CA's name) and `RemovalRisk` (FINISH-1 Part D). The proof token of `Get-MspkiCaRetirementProof` stays in memory and is never
written to a finding.

## results.json
- `RunInfo.ToolVersion` (NIGHT-5, D96): the full version of the build that made the run, read from the release stamp `src/BuildInfo.psd1` by
  `Get-MspkiBuildInfo` (`src/Model/BuildInfo.ps1`), the same reader the window's title bar uses; the module version in a working copy. Every
  CSV file names it in a last column, `ToolVersion`; `QuantumInventory.json` has the field `ToolVersion`.
- `Inventory.AdRead`: whether a domain controller answered the read of Public Key Services (found or missing); `Inventory.AdReadIssue`:
  why not (`Unreachable` or `Refused`, audit 4 L-7; empty once read). The window and the local-evidence stage word their advice from them.
- `Schema` = `mspki-healthcheck/2`, `SchemaVersion` = 2, new `Graph` = `{ SchemaVersion; Counts { Entities, Observations, Relations,
  ExpectedMissing, ByType }; Entities[]; Observations[]; Relations[] }`, sorted by id. Entity = `{ Id; Type; Name; Properties }`.
- `Coverage` (batch 2): what the run checked, per score area, built by `Get-MspkiRunCoverage` (`src/Model/Coverage.ps1`, pure) from the
  findings, `RunInfo.Methods` and the inventory. `{ SchemaVersion; State (Full | Partial | NotChecked); Completed; AdRead; ChecksRan;
  ChecksTotal; Text; Reasons[]; Cas[] { Name; Read; Why; WhyText; CrlChecked; CrlCount; CertChecked }; Areas[] { Key; Name; State (Full |
  Partial | NotChecked | NotApplicable); Ran; Total; Short; Text; Checks[] { Id; What; State; Detail; Done; Gap; Counted }; Beyond[] { Short;
  Text } } }`. `Cas[].Why` (FIX-1) is by the status code of the CA's read finding: `Refused` (`PERMISSION_DENIED`), `ServiceStopped`
  (`SERVICE_STOPPED`: the service state was read on the CA host), `Unknown` (`CA_NO_ANSWER`: the cause could not be told), `NotTried`
  (network checks off) or `Unreachable`. Check states: `Ran`, `Partial`, `Refused` (the account was turned down), `Failed` (tried and did
  not work), `NotAttempted` (never tried) (these count), `NotApplicable` (nothing to check) and `Beyond` (this
  tool never checks it from here, for example the CA's registry flags: listed, never counted). The adapter rebuilds it for a file written
  before the field existed, so every reader (score, area bars, headline, Timeline, executive summary) uses one set of coverage facts.
  `Coverage.AdminOnly` (FINISH-1 B1, owner decision D27; `Get-MspkiAdminOnlyGap`, pure, from the findings): the administrator-only
  checks that were not read. `{ NotRead (checks, 0 to 2); NeedsRights; Items[] { Key (caside | cadb); Name; Cas[]; NeedsRights; Why;
  Text }; Text; Short; HeadlineTail }`. A score computed without them reads "N or lower" (GUI-EXPERIENCE section 6). A file written
  before the field existed gets the same facts from its findings.
- `Inventory.TemplateMatrix` (NIGHT-1 C1, REQUIREMENTS CT-01 to CT-04; built by `Get-MspkiTemplateMatrix`, `src/Model/TemplateMatrix.ps1`,
  pure, after the finding keys are set): `{ TemplatesRead; CAs[] { Name; Config; ListSource; AdCount; CaCount (null when the CA was not
  read); Disagreements; PublishesNothing }; Templates[] { Name; ObjectFound (null when the templates were not read); DisplayName;
  SchemaVersion; Oid; Purposes; Validity; Renewal; SubjectFrom; ManagerApproval; RaSignatures; MinimalKeySize; Enroll; AutoEnroll;
  AclRead; PublishedOn; Cells[] { CA; State (Confirmed | Referenced | AdOnly | CaOnly | None); Text }; Risks[] { Id; Key; Status;
  StatusCode; Message } }; Counts { Templates; CAs; PublishedNowhere; CAsPublishingNothing; Disagreements; MissingObjects } }`.
  `Enroll`/`AutoEnroll` name broad groups only and count every other principal (no account names, no SIDs: audit 2 L3). The same rows
  are written to `template-matrix.csv`; report.html has the section `#template-matrix`. Template objects gain `ValidityText`,
  `ValidityDays`, `RenewalText` (from `pKIExpirationPeriod` / `pKIOverlapPeriod`) and `MinimalKeySize`.
- `Inventory.IssuedCertificates` (NIGHT-1 C2, only with `-IncludeIssuedCertificates`): `{ Requested; MaxRows; CAs[] { CA; Config;
  Status (Read | Truncated | Cancelled | Unsupported | PermissionDenied | NotRead | Timeout | Error); Reason (FINISH-1 B2, A6A-06: why
  the status is NotRead: NetworkOff | CaNotRead; empty otherwise and in older files); Rows; Truncated; Pages; ElapsedMs;
  Summary { Total; Issued; Revoked; Expired; Expiring30; Expiring60; Expiring90 (cumulative, issued and not expired); ByTemplate[]
  { Template; Count }; TopRequesters[] (10) { Requester; Count }; FromUnpublishedTemplates { Count; Templates[] } } } }`. No row is in
  results.json: the rows (CA, request id, template, requester, common name, valid from, valid to, serial number, status; never a blob) go
  to `issued-certificates.csv` in the run folder. Method outcome `CA:CertificateAuthority.View:Issued`.
- Readers go through `ConvertFrom-MspkiResultsDocument` (exported): format 1 is accepted (no graph, empty `EntityIds`, a `Notice` the
  GUI shows in its banner); a newer format throws a plain-language message. The report re-export uses the same adapter.
- Size: every reader (GUI, report re-export, tests) goes through `ConvertFrom-MspkiJson` (`src/Model/JsonReader.ps1`: in-box JavaScriptSerializer,
  `MaxJsonLength = [int]::MaxValue`), so there is no ~2 MB limit; a 10 MB file is tested. Still keep entity
  properties short (no certificate bytes, no ACLs in the graph).

## How it is built during a run
1. After discovery: `Add-MspkiInventoryToEntityGraph` (forest, domains, containers, CAs, CA certificate generations, templates).
2. During the endpoint checks: `Register-MspkiProbeResult` per URL variant (CRL or certificate seen, or expected and missing) and
   `Register-MspkiCaOwnCrl` (the CA's own CRLs).
3. At the end (also for a cancelled run): the inventory pass again (leads, NDES hosts, CEP, connector are known by then), then
   `Add-MspkiFindingEntityLink`, then `Get-MspkiEntityGraphExport` into results.json.

## Endpoint identity (D2)
- Every Host entity in the graph is looked up once per run (`Resolve-MspkiDnsIdentity`, cached as `dnsid|<name>`, one time-limited runspace
  for all names): A/AAAA with the CNAME chain, then PTR for every address. `Resolve-DnsName -DnsOnly` when the in-box DnsClient module exists
  (Confirmed), else .NET `Dns` (Inferred: Windows may answer from NetBIOS/LLMNR). Nothing is looked up with `-SkipNetwork`.
- Observations on the host: `Seen DNS` (query name, A/AAAA), `Seen DNS <reverse name>` (PTR), `ExpectedMissing DNS` for a name or PTR with no
  record (location = the name or its `in-addr.arpa` / `ip6.arpa` name), `Seen Certificate tls://host:port` for a served certificate,
  `Seen HTTP <url>` with the Server header.
- Web Enrollment: `GET http(s)://<Enterprise CA host>/certsrv/` (anonymous, no redirects, body not read). Any answer other than 404 gives a
  Service entity `service:webenrollment:<endpoint id>` (Seen HTTP, Inferred), `servedBy`, `hostedOn` and `enrollsVia` the CA (Inferred).

## NDES without the CA database view (D4, WP3)
- Templates with the NDES RA purpose (CEPEncryption, EnrollmentAgentOffline, or Certificate Request Agent EKU + subject supplied in the
  request) that a CA publishes; their Enroll ACEs minus the default admin groups (and broad groups, which name no host) give Account entities.
- Each account is read once by `<SID=...>` (base scope, selected DC); groups one level, a gMSA's allowed computers from `msDS-GroupMSAMembership`.
  An account that cannot be read gets `ExpectedMissing AD <SID=...>` (Unknown: deleted, or hidden from this account).
- The NDES Service is `Seen` only when it answered GetCACaps/GetCACert (ConfirmedEndpoint); candidates are `Referenced` (Inferred) and their
  host has the role `NDESCandidate`. The CA certificates in GetCACert get a `Seen HTTP` observation (issuing CA or "chain").

## Live events for the window (GX1)
With `-Control` (the window's run control, `src/Model/RunControl.ps1`) the engine also queues graph and probe items next to the stage and log items. Without a
control nothing is queued and nothing else changes (the command line writes the same results.json). Items are plain data with `Kind` and `Time`:
- `Entity`: `Id`, `Type`, `Name`, `Parents` (ids the entity sits under, when known at creation: a domain, container or CA under its forest, a CA certificate under
  its CA, a CRL under its signing certificate, an endpoint under its host). One item per new entity; a merge into an existing entity sends nothing.
  The endpoints of the lead registry and their hosts are announced as soon as the endpoint and enrollment-service stages have run (`Send-MspkiLeadEntityEvent`,
  announce-only: the graph is not touched and the final pass does not announce them twice), so the map does not wait for the end of the run.
- `Relation`: `From`, `Type`, `To`, one item per new relation (an entity is always announced before a relation that names it).
- `Probe`: `Phase` (`Start` or `End`), `Probe` (`DNS`, `TCP`, `TLS`, `HTTP`, `LDAP`), `Id` (the endpoint id for a URL, the host id for DNS, TCP and TLS) and, on `End`,
  `Outcome` (the probe's status code). A cached answer sends nothing. A TLS probe contains a nested TCP pair.
Measured on the lab (2026-11-23): all 100 entities and 122 relations announced, 100 % before the last stage ended; run time with and without a control 19.5 s and 19.4 s.

## Finding identity changes of FIX-5 B4 (key rules version 2; compatibility with earlier results)
Before the release, three findings changed what they say about themselves (B2-04, B2-05, B2-07 in `docs/SCENARIOS.md` §2.3). Results
written by earlier builds still open, and History and compare still pair their findings with the new ones
(`tests/Fix5.Identity.Tests.ps1`, with `tests/fixtures/results-before-fix5.json` written by the build before the change).
- `FindingKeyVersion` (new, top level of results.json): `2` for this build. Absent or `1`: written before FIX-5.
- **B2-05, one CA, one name.** CRL findings (category `CRL`) now name their CA by its name (`Example-Sub-CA2`) in `Target` and in the
  message, as every other finding does; the full subject stays in the evidence (`Issuer: CN=...`). The key identity of a CRL finding uses
  the CA name in both cases (a target that starts with `CN=` is reduced to that name), so the same CRL check keeps one identity. When a
  file with key rules 1 is read (`ConvertFrom-MspkiResultsDocument`), its CRL findings with a full-subject target get the key this build
  gives the same finding (`Update-MspkiLegacyFindingKey`); the target is shown as written and the old key is kept as `LegacyKey`. Every
  other key of an older file is unchanged. The window and the coverage model match a CA's CRL findings by either form.
- **B2-07, one unresolvable host is one failure.** Identical probe-stage Fails `DNS_FAIL` for AIA, CDP and Freshest CRL addresses on one
  host become one Fail on the first address (`Merge-MspkiSameHostFailure`): its message says how many addresses fail the same way, its
  evidence lists them, `EntityIds` keeps every address, and `MergedFrom[] { Category; Endpoint }` names the others. `Set-MspkiFindingKey`
  gives it `MergedKeys[]`: the keys those separate findings had. Compare pairs an older run's separate finding with the merged one by
  these keys (counted as still open, never as resolved). The reference review's line for a current address that does not answer is now
  Information (the address's own finding reports it), and no message names an internal class (`UnreachableReference`).
- **B2-04, the template matrix.** `Enroll` and `AutoEnroll` (results.json, `template-matrix.csv`, report.html) now also name the built-in
  administrator groups by their well-known names (Domain Admins, Enterprise Admins, Schema Admins, BUILTIN\Administrators, SYSTEM,
  Domain Controllers, Enterprise Domain Controllers; decided by SID): "Domain Admins and Enterprise Admins (administrator groups)" instead
  of "2 other account(s) or group(s)". Every other principal is still only counted; no account name and no SID is written.

## Parity data of FIX-5 C1 (docs/PARITY.md, GUI-DESIGN section 14)
- `Inventory.EndpointTable` (`Get-MspkiEndpointTable`, `src/Model/EndpointTable.ps1`, pure; rebuilt from `Inventory.Leads` for an older
  result): `{ Rows[] { Kind; KindText; Url; Host; Scope; FoundIn; RelatedCAs; Contacted; Dns; Tcp; Tls; Http; Content; Result; StatusCode;
  FindingIds[] }; Counts { Addresses; Contacted; NotContacted; Failing; ByKind } }`. One row per URL variant of every lead; a layer value is
  the worst of the findings on that address (Fail, Refused, Warning, Pass, or empty when not tested). Also `endpoints.csv` and report.html
  "Addresses the run found".
- `Inventory.LocalCertificates` (`Get-MspkiLocalCertificateList`, `src/Model/LocalCertificateList.ps1`, pure, from the graph export):
  `{ Rows[] { Subject; IssuedBy (the CA by name through issuedBy and certificateOf); Issuer; Template; NotBefore; NotAfter; DaysLeft; Expired;
  Stores; Origin; DnsNames; Thumbprint }; Counts { Certificates; Expired; Expiring30; FromDiscoveredCa } }`; public facts only. Also
  `local-certificates.csv` and report.html "This computer's certificates".
- `Inventory.CaCertificateFiles[] { Thumbprint; CAName; File }`: the CA certificates the run read, written as public DER `.cer` files beside
  results.json (`Write-MspkiOutputCertificate`: only `.cer`, only inside the output folder, only certificate-shaped bytes).
- `Inventory.WatchList { Rows[]; Counts }` (LAB-5, only when `-WatchAddress` is given; `src/Analyzers/WatchList.ps1`). Row: `{ Address; Host; Port; Url;
  Valid; Reason; Contacted; Status; Code; Protocol; Subject; Issuer; Thumbprint; SerialNumber; NotBefore; NotAfter; DaysLeft; DnsNames[]; IpAddresses[];
  Chain[] { Name; Subject; Role (Server / CA / Root); Thumbprint; NotAfter; DaysLeft }; ChainTrusted; ChainErrors[]; NameUsed; NameMatch; MatchedBy;
  Problems[]; ElapsedMs; FindingId }` (a refused or not-contacted address has only the first fields). Counts: `{ Addresses; Refused; Contacted;
  Passing; Warning; Failing; Unreadable }`. Public facts only; `RunInfo.Parameters.WatchAddress` lists the addresses (a typed password removed).
- report.html "Which right unlocks which check": `src/Knowledge/Rights.psd1` (data only) joined with the run's coverage states.

## Decommission readiness (BUILD-3 F3)
- `Inventory.DecommissionReadiness { SchemaVersion = 1; Requested; CAs[] { CA; Host; Enterprise; Verdict (NotReady / NotKnown (FIX-6) / ReadyExcept /
  NothingFound); VerdictText; Meaning; Reasons[]; Items[] { Kind; Name; Detail; Blocking }; NotChecked[] } }`. Kinds: ValidCertificates,
  IssuedCA, TemplatesOnlyHere, LocalCertificates, Services (blocking) and DirectoryEntries (clean-up); texts in
  `src/Knowledge/Decommission.psd1`. Built by `Get-MspkiDecommissionReadiness` (`src/Model/DecommissionReadiness.ps1`), pure.
- The issued-certificate summary per CA (`Inventory.IssuedCertificates.CAs[].Summary`) gains `Valid`, `LatestValidNotAfter` and
  `ValidByTemplate[] { Template; Count; LatestNotAfter }` (issued, not revoked, not expired). Older results lack them; readiness then says so.
- `decommission-readiness.csv`: CA, Verdict, Kind, Item, Detail, Blocks retirement.
- The window reads both tables as they are (FINISH-1 Part C): `Inventory.EndpointTable` is the "Addresses" view of "CAs and templates"
  (`Get-MspkiGuiAddressView`; a results file without the table shows a designed empty state: the window does not rebuild it), and
  `Inventory.DecommissionReadiness` is the "Can I retire this CA?" view (`Get-MspkiGuiRetirePane`; without it the view says "Not worked
  out" and gives no verdict). The developer estate sample writes both.