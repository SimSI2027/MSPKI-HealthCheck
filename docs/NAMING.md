# Naming scheme for examples, fixtures, tests and docs

The repository is public. Real lab names never appear here, in current files or in history (see `CLAUDE.md`, standing directives).
This scheme gives every role in a typical lab a generic, readable name that mirrors the lab's structure without revealing it. The
real-to-generic mapping is kept only in `C:\ClaudeCode\private\NAME-MAP.txt` (outside the repository, never committed).

IP addresses may be real. Prefer the documentation ranges (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`) in new fixtures.

## Reserved DNS names
Only `example.test` and its sub-domains are used (`.test` is reserved by RFC 6761 and never resolves on the public internet).
Documentation examples, screenshots, `demo/` and the demo site use the fictional company in `docs/DEMO-WORLD.md` instead
(`alcyone-orbital.example`; `.example` is reserved by RFC 2606). Tests and fixtures keep `example.test`.

| Role | Generic name | Notes |
|---|---|---|
| Forest root and primary domain | `corp.example.test` | NetBIOS name `CORP` |
| Second tree in the same forest | `branch.example.test` | a tree root, not a child of `corp` |
| Child domain | `child.corp.example.test` | |
| Forest trusted from outside (inbound or outbound) | `partner.example.test` | |
| Second tree of that outside forest (TRUST-FW) | `partner2.example.test` | NetBIOS `PARTNER2`; covered by the same forest trust |
| An unrelated outside host | `elsewhere.example.test`, `other.example.test` | for scope tests (External / OtherForest) |
| PKI zone (CA, CDP, AIA, OCSP hosts) | `pki.example.test` | the DNS zone for PKI roles |

## Hosts
Names say the role, then a two-digit number. A new host gets the next number (`sub-ca02`).

| Role | Generic name |
|---|---|
| Domain controller | `dc01.corp.example.test`, `dc02.corp.example.test` |
| Offline or online root CA | `root-ca01.pki.example.test` |
| Second root CA (the lab's offline standalone root, not domain-joined) | `root-ca02` (workgroup host: no DNS suffix) |
| Issuing (subordinate) CA | `sub-ca01.pki.example.test`, `sub-ca02.pki.example.test` |
| NDES / SCEP server | `ndes01.pki.example.test` |
| Certificate Enrollment Web Service / Policy Web Service | `ces01.pki.example.test`, `cep01.pki.example.test` |
| Both enrolment web services on one host (the lab's BUILD-3 server) | `cepces01.corp.example.test`, reached through the alias `enroll.corp.example.test` |
| The throwaway CA of the stale-object test (BUILD-3 F4; its objects were removed again, its host names never resolved) | CA `Example-Ghost-CA`, host `ghost-ca01.corp.example.test`, CES host `ghost-ces01.corp.example.test` |
| Domain controller of the second tree (BUILD-4) | `branch-dc01.branch.example.test` |
| The third sub CA, a member of the second tree, for devices and NDES (BUILD-4) | `sub-ca03.branch.example.test` (CA name `Example-Sub-CA3`) |
| Offline root CA of the post-quantum pilot hierarchy (LAB-6; workgroup, kept switched off) | `pqc-root01` (workgroup host: no DNS suffix) |
| Enterprise sub CA of the post-quantum pilot hierarchy (LAB-6; member of the root domain) | `pqc-sub01.corp.example.test` |
| Domain controller of the trusted outside forest (BUILD-4; only resolved and port-tested, never touched) | `partner-dc01.partner.example.test` |
| Domain controller of the outside forest's second tree (TRUST-FW; only resolved and port-tested, never touched) | `partner2-dc01.partner2.example.test` |
| The lab router between the subnets and the outside forest (TRUST-FW) | "the router"; from LAB-5 its web interface has a DNS name: `router01.corp.example.test`, addresses shown as `192.0.2.1` (LAN) and `198.51.100.1` (root domain) |
| Online Responder (OCSP) | `ocsp01.pki.example.test` |
| CDP / AIA web server | `crl01.pki.example.test` (or `pki.example.test` for a shared alias) |
| Ordinary web server or the computer the tool runs on | `web01.corp.example.test`, `ws01.corp.example.test` |
| A DNS alias that has no record | `app.corp.example.test` |

Older fixtures use `ca01`, `ca02` (CA hosts), `scep-gw01` to `scep-gw09` (NDES hosts) and `ces`, `ocsp`, `pki`, `pki2` under
`corp.example.test`. They are generic as well and stay valid; do not rename them only to follow this table. New fixtures should use the
table above.

## Names inside Active Directory
| Role | Generic name |
|---|---|
| Root CA (the CA's own name) | `Example-Root-CA` (the second, offline root: `Example-Root-CA2`) |
| Subordinate CA | `Example-Sub-CA` (a second one: `Example-Sub-CA2`) |
| Custom certificate template | `Example-<purpose>`, for example `Example-WebServer`, `Example-RDPServerAuth`, `Example-NDES-01` |
| Template applied to an application | `ExampleApp`, `ExampleApp2` |
| NDES service account | `svc-ndes` (registration-authority account: `svc-ndes-ra`) |
| Ordinary administrator / standard account used in examples | `CORP\pki-admin`, `CORP\std-user` |
| A device certificate subject | `device01` |
| Group policy object | `Example RDP Certificate Binding` |
| Site | `Default-First-Site-Name` (a Microsoft default) |
| Lab copy of the OCSP Response Signing template (FIX-2) | `Example-OCSPResponseSigning` |
| Templates of the sub CA under the offline root (BUILD-2) | `Example-TLSWebServer`, `Example-ComputerAuth`, `Example-UserAuth` |
| The sub CA under the offline root (BUILD-2; host `sub-ca02`) | `Example-Sub-CA2` |
| Publishing share on the PKI web server (BUILD-2) | `PKI$` (a generic name, not mapped) |
| Service account of the enrolment web services (BUILD-3) | `svc-cepces` |
| Account that clients outside the forest use to enrol (BUILD-3) | `enroll-xforest` |
| Group allowed to enrol on the cross-forest template (BUILD-3) | `Example-CrossForest-Enrollers` |
| Template for clients outside the forest (BUILD-3) | `Example-CrossForestAuth` |
| Working folder on the enrolment web services host (BUILD-3) | `C:\CEP_CES\` (a generic name, not mapped) |
| Domain administrator of the second tree (BUILD-4) | `BRANCH\branch-admin` (NetBIOS name of the second tree: `BRANCH`) |
| The third sub CA (BUILD-4; host `sub-ca03`) | `Example-Sub-CA3` |
| Templates of the third sub CA (BUILD-4) | `Example-DeviceAuth` (computers of both domains), `Example-SCEPDevice` (NDES) |
| The NDES device template in use before BUILD-4 Part D | `Example-NDES-DeviceClient` |
| Plain user of the second tree, for normal-user runs there (BUILD-4) | `BRANCH\std-user` |
| The post-quantum (ML-DSA) pilot root CA and sub CA (LAB-6; hosts `pqc-root01`, `pqc-sub01`) | `Example-PQC-Root-CA`, `Example-PQC-Sub-CA` |
| Templates of the post-quantum pilot sub CA (LAB-6) | `Example-PQC-WebServer`, `Example-PQC-ComputerAuth` |
| Publishing share of the pilot's web subfolder (LAB-6) | `PKIPQC$` (a generic name, not mapped); folder `C:\PKI\pqc`, served as `/pki/pqc/` |

Microsoft's own names (`SubCA`, `CA`, `WebServer`, `User`, `Machine`, `EnrollmentAgent`, `MSCEP-RA`, container names such as
`Public Key Services`) are not lab names and stay as they are.

## Rules
1. A new fixture, test, example or doc line uses a name from this file. If a role is missing, add it here first (in the same style), then use it.
2. Distinguishing parts of a real name (a company, project, person, or lab prefix) are never carried over, not even as a prefix, suffix or
   part of a certificate subject. The generic name replaces the whole real name.
3. Never write the real name next to its generic name anywhere in the repository. The mapping lives only in `NAME-MAP.txt`.
4. A local pre-commit hook (not committed) blocks any commit whose staged content, message or author contains a name from `NAME-MAP.txt`.
5. The M14 history check (`tests/Hygiene.Tests.ps1`) accepts `MSPKI_PRIVATE_NAMES_FILE` pointing at `NAME-MAP.txt` and counts every name in every
   commit, message, path and identity.
