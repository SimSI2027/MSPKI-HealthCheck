# Migration Planner: what the product already reads

MIG-0 (2026-12-09), an audit of the code against `docs/MIGRATION-DESIGN.md` sections 6 and 8. No code changed. Method: reading the
discovery, analysis and model code; nothing was run against a PKI.

**Answers:** **Yes** = the evidence is read today and is in the results file. **Partly** = some of it. **No** = none of it.
**Accounts:** *user* = any domain user (a CA's own properties assume the default "Request Certificates" right on the CA); *admin* =
administrator of the host that is read; *CA database* = rights to list the CA's requests, plus the CA database reader on this computer.

| | Yes | Partly | No | Total |
|---|---|---|---|---|
| Section 6 components | 5 | 5 | 4 | 14 |
| Section 8 rules (evidence for the rule) | 9 | 6 | 5 | 20 |

## 1. Section 6: components

| Component | Answer | Where in code | Account | In results.json | Missing |
|---|---|---|---|---|---|
| CA identity | Yes | `Get-MspkiEnterpriseCA`; `Get-MspkiCAProperty` (CA type, signing certificates); `Merge-MspkiCACertificate` (generations tied by keys, D59); `Get-MspkiCaConfiguration` (key provider) | user; provider: admin | `Inventory.EnterpriseCAs[].Properties`, `.CACertificates[].Info`, `.CaSettings[].Platform`, `.Hierarchy` | none. A CA whose host was not read has an Inaccessible provider |
| CA configuration | Partly | `Get-MspkiCaConfiguration`: audit filter, edit flags, interface flags, active policy module, disabled extensions, CA security. `ConvertFrom-MspkiCAPropertyResult`: the resolved AIA, CDP and OCSP addresses | admin; addresses: user | `Inventory.CaSettings`, `.EnterpriseCAs[].Properties` | validity periods; CRL, delta and overlap periods; publication URLs **with their tokens and flags**; exit modules |
| CA database and logs | No | none | | | location, size, log location, free disk |
| CAPolicy.inf | No | none | | | presence and content |
| Key archival | Yes | `Get-MspkiKraObject`; `Get-MspkiCAProperty` (KRA certificates configured and usable) | user | `Inventory.Kra`, `.EnterpriseCAs[].Properties.KraCertCount` | none (archival on = the CA reports at least one KRA certificate) |
| AD objects | Yes | `Get-MspkiEnterpriseCA`, `Get-MspkiAdCACertificate`, `Get-MspkiAdCdpObject`, `Get-MspkiKraObject` | user | `Inventory.EnterpriseCAs`, `.CACertificates` (In AIA / Certification Authorities / NTAuth), `.CdpObjects`, `.Kra` | none |
| Templates | Yes | `Get-MspkiTemplateObject`, `Get-MspkiTemplateMatrix`; "only this CA" in `Get-MspkiDecommissionReadiness` | user | `Inventory.Templates`, `.TemplateMatrix`, `.DecommissionReadiness` | none |
| Addresses | Yes | lead registry (`ConvertTo-MspkiLeadExport`), `Get-MspkiEndpointTable`; aliases: `Resolve-MspkiDnsIdentity`, `Add-MspkiHostIdentityToGraph` | user | `Inventory.Leads`, `.EndpointTable`; `Graph` (host `AliasChain`, `CanonicalName`, addresses, `resolvesTo`) | no stored "names the host / uses an alias" field: MIG-1 derives it. The configured form with tokens is in the row "CA configuration" |
| Certificates in use | Partly | CA certificate `NotAfter`; `Get-MspkiIssuedCertificateSummary` (`LatestValidNotAfter` per CA and template, opt-in) | user (bound); CA database (exact) | `Inventory.CACertificates[].Info`, `.IssuedCertificates` | nothing ties an expiry date to an **address**. Which addresses an older certificate carries is not known (certificate blobs are never read, IC-02) |
| Web Enrolment, OCSP, CEP, CES | Partly | `Invoke-MspkiEndpointIdentityAnalysis` / `Test-MspkiWebEnrollment`; `Invoke-MspkiEnrollmentServiceAnalysis`; `Test-MspkiCesServiceAccount`; `Test-MspkiOcspResponderAnswer`, `Test-MspkiOcspResponderUse`; TLS certificate: `Test-MspkiTlsEndpoint`; IIS: `Get-MspkiWebHostState` | user; IIS: admin | findings; `Graph` (services, `hostedOn`, TLS certificates). The IIS read is kept only as evidence text | IIS application and pool as a stored fact (read only for a failing address, never on a CA host: D31); OCSP revocation configurations; cross-forest use; Web Enrolment on a host that is not a CA host |
| NDES | Partly | `Invoke-MspkiNdesAnalysis`; RA certificates and issuing CA: `ConvertFrom-MspkiNdesCaCertificate`, `Get-MspkiNdesCaLink`; accounts and SPNs: `Find-MspkiNdesTemplateAccountHost`; templates: `Get-MspkiNdesTemplateConfig` | user; templates: admin | `Inventory.NdesHosts`; `Graph` (accounts, RA certificates, `enrollsVia`) | the service account **named in the configuration**: today's accounts are inferred from template permissions and SPNs |
| Publishing paths | No | none | | | shares, folders and write rights used to publish CRLs and CA certificates |
| Network paths | Partly | `Get-MspkiEndpointTable`: DNS, TCP, TLS, HTTP per address, **from this computer only** | user | `Inventory.EndpointTable` | other client subnets. The "PKI path check" the design names is `tools\dev\Test-LabPkiPaths.ps1`: developer-only, never shipped, and also one computer |
| Consumers outside the PKI | No | none (by design). `Get-MspkiLocalCepPolicy` and `Invoke-MspkiIntuneConnectorAnalysis` look at this computer only | | | checklist |

## 2. Section 8: rules

| Rule | Answer | Evidence today (code; account) | In results.json | Missing |
|---|---|---|---|---|
| MR-01 host-named address in issued certificates | Partly | addresses the CA writes into certificates (`Get-MspkiCAProperty`; user) and found in certificates and CRLs (leads; user) | yes | latest expiry per address (upper bound only, from the CA certificate or the opt-in issued reader) |
| MR-02 alias points at this host | Yes | `Resolve-MspkiDnsIdentity`, `Add-MspkiHostIdentityToGraph` (CNAME chain, and a second A record by shared address); user | `Graph` | none |
| MR-03 key in an HSM | Yes | `CspProvider`, `CspProviderType` (`Get-MspkiCaConfiguration`; admin); classified in `QuantumReadiness.ps1` | `Inventory.CaSettings[].Platform` | "HSM" is inferred from a provider that is not Microsoft's |
| MR-04 legacy CSP | Yes | same; admin | same | none |
| MR-05 key archival | Yes | `Get-MspkiCAProperty`, `Get-MspkiKraObject`; user | yes | none |
| MR-06 custom policy or exit module | Partly | active policy module name (`Get-MspkiCaConfiguration`; admin) | `Inventory.CaSettings[].PolicyModule` | exit modules; each module's file. Where its installer comes from cannot be read |
| MR-07 CAPolicy.inf | No | none | | presence |
| MR-08 several roles on one server | Partly | roles found by what answers or is published, per host (services in the graph; user) | `Graph` | the server's own list of installed role services |
| MR-09 CEP or CES serves another forest | Partly | CES addresses (AD), trusted domains (`Get-MspkiAdContext`), CES account and delegation; user | yes | whether a client of another forest uses it |
| MR-10 NDES | Partly | RA certificates, issuing CA, inferred accounts and SPNs (user); Intune connector on this computer only | yes | configured service account; the connector on the NDES host |
| MR-11 OCSP revocation configurations | Partly | which CA each responder address answers for, and its signing certificate (`Test-MspkiOcspResponderAnswer`; user) | findings, `Graph` | the revocation configurations themselves (CA config string, CRL addresses, signing template) |
| MR-12 enrolment object host name, stale objects | Yes | `Get-MspkiEnterpriseCA`; `Invoke-MspkiStaleReferenceAnalysis`, `Get-MspkiCaLeftoverFinding`; user | yes | none |
| MR-13 database and log size | No | none | | all of it |
| MR-14 offline root CRL window | Yes | `Test-MspkiOfflineRootCrl`, `Get-MspkiCaHierarchy`; user | finding; CRL `NextUpdate` in `Graph`; `Inventory.Hierarchy` | none |
| MR-15 publishing path | No | none | | shares and rights |
| MR-16 target OS supports the algorithms | Yes | CA key and signature algorithm (user); `Get-MspkiQuantumPlatformVerdict` (D52) | `Inventory.QuantumReadiness` | none (the target OS is the user's "planned" input) |
| MR-17 CA certificate near renewal | Yes | `Test-MspkiCACertificateHealth`; user | yes | none |
| MR-18 templates only on this CA | Yes | `Get-MspkiTemplateMatrix`, `Get-MspkiDecommissionReadiness`; user | yes | none for the list. The window **length** cannot be measured: it stays an estimate or `<UNRESOLVED>` |
| MR-19 client paths to the new address | No | the new address does not exist yet and a typed value is not an authoritative source (hard rule 4) | | checklist |
| MR-20 consumers outside the PKI | No | none (by design) | | checklist |

## 3. What the planner can reuse directly

| Need | Reuse | Note |
|---|---|---|
| Addresses | `Inventory.Leads`, `Inventory.EndpointTable` | each with where it was found, its CAs and the layer results |
| Aliases and host identity | host entities in `Graph` (`AliasChain`, `CanonicalName`, `resolvesTo`) | `Get-MspkiForestDnsAnswer` / `Get-MspkiCaHostFact` ask the forest's DNS directly |
| Stale objects of the old host | `Invoke-MspkiStaleReferenceAnalysis`, `Get-MspkiCaLeftoverFinding` | removal rules D25 and D40 still apply |
| "Can I retire this CA?" | `Get-MspkiDecommissionReadiness` (`Inventory.DecommissionReadiness`) | dependencies, templates only here, directory entries, what was not checked: the base of the Decommission phase |
| Issued certificates | `Get-MspkiIssuedCertificateInventory` (opt-in) | valid count and latest expiry per template |
| CA hierarchy and offline roots | `Get-MspkiCaHierarchy` | an offline root has **no host name**: the planner must let the user pick a CA, not only a server |
| PKI path check | `Inventory.EndpointTable` | from this computer only; the developer tool is not reusable in the product |
| D31 IIS read | `Get-MspkiWebHostState`, `Select-MspkiWebSiteForAddress` | the reader is reusable; D31 does not allow it on a CA host or without a failing PKI address in today's code |
| Quantum Readiness platform reads | `Get-MspkiQuantumPlatformVerdict`, `Inventory.CaSettings[].Platform`, `Get-MspkiHostOperatingSystem` | source OS, build and key provider |
| Before and after | `Compare-MspkiGuiRun` | pairs findings and entities of two results files, but lives in `src\Gui\`: MIG-1 needs an engine-side comparison of migration facts |

## 4. Gaps: the smallest read that fills each

Every read below is read-only, in-box and sent only to a host the run already names. The WMI reads use the session type of the CA-side
settings (WinRM, Kerberos, `StdRegProv` or a filtered query). None enumerates computers, zones or policies (hard rule 4, D54).
**Decision** marks a read that goes beyond what an owner decision allows today (D11: listed CA-side settings; D31: IIS state on a
non-CA host): the owner should approve it before MIG-1 or MIG-2 builds it. Class and registry names are to be verified when building.

| Gap (rows, rules) | Smallest read | Fits the rules | Account | Decision |
|---|---|---|---|---|
| Validity and CRL periods, publication URLs with tokens, exit modules (CA configuration; MR-01, MR-06) | more values under the CA's `CertSvc\Configuration` key, in the existing read | yes | admin of the CA host | widen D11 |
| Policy and exit module files (MR-06) | the module's COM registration on the CA host | yes. Where to get its installer: **checklist** | admin | widen D11 |
| Database and log location, size, free disk (MR-13) | `DBDirectory`, `DBLogDirectory` from the registry; size of the files in those two folders and free space (filtered CIM queries) | yes | admin of the CA host | widen D11 |
| CAPolicy.inf **present** (MR-07) | one CIM file query for `<Windows>\CAPolicy.inf` | yes | admin of the CA host | widen D11 |
| CAPolicy.inf **content** | read the file directly when the run is on the CA host | **not remotely**: it needs the administrative share, which security tools watch closely. Remote run: **checklist** ("copy this file"), which is also what the runbook does | admin, local | yes, for the local read |
| Installed role services (MR-08) | the installed AD CS and IIS role services of the chosen server (`Win32_ServerFeature`) | yes | admin of that server | new |
| IIS application, pool and binding as facts (Web roles) | the existing IIS reader, for the chosen server, stored in the inventory | yes | admin of that server | widen D31 (CA hosts; no failing address needed) |
| OCSP revocation configurations (MR-11) | the Online Responder's configuration keys: names, CA configuration, CRL addresses, signing template. Never provider passwords (rule 7) | yes | admin of the responder | new |
| NDES configured service account (MR-10) | the owner of the running worker process of the SCEP pool. **Not** the IIS pool object: it can carry the pool password (rule 7) | yes; pool not running: Unresolved | admin of the NDES host | widen D31 |
| Intune connector on the NDES host (MR-10) | the connector's service, by name, on that host. Which cloud profiles point at it: **checklist** | yes | admin of the NDES host | new |
| Publishing shares and rights (Publishing paths; MR-15) | the share and folder permissions of the targets named in the CA's publication URLs, on the named hosts only | yes; depends on the tokens read above | admin of the CA and web hosts | new |
| Latest expiry per address (Certificates in use; MR-01) | no new read: upper bound = latest expiry the CA can have issued (CA certificate, or `LatestValidNotAfter` with the opt-in reader), applied to every address of that CA, marked **Inferred** | yes | user; CA database | none |
| Cross-forest use (MR-09) | with the opt-in reader, requester domains that are not in this forest (Inferred). Otherwise **checklist** | partly | CA database | none |
| Network paths and the new address (Network paths; MR-19) | none: reachability from another subnet can only be tested from it, and the new server does not exist | **cannot be filled: checklist** (run the health check on a client of each subnet after the move; the before/after comparison covers it) | | |
| Consumers outside the PKI (MR-20) | none: finding them means scanning the estate | **cannot be filled: checklist** (by design) | | |

### Cannot be filled within the rules (shown as checklist items)
1. Network paths from other client subnets, and to the planned new address (section 6 "Network paths"; MR-19).
2. Consumers outside the PKI (section 6 "Consumers outside the PKI"; MR-20).

Parts of otherwise fillable rows that are also checklist items: CAPolicy.inf content on a remote run; a custom module's installer;
the cloud profiles behind an Intune connector; cross-forest use without the issued-certificate reader; which addresses older
certificates carry.

## 5. What MIG-1 needs first

1. **Owner decision:** widen D11 to the extra CA-side values (periods, publication URLs with tokens, exit modules, database and log
   location and size, CAPolicy.inf presence). Without it MR-07 and MR-13 are checklist items and the runbook is full of `<UNRESOLVED>`.
2. A migration fact model with the five evidence states, built from the existing inventory and graph; every unread value is
   Inaccessible with the right it needs, or Unresolved.
3. Address classification: names the host, uses an alias of it, serverless LDAP, or elsewhere (derived from leads and host identity),
   with the Inferred latest expiry per CA.
4. A way to pick an offline root (a CA with no host name) as well as a server.
5. An engine-side before/after comparison (CA name and keys, addresses, roles, AD objects); today's comparison is window code and
   compares findings.
6. A statement in the plan that network paths are tested from this computer only (design section 6 should not promise "which client
   subnets").

MR-01, MR-02, MR-14, MR-16, MR-17 and MR-18, the rules the design gives MIG-1, can all start from what is read today.
