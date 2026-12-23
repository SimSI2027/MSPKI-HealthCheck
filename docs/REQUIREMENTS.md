# MSPKI Health Check: requirements

## 1. Goal
Run `Invoke-MspkiHealthCheck.ps1` from any domain-joined Windows computer with no configuration. The tool
works out the Microsoft PKI infrastructure on its own, checks its health and produces an evidence-based
report. Every result says where it came from and how sure the tool is.

The rules in `CLAUDE.md` apply everywhere and take priority over anything below.

## 2. Ways of running it
- `.\Invoke-MspkiHealthCheck.ps1`: full run with defaults. Output goes to `out\<yyyyMMdd-HHmmss>\`.
- Optional parameters: `-OutputPath`, `-TimeoutSeconds` (default 5), threshold overrides, `-SkipNetwork`,
  `-NoOpen` (report.html opens in the default browser at the end of a run unless this is given),
  `-UseSystemProxy` (opt-in: the HTTP probes use the system proxy settings, without credentials; by default they connect
  directly), `-IncludeNdesAdminProbe` (opt-in: also send the one anonymous request to the NDES admin page),
  `-CertificateFile <path.cer>` (end-to-end validation) and `-IncludeCertUtilVerify` (opt-in) are PLANNED: the entry script has neither yet (AUDIT-6A A6A-24).
- No administrative rights needed. Checks that need extra rights record `PermissionDenied` and the run continues.
- Exit codes (decided in FIX-1 item 2.7, PD-11; `src/Model/ExitCode.ps1`, `tests/Fix1.ExitCode.Tests.ps1`). The highest-ranking row
  that applies wins, in the order 4, 6, 5, 3, 2, 0:

  | Code | Name | When |
  |---|---|---|
  | `4` | Failures | at least one finding is Fail or Critical |
  | `6` | Incomplete (permissions) | a check that a normal domain user is expected to complete was refused to this account (`PERMISSION_DENIED`), for example a CA host that refuses ordinary accounts its request interface. Admin-only checks never count (below) |
  | `5` | Incomplete (a check could not be completed) | a check this tool makes could not be completed for another reason: status Error; `UNSUPPORTED` (this computer cannot make the check); `CA_NO_ANSWER` (a CA did not answer, cause not known); `NOT_TESTED` (a service could not be asked at all); or the run was interrupted |
  | `3` | Warnings | at least one Warning |
  | `2` | Informational | an Information finding that is more than a plain inventory fact (its code is not `OK`) |
  | `0` | Passed | every check passed or was not applicable |

  What does **not** make a run incomplete: a finding with the status NotApplicable, whatever its code, and a check that is skipped by
  design or by the user's own switch (Skipped with `NOT_APPLICABLE`: `-SkipNetwork`, the Intune connector on another computer, which
  this tool never looks for, the CA database reader that is not installed on this computer). Nothing the tool can do was left undone.

  **Admin-only checks (owner decision D19, 2026-12-01; FIX-5 B1, `tests/Fix5.ExitCode.Tests.ps1`).** A check that only an
  administrator can complete is reported as "needs rights" (`Skipped`, `PERMISSION_DENIED`) in the findings, the coverage and the
  report, but it does not by itself give `6` or `5`. Today these are the CA-side settings (source `CAHost:WMI:StdRegProv`: remote
  management rights on the CA host), the templates NDES uses (`NdesHost:WMI:StdRegProv`, FIX-6), the local service list
  (`Local:Win32_Service`) and the CA database reads (source `CA:CertificateAuthority.View`: Read on the CA, for CA
  administrators and certificate managers). The exit-code explanation (report, window) says how many such checks were not made.
  FIX-6 (AUDIT-6B A6B-27, D27): the same holds when such a check got **no answer** or an error (remote management closed, a host
  that does not resolve): it is reported (`NOT_TESTED`), counted in the explanation, and does not give `5`. Precedence cases, each
  tested: a Fail gives `4` whatever else is there; a refusal a normal user should not get gives `6` (also with `NOT_TESTED` or an
  interrupted run); without one, `NOT_TESTED`, `UNSUPPORTED`, `CA_NO_ANSWER`, Error or an interrupted run give `5`; then a Warning `3`;
  then a non-`OK` Information `2`; else `0`, also when admin-only checks were refused. Result in the lab (FIX-5): a normal user's
  run went from `6` to `3` (its four LDAP-only warnings; the administrator's run is also `3`, with the two CA auditing warnings it alone can read).
  **BUILD-3 C3-06:** the same holds when `-IncludeIssuedCertificates` finds no CA database reader on this computer (`UNSUPPORTED` from the
  CA database read): the finding stays, the explanation says the inventory was not read, and the code is not `5` for it
  (`tests/Build3.ExitCode.Tests.ps1`). Any other `UNSUPPORTED` check still gives `5`.

## 3. Finding model (build this first; everything else depends on it)
Every result is one object created by `New-MspkiFinding`:

| Field | Meaning |
|---|---|
| `Id`, `Timestamp`, `Stage` | unique id, UTC time, discovery/check stage |
| `Key` | deterministic across runs (GX8): `k1-` and 20 hex characters of the SHA-256 of category, status code, rule (the knowledge topic of a non-passing finding), target and endpoint; the order tells apart two findings with the same identity. The status is not part of it, so a check that got worse keeps its Key |
| `Category` | CA, Hierarchy, CRL, AIA, CDP, OCSP, ADContainer, Template, CEP, CES, NDES, IntuneConnector, StaleRef, ADDependency, Run, Identity, WebEnrollment, LocalEvidence |
| `Role` | PKI role of the target (EnterpriseRoot, StandaloneRoot, Intermediate, IssuingCA, CDPEndpoint, …, Unknown) |
| `Target` / `Endpoint` | object or host / normalised URL |
| `RelatedCA` | CA (and certificate thumbprint) this belongs to, where known |
| `Sources` | **array** of every discovery source (e.g. `AD:EnrollmentServices`, `Cert:<thumbprint>:CDP`, `Policy:CEP`) |
| `Confidence` | `Confirmed` (authoritative and validated) · `Referenced` (explicitly in a cert/CRL/AD object/policy) · `Inferred` (built from strong evidence, not validated) · `Unknown` |
| Layer statuses | `DiscoveryStatus`, `DnsStatus`, `TcpStatus`, `HttpStatus`, `RedirectStatus`, `TlsStatus`, `ContentStatus`, `ChainStatus`, each `NotTested` until it is tested |
| `Status` | Pass · Information · Warning · Fail · Critical · NotApplicable · Skipped · Error |
| `Severity` | (templates/security) High · Medium · Low · Information · ReviewRequired |
| `StatusCode` | stable machine code (see below) |
| `Scope` | Local · OtherForest · External (from the DNS suffix compared with the current forest's domains) |
| `Forest`, `Domain` | context the run discovered |
| `Message`, `Evidence` (array of strings), `Remediation`, `Notes` | human-readable details; Evidence lists every condition behind the result |

**StatusCode values (keep them separate, never merge them):** `DNS_FAIL`, `TCP_FAIL`, `TIMEOUT`, `HTTP_REDIRECT`,
`HTTP_400`, `HTTP_401_403`, `HTTP_404`, `HTTP_500`, `TLS_HANDSHAKE_FAIL`, `TLS_UNTRUSTED_ROOT`, `TLS_PARTIAL_CHAIN`,
`TLS_NAME_MISMATCH`, `CONTENT_WRONG_TYPE`, `SIGNATURE_INVALID`, `OBJECT_EXPIRED`, `OBJECT_EXPIRING`, `STALE_DATA`,
`PUBLICATION_FAIL`, `RETRIEVAL_FAIL`, `EXPECTED_OFFLINE`, `PERMISSION_DENIED`, `NOT_CONFIGURED`, `NOT_DISCOVERED`,
`NOT_APPLICABLE`, `UNSUPPORTED`, `OK`.
Added in build phase B for CA chains (local trust, not TLS): `CHAIN_UNTRUSTED_ROOT`, `CHAIN_PARTIAL`, `CHAIN_INVALID`.
Added in build phase D for the template review: `CONFIG_RISK` (a configuration that matches a reviewed risk pattern; the Evidence lists every condition). Absence of a pattern is reported as `OK`.
Added after the audit (docs/AUDIT.md M10) so that different failures are not reported under one code:
`INTERNAL_ERROR` (an unexpected exception or an unclassified failure, which can be a fault in this tool; never an unreachable server),
`HTTP_OTHER` (an HTTP answer with no code of its own: 1xx, 2xx other than 200, 3xx without Location, 405, 407, 410),
`CLOCK_SKEW` (an object dated in the future, for example a CRL whose thisUpdate is ahead of this computer's clock),
`CONFIG_MISMATCH` (AD and the CA disagree: template lists, Enrollment Services certificates) and
`STALE_REFERENCE` (a stale-reference candidate, review only). `STALE_DATA` is now only "an older CRL number" and
`RETRIEVAL_FAIL` only "the server could not be reached or the answer could not be retrieved". An HTTP 200 that is not a SCEP capability list is `CONTENT_WRONG_TYPE`. An HTTP response larger than the size limit of the
request (10 MB in general, 64 MB for CRL downloads) is `SIZE_LIMIT`: it was not read, and for a CRL it is an Information result, never a
failure or exit code 4 (audit 2 M3). A TLS trust failure of an HTTP request is named by a separate handshake to
the host of the failing hop (`TLS_UNTRUSTED_ROOT`, `TLS_NAME_MISMATCH`, `TLS_PARTIAL_CHAIN`, `OBJECT_EXPIRED` or `TLS_HANDSHAKE_FAIL`). A signature that
could not be checked (unsupported algorithm, or a .NET Framework without the APIs) is `UNSUPPORTED`, never `SIGNATURE_INVALID`.

Added by audit 2 M8 so that one code means one cause (the last column of the list above is what each code means now):
- `RETRIEVAL_FAIL`: an object or answer could not be retrieved from a server, and nothing says why: an unreachable failure whose error number is not one of those below, or an answer that could not be read.
- `RPC_FAIL`: an RPC connection failed: "RPC server unavailable" (0x800706BA) or "no endpoint registered, the service is not running" (0x800706D9). For a CA read over DCOM after TCP 135 answered it is the slow case (a firewall on the dynamic RPC ports is the usual cause).
- `DIRECTORY_UNAVAILABLE`: a directory server could not be contacted: "server is not operational" (0x8007203A) or "domain cannot be contacted" (0x8007054B). Used for an LDAP read of a URL, and for RootDSE when no domain controller answers.
- `DIRECTORY_ERROR`: an LDAP read failed with an error that no rule classifies (the error number is in the evidence), or the LDAP URL could not be used. It is not a guess at the cause.
- `DC_NOT_FOUND`: no domain controller answered for RootDSE, so the naming contexts were built from the domain name (Warning, Inferred). Later stages show whether a domain controller serves them.
- `NETWORK_PATH_FAIL`: the network path was not found (0x80070035).
- `SERVICE_FAILING` (test round 0, B-3): a service that the evidence names answers every request with a server error (NDES: HTTP 500 to both GetCACaps and GetCACert). The service exists and is broken: Fail.
- `SERVICE_STOPPED` (FIX-1, PD-1): the state of Certificate Services on a CA host was read in this run and the service is not running. Fail, Confirmed, severity High. The read is one in-box, read-only query of that one service on that CA host (an Enterprise CA host named by AD), made only after the read of the CA failed (owner decision OD-11).
- `CA_NO_ANSWER` (FIX-1, PD-1): a CA host answered on TCP 135 and then ended the read of the CA at once (0x800706BA), and the service state could not be read with this account. A stopped CA service and a DCOM refusal of the account look exactly alike from outside, so the cause is **not known**: Warning, confidence Unknown, with ranked causes. It is never reported as `PERMISSION_DENIED`. A quick failure is `PERMISSION_DENIED` (Inferred) only when the service state was read as Running, or (as before) when the CA itself answered "access denied".
- `PUBLICATION_OVERDUE` (FIX-1, A5-02, PD-4): a base or delta CRL is past its Next CRL Publish time (the Microsoft extension in the CRL) by more than the grace period (`-CrlPublicationGraceMinutes`, 60 by default) and this run saw no newer CRL of that CA key and type, at any location or at the CA itself. Warning, severity Medium, while the CRL is still valid; once its next update passes it is `OBJECT_EXPIRED` (Critical when the signature verifies). This is the one rule: the Timeline (same grace period), the CA card, `report.html` and the executive summary read the finding.
- `NOT_TESTED` (FIX-1, PD-6): something this tool looks for could not be asked at all, so it is neither found nor absent: the standard CES and CEP addresses on an Enterprise CA host whose HTTPS does not work from this computer (the port is open, the TLS handshake fails, no request was sent). Skipped, Confirmed, one finding per host; the window shows "Could not check"; the coverage check is Partial. It is kept apart from `NOT_DISCOVERED` (asked and nothing answered). Open owner decision (D1-WP3): whether the standard SCEP path is also tried on a proven CA host; today NDES is only probed on hosts that NDES evidence names.
- `RETRIEVAL_ORDER`: the AIA or CDP URL list is ordered so that clients try failing URLs first, or none of the URLs works from here.
- `CONTENT_WRONG_TYPE`: the answer is not the kind of object expected (not a certificate or CRL, not a SCEP capability list, not a service page).
- `CONTENT_MISMATCH`: the answer is the right kind of object but the wrong one (a certificate for another subject or another key generation, a CRL from another issuer, a base CRL at a delta CRL location).
- `SIZE_LIMIT`: the answer is larger than the size limit of the request (10 MB in general, 64 MB for CRLs); it was not read. For a CRL it is Information; for an AIA certificate (a few KB in reality) it is a Fail, because the location serves something else.
- `CONFIG_MISMATCH`: also used when AD names a CA that the CA host does not answer for ("no CA of that name").
- `ENROLLMENT_FAIL`: certificate enrollment on this computer reported an error (an event in the Application log).
- `CHAIN_INVALID`: also used for a TLS handshake that completed but whose certificate chain has an error other than an untrusted root, a partial chain or an expired certificate; `TLS_HANDSHAKE_FAIL` is only a handshake that did not complete.
- `NOT_APPLICABLE`: also used for the COM class `CertificateAuthority.Request` when it is not registered on this computer: a limit of this computer, not a finding about the CA. The CA database reader (`CertificateAuthority.View`) that is not installed is `UNSUPPORTED` in both reads that use it (NDES evidence and the issued-certificate inventory; FINISH-1, AUDIT-6A A6A-20), shown as "Could not check"; it never makes a run incomplete (section 2).
- A host identity summary is `OK` only when DNS returned an address; otherwise it is `TIMEOUT` or `DNS_FAIL`.

Rules:
- An endpoint failure is not the same thing as local trust failure.
- A TLS name mismatch is not service unavailability.
- A redirect is recorded on its own, separately from the final download result.
- "Not discovered", "not configured", "not reachable" and "not applicable" must stay distinct.

## 4. Discovery design
### 4.1 Seeds (authoritative starting points)
- RootDSE: `configurationNamingContext`, `rootDomainNamingContext`, `dnsHostName` (the DC selected for the run).
- `System.DirectoryServices.ActiveDirectory` for the current domain, forest, forest domains, AD site and trusts.
- `CN=Public Key Services,CN=Services,<ConfigNC>`: `Enrollment Services`, `Certification Authorities`,
  `AIA`, `CDP`, `Certificate Templates`, `OID`, `KRA`, `NTAuthCertificates`. Use targeted one-level/base
  searches with explicit attribute lists. Never search the whole forest.
- Each Enterprise CA's `pKIEnrollmentService` object: `dNSHostName`, `cACertificate`, `certificateTemplates`,
  `msPKI-Enrollment-Servers` (CES URLs, so CES URLs never have to be built from names).
- CA properties through `CertificateAuthority.Request` → `GetCAProperty` (the same call `certutil -CAInfo` uses):
  CA certificates (current and previous), chain, CRL state, CA type. This replaces `certutil -ping`.
- Local computer: enrollment policy servers under `HKLM`/`HKCU\Software\Policies\Microsoft\Cryptography\PolicyServers`
  (CEP), machine certificate stores, installed services and products (Intune Connector, read locally only).

### 4.2 Leads (only these get probed)
- A lead is a host or URL taken from a seed, certificate (AIA caIssuers, OCSP, CDP), CRL (Freshest CRL,
  IDP), AD object or policy. Each lead records **which object it came from**.
- Probing a lead may add new leads only by parsing objects it downloads (e.g. an issuer certificate's CDP).
  Maximum depth 5. Cap of 1000 leads per run. Both limits are logged and shown under Run details if reached.
- **Normalise before deduplicating:** host-name case; scheme (keep http and https as variants of one
  endpoint); `%20` and spaces; trailing slash; short name → FQDN only where DNS proves the same host (the short name resolves to
  that FQDN, or both resolve to one canonical name; a shared IP alone is not proof; the short URL stays as an alias). When duplicates
  merge, combine `Sources`; never drop any.
- **Scope:** compare the DNS suffix with the current forest's domains → `Local`, with trusted forests →
  `OtherForest`, anything else → `External`. A cross-environment reference goes to review; it is never a
  failure by default: for `External` and `OtherForest` a Fail or Critical result is capped at `Warning` with severity
  `ReviewRequired`, and the Evidence says so and what the uncapped status would have been. (A PKI that publishes its
  CDP/AIA/OCSP under a DNS name outside the forest's domains therefore gets review items for those hosts, not failures.)
- **LDAP locations:** an LDAP bind sends the Windows credentials of the user running the tool, so a host named in an LDAP
  URL is contacted only when it is the selected domain controller, a domain controller of the forest (server objects under
  CN=Sites of the Configuration partition), or a host in one of the forest's own DNS domains named by an Authoritative or
  Verified lead (AD, CA properties, or a downloaded object whose signature was verified); with `-SkipNetwork` only when it is
  the selected domain controller. A name in the forest's DNS zone alone is not proof (audit 2 H1).
- **Links in downloaded CRLs** (Freshest CRL) are followed only when the CRL's signature verified with a discovered CA
  certificate. IDP is read as a fact and never followed. Every lead records its trust: Authoritative, Verified or Unverified. A serverless URL goes to the selected domain controller.
  Any other LDAP URL is reported as `Skipped` / `NOT_APPLICABLE` ("not contacted") with the reason.
- **Following links:** a certificate downloaded from an AIA location contributes its own links, and counts as an issuer for
  signature checks, only when it is the expected issuer AND its key is proven (the signature of a referencing certificate
  verifies with it, or it is identical to a CA certificate already known from AD or the CA). Otherwise nothing in it is followed.

### 4.3 Probes (shared, cached for the run)
- DNS (`[System.Net.Dns]`), TCP connect, HTTP(S) via `HttpWebRequest` with `AllowAutoRedirect = $false`
  (follow redirects manually and record each hop), TLS server certificate, chain and name check, LDAP/LDAPS bind and latency.
  A redirect is followed only to the host the request named or to a host already named by trusted evidence (an Authoritative
  or Verified lead, or a forest domain controller). Any other target is recorded in the evidence and never contacted, and no
  separate TLS handshake is made with it (audit 2 M9).
  HTTP probes connect directly (no proxy, no WPAD) unless `-UseSystemProxy` is given; the proxy mode is recorded in RunInfo and
  in the Evidence of every HTTP result. TLS protocol versions are passed explicitly (1.2, 1.1, 1.0, plus 1.3 where the
  .NET Framework has it), and the process-wide setting used by `HttpWebRequest` is raised for the run and restored afterwards.
  RunInfo records the .NET Framework release, whether the signature APIs exist and the TLS setting found.
- Cache results by normalised key. Every probe has a timeout. Check for cancellation (Ctrl+C) between probes.

## 5. Checks by area
### 5.1 CA, hierarchy and lifecycle
- Role from the evidence: self-signed and not an Enterprise CA → StandaloneRoot; in Enrollment Services →
  Enterprise; also check Basic Constraints and path length. Otherwise `Unknown`. Don't assume a two-tier design.
- For each CA certificate show: valid from/to, days left, parent, chain status, key algorithm/length, signature
  algorithm, Basic Constraints, Key Usage, current vs historical, self-signed as expected, and whether it
  expires after its parent.
- Thresholds (parameters): root CA certificate warning 730 days / critical 365 days. Issuing CA certificate
  warning 180 / critical 90.
- A CA certificate is graded as being in use (Critical when expired or inside the critical period) only when its lifecycle is
  `Current` with `Confirmed` or `Referenced` confidence. An expired certificate whose lifecycle is only inferred or unknown (an old
  root left in a container, an AD copy that is not among the CA's own signing certificates) is a review item (`Information` /
  `ReviewRequired`), and within the critical period it is capped at `Warning`.
- The issuer of a certificate or CRL is found by name AND key: when the object names the key that signed it (Authority Key
  Identifier), only a certificate with that Subject Key Identifier can be the issuer. Certificates with the same name but another
  key are another key generation: "issuer not found" (`CHAIN_PARTIAL`), not a bad signature.
- An offline root with a valid certificate and CRL is `EXPECTED_OFFLINE`, not a failure.

### 5.2 CRLs (base and delta)
- Show ThisUpdate, NextUpdate, validity period, % of lifetime used, time remaining, CRL number,
  base/delta, issuer, whether the issuer matches, signature check, download source.
- Decode with the CertEnroll COM CRL object or a small pure-PowerShell ASN.1 reader. Use `certutil` only if neither works.
- Thresholds (parameters, separate for offline roots and issuing CAs): Pass < 75% · Warning 75–95% · Critical ≥ 95% ·
  Fail when expired · NotApplicable when delta CRLs are disabled · Unknown when it can't be validated.
- Enabled or disabled delta CRLs are a configuration fact, not an error.
- The CA's own current base and delta CRL are read with `GetCAProperty` (CR_PROP_BASECRL 17 / DELTACRL 18, Base64
  data decoded only by `ConvertFrom-MspkiBase64Data`) and compared with each CDP location by issuer, base/delta and
  CA version. Same CRL number = published correctly (Pass). Older number = `PUBLICATION_FAIL` (the served CRL has
  expired, or the CA's newer CRL is older than `-CrlPublicationGraceMinutes`, default 60) or `STALE_DATA` (the CA's
  newer CRL is younger than that, so publication may still be in progress).

### 5.3 AIA / CDP / OCSP endpoints
- Check every lead's layers separately (§3). Validate downloaded content (is it a certificate or CRL, and the right one?).
  "The right one" means the expected name AND the right key: an AIA certificate is `Confirmed` only when its key is proven (§4.2);
  a name match alone is `Referenced`, and a certificate with the right name but another key is a warning.
- A lead that only expired or historical CA certificates (or only an older signing-certificate index of a CA) carry is a review item
  when its probe fails (`Information` / `ReviewRequired`, with the original status code), never a failure; the stale-reference
  review (§5.9) still sees the failure.
- OCSP: find the URL from AIA. Reachability is not health. Do a full validation only with `-CertificateFile`.
- OCSP answer for a revoked certificate (owner decision D20, FIX-5 B2, F4-05; `Test-MspkiOcspRevokedAnswer`, `tests/Fix5.OcspRevoked.Tests.ps1`).
  When a responder answered the run's own anonymous request correctly (D15) and the run holds a CRL of the same CA key whose signature
  verified with that CA certificate, the responder is asked (the same anonymous GET, no credentials, no nonce) about the most recent
  revocation on it (newest delta CRL first; entries removed from the CRL skipped; at most 20,000 entries read). "revoked": evidence on the
  responder's Pass. "good" while the responder already holds that CRL (its answer for a new number carries revocation data at least as new):
  Fail, High, `STALE_DATA`, topic `OCSP_REVOKED_ANSWERED_GOOD`, first cause the response cache (lab-proven), playbook RP-25 offered. "good"
  while it does not hold that CRL yet: Warning, Medium, first cause "not loaded yet" (no script). "unknown": Warning `CONTENT_MISMATCH`.
  With `-SkipNetwork` nothing is asked.

### 5.4 AD PKI container consistency (review only, never recommend deletion)
- An Enterprise CA without matching AIA or Certification Authorities data
- An authentication CA missing from NTAuth (a CA that publishes no template that can be used to sign in, or whose template objects
  were not read, is reported as `Information` only)
- A template published by no active CA, or a published template name with no template object
- Several CA certificates with no clear current/historical split
- KRA configured but its certificate is missing or expired
- An OID linked to a group that can't be resolved
- AD publication that disagrees with the CA's properties

### 5.5 Certificate templates (defensive review, no enrollment code)
- Read `msPKI-Certificate-Name-Flag`, `msPKI-Enrollment-Flag`, `pKIExtendedKeyUsage`,
  `msPKI-Certificate-Application-Policy`, `msPKI-RA-Signature`, `msPKI-RA-Application-Policies`, `msPKI-RA-Policies`,
  `msPKI-Certificate-Policy`, the security descriptor, and `msDS-OIDToGroupLink` on OIDs. Resolve each SID **once per run** (cache).
- "Broad groups" means Everyone, Authenticated Users, Domain Users, Domain Computers, plus their forest equivalents.
- Every pattern rests on permissions. Effective access (group nesting, Deny ACEs on containing groups, ACE order, the CA's
  Request Certificates permission, enrollment agent restrictions) is not computed, so a match is at most `Referenced`, and
  `Inferred` with severity `ReviewRequired` when a Deny ACE for the principal or a group that contains it exists.
- A finding needs **every** condition below and lists each one in `Evidence`. One flag on its own is never a finding:
  - **ESC1**: published + broad enroll + enrollee supplies subject + client-auth-capable EKU (Client Auth, PKINIT,
    Smart Card Logon, Any Purpose, or no EKU) + no manager approval + no authorised signatures.
  - **ESC2**: published + broad enroll + Any Purpose or no EKU + no approval + no signatures.
  - **ESC3**: published + broad enroll + Certificate Request Agent EKU + no approval + no signatures, **and** another
    published template that accepts enrollment-agent signatures (every schema version 1 template; version 2+ with
    `msPKI-RA-Signature` >= 1 and the Certificate Request Agent policy), is client-auth capable, needs no approval and lets
    the agent's principals enroll (same broad group, Everyone or Authenticated Users).
  - **ESC4**: broad groups with write-DACL, write-owner, generic-write, full-control or write-all-properties rights on a template object, or a write to one of the attributes that decide what a certificate may be used for (name flags, enrollment flags, EKU and application policies, issuance and RA policies, RA signatures, private key flags, minimal key size). A write to any other single attribute is not counted (audit 2 M11).
  - **ESC9**: `CT_FLAG_NO_SECURITY_EXTENSION` + client-auth EKU + broad enroll. Severity `ReviewRequired`, because DC
    certificate-binding enforcement can't be confirmed from here.
  - **ESC13**: an issuance policy linked to a group by `msDS-OIDToGroupLink` + a template carrying that policy + broad enroll.
  - **ESC15** (FIX-2 B2, CVE-2024-49019): schema version 1 + enrollee supplies the subject + broad enroll + no approval + no
    signatures. A **condition**, not a proven exposure: it matters only on a CA without the November 2024 updates, which the tool cannot
    read. Severity Medium, confidence `Inferred`, never `Confirmed`; the evidence says what was not read.
- Unpublished templates are reported at one severity step lower and marked `Unpublished`.

### 5.5b CA-side settings (FIX-2 B1, owner decision D11)
- Read **read-only** from the CA host named by the CA's Enrollment Services object, and only there: `AuditFilter`, `InterfaceFlags`,
  `EditFlags` and `DisableExtensionList` of the active policy module, and the CA's `Security` descriptor, through WMI `StdRegProv`
  `Get*Value` over WS-Management (Kerberos, port 5985), time-limited. Never Remote Registry (it would start a service on the host),
  never a command on the host, never `certutil`, no compiled code (`docs/RESEARCH.md`, "CA-side settings").
- Findings (category `CA`, source `CAHost:WMI:StdRegProv`, all `Confirmed` because each value is read directly):
  - CA auditing off (no filter or 0): Warning, `NOT_CONFIGURED`, Medium; partial: Warning, Low, naming the missing categories. The
    Windows audit policy on the host is not readable and is listed under "not covered".
  - **ESC6** `EDITF_ATTRIBUTESUBJECTALTNAME2` set: Fail, `CONFIG_RISK`, High.
  - **ESC11** `IF_ENFORCEENCRYPTICERTREQUEST` not set: Warning, `CONFIG_RISK`, High.
  - **ESC16** the SID extension `1.3.6.1.4.1.311.25.2` in `DisableExtensionList`: Warning, `CONFIG_RISK`, High.
  - **ESC7** Manage CA or Issue and Manage Certificates for a broad group: Fail, High; Manage CA for any other principal than
    Administrators, Domain Admins, Enterprise Admins or SYSTEM: Warning, `ReviewRequired`; Issue and Manage Certificates only:
    Information, `ReviewRequired` (a normal delegated role). Group members are not expanded.
  - What is clean: one Pass per CA that names each clean check.
- Not read: refused account = **"Needs rights"** (`Skipped`, `PERMISSION_DENIED`, no exit code of its own: owner decision D19, §2), never a pass and never silence; no
  answer = `NOT_TESTED` (exit code 5); `-SkipNetwork` = `NOT_APPLICABLE`; the host has no such CA = `CONFIG_MISMATCH` Warning.
- Coverage: check `security.caside` (Ran, Partial, Refused, NotAttempted, Failed), filed under the area "CA hierarchy", which scores
  its findings (FINISH-1 B2, AUDIT-6A A6A-04; the id keeps its name). A results file written before FIX-2 keeps the line under
  "not covered".

### 5.6 CEP / CES
- CES: from `msPKI-Enrollment-Servers` (format: priority, auth type, renewal-only, URL) → `Referenced`.
- CEP: from local policy → `Referenced`. A URL built from a CA's host name is `Inferred` and labelled "constructed candidate".
- A response of HTTP 400 or 405 (the web service's own answer to a bare GET), or a 200 with a service page, proves that the service responds
  (`ConfirmedResponding`, Pass, Confirmed). HTTP 401, 403 and 3xx do not: a site-wide rule, a WAF, an IP restriction or "SSL required" gives the
  same answer for every path, including a service that was removed. They are "reachable, authentication required" (`AuthRequired`,
  Information, `HTTP_401_403`) and "redirected" (`Redirected`, Information, `HTTP_REDIRECT`), Referenced, never Confirmed. Report reachability,
  authentication required, TLS trust, TLS name match and content as separate fields.
  An HTTP 5xx answer proves only that a web server is there while the service behind it fails (for example a stopped application
  pool answers 503): the endpoint is `Failing` and the result is `Fail` / `HTTP_500`, never Pass and never Confirmed.
- Classifications: Configured (policy) · Discovered (AD) · ConstructedCandidate · ConfirmedResponding · AuthRequired · Redirected · Failing · Unreachable.
- **BUILD-3 C2 (C3-01, C3-03 to C3-05).** A published CES finding names its authentication type, "renewal only" and the CA it fronts.
  An anonymous 401 with a Windows sign-in challenge from a published Kerberos endpoint, and a 403 from a published client-certificate
  endpoint, are "the expected answer" (Information, Referenced, topic `CES_CEP_SIGNIN_EXPECTED`), never a failure topic. The standard CEP
  paths (Kerberos, user name, certificate, and `KeyBasedRenewal_ADPolicyProvider_CEP_Certificate`) are tried on every host that a published
  CES address names (proven PKI by AD, rule 4) and reported in one finding per host (Information `OK` when they answer, Warning `HTTP_500`
  when one fails, Inferred); the CA-host candidates stay the six standard CES/CEP paths. For every host of a published CES the
  product reads from AD (global catalog of the selected domain controller, then base reads; a normal user can read all of it): the owner
  of `HTTP/<host>` (or `HOST/<host>`), that account's state (disabled, locked out) and its delegation to the host of each CA it fronts
  (`HOST` and `rpcss`, "any authentication protocol" when a client-certificate endpoint is not renewal-only, or resource-based delegation
  on the CA computer; none needed for renewal-only endpoints or a CES on the CA host). Findings: duplicate SPN Fail; no SPN owner Warning
  (with a Kerberos endpoint); owner disabled or locked out Fail; delegation missing Warning; unconstrained delegation Warning (risk); all
  well Pass. That the SPN owner runs the service is inferred (Inferred). Nothing is sent to the service; nothing with `-SkipNetwork`.
  Tests: `tests/Build3.EnrollmentServices.Tests.ps1`, `tests/Build3.CesAccount.Tests.ps1`.

### 5.7 NDES / SCEP
- Evidence for a candidate host:
  1. CA database (read-only `CertificateAuthority.View`, needs CA Read rights; otherwise `PermissionDenied`):
     hosts issued certificates from the **CEP Encryption** and **Exchange Enrollment Agent (Offline request)** templates.
  2. Templates and EKUs typically used for SCEP.
  3. Enrollment URLs in policy or certificates.
- Probe only candidate hosts, and only these requests:
  - `GET /certsrv/mscep/mscep.dll?operation=GetCACaps` and `GetCACert`. These are standard read-only SCEP operations.
  - `/certsrv/mscep_admin/` **only with `-IncludeNdesAdminProbe`**, and then **anonymously only** (`UseDefaultCredentials = $false`,
    no credentials, body never read). An admin page that is wrongly open to anonymous users creates a one-time challenge password when
    it is requested, which would be a write to a remote system, so by default this request is not sent. A 401 or 403 never
    confirms an endpoint (IIS answers 401 for every path below a site that requires Windows authentication, and a WAF or an IP
    restriction answers 403 for every path). **Never send credentials there**: an authenticated request generates a challenge password.
- Candidates from principals (audit 2 L5): a host named by an account that holds Enroll on an NDES RA template counts as a candidate, because the evidence is
  in AD (the template ACL in the Configuration partition, and the account's own dNSHostName or HTTP/ SPNs). The same holds for the hosts of the members
  of such a group (one level, at most 25 members) and for the computers allowed to use such a gMSA: the group or gMSA is the authoritative
  evidence, the member is the account that names the host, and the graph links the host from that member. These hosts get only the two
  anonymous GETs of this section. BUILTIN\Users and Anonymous Logon are broad principals (they name no host and are not read as candidates).
- Classifications: ConfirmedEndpoint · ReferencedEndpoint · ProbableCandidate · UnconfirmedCandidate · NotDiscovered.
  `ConfirmedEndpoint` needs a SCEP capability list from GetCACaps or a certificate from GetCACert. `NotDiscovered` is `Inferred` when a CA
  database was read and `Unknown` when none could be read; it is never `Confirmed`.

### 5.8 Intune Certificate Connector
- Check only the local machine: services (name, status, start type, executable path), installed products, certificate stores
  (metadata only).
- Keep the signature list of service and product names in one file, `src/Discovery/IntuneConnectorSignatures.ps1`, with a
  comment pointing to the Microsoft source it came from.
- Hosts other than the local one: report `UNSUPPORTED` with the note "remote connector discovery is not reliable without
  Microsoft Graph". Never assume an NDES host is a connector host.

### 5.9 Historical and stale references (review only)
- Compare active Enterprise CA objects, current and historical CA certificates, AIA/CDP in AD, URLs in current and expired
  certificates, DNS results, reachability.
- Classifications: ActiveConfirmed · CurrentReference · HistoricalReference · UnreachableReference · StaleReferenceCandidate.
- Never classify by host name, OS, age or reachability alone. An old URL may still be needed by certificates that haven't
  expired; say so in the Evidence.
- BUILD-3 F4 (C3-20): when an Enterprise CA object's host does not answer, each other directory entry of that CA (AIA, CDP, KRA, NTAuth value, Certification Authorities for a root) is its own review finding (`STALE_REFERENCE`, "Leftover kind" in the evidence, Inferred), saying why it matters and when it may go (AIA and CDP: while certificates it issued can be valid, keep them). The product never deletes; owner-run clean-up scripts (RP-37 to RP-41) refuse a CA whose host answers.

### 5.10 Focused AD dependencies
- Selected DC, site, DNS, LDAP/LDAPS bind and latency, time offset to the DC, and Configuration-partition replication health
  only if it can be read without admin rights. Record how long each stage takes. Do not turn this into a general AD health check.

### 5.11 Optional
- `-CertificateFile`: `X509Chain` with online revocation, listing each embedded URL and its result. `-IncludeCertUtilVerify`
  also runs `certutil -verify -urlfetch` and parses the output.
- Later phase: CES SPNs and service-account encryption types (read-only, informational).

## 6. Outputs
- `results.json` (all findings plus run metadata: forest, domain, DC, user context, admin yes/no, stage timings,
  methods tried and their outcome), `findings.csv` (opens in Excel), `report.html`, `run.log`.
- `report.html` is a single offline file: inline CSS/JS, no CDN, no web fonts. Sections: Summary, Discovery Map
  (hierarchical tree: forest → CAs → certs → endpoints/templates/CES/NDES, each showing confidence and source),
  Findings (filter by category/status/confidence), Evidence, Run details.
- Native Excel (.xlsx) is deferred. If it's added later, use pure OpenXML with no Excel COM.
- Exports are cleaned: no private keys, secrets or raw security descriptors beyond the resolved names.

## 7. Phases (test before moving on)
The work is tracked as five build phases. Each one groups the detailed steps in the table below.

| Build phase | Scope | Steps |
|---|---|---|
| **A** | Skeleton + AD/CA discovery: module, finding model, log, JSON, Pester; forest, domain, DC, PKI containers, Enterprise CAs, every CA certificate generation, CA properties (or permission denied) | 0, 1 |
| **B** | Following links (lead registry, normalisation, scope, probes), web checks, CRL and CA certificate health | 2, 3 |
| **C** | HTML report, CSV, exit codes | 4 |
| **D** | Template/CA security review, CEP/CES, NDES, Intune Connector (local), stale references | 5, 6, 7 |
| **E** | Extras | 8, 9 |

| # | Phase | Done when |
|---|---|---|
| 0 | REF-INVENTORY + skeleton: module, `New-MspkiFinding`, log, JSON writer, Pester harness, entry point | empty run writes a valid `results.json` |
| 1 | Seeds: forest/domain/DC, PKI containers, Enterprise CAs, CA properties | fixture tests pass; live run lists CAs with sources |
| 2 | Lead registry + normalisation + scope; Probes with cache/timeouts | dedup tests pass; AIA/CDP leads probed with separate layer statuses |
| 3 | CA lifecycle, hierarchy, CRL analysis | thresholds tested with fixtures |
| 4 | HTML report + CSV + exit codes | report opens offline; exit codes tested |
| 5 | AD container consistency + template review | each ESC rule has a positive and negative fixture test |
| 6 | CEP/CES, NDES/SCEP, Intune local | NDES probes limited to the allowed requests (test asserts it) |
| 7 | Stale-reference analysis | every classification has evidence |
| 8 | Optional: `-CertificateFile`, AD dependencies, Kerberos/CES review | — |
| 9 | Optional: WPF launcher (XAML in its own file) and xlsx | — |

## 8. Testing
- Fixtures: sanitised samples (LDAP results as JSON, `.cer` and `.crl` files from a lab) using `example.test` names only.
- Zero-configuration test: run on a domain-joined computer as a standard user with no parameters. It must finish, report
  every discovery method's outcome, and show no false Confirmed results.
- Side-by-side: the same computer, v2.5.0 vs this tool. Compare the CAs, templates, AIA/CDP and CES each one found and
  explain every difference.
- Rollback: keep using v2.5.0 from its original location. This project never touches it.

## 9. Known limits (state them in the report)
- NDES detection depends on CA read rights or on references existing.
- Intune Connector detection is local only.
- ESC9 can't be fully judged without DC registry settings.
- CEP URLs only appear if policy on this computer points to them.
- The template review covers the patterns ESC1, ESC2, ESC3, ESC4, ESC9, ESC13 and ESC15 (ESC15 as an Inferred condition: the
  CA's update level cannot be read). The CA-side patterns ESC6, ESC7, ESC11, ESC16 and CA auditing are read from the CA hosts only
  when the account may use remote management there (§5.5b); otherwise "needs rights". The Windows audit policy of the CA hosts,
  ESC5, ESC10, ESC12 and ESC14 are not covered. Effective permissions (group nesting, deny ACEs) are not computed.
- A constructed CEP/CES candidate (standard Microsoft path on an Enterprise CA host) stays `Inferred` even when something answers.
- The CA database shows all requests only to CA administrators and certificate managers; for other accounts, "no NDES
  found" is not proof that none exists.
- A stale-reference candidate is never a conclusion: this tool cannot see the certificates a CA issued, so an old URL may
  still be needed by certificates that have not expired.
- Hosts whose DNS name is outside the forest's own domains (scope `External` or `OtherForest`) are graded at most `Warning` /
  `ReviewRequired`. A PKI that publishes CDP, AIA or OCSP under another DNS name therefore shows review items, not failures, for them.
- Signature checks need the public-key signature APIs of .NET Framework 4.6.2 or later. Without them every signature is reported
  as "could not be checked" (`UNSUPPORTED`, never `SIGNATURE_INVALID`), with one finding at the start of the run.
- The TLS probe offers TLS 1.2, 1.1 and 1.0 (and 1.3 where the framework has it) and reads the server certificate; a server that
  allows only TLS 1.3 on a framework without it cannot be probed. The Windows chain engine may fetch missing intermediate
  certificates itself while it builds a chain for the TLS probe; those fetches are not bounded or logged by this tool.
- There are still no recorded samples from a real AD CS: the CR_PROP ids, the `CertificateAuthority.View` column names, the
  `msPKI-Enrollment-Servers` layout and the v4 template attribute formats are assumptions until the first live run (docs/TESTING.md).

## 10. Remediation (Fix mode)
Owner decision D3 (2026-11-29). Design: `docs/FIX-MODE.md`. Scenarios and lab proof: `docs/SCENARIOS.md`. Proven fixes:
`docs/REMEDIATION-PLAYBOOK.md`. Sections 1 to 9 describe the scan engine, which stays read-only. Everything in this section is the
only exception to hard rule 1, and every other rule of `CLAUDE.md` applies to it unchanged (D4). Each requirement has an id and a test.
"Fake" means a test double of a mechanism (§10.7); no automated test changes a real system.

### 10.1 Separation from the scan engine
| Id | Requirement | Test |
|---|---|---|
| FX-01 | Every line of code that can change anything outside `out\` lives in `src\Remediation\`, a module of its own (`MspkiRemediation.psd1`). | Static: a list of state-changing calls (directory commit, registry set, service control, COM admin methods, file writes outside the output guard) is searched in every other folder and in both entry scripts; zero hits. |
| FX-02 | The scan engine never loads, dot-sources, names or calls the Remediation module. The dependency is one way: Remediation may call engine functions to read and to verify. | Static: the word and the module name do not occur in `src\MspkiHealthCheck.psm1`, `src\Model`, `Probes`, `Discovery`, `Analyzers`, `Reporters`, `Knowledge` or `Invoke-MspkiHealthCheck.ps1`. Dynamic: after a full engine run in a fresh process, no command of the Remediation module exists in the session. |
| FX-03 | With Fix mode off, the window has not imported the Remediation module. It is imported when the switch is turned on, and removed when it is turned off. | Window test: command count before, on, after. |
| FX-04 | The fix catalog is data only (`src\Remediation\Catalog\*.psd1`, read with `Import-PowerShellDataFile`). A catalog entry names its functions; the names must be in the module's fixed allow-list. No script text, no command line and no encoded data in the catalog. | Same checks as `tests/Diagnosis.Tests.ps1` (literals only), plus: every function name in the catalog exists in the allow-list, and nothing outside the allow-list can be reached from an entry. |
| FX-05 | A fix never edits a run's `results.json`, `report.html` or `findings.csv`. What a fix did is recorded only in the change journal (§10.6); the next run shows the new state. | File hashes of the run folder before and after a fake fix are equal. |
| FX-06 | `Invoke-MspkiHealthCheck.ps1` has no Fix mode parameter. Fix mode is reachable only from the window (users only ever use the GUI). | Parameter list test. |

### 10.2 The Fix mode switch
| Id | Requirement | Test |
|---|---|---|
| FX-10 | Fix mode is off at every start of the window. The setting is never saved. | Start the window twice with the switch turned on in between; second start is off; no settings file holds it. |
| FX-11 | While Fix mode is on, a banner is visible on every page. It names the account, says that this window can change the environment, and carries the word "Experimental". It cannot be closed while the mode is on. | View-model test for every page; snapshot frames. |
| FX-12 | Fix mode is labelled Experimental until an independent audit of the Remediation module has passed. The state is one constant in the module; the audit that clears it is named in `docs/FIX-MODE.md`. | The label is shown whenever the constant is set; a docs test fails when the constant is cleared without an audit entry. |
| FX-13 | Fix mode can be turned on only for a live run of this session: same computer, same account, finished, and not older than 30 minutes. It is refused for an earlier run opened from disk, for a cancelled run, and for demo or simulated data. The refusal says why. | One test per refusal. |
| FX-14 | Turning the switch on changes nothing by itself: it only reveals the fix state of each finding. | With a recording fake, zero mechanism calls after switching on. |
| FX-15 | The product never elevates itself (no `runas`, no UAC prompt it triggers, no credential prompt). Rights are those of the account that started the window. | Static: no credential or elevation API in `src\Remediation\` or `src\Gui\`. |

### 10.3 Fix eligibility
| Id | Requirement | Test |
|---|---|---|
| FX-20 | A Fix button is offered only when ALL of the following are true. If one is false the finding gets guided steps instead (FX-23). | One test per condition: all true gives a button; each one false alone gives no button, with the reason recorded. |
| FX-20a | **Confirmed cause.** The cause the fix addresses is `Confirmed` by evidence read in this session with the user's own rights: the fix's precheck reads the faulty state directly (for example the service state "Stopped", or the attribute value) and that reading is kept as evidence. A finding that is itself `Confirmed` and names the cause also qualifies, and is still re-read by the precheck. A ranked "most likely" cause, a cause that is only `Inferred` or `Referenced`, or evidence from an earlier run never qualifies. | A matching catalog entry whose precheck cannot read the state: no button. A cause known only from the ranking: no button. |
| FX-20b | **Deterministic.** The same before-state always produces the same single change. No choice is made for the user, and nothing depends on a guess. | The plan built twice from one state is identical (hash). |
| FX-20c | **Backup and restore.** The prior state can be saved in a form the rollback can put back, and the backup was written and read back before the change. | Apply is refused when the backup cannot be written or read back. |
| FX-20d | **Rights checked live.** The account's rights were tested against the exact target in this session, without changing it, and are sufficient. Group names alone are not proof. | Fake that denies the rights probe: button disabled (FX-21). |
| FX-20e | **Proven in the lab.** The catalog entry carries dates for all five lab steps (inject, detect, fix, verify, rollback) and the fix is listed under "Proven fixes" in the playbook. | Catalog test: an entry with a missing date cannot have `Mode = 'Button'`. |
| FX-20f | **In scope.** The target was discovered by this run, belongs to this forest (`Scope = Local`), and the fix acts on that target only. | External or OtherForest target: no button. |
| FX-20g | **Unchanged since the run.** The precheck immediately before the change finds the same state that the preview showed. | State changed between preview and apply: apply stops, nothing is changed. |
| FX-21 | When a fix exists but the rights are missing, the button is shown disabled, with the reason and the exact rights needed, the account that was tested and how it was tested. It is never hidden. | View-model test; the text names the right and the target. |
| FX-22 | A fix whose automation is too risky or not fully reversible is `Guided`: steps, never a button. No code path can apply a Guided entry. | Catalog test: a Guided entry names no apply function; calling apply with its id throws. |
| FX-23 | Every non-passing finding family is classed in the catalog as Button, Guided or No fix, with the reason (`docs/FIX-MODE.md` §7). A family without a class fails the build. | Test over the status codes and knowledge topics. |

### 10.4 The life of one fix
| Id | Requirement | Test |
|---|---|---|
| FX-30 | Every fix runs these stages in this order: precheck, preview, backup, apply, verify; rollback stays available afterwards. A failed stage stops the sequence. A failure after apply offers rollback at once. | Recording fake: order, and the stop at each stage. |
| FX-31 | The preview shows the exact change: target, value before, value after, the mechanism used, and the manual steps that do the same. What is confirmed is what is applied: apply accepts only the plan object the preview showed (checked by hash). | Changed plan after preview: apply refuses. |
| FX-32 | Before the user confirms, the dialog states: risk level (Low, Medium, High), reversibility (Full or Partial; a fix that is not reversible is never a button), restart impact (none, or which service restarts, for about how long, and who is affected; a fix that needs a reboot is never a button), and change-window advice. | Catalog test: all four fields present for every Button entry; view-model test that all four are in the dialog. |
| FX-33 | The backup is written under `out\fix\<fix run id>\` through the output guard, before apply. It holds the before-state in restorable form and never a key, password or other secret. | Apply without a readable backup is refused; secret-pattern scan of the backup in the fake runs. |
| FX-34 | Verify re-runs the engine checks that produced the finding (the same functions the scan uses) and shows the result. "Fixed" is shown only when the finding is gone or passes. Otherwise the state is "Changed, not verified" and rollback is offered. Success is never claimed without verify evidence. | Fake where apply succeeds and the check still fails: state "Changed, not verified". |
| FX-35 | Rollback restores the saved state, then re-runs the same checks and confirms the original finding is back (restore check). It is offered only while the backup exists and the current state still equals the after-state; otherwise guided restore steps are shown. | Rollback after a third-party change: refused with guided steps. |
| FX-36 | One fix at a time. Stages before apply can be cancelled. The apply stage is one short step and cannot be cancelled halfway. | Second fix while one runs: refused. |
| FX-37 | Every call has a timeout. When a call times out after apply started, the state is read again and reported as it is ("unknown" when it cannot be read), never assumed. | Timeout fake. |

### 10.5 Confirmation
| Id | Requirement | Test |
|---|---|---|
| FX-40 | Two steps: Review (the preview) and Confirm. Cancel is the default button; Enter never confirms; the confirm button is enabled only after the preview was shown in full. | Keyboard test on the dialog. |
| FX-41 | A High-risk fix needs typed confirmation: the user types the name of the target. | Wrong text: confirm stays disabled. |
| FX-42 | No "fix all". Each fix is reviewed and confirmed on its own. (A queue for Low-risk fixes is an open owner decision; default: none.) | No command applies more than one plan. |
| FX-43 | A confirmation is for one fix on one target, once. It is never remembered. | Second run of the same fix asks again. |

### 10.6 Audit trail
| Id | Requirement | Test |
|---|---|---|
| FX-50 | Every stage of every fix (including refused, cancelled and failed ones) is appended to `out\fix\journal.jsonl`: who (account and SID), on which computer, when (UTC), fix id and catalog version, product version and commit, the run the evidence came from, target, before, after, mechanism, result, verify result, backup path. | Journal content after fake runs of each outcome. |
| FX-51 | The journal is append-only for the product, and each line carries the SHA-256 of the line before it, so a removed or edited line is visible. The window shows "journal intact" or "journal changed". | Edit a line: the check reports it. |
| FX-52 | Each fix also writes a change record a person can attach to a change ticket (plain HTML or text, one page). | File exists and holds the FX-50 fields. |
| FX-53 | Journal and change records hold no secret and no key material. | Pattern scan in tests. |

### 10.7 Safety limits
| Id | Requirement | Test |
|---|---|---|
| FX-60 | No secrets are handled. No key is created, exported, imported or deleted. No certificate is requested, issued, renewed or revoked. No password is set or read. | Static scan of `src\Remediation\` for the enrollment, key and credential APIs. |
| FX-61 | A fix uses only the mechanisms listed in `docs/FIX-MODE.md` §3, each behind one wrapper function that tests replace with a fake. Windows PowerShell 5.1 and in-box components only; hard rule 6 (AV/EDR-safe) applies in full. | Static: the mechanism APIs occur only in the wrapper files; hygiene test extended to the folder. |
| FX-62 | No fix deletes an object, replaces a whole security descriptor, or changes more than the one value its preview shows. | Recording fake: one write per plan, equal to the preview. |
| FX-63 | No fix runs code on another computer: no PowerShell remoting, no remote process, no scheduled task, no service creation, no file copied to another computer. (Whether a fix may act on a remote host at all, or only when the window runs on that host, is an open owner decision.) | Static scan. |
| FX-64 | Every action is documented: the playbook entry gives manual steps that do exactly what the button does. Nothing is hidden, obfuscated or encoded. | Docs test: every Button entry has a playbook entry. |
| FX-65 | A normal user can turn Fix mode on; every fix then shows as "needs more rights" with the reason (D5). Nothing in the scan result changes because Fix mode is on. | Run as a standard user (owner's verification) and a view-model test with a denying fake. |

### 10.8 Tests and proof
| Id | Requirement | Test |
|---|---|---|
| FX-70 | Each fix is built red then green against fakes: first the tests that fail, then the code. | Review rule; test files carry the red commit in the history. |
| FX-71 | No automated test contacts or changes a real system; the mechanism wrappers throw when the test guard is set and no fake is installed. | Guard test. |
| FX-72 | A fix becomes a Button only after lab proof in an approved batch: inject, detect, fix, verify, rollback, each with a date, recorded in the catalog and in the playbook. | FX-20e. |

## 11. Fix scripts and inventory views (owner, 2026-11-29, session NIGHT-1)
Each requirement has an id and a test. "Lab-proven" means all four steps ran in an approved batch and were recorded with dates in
`docs/REMEDIATION-PLAYBOOK.md` under "Proven fixes": inject, fix, verify and rollback.

### 11.1 "Copy fix script"
| Id | Requirement | Test |
|---|---|---|
| FS-01 | Every non-passing finding whose fault has a lab-proven fix offers **Copy fix script**: it copies a standalone, commented Windows PowerShell 5.1 script that the user reviews and runs themselves. The product never runs it (hard rule 1); copying text to the clipboard is the only action. | View-model test: a finding whose topic has a proven script shows the action; one without does not. Static: no code path executes the script text. |
| FS-02 | The script is shown next to: why the fault happens, why the fix works, the rights needed (and on which host), how to verify, and how to undo. A script without all five texts is not offered. | Catalog test: every script entry has the five fields, non-empty. |
| FS-03 | Only scripts proven by inject, fix, verify and rollback may be offered. The catalog entry carries the four dates and the playbook id; an entry with a missing date is never shown. | Catalog test against `docs/REMEDIATION-PLAYBOOK.md`: every offered id is under "Proven fixes" with four dates. |
| FS-04 | The script text is data (read with `Import-PowerShellDataFile`, literals only), takes the target names from the finding as parameters with the discovered values filled in as defaults, and holds no environment data in the repository. It obeys hard rules 5 to 7: in-box only, no encoded or downloaded code, no secrets. | Diagnosis-style literal test; hygiene patterns (no `Invoke-Expression`, no Base64 code, no credential APIs) applied to every script text. |
| FS-05 | Every script starts with a read-only precheck that stops without change when the fault is not present, writes a backup before the change, and ends with the same verify step the playbook names. | Static test per script: a precheck block, a backup block and a verify block exist in that order. |
| FS-06 | (FIX-4) **Offerable.** A catalog entry is offered (attached to a finding, shown, copied) only when it is offerable: every text a stranger needs is filled (why it happens, why the fix works, rights needed, where to run, every parameter described, the script, how to verify, how to undo, risk level as `Low`/`Medium`/`High: why`, restart impact as `None: why` or `Restarts <what>: about <how long>; <who notices>`, proven date); it is mapped to at least one finding the product really emitted in the lab; and the lab proof has a date for inject, detect, fix, verify and undo that the playbook records too. The catalog marks every entry `Offerable` true or false, with `NotOfferableWhy` when false; the matcher needs both the mark and the definition. | `tests/Fix4.Offerable.Tests.ps1`: the definition on a synthetic entry (each missing part named); a non-offerable entry whose rule matches is never attached; every mark is true; the five dates equal the playbook's; every offerable entry matches its recorded lab finding (`tests/fixtures/fix-findings.json`, generic names). |
| FS-07 | (FINISH-1, owner decision D23) **Confirmed cause only.** A fix script is offered on a finding only when the run's own evidence confirmed the specific cause that the script repairs: the catalog entry names one cause (`Repairs`, an id of `src/Knowledge/FixCauses.psd1`), and the finding carries that cause with its evidence sentence (`ConfirmedCauses`), written where the engine read the fact and only on a finding whose Confidence is Confirmed. Status code, category, topic and message are never enough. Every place that shows a script says first which cause it repairs and what the run observed. | `tests/Finish1.FixCause.Tests.ps1`: each condition of the gate false alone gives no offer; a finding without a confirmed cause, an Inferred finding and an older results file offer nothing. |
| FS-08 | (D24) **The user chooses.** When more than one script is offered on a finding, the user chooses from a list that names the cause each one repairs. The product never opens, prints or preselects "the first". | `tests/Gui2.FixScript.Tests.ps1`, `tests/Gui2.FixWindow.Tests.ps1`: no sheet without a named entry; two rows, two buttons, the chosen entry opens. |
| FS-09 | (D25) **Removal scripts.** A script that deletes or removes directory objects, NTAuth entries, published addresses or the like (`Class = Removal`) is offered only with positive proof that the CA or the installation is retired (`Get-MspkiCaRetirementProof`: independent facts that agree; "this computer could not resolve or reach it" is never one). On screen the user types the name of the retired CA before Copy or Save work; until then the screen holds no script text. report.html never prints a removal script. A removal script is never eligible for a one-click Fix. | `tests/Finish1.FixCause.Tests.ps1` (the proof), `tests/Finish1.Retirement.Tests.ps1` (the audit's live case), `tests/Finish1.FixShown.Tests.ps1`, `tests/Gui2.FixWindow.Tests.ps1` (the lock, by keyboard and UI Automation). |
| FS-10 | (D26) **Entry states.** Every catalog entry has one state: `Offerable`, `UnderRevision` or `Withdrawn`, with the reason. Only an `Offerable` entry can be offered (FS-07 still applies). An entry that is under revision or withdrawn reaches no screen, report, clipboard text, saved file or count; the finding says "A proven script for this problem is being revised" (never for a withdrawn one). A state moves towards `Offerable` only with an owner decision. | `tests/Finish1.FixStates.Tests.ps1`: the pinned list (16, 25, 3) and one test per entry that is not offerable. |

### 11.2 "CAs and templates" view
| Id | Requirement | Test |
|---|---|---|
| CT-01 | A matrix shows which CA publishes which template: one row per template object, one column per Enterprise CA, each cell saying "published (AD says so)", "published (the CA confirms)", "AD and CA disagree" or empty. It works for a normal domain user (AD only, `Referenced`); the CA's own list (`Confirmed`) is added when the CA answers. | Model test with a fixture: every cell state; a run without CA access gives only Referenced cells. |
| CT-02 | For every template the view shows: display name, schema version, purposes (EKU), validity, where the subject comes from, approval and signature requirements, minimum key size, who may enrol and auto-enrol (summarised), and links to its risk findings. | Model test: each field filled from a fixture template; the risk links name existing finding ids. |
| CT-03 | Findings: a template published on no CA (Information), a CA that publishes nothing (Warning), AD and CA lists that disagree (Warning, both lists in the evidence). | One test per finding. |
| CT-04 | The relations are in the entity graph (CA `publishes` template) and the matrix is in `results.json`; `report.html` has a matrix section and `template-matrix.csv` is written. | Reporter tests. |

### 11.3 "Issued certificates" view
| Id | Requirement | Test |
|---|---|---|
| IC-01 | An opt-in switch (off by default) reads what each CA has issued: request id, template, requester, common name, valid from, valid to, serial number, status, key algorithm and length (counted per algorithm for Quantum Readiness, not in the CSV). Never a certificate or key blob. | Parameter test (default off); column list test. |
| IC-02 | It runs only when the in-box CA administration view component exists on the computer and the account may read the CA. Otherwise one honest, distinct status per CA: component not present (`UNSUPPORTED`), or permission denied (`PERMISSION_DENIED`), each saying what is needed. | Fake view: component missing; access denied; both give their own status. |
| IC-03 | Read-only, paged, capped (default 50,000 rows per CA; the result says when it was truncated), cancellable, with a time limit per CA. | Fake view with more rows than the cap: truncated flag and count; time-limit fake. |
| IC-04 | Summaries: per CA and template counts; certificates expiring within 30, 60 and 90 days; top requesters; certificates from templates that no CA publishes now. In `results.json`; the rows in `issued-certificates.csv` under the run folder. | Model test over a fake result set. |
| IC-05 | Plain COM automation of the in-box view only: no `certutil`, no compiled code. | Hygiene test over the reader file. |

### 11.4 Status (NIGHT-1, 2026-11-30): awaiting independent verification
- CT-01 to CT-04: built in the engine, model and reports (commit after `b61da99`): `Inventory.TemplateMatrix`, the "publishes no
  template" finding (`CA_NO_TEMPLATES`), CA-confirmed `enrollsVia` relations, report section `#template-matrix`, `template-matrix.csv`.
  Live (both accounts, lab): 43 templates x 2 CAs, 19 published on no CA, no disagreement. The window page is PW-2 (ROADMAP).
- IC-01 to IC-05: built in the engine (`-IncludeIssuedCertificates`, `-IssuedCertificateMaxRows`, `src/Discovery/IssuedCertificates.ps1`).
  Live: on a client without the AD CS management tools both accounts get `UNSUPPORTED` per CA ("component not present"); the same
  read-only reader run on the issuing CA host returned 15 issued or revoked rows in two pages, equal to an independent count on that host.
  The `PERMISSION_DENIED` path for a normal user is covered by tests only (it needs a client with the management tools). Window page: PW-5.
- FS-01 to FS-05: not built (the catalog of proven scripts comes first: `docs/REMEDIATION-PLAYBOOK.md`).
- Outputs (§6) gain `template-matrix.csv` (always, when templates or CA lists were read) and `issued-certificates.csv` (opt-in).

### 11.5 Status of the window pages (GUI-1, 2026-11-30): built, awaiting independent verification
- CT (11.2) in the window: page "CAs and templates" (third in the navigation pane, Ctrl+3), view **Templates**: one row per template, one
  column per Enterprise CA in hierarchy order, each cell in words and with a mark ("Published" = the CA confirms, "AD says so" = only the
  directory lists it, "AD only" / "CA only" = they disagree), search, filters (CA, purpose, risks, published on no CA, disagreements),
  sorting, a frozen first column and header, a details pane with the template's risk findings, "what this CA serves" from a CA, copy
  and CSV export of what is on show. Design: `docs/GUI-DESIGN.md` section 11.5.
- View **Hierarchy** (new requirement from B2-01, `docs/SCENARIOS.md` 2.3): every CA under the CA that signed it, one block per root;
  an offline root is shown as "expected to be off" and is never a fault; type, validity with time left, CRL state, templates served and
  certificates issued. The model is `Inventory.Hierarchy` in results.json (`src/Model/Hierarchy.ps1`); placement by key identifier is
  marked confirmed, placement by issuer name is marked "issuer not confirmed", an issuer not found in the run is named as such.
- IC (11.3) in the window: view **Issued certificates** with the run option "Also read the issued certificates" (off by default, with a
  plain explanation): counts, expiring in 30 / 60 / 90 days, top requesters, certificates of templates no CA publishes now, and a
  searchable, sortable table read in the background. A capped read says so. No rows is never silence: "not requested", "component not
  present on this computer" and "permission denied" are distinct states, per CA.
- Measured on the development machine (median of three, time on the window's thread): with 500 templates x 20 CAs and with 50,000
  issued rows no action takes more than 50 ms; building the matrix (about 1.2 s) and reading the rows (about 4 s) run in the background
  worker. Tests: `tests/Gui1.Hierarchy.Tests.ps1`, `tests/Gui1.Pki.Tests.ps1`, `tests/Gui1.PkiWindow.Tests.ps1`.
- Not verified by a person: a screen reader speaking the page, real Windows high contrast, DPI above 100 percent, and a normal-user run
  with the AD CS management tools present (the "permission denied" state is covered by tests and by the sample only).

### 11.6 Status (FIX-3, 2026-11-30): fixed, awaiting independent verification
- FS-01 to FS-05, data part: the catalog `src/Knowledge/FixScripts.*.psd1` then held 23 entries (current numbers: 44 entries, 27 offerable, 16 under revision, 1 withdrawn; `docs/FIX-12.md`), one per playbook fix proven by inject,
  fix, verify and rollback (RP-01 to RP-19, RP-21 to RP-24; RP-20 has no rollback run, RP-25 no script). Each script is the playbook's,
  unchanged, read with `Import-PowerShellDataFile` and never run by the product (`tests/Fix3.FixScripts.Tests.ps1` proves it with a
  poisoned catalog). Each finding in results.json lists the ids of the entries that apply to it (`FixScripts`). Not built: the
  "Copy fix script" action in the window and report.html (FS-01, FS-02), and the FS-03 and FS-05 static tests; fields the playbook
  lacks are empty (ROADMAP "Fix scripts").
- CT and IC in the window (11.5), from the independent round REVIEW-GUI-1: a CA's card and row use only its own findings (an unread
  CA's CRLs say "not checked"); issued times stay UTC; an expired certificate says "Expired"; "component not present" says the view
  has no data, with the neutral mark; "normal for built-in templates" only for schema version 1 templates; a CA with only Pass or
  Information findings shows "Healthy" with its number of notes. Screen readers get plain-language names on every page
  (`tests/Fix3.Accessibility.Tests.ps1`), the chips answer UI Automation, and the palette ranks a CA's or template's own entry first.

### 11.7 Status (FIX-4, 2026-12-01): built, awaiting independent verification
- FS-03 to FS-06 are enforced by tests (`tests/Fix4.Offerable.Tests.ps1`, `tests/Fix4.Coverage.Tests.ps1`): 26 catalog entries, 24 offerable
  (every field, every parameter, five lab dates equal to the playbook's, a recorded lab finding per mapping). FS-01 and FS-02 (the action
  in the window and report.html) are still to build; the matcher already attaches only offerable entries to findings in results.json.

### 11.8 Status (GUI-2, 2026-11-30): built, awaiting the release audit
- FS-01 and FS-02 are built in the window and in report.html (design: `docs/GUI-DESIGN.md` section 12). A finding with a proven script
  shows a "Proven fix script" card in its details on every page; "Open fix script" opens one screen in a fixed order: what is wrong, why it
  happens, why the fix works, risk and restart, rights and where to run, the values, the script, how to verify, how to undo, the lab proof
  and one honest line. Actions: copy the script (with a comment header naming the finding and the catalog entry), copy the verify steps,
  copy the undo steps, copy the command line, save as a `.ps1` file under the run's folder in `out\`. Each is confirmed in the screen.
- FS-04: a value is filled from the finding only when the catalog names the field it comes from and the finding states it exactly;
  everything else is written `<REPLACE-ME:Name>` and counted ("n values left to fill"). The proven script text is never rewritten.
- FS-06: entries that are not offerable are never shown. The window matches findings against the current catalog and does not trust
  ids stored in an older results.json.
- The product never runs a script: `tests/Fix3.FixScripts.Tests.ps1` proves it for the model, the screen, the saved file and the report
  with a catalog whose every script would leave a mark, and with a static check that the new code holds no dynamic call.
- Tests: `tests/Gui2.FixScript.Tests.ps1`, `tests/Gui2.FixWindow.Tests.ps1` (keyboard only, clipboard, saved file, names, 50 ms),
  `tests/Gui2.Report.Tests.ps1`.
- Open: placeholders cannot be edited in the window (the user replaces them in their own editor); see `docs/ROADMAP.md`.

### 11.9 Decommission readiness (BUILD-3 F3, 2026-12-02): built, awaiting independent verification
| Id | Requirement | Test |
|---|---|---|
| DR-01 | For every CA of the run (or the names given with `-DecommissionCA`), the product lists what still depends on it, from the data the run already has and without any new probe: valid certificates it issued by template with the latest expiry (from the issued-certificate inventory when it was read), CA certificates it issued (subordinate CAs in the directory), templates that only it publishes, this computer's certificates from it, services that depend on it or run on its host (published CES addresses, an Online Responder for it or on its host serving other CAs, Web Enrollment, unpublished CES/CEP on its host), and the directory entries that name it (Enrollment Services, Certification Authorities, AIA, CDP, KRA, NTAuth; AIA and CDP "keep until" the last valid certificate expires). | `tests/Build3.Decommission.Tests.ps1` |
| DR-02 | A plain verdict per CA: "Not ready" (an item blocks retirement), "Ready except for the listed items" (only clean-up, or a part could not be checked), "Nothing found" (with what could not be checked). Without the issued-certificate inventory the verdict is never "Nothing found", and the list says how to get it. | as above |
| DR-03 | Data in `Inventory.DecommissionReadiness` (results.json), `decommission-readiness.csv` (one row per item and per not-checked line), a report.html section "Decommission readiness" in the existing style with the advice per kind (`src/Knowledge/Decommission.psd1`, data only). Read-only; nothing is ever changed. The window screen is in the GUI backlog (`docs/GUI-DESIGN.md` section 15). | as above; live: three legacy and new CAs "Not ready" with their dependencies (SCENARIOS §3.9) |

### 11.10 Status (FINISH-1, 2026-12-05): fixed, awaiting final verification
*Counts of that date. Current (FIX-12): 44 entries, 27 offerable, 16 under revision, 1 withdrawn; every offerable cause can be confirmed (`docs/FIX-MODE.md` 12.8).*
- FS-07 to FS-10 (owner decisions D23 to D26): built. A script is offered only for a cause the run confirmed on a Confirmed finding;
  several are chosen by cause; a removal script needs proof of retirement and the CA's name typed, and is never in report.html; every
  entry has a state (16 offerable, 25 under revision, 3 withdrawn). Design and "as built": `docs/FIX-MODE.md` section 12. No script
  was repaired in this session; seven causes cannot be confirmed by the engine yet (`docs/ROADMAP.md`, "FINISH-1: engine gaps").
- D27: a score computed without the administrator-only checks is shown as partial and names what was not read; no such check
  changes the exit code (section 2).
- DR-01 to DR-03 gain their screen: "Can I retire this CA?" in the details pane of "CAs and templates" (`docs/GUI-DESIGN.md` section 15).
- PW-3 and PW-4 gain their screen: the "Addresses" view of "CAs and templates" (`docs/GUI-DESIGN.md` section 14.1). Not built: "Check
  again" for one address and the list filling live during a run; the other four views of section 14.2 (`docs/ROADMAP.md`).
- FS-09, as built in Part D: what the user confirms as retired comes from the cause (the CA, or only an earlier installation of a
  CA that runs today); the screen never asks anyone to confirm that a running CA is retired (`docs/FIX-MODE.md` 12.12).
- DR-01 to DR-03, as built in Part D: a CA the run holds no data on gets "Not worked out" with the reason, never a verdict.
- Tests: `tests/Finish1.*.Tests.ps1`. Rubric scores of the builder's round: `docs/GUI-DESIGN.md` section 7, not a declared pass.
  The real window was driven by keyboard for the fix-script jobs and both new views (all checks pass).

### 11.11 Status (FIX-7, 2026-12-06): fixed, awaiting independent verification
- D28 (live run only, V1-01): a fix script, the removal sheet included, is offered only for a cause confirmed by a check run live in
  this window on this computer. A results file opened from disk (edited, foreign, or the app's own earlier save) is a read-only
  report: every "Copy fix script" path is off, and the page says why in one line and offers "Run the check now". A report rebuilt from
  a results file prints no fix script. Tests: `tests/Fix7.LiveOnly.Tests.ps1`.
- The 50 ms rule has one stated exception (V1-30): applying the Overview's computed answer on the window's thread is one step that
  measured a median of 46 to 48 ms and a worst of 57 to 58 ms on the real lab files (VERIFY-1 E5; FIX-7 measured again: median 49
  to 51 ms, worst 57 to 69 ms), and a median of 53 ms, worst 61 ms, on the suite's 245-finding estate. The suite bounds it at 150 ms (`tests/Finish1.StageTimes.Tests.ps1`); every other step
  of a show keeps the 50 ms rule.
- Record of the session: `docs/FIX-7.md`.
### 11.12 Watch-list (LAB-5, 2026-12-06): built, awaiting independent verification
The user lists addresses; the run reads the certificate each one presents. Engine and data only; the window's screen comes with GUI-7.
- WL-01 Input: `-WatchAddress` on both entry points (and `Start-MspkiHealthCheck`), a list of host names, host:port, IP addresses (IPv6 in
  brackets with a port) or https:// URLs (the path is ignored). Empty by default: nothing is contacted. Duplicates (same host and port) are
  read once. Anything else (another scheme, a port outside 1-65535, text that is not a host name, a user name or password in the URL) is
  refused with a reason as a NotApplicable finding; nothing is contacted for it and a typed password is never kept.
- WL-02 Reading: one TLS handshake per address through the Probes layer (`Test-MspkiTlsEndpoint`: cached, time-limited, explicit protocol
  set). The connection is never rejected, so an untrusted, expired or wrongly named certificate is still read. Nothing else is sent: no web
  request, no sign-in, no client certificate. Bounded discovery (rule 4) is kept: an address the user lists is the user's explicit input,
  not something the tool goes looking for. With `-SkipNetwork` nothing is contacted (NotApplicable, `NOT_TESTED`).
- WL-03 Facts per address: subject, issuer, serial number, validity, DNS and IP alternative names, the chain Windows built on this computer
  (server first: name, role Server / CA / Root, thumbprint, end date, days left), the chain errors, whether the chain is trusted on this
  computer, the name used and whether it matches (and by what: DNS name, wildcard, IP address, or a common name without alternative names).
- WL-04 Grading: the server certificate warns at 30 days or less (the same window as this computer's own certificates) and fails when
  expired; each CA in the chain is graded with the CA thresholds (`RootCa*`, `IssuingCa*`); an untrusted root, an incomplete chain or another
  chain error fails; a name that is not in the certificate fails. Every problem is listed; the status and code are the worst one's.
  An address whose certificate could not be read is a Warning with its DNS, TCP, timeout or handshake code; it never stops the run.
- WL-05 Explanations: four topics (`WATCHED_CERT_EXPIRY`, `WATCHED_CERT_UNTRUSTED`, `WATCHED_CERT_NAME`, `WATCHED_ADDRESS_UNREADABLE`),
  all guided steps only (a certificate on someone's device is never repaired by a script).
- WL-06 Output: one `Identity` finding per address (target "Watched address <address>", source `User:WatchAddress`), and
  `Inventory.WatchList { Rows[]; Counts }` in results.json (`docs/DATA-MODEL.md`). Tests: `tests/Lab5.WatchList.Tests.ps1` (40, red then
  green, including a live read from a TLS listener on 127.0.0.1). Lab proof: `docs/LAB-5.md`.
