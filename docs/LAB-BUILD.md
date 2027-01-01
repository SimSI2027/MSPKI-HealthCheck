# Lab build guide: the second hierarchy, enrollment services, the second tree and the forest trust

Built in session NIGHT-1 (2026-11-29/30) under owner decision D7. Generic names from `docs/NAMING.md`: `root-ca02` (the offline root
host), `Example-Root-CA2` (its CA name), `web01` (the PKI web server, also the computer the tool runs on), `pki.corp.example.test`
(the publication alias), `dc01`, `corp.example.test`. The legacy hierarchy (`Example-Root-CA`, `Example-Sub-CA`) is not touched by
this build and keeps its LDAP-only AIA/CDP as a permanent real fault. Real names, logs and copies are kept outside the repository.

## 1. What was built

| Piece | State |
|---|---|
| `root-ca02` | Windows Server 2025, workgroup (not domain-joined), no default gateway, no DNS server. Reached only from `web01` with PowerShell remoting (WinRM over HTTP with Negotiate, the host's local Administrator; `web01` lists its IP address in the WinRM client's TrustedHosts). Shut down once the sub CA ran, as an offline root is (section 7.9). |
| `Example-Root-CA2` | Standalone Root CA, RSA 4096 in the Microsoft Software Key Storage Provider, SHA-256, 20 years (2026-11-30 to 2046-11-30). Its own certificate holds only Key Usage, Basic Constraints, Subject Key Identifier and CA Version: **no CDP and no AIA**. |
| CRL | Base CRL every 26 weeks (next update about 183 days after publication, with the CA's default overlap). No delta CRL. |
| Issued CA certificates | 10 years. CDP and AIA in issued certificates: HTTP first (`http://pki.corp.example.test/pki/...`), then LDAP (the Configuration partition). |
| Directory naming | `DSConfigDN` and `DSDomainDN` set to the forest's Configuration partition and domain, so the LDAP addresses written into issued certificates are complete although the CA is not domain-joined. |
| Auditing | The CA audits all seven event groups (`AuditFilter` = 127) and the "Certification Services" audit subcategory logs success and failure. |
| Publication point on `web01` | A new virtual directory `/pki` under the existing default web site, physical folder `C:\PKI`: anonymous access only, plain HTTP, Windows sign-in off, double escaping allowed, directory listing off, `.crt` served as `application/pkix-cert` and `.crl` as `application/pkix-crl` (RFC 2585). Folder rights: administrators and SYSTEM full, users and the anonymous web identity read only. No existing site, binding or certificate was changed. |
| DNS | `pki.corp.example.test`: a CNAME to `web01`. |
| AD | The root certificate in Certification Authorities and AIA; its CRL under `CDP\root-ca02`. Domain computers trust the root after their next policy refresh. |

## 2. Every setting and why

Sources (paraphrased, not copied): Microsoft Learn, "Prepare the CAPolicy.inf File" (section meanings, empty CDP/AIA sections for a
root, `LoadDefaultTemplates`, `AlternateSignatureAlgorithm`); Microsoft Learn, "Test Lab Guide: Deploying an AD CS Two-Tier PKI
Hierarchy" (offline standalone root, `DSConfigDN`, delta CRLs off on an offline root, LDAP and HTTP entries in the publication lists);
Microsoft Learn, "PKI design considerations using Active Directory Certificate Services" (HTTP reachable by every client, plan the
URLs before the first certificate is issued); RFC 2585 (MIME types). Dates of access: 2026-11-30.

| Setting | Value | Why |
|---|---|---|
| `CAPolicy.inf` written before setup | in `%windir%` | Setup reads it only while the CA is installed or renewed; written later it has no effect on the root certificate. |
| `[CRLDistributionPoint]`, `[AuthorityInformationAccess]` empty | no CDP/AIA in the root certificate | Nothing checks the revocation of a self-signed root, and a root has no issuer to point to. An address in the root certificate would only be a dead link to maintain for 20 years. |
| `RenewalKeyLength=4096`, `RenewalValidityPeriodUnits=20` years | | The renewal keeps the strength and lifetime of the first certificate. |
| `CRLPeriodUnits=26` weeks, `CRLDeltaPeriodUnits=0` | | The root is switched on only to sign a subordinate CA certificate or a new CRL. A long base CRL keeps the issuing CA working between those ceremonies; a delta CRL would expire within days while the root is off. |
| `LoadDefaultTemplates=0` | | A standalone CA does not use templates; it keeps the setting explicit. |
| `AlternateSignatureAlgorithm=0` | PKCS#1 v1.5 | The widest support among clients and devices (NDES, network gear); RSASSA-PSS buys nothing here. |
| RSA 4096, SHA-256, Software KSP | | Current strength for a 20-year root; a KSP (not a legacy CSP) allows modern algorithms. No HSM in this lab: the key is protected by the VM being offline. |
| CA validity 20 years | | Long enough to outlive two generations of 10-year issuing CAs. |
| `ValidityPeriodUnits=10` years | for issued CA certificates | An issuing CA certificate must end before its root's; 10 years leaves room for renewal at half life. |
| CDP list | `1:` local file; `2:` HTTP; `2:` LDAP | HTTP first: every client (domain-joined or not) can reach it, and it is quick to fail over. LDAP second, as Microsoft's test lab guide does, for domain clients when the web server is down. The offline root cannot publish to LDAP itself (flag 1 is not set): the CRL is copied there by hand (section 3). No IDP or "freshest CRL" flags: there is no delta CRL. |
| AIA list | `1:` local file; `2:` HTTP; `2:` LDAP | Same reasoning; clients build the chain from the first address that answers. |
| `DSConfigDN`, `DSDomainDN` | the forest's Configuration partition and domain | A workgroup CA cannot look these up. Without them the `%6` part of the LDAP addresses stays empty and issued certificates would name an unusable LDAP address. |
| `AuditFilter=127` and the audit subcategory | | Both are needed: the CA decides what to audit, Windows decides whether the Security log records it. Every ceremony is then visible. |
| HTTP, not HTTPS, for CRLs and certificates | | Revocation checking over HTTPS would need revocation checking of the web certificate first (a loop). CRLs and CA certificates are signed, so they need no transport protection. |
| `allowDoubleEscaping` on `/pki` | | Delta CRL names contain `+`; IIS request filtering rejects them otherwise. Not needed by the root (no delta) but by the issuing CA that will publish here. |
| Anonymous only, no Windows sign-in | | Any client must fetch without credentials; offering sign-in on a publication point only invites relay. |
| A DNS alias, not the host name | | The URL in every issued certificate must outlive the web server; moving it later needs only a DNS change. |

## 3. How to repeat it

1. On `root-ca02` (local Administrator): check the clock against the domain (`w32tm /query /status`; in Hyper-V the integration
   service keeps it right) before setup, because the certificate's start date comes from it.
2. Write `%windir%\CAPolicy.inf` with the `[Certsrv_Server]` values of section 2 and the two empty sections.
3. `Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`, then
   `Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName <name> -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -KeyLength 4096 -HashAlgorithmName SHA256 -ValidityPeriod Years -ValidityPeriodUnits 20`.
4. Set the CA registry values with `certutil -setreg`: `CA\DSConfigDN`, `CA\DSDomainDN`, `CA\CRLPeriod Weeks`, `CA\CRLPeriodUnits 26`,
   `CA\CRLDeltaPeriodUnits 0`, `CA\ValidityPeriod Years`, `CA\ValidityPeriodUnits 10`, `CA\CRLPublicationURLs` and
   `CA\CACertPublicationURLs` (the lists of section 2), `CA\AuditFilter 127`; then
   `auditpol /set /subcategory:"Certification Services" /success:enable /failure:enable`.
5. Restart the CA service, wait until `certutil -ping` answers, and publish a CRL (`certutil -crl`).
6. On `web01`: back up the IIS configuration (`appcmd add backup <name>`), create `C:\PKI` with read-only rights for users, add the
   virtual directory `/pki` and set, for that location only: anonymous on, Windows sign-in off, `sslFlags` None, `allowDoubleEscaping`
   true, directory listing off, `.crt` as `application/pkix-cert` (remove the inherited mapping first).
7. On the DNS server: CNAME `pki` to `web01`.
8. Copy the root certificate and CRL from `root-ca02` (`%windir%\System32\CertSrv\CertEnroll`) to `C:\PKI` under the file names that
   the URL lists produce (`<CA name>.crt`, `<CA name>.crl`).
9. As an Enterprise Admin: `certutil -dspublish -f <root>.crt RootCA` and `certutil -dspublish -f <root>.crl <root host name>`.

## 4. How to verify it

| Check | Expected (measured 2026-11-30) |
|---|---|
| Root certificate | RSA 4096, sha256RSA, 20 years, extensions: Key Usage, Basic Constraints, Subject Key Identifier, CA Version only |
| CRL | issuer is the root, CRL number 2, next update 26 weeks plus the overlap, no delta |
| `certutil -getreg CA\CRLPublicationURLs` / `CACertPublicationURLs` | the three entries each, HTTP before LDAP |
| `certutil -getreg CA\AuditFilter`; `auditpol /get /subcategory:"Certification Services"` | 127; Success and Failure |
| Anonymous GET (no proxy) of both files under `/pki` | 200, `application/pkix-cert` and `application/pkix-crl`, bytes equal to the CA's files |
| `certutil -verify <downloaded CRL> <root certificate>` | "CRL signature is valid" |
| AD | the root's object in Certification Authorities and AIA (one certificate each), its CRL object under `CDP\root-ca02` |
| A domain computer after `gpupdate /target:computer /force` | the root is in the enterprise Root store and its chain builds |
| The product (administrator and standard user) | the root is listed as a standalone root (current generation), chain Pass, the AD CRL read and "CRL of the offline root lasts 183 days" Pass; nothing claims the HTTP point was checked (no certificate names it yet) |

## 5. Not done here (later sessions)

- ~~Back up the root's key and database~~: done in session FIX-2 (kept privately, outside the repository; owner decision D17).
- ~~Build the new sub CA~~: done in session BUILD-2, section 7.
- Taking the root offline: section 7.9.

## 6. Online Responder (OCSP) for the legacy issuing CA (session FIX-2, 2026-11-30)

Owner-approved build (FIX-2 C1). It turns the responder that was installed on `root-ca01` but never configured (fault d1, S-04) into a
working one for `Example-Sub-CA`. Generic names as in `docs/NAMING.md`.

**What was set, and why**

| Where | Setting | Why |
|---|---|---|
| AD, Certificate Templates | New template `Example-OCSPResponseSigning`: an exact copy of the standard **OCSP Response Signing** template (schema 3, OCSP Signing EKU, `id-pkix-ocsp-nocheck`, two-week validity, key in the machine store), with Enroll and Autoenroll for the computer account of `root-ca01` | The responder enrolls and renews its own signing certificate. Microsoft's procedure grants these rights on the standard template; the lab rule "never modify a pre-existing template" asks for a copy instead. A schema 3 copy keeps every setting of the standard one |
| `Example-Sub-CA` | The new template is published on the CA | Only a published template can be issued |
| `Example-Sub-CA` (`CACertPublicationURLs`) | One more entry `32:http://root-ca01.corp.example.test/ocsp` (flag 32 = put it in the OCSP part of the AIA extension); CA service restarted | Certificates issued from now on name the responder; clients ask it before downloading CRLs |
| `root-ca01`, Online Responder | Revocation configuration `Example-Sub-CA`: the CA certificate of `Example-Sub-CA`; CA `sub-ca01\Example-Sub-CA`; signing template `Example-OCSPResponseSigning`; signing flags 0x29D (automatic selection, enroll and renew automatically, signer must be issued by the CA, responder ID by name, silent); hash SHA-256; revocation provider = Microsoft CRL provider with the CA's base and delta CRL **LDAP** addresses; CRL refresh 15 minutes | The responder answers from the CA's own CRLs. LDAP because the legacy CAs publish only there (fault b, kept on purpose by D7). The 15-minute refresh bounds how late a revocation shows up in OCSP answers |

**How it was done (in-box only).** Template copy and publication with `[ADSI]`; the CA's URL list with the registry provider over
PowerShell remoting and a restart of Certificate Services; the revocation configuration with the in-box COM objects
`CertAdm.OCSPAdmin` and `CertAdm.OCSPPropertyCollection` on `root-ca01` (they come with the Online Responder management tools).
Backups first: the responder's registry key and an IIS configuration backup on `root-ca01`; the CA configuration key and the AIA URL
list of `Example-Sub-CA`; the CA's template list.

**Verified.** The responder enrolled its own signing certificate at once (revocation configuration status 0). A new certificate from
the standard `WebServer` template carries the OCSP address; `certutil -verify -urlfetch` reports "Verified OCSP" for it. The
certificate was then revoked and the CRLs published (both base and delta CRL in AD list it). **Explained in BUILD-2 (D1):** ten minutes later, after two
restarts of the responder service and a chain-cache resync on its host, the responder still answered "good" for it. Cause, proven: the
responder keeps each signed answer in a response cache inside the IIS worker of `/ocsp` until the answer's next update (the base CRL's,
two weeks), also after it loads a newer CRL, and a service restart does not clear it; recycling the `OCSPISAPIAppPool` application pool
does (`docs/REMEDIATION-PLAYBOOK.md` RP-25). The test certificate and its key were deleted.

**How to undo it.** On `root-ca01`: delete the revocation configuration (Online Responder Management, or `OCSPAdmin`
`DeleteCAConfiguration` + `SetConfiguration`), then delete the OCSP signing certificate from the computer store (or import the saved
registry key and restart the responder). On `sub-ca01`: remove the `32:http://.../ocsp` entry from `CACertPublicationURLs` (or import
the saved configuration key) and restart Certificate Services. In AD: unpublish `Example-OCSPResponseSigning` from `Example-Sub-CA`,
delete the template object, and revoke the signing certificates it issued. Certificates issued while the entry was there keep naming
the responder; clients fall back to the CRL when it does not answer.

## 7. The sub CA under the offline root (session BUILD-2, 2026-11-30)

Owner-approved build (BUILD-2 Part B). It completes the second hierarchy: `Example-Root-CA2` (offline, on `root-ca02`) signs one
**Enterprise Subordinate CA**, `Example-Sub-CA2` on `sub-ca02` (Windows Server 2025, domain-joined, no other role). The owner chose
learner-friendly names (decision D18): an "offline root CA" and a "sub CA" under it. Every step below was run and verified in the lab;
the commands use the generic names.

Sources (paraphrased, not copied; read 2026-11-30): Microsoft Learn, "Test Lab Guide: Deploying an AD CS Two-Tier PKI Hierarchy"
(CAPolicy.inf for the subordinate, `LoadDefaultTemplates=0`, the request carried to the offline root, AIA/CDP configured after
installation); Microsoft Learn, "Securing PKI: Planning a CA Hierarchy" and "Server Certificate Deployment Planning" (a path length
constraint of 0 on an issuing CA that only signs end-entity certificates; the constraint is fixed when the certificate is issued);
Microsoft Learn, "Revoke certificates and publish CRLs in AD CS" (`CRLPublicationURLs` flags, delta CRL names with `+`, publication to a
file share the CA can write to, base and delta CRL roles); Microsoft Learn, "Certification Authority Guidance" (IIS double escaping for
delta CRLs); NIST SP 800-57 Part 1 and SP 800-131A (RSA 2048 acceptable only up to 2030).

### 7.1 What was built

| Piece | State |
|---|---|
| `sub-ca02` | Enterprise Subordinate CA `Example-Sub-CA2`, RSA 4096 in the Microsoft Software Key Storage Provider, SHA-256. Certificate from `Example-Root-CA2`: 10 years (2026-11-30 to 2036-11-30), **Path Length Constraint = 0** (critical Basic Constraints), CDP and AIA naming HTTP on the alias first, then LDAP |
| Its publication lists | CRL: local file (base + delta), the file share on `web01` (base + delta), `http://pki.corp.example.test/pki/<CA name><+>.crl` (in certificates and as "freshest CRL"), LDAP (published by the CA, in certificates). CA certificate: local file, the share, HTTP on the alias, LDAP |
| CRL timing | Base CRL every week, valid 48 hours longer (overlap); delta CRL every day, valid 12 hours longer |
| Issued certificates | at most 2 years (`ValidityPeriodUnits`); the templates below ask for 1 year |
| Auditing | CA audit filter 127 (all seven groups) and the Windows "Certification Services" audit subcategory (success and failure) |
| Normal-user access | The host's "Certificate Service DCOM Access" group holds Authenticated Users and both machine-wide DCOM limits carry that group (what setup writes); the CA's own security gives Authenticated Users "Request certificates" only |
| Publishing share on `web01` | Hidden share `PKI$` on `C:\PKI` (the folder IIS serves as `/pki`). Share right **Change only for the computer account of `sub-ca02`** (administrators: Read); NTFS Modify for the same account; one inbound firewall rule on `web01` allows SMB (TCP 445) from `sub-ca02`'s address only |
| Templates (copies, published on `Example-Sub-CA2` only) | `Example-TLSWebServer`, `Example-ComputerAuth`, `Example-UserAuth` (7.5) |
| AD | `Example-Sub-CA2` in Enrollment Services, AIA, KRA and NTAuth; its CDP container with base and delta CRL |

### 7.2 Every setting and why (and what goes wrong without it)

| Setting | Why | Without it |
|---|---|---|
| `CAPolicy.inf` in `%windir%` **before** setup | Setup reads it only while installing or renewing | The settings below are silently not used |
| `[BasicConstraintsExtension] PathLength=0`, `Critical=Yes` | This CA signs only users, computers and web servers, never another CA. The constraint travels in its certificate, so every client enforces it | A stolen sub CA key could create a hidden "sub-sub CA" that clients trust. Check: the issued certificate must show `Path Length Constraint=0` (the offline root honoured the request's extension; Microsoft also allows setting `CAPathLength` on the parent instead) |
| `LoadDefaultTemplates=0` | An Enterprise CA otherwise publishes about ten default templates at install, some enrollable by every user | Templates nobody chose are live from minute one. Side effect to expect: until the first template is published the CA logs event 44 ("policy module ... no valid certificate templates") at each start |
| RSA 4096, SHA-256, Software KSP | The certificate lives to 2036; RSA 2048 counts as adequate only to 2030. 4096 matches the root and every client supports it; SHA-256 is universally supported. A KSP (not a legacy CSP) allows modern algorithms | A 2048-bit key would need an early re-key before 2030 |
| `AlternateSignatureAlgorithm=0` | PKCS#1 v1.5 signatures, the widest client support | Some devices fail to validate RSASSA-PSS |
| `RenewalKeyLength=4096` | A renewal keeps the strength | Renewal falls back to a default key size |
| CRL period 1 week + 48 h overlap; delta 1 day + 12 h | Revocations reach clients within a day (delta) while the base stays small to download weekly; the overlap gives two days to repair a failed weekly publication before clients see an expired CRL | Too short: every hiccup breaks revocation checking. Too long: a revoked certificate keeps working for weeks |
| CDP list order: file, share, HTTP, LDAP | Only HTTP and LDAP are written into certificates (flag 2), HTTP first: every client can reach it, domain-joined or not, and an unreachable HTTP address fails fast | LDAP only (the legacy CAs' permanent fault): non-domain clients and devices cannot check revocation |
| Flag 4 on the HTTP CRL address | Puts the delta CRL's address into the base CRL ("freshest CRL") | Clients never find the delta CRL; revocations show up a week late |
| Flag 65 on the share | The CA itself writes base (1) and delta (64) CRLs to the web folder at every publication | Someone has to copy files by hand or by a task; the web copy goes stale (scenario C5) |
| The share writable only by the CA's computer account | The CA service runs as Local System, which reaches the network as the computer account. Nobody else needs write access | Anyone with write access could replace a CRL file with an older, still validly signed CRL and hide a revocation until it expires |
| `ValidityPeriodUnits=2` years | A ceiling for anything this CA issues; templates set the actual lifetime | A template with a long lifetime would get it |
| `AuditFilter=127` + audit subcategory | The CA decides what to audit, Windows decides whether the Security log keeps it | No record of who issued, revoked or changed the CA |
| DCOM access group + limits | Normal users reach the CA over DCOM (enrolment, and this tool's CA read) only through that group | Users get "access denied" or RPC errors on enrolment (the legacy root's fault S-02) |

### 7.3 How it was done (repeatable)

1. On `sub-ca02` (domain admin): write `%windir%\CAPolicy.inf`:
   ```
   [Version]
   Signature="$Windows NT$"
   [BasicConstraintsExtension]
   PathLength=0
   Critical=Yes
   [Certsrv_Server]
   RenewalKeyLength=4096
   LoadDefaultTemplates=0
   AlternateSignatureAlgorithm=0
   CRLPeriod=Weeks
   CRLPeriodUnits=1
   CRLDeltaPeriod=Days
   CRLDeltaPeriodUnits=1
   ```
2. `Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`, then
   `Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName <name> -KeyLength 4096 -HashAlgorithmName SHA256 -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -OutputCertRequestFile C:\LabCA\<name>.req`
   (an Enterprise Admin; over PowerShell remoting pass `-Credential`, because setup writes to AD from the CA host and a remoting
   session cannot pass your sign-in on: the "second hop"). The CA stays stopped: "installation is incomplete" is expected.
3. **The ceremony.** Carry the `.req` file to the offline root. In the lab it went over PowerShell remoting (`Copy-Item -ToSession`);
   **a real company uses removable media** (a dedicated USB stick, kept with the root), because an offline root has no network at all.
   On `root-ca02`: `certreq -submit -config "<root host>\<root CA name>" <name>.req` (a standalone root holds every request as pending),
   check the request, `certutil -resubmit <RequestId>` (issue), `certreq -retrieve <RequestId> <name>.crt`. Check the certificate:
   10 years, `Path Length Constraint=0`, CDP and AIA naming the HTTP alias first.
4. Carry the `.crt` back and install it. `certutil -installcert <name>.crt` also writes to AD, so it fails over remoting
   (`0x800704dc`, second hop); in a temporary task it hung on an invisible prompt and, once stopped, could not be repeated
   (`0x8007000d`: the key had already left the request store). What worked, and is the cleaner way: remove the half-finished
   configuration (`Uninstall-AdcsCertificationAuthority -Force`; the key and certificate stay in the computer store) and run setup
   again re-using the issued certificate:
   `Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CertificateID <thumbprint> -Credential <Enterprise Admin>`.
   The CA then starts, writes itself to Enrollment Services, AIA and NTAuth, and publishes its first CRLs.
5. On `web01`: `icacls C:\PKI /grant "<DOMAIN>\<sub CA host>$:(OI)(CI)M"`;
   `New-SmbShare -Name 'PKI$' -Path C:\PKI -ChangeAccess '<DOMAIN>\<sub CA host>$' -ReadAccess 'BUILTIN\Administrators'`;
   `New-NetFirewallRule -DisplayName '<name>' -Direction Inbound -Protocol TCP -LocalPort 445 -RemoteAddress <sub CA address> -Profile Domain -Action Allow`.
6. On `sub-ca02`: set the two URL lists **as multi-string values** (one entry per line). Careful: `certutil -setreg` with a PowerShell
   string that contains line breaks stores ONE entry, and the CA then logs events 65/66 "could not publish ... the directory name is
   invalid" with the whole list as one location. Use `Set-ItemProperty <CA config key> -Name CRLPublicationURLs -Type MultiString -Value @(...)`
   (or `Add-CACrlDistributionPoint` / `Add-CAAuthorityInformationAccess`):
   - `CRLPublicationURLs`: `65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl`, `65:\\web01.corp.example.test\PKI$\%3%8%9.crl`,
     `6:http://pki.corp.example.test/pki/%3%8%9.crl`, `79:ldap:///CN=%7%8,CN=%2,CN=CDP,CN=Public Key Services,CN=Services,%6%10`
   - `CACertPublicationURLs`: `1:C:\Windows\system32\CertSrv\CertEnroll\%1_%3%4.crt`, `1:\\web01.corp.example.test\PKI$\%3%4.crt`,
     `2:http://pki.corp.example.test/pki/%3%4.crt`, `3:ldap:///CN=%7,CN=AIA,CN=Public Key Services,CN=Services,%6%11`
   - `certutil -setreg CA\CRLOverlapPeriod Hours` / `CA\CRLOverlapUnits 48`; `CA\CRLDeltaOverlapPeriod Hours` / `CA\CRLDeltaOverlapUnits 12`;
     `CA\ValidityPeriod Years` / `CA\ValidityPeriodUnits 2`; `CA\AuditFilter 127`;
     `auditpol /set /subcategory:"Certification Services" /success:enable /failure:enable`.
   - `Restart-Service CertSvc`; wait until `certutil -ping` answers; `certutil -crl`.
   The CA writes its **CA certificate** file to file locations only at installation and renewal, so copy it to `C:\PKI\<name>.crt` once
   by hand (and again after every renewal). Copy the **DER** file the CA wrote to its `CertEnroll` folder, not the `.crt` that
   `certreq -retrieve` produced: that one is Base64 text (in the lab: 2796 bytes instead of 1992). Windows accepted the Base64 file, but
   RFC 5280 asks for DER at an HTTP AIA address and other clients may refuse it. The lab served it for an hour before this was
   noticed and corrected; the product did not notice it (B2-11).
7. Templates and publication (7.5), then a CA service restart.

### 7.4 How to verify it (measured 2026-11-30)

| Check | Expected |
|---|---|
| `certutil -dump <sub CA cert>` | issuer `Example-Root-CA2`, 10 years, RSA 4096, sha256RSA, `Path Length Constraint=0`, CDP/AIA HTTP then LDAP |
| `certutil -ping` on the CA; Application log | the CA answers; event 26 "started", no revocation error, no event 65/66 |
| Files on the share | `<name>.crl` and `<name>+.crl` appear with every `certutil -crl` |
| Anonymous GET (no proxy) of `<name>.crl`, `<name>+.crl` (also as `%2B`) and `<name>.crt` | 200, `application/pkix-crl` / `application/pkix-cert`, bytes equal to the CA's files |
| `certutil -verify -urlfetch <an issued certificate>` | every element fetched from `http://pki.corp.example.test/pki/...`: sub CA certificate, base CRL, delta CRL, root certificate, root CRL; "Leaf certificate revocation check passed" |
| AD | Enrollment Services, AIA, KRA objects for the CA; its CDP object with base and delta CRL; NTAuth one value more |
| The product, administrator and standard user | the new CA read by both accounts (DCOM access works); its AIA/CDP HTTP-first Pass; the web copy "serves the same base (and delta) CRL number as the CA"; chain Pass; CA-side settings (administrator) Pass with audit filter 127; template review 0 findings for the three new templates |

### 7.5 The templates (copies; nothing pre-existing was changed)

Each one is a schema 2 copy of a Microsoft template, with its own OID object (as the console's "Duplicate Template" writes), minimum key
size 2048, private key **not exportable**, 1 year with renewal in the last 6 weeks, no issuance policy, no authorised signatures, no
"no security extension" flag. Published on `Example-Sub-CA2` only; the legacy CAs' lists were not touched; no GPO was changed.

| Template | Copy of | Purpose (EKU) | Subject | Who may enrol | Why it is safe (no ESC pattern) |
|---|---|---|---|---|---|
| `Example-TLSWebServer` ("TLS Web Server") | Web Server | Server Authentication only | from the request (web site names are not in AD) | Domain Computers: Enroll | **CA manager approval** for every request (the manager checks the names); no client authentication, so a supplied name cannot be used to sign in (not ESC1/ESC2); no agent EKU (not ESC3); only administrators may change it (not ESC4); schema 2 (not ESC15) |
| `Example-ComputerAuth` ("Computer Authentication") | Workstation Authentication | Client Authentication | built from AD: the computer's DNS name (CN and SAN) | Domain Computers: Enroll, Autoenroll | the requester cannot choose the name |
| `Example-UserAuth` ("User Authentication") | User | Client Authentication | built from AD: directory path, UPN in the SAN | Domain Users: Enroll, Autoenroll | the requester cannot choose the name |

How: `[ADSI]` copy of the source's `pKI*`/`msPKI*` values, then the settings above; a new OID under the forest's template OID arc and
its `msPKI-Enterprise-Oid` object in `CN=OID`; Enroll/Autoenroll extended rights for the one group; the name added to the CA's
Enrollment Services `certificateTemplates`; CA service restarted (event 44 disappears).

### 7.6 Certificates issued (kept: the issued-certificate inventory needs real data)

| Template | To | How |
|---|---|---|
| `Example-ComputerAuth` | `web01` (computer store) | `Get-Certificate -Template <name> -CertStoreLocation Cert:\LocalMachine\My` |
| `Example-UserAuth` | `CORP\pki-admin` (user store) | the same in `Cert:\CurrentUser\My` |
| `Example-TLSWebServer` | `web01` (computer store; names `web01.corp.example.test`, `pki.corp.example.test`) | request pending, approved by the CA manager (`certutil -resubmit <id>` on the CA), retrieved with `Get-Certificate -Request`. **Not bound** to any web site |

### 7.7 What would go wrong, and how the lab proves it

The faults of BUILD-2 Part C were injected on exactly this build (the alias removed, a CRL file missing, a wrong content type, double
escaping off, the share no longer writable, the web site stopped, the CA service stopped, the CA certificate missing from AIA and from
NTAuth). Results and the proven fix scripts: `docs/SCENARIOS.md` section 3.3 and `docs/REMEDIATION-PLAYBOOK.md`.

### 7.8 How to undo it

1. Unpublish and delete the three templates and their OID objects; revoke the certificates they issued.
2. On `sub-ca02`: `Uninstall-AdcsCertificationAuthority -Force` (with `-Credential` of an Enterprise Admin over remoting), then
   `Uninstall-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`; remove `%windir%\CAPolicy.inf`.
3. In AD: delete the CA's objects in Enrollment Services, AIA, KRA and CDP, and its NTAuth value.
4. On `root-ca02`: revoke the sub CA certificate (`certutil -revoke <serial> 5` = cessation of operation), publish a new root CRL,
   copy it to `C:\PKI` and to AD (`certutil -dspublish -f`).
5. On `web01`: remove the share `PKI$`, the NTFS entry for the CA's computer account and the firewall rule; delete the sub CA's files
   in `C:\PKI`.

### 7.9 The offline root goes offline

Once the sub CA runs, `root-ca02` is shut down from inside Windows, as a real offline root is (BUILD-2 E2). Its CRL (CRL number 2) is
valid until **2027-05-31** (next update; the CA planned its next publication for 2027-05-30). Start it again:

- **before 2027-05-30**, to publish a new CRL (`certutil -crl`), then copy it to `C:\PKI` on `web01` and to AD
  (`certutil -dspublish -f <root>.crl <root host>`), and shut it down again. Put the date in a calendar with a reminder two weeks ahead:
  if the root CRL expires, every chain under `Example-Root-CA2` fails revocation checking;
- to sign another CA certificate (a new sub CA, or the renewal of `Example-Sub-CA2`, due at about half its life, around 2031);
- to revoke the sub CA certificate if its key is ever compromised.

## 8. The sub CA on the Online Responder (session FIX-4, 2026-12-01; owner-approved, kept)

Owner-approved build (LAB-NEEDS item 11). `Example-Sub-CA2` is now served by the existing Online Responder on `root-ca01`, and the
certificates it issues from now on name that responder. Generic names as in `docs/NAMING.md`.

**What was set, and why**

| Where | Setting | Why |
|---|---|---|
| AD, `Example-Sub-CA2` (Enrollment Services) | `Example-OCSPResponseSigning` (the copy built in section 6) added to the CA's template list | The responder enrolls its signing certificate for this CA from this CA; the computer account of `root-ca01` already had Enroll and Autoenroll on the template |
| `root-ca01`, Online Responder | Revocation configuration `Example-Sub-CA2`: the CA certificate of `Example-Sub-CA2`; CA `sub-ca02\Example-Sub-CA2`; signing template `Example-OCSPResponseSigning`; signing flags 0x29D (as in section 6); hash SHA-256; Microsoft CRL provider with the CA's base and delta CRL **HTTP** addresses on the `pki` alias; CRL refresh 15 minutes | HTTP addresses, not LDAP: the second hierarchy publishes over HTTP first, and the responder then reads exactly what non-domain clients read |
| `Example-Sub-CA2` (`CACertPublicationURLs`) | One more entry `32:http://root-ca01.corp.example.test/ocsp`, written as a multi-string value; CA service restarted | Certificates issued from now on carry the OCSP address in their AIA extension |

**How it was done (in-box only).** Backups first: the responder's registry key and an IIS configuration backup on `root-ca01`, the CA
configuration key of `Example-Sub-CA2`, its template list. The template list with `[ADSI]`; the revocation configuration with the in-box
COM objects `CertAdm.OCSPAdmin` and `CertAdm.OCSPPropertyCollection` on `root-ca01`; the URL list with the registry provider over
PowerShell remoting, then a restart of Certificate Services.

**What surprised us (both are now in the record).**
1. The new revocation configuration did not enroll its signing certificate on its own within a minute (error code 0x8009100e); a restart of
   the Online Responder service started the enrollment, and the configuration reported error code 0 with a signing certificate issued by
   `Example-Sub-CA2`.
2. The responder's IIS web proxy then still answered **"unauthorized"** for every serial number of the new CA, two minutes after the
   service had loaded the configuration. One recycle of the `OCSPISAPIAppPool` application pool made it answer. So: after adding a
   revocation configuration, recycle the responder's application pool once (or wait for its own refresh), then test.

**Verified (2026-12-01).** A new certificate from `Example-Sub-CA2` (template `Example-UserAuth`, requested by the administrator for
itself) carries `http://root-ca01.corp.example.test/ocsp`. The responder answered **good** for it (a direct OCSP request, and
`certutil -verify -urlfetch`: "Verified OCSP"). The certificate was then revoked and the CRLs published. After the responder's 15-minute CRL
refresh, a fresh serial number got the new CRL data while the test certificate still got the **cached "good"** produced before the
revocation (the cache behaviour found in BUILD-2, playbook RP-25); a Windows client accepted the revoked certificate. The RP-25 script
recycled the application pool and the answer became **revoked** (direct request and `certutil`: "Revoked OCSP"). The health check reports
the responder as working for `Example-Sub-CA2` (Pass) for both accounts. The test certificate was deleted with its key afterwards; its
revocation stays in the CA database and CRL, as revocations do.

**How to undo it.** On `root-ca01`: delete the revocation configuration `Example-Sub-CA2` (Online Responder Management, or `OCSPAdmin`
`DeleteCAConfiguration` + `SetConfiguration`) and the OCSP signing certificate it enrolled from the computer store; recycle the
responder's application pool. On `sub-ca02`: remove the `32:http://.../ocsp` entry from `CACertPublicationURLs` (or import the saved
configuration key) and restart Certificate Services. In AD: remove `Example-OCSPResponseSigning` from the template list of
`Example-Sub-CA2`. Certificates issued while the entry was there keep naming the responder; clients fall back to the CRL when it does not
answer.

## 9. Enrolment web services in front of the sub CA (session BUILD-3, 2026-12-01)

Owner-approved build (BUILD-3 Part B). One new server, `cepces01` (Windows Server 2025, domain-joined, no role before), carries both
the **Certificate Enrollment Policy Web Service** (CEP: tells a client which templates it may use and where to send requests) and the
**Certificate Enrollment Web Service** (CES: takes the request over HTTPS and passes it to the CA). Both front `Example-Sub-CA2` on
`sub-ca02`, the sub CA under the offline root, **not** the legacy `Example-Sub-CA`: the legacy hierarchy is to be migrated and retired
(D21), and new services must not add dependencies on it. Purpose: enrolment for computers and users of the second forest
(`partner.example.test`) across the forest boundary, and real data for the health check. The owner accepts both services on one host.
This section was written **before** the installation (the design), then completed with what the build showed.

### 9.1 Sources (read 2026-12-01; paraphrased, not copied)

- Microsoft Learn, "Certificate Enrollment Web Service overview" and "Certificate Enrollment Policy Web Service overview" (the two
  roles, the three authentication types, renewal-only mode, which clients each type suits).
- Microsoft Learn, "Configure the Certificate Enrollment Web Service role service" (service account, SPN, delegation to the CA's
  `HOST` and `rpcss` services: "Kerberos only" for Windows integrated authentication, "any authentication protocol" for client
  certificate authentication; the computer account instead when the pool runs as the built-in identity; key-based renewal).
- Microsoft Learn, "Configure Certificate Enrollment Web Service for certificate key-based renewal on a custom port", and the
  "Test Lab Guide: Demonstrating Certificate Key-Based Renewal" (Windows Server 2012 R2): the template needs CA certificate manager
  approval, "valid existing certificate" for re-enrolment and "allow key based renewal"; the CA needs the renew-on-behalf-of edit flag;
  CEP in key-based renewal mode returns only such templates and CES in that mode accepts only renewals; clients need Windows 8 /
  Server 2012 or later.
- Microsoft Learn, cmdlet references `Install-AdcsEnrollmentWebService` (`-AuthenticationType`, `-ServiceAccountName`,
  `-RenewalOnly`, `-AllowKeyBasedRenewal`) and `Install-AdcsEnrollmentPolicyWebService` (`-AuthenticationType`, `-KeyBasedRenewal`; it
  has no service account parameter).
- Microsoft Support KB5005413, "Mitigating NTLM relay attacks on Active Directory Certificate Services": Extended Protection for
  Authentication **Required** on the CES application in IIS **and** `extendedProtectionPolicy policyEnforcement="Always"` in the CES
  `web.config` binding; HTTP off; Require SSL (without it the Extended Protection setting has no effect); Kerberos instead of NTLM.
- Microsoft AskDS blog, "Enabling CEP and CES for enrolling non-domain joined computers for certificates", and the Windows Server
  2008 R2 article "Configuring Certificate Enrollment Web Services for Enrollment Across Forest Boundaries": Kerberos endpoints work
  across forests only with a two-way forest trust; user name and password works without a trust; the policy service reads templates
  from its own forest over LDAP.
- MS-WCCE (renewal on behalf of another subject: the request is authenticated by the key that signs it) and MS-CRTD
  (`msPKI-Enrollment-Flag` values).

### 9.2 Design decisions and why

| Decision | Why | What breaks without it |
|---|---|---|
| Both services on `cepces01`, not on the CA | A CA should run nothing that faces clients over the web; a web server is far more exposed than the CA's RPC interface. One host for both is a lab compromise the owner accepted | On the CA host, a web-facing flaw would be one step from the CA key |
| They front `Example-Sub-CA2` only | The legacy hierarchy is being retired (D21); its CDP/AIA are LDAP-only, which outside clients cannot reach anyway | Outside clients would get certificates whose revocation they cannot check |
| One DNS alias `enroll.corp.example.test` in every URL | The URLs live in the CA's directory object and in client policy for years; an alias lets the service move to another host by a DNS change | Moving the service means re-publishing URLs and reconfiguring every client |
| A domain user account `svc-cepces` runs every CEP and CES application pool | Kerberos needs the service ticket for `HTTP/enroll.corp.example.test` to be readable by the process that answers. One account for all pools means one SPN on one account; CES needs a domain account anyway to be delegated | With CEP on the built-in identity (the computer account) and CES on the domain account, one `HTTP/` name would need two owners: Kerberos then fails for one of them and the client falls back to NTLM, or fails |
| SPN `HTTP/enroll.corp.example.test` on `svc-cepces`, and nothing else | Clients ask for a ticket to the host name in the URL; no URL uses the server's own name, and `HOST/cepces01` stays on the computer account for remote administration | A missing SPN: Kerberos fails, the client falls back to NTLM (relay exposure) or fails; a duplicate SPN: the domain controller cannot pick an owner and Kerberos fails |
| Constrained delegation from `svc-cepces` to `HOST/sub-ca02` and `rpcss/sub-ca02` only, "use any authentication protocol" | CES passes each request to the CA **as the client** (the CA checks the template rights of the client, not of the web service). The CA is on another host, so CES must be allowed to act for the client there. Microsoft documents exactly these two services. "Any protocol" (protocol transition) is required for the certificate (key-based renewal) endpoint; Kerberos-only would serve the integrated endpoint alone | No delegation: every CES request fails at the CA (access denied), although CEP works |
| Endpoints: **Kerberos** (computers and users of this forest), **user name and password** (clients outside the forest), **client certificate with key-based renewal** (outside clients renew with the key they already hold) | The trust between the forests is one-way: the second forest trusts this one, so its users and computers cannot sign in here and Kerberos cannot serve them. A user name and password of an account in **this** forest needs no trust. Key-based renewal lets an outside computer renew without storing that password, which is what Microsoft built the feature for | Without the user-name endpoint the outside clients have no way in; without key-based renewal every renewal needs the password again (or an engineer) |
| A dedicated enrolment account `enroll-xforest`, in a dedicated group `Example-CrossForest-Enrollers`, the only group allowed to enrol on the cross-forest template | The user-name endpoint authenticates **this forest's** account; the template's subject comes from the request (the outside client's names are not in this directory), so who may ask must be tightly limited | Domain Users with "subject from the request" and client authentication is ESC1: any user could ask for a certificate naming an administrator |
| CA certificate manager approval on the cross-forest template; renewals approved by the valid existing certificate | A person checks every first request's names; Microsoft requires the approval for key-based renewal; a renewal re-uses the approved subject | Without approval the enrolment account alone decides the names in a certificate that can sign in |
| HTTPS only: no port 80 binding, Require SSL on every application, Extended Protection Required on the Windows-authentication applications, NTLM off for them (Negotiate:Kerberos) | KB5005413: Windows sign-in over a web endpoint can be relayed; Extended Protection binds the sign-in to this TLS channel, and Kerberos-only removes the NTLM relay path. The user-name endpoint sends a password, which must only ever travel inside TLS | An HTTP binding or optional Extended Protection reopens the relay path behind ESC8 |
| TLS certificate from `Example-TLSWebServer` (CA manager approval) naming `cepces01.corp.example.test` and `enroll.corp.example.test` | Clients connect to the alias; administrators sometimes test against the host name | A name not in the certificate: TLS fails before any enrolment |
| Windows Firewall: inbound TCP 443; remote administration as Windows ships it; the HTTP rule off | Only HTTPS is a service; WinRM stays for administration | An open port 80 invites a plain-HTTP binding to be added later without anyone noticing |
| IIS logs, notes, backups under `C:\CEP_CES\` | One place an engineer looks | Logs scattered under `inetpub` and `Windows\System32` |

**The risk this design accepts, stated plainly.** Delegation with protocol transition lets `svc-cepces` obtain a ticket to the CA
host's `HOST` service **as any user** who is not protected from delegation. Whoever controls `svc-cepces` (its password, or code
running in one of its application pools) can therefore act on `sub-ca02` as an administrator. Treat `svc-cepces` and `cepces01` as
part of the CA's security tier: a long random password (the lab uses its shared password), no interactive sign-in, administrators
of the CA in "Protected Users" or marked "sensitive and cannot be delegated" (a real company should do this; the lab's pre-existing
accounts are not changed), and `cepces01` managed like the CA. Microsoft's alternative is no delegation at all: CES on the CA host itself.

### 9.3 Endpoints (all on `https://enroll.corp.example.test`)

| Service | Path | Authentication | For |
|---|---|---|---|
| CEP | `/ADPolicyProvider_CEP_Kerberos/service.svc/CEP` | Windows integrated (Kerberos) | computers and users of this forest |
| CEP | `/ADPolicyProvider_CEP_UsernamePassword/service.svc/CEP` | user name and password | clients outside the forest |
| CEP | `/KeyBasedRenewal_ADPolicyProvider_CEP_Certificate/service.svc/CEP` (key-based renewal mode) | client certificate | renewal by an outside client with its current certificate |
| CES | `/Example-Sub-CA2_CES_Kerberos/service.svc/CES` | Windows integrated (Kerberos) | as above |
| CES | `/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES` | user name and password | as above |
| CES | `/Example-Sub-CA2_CES_Certificate/service.svc/CES` (renewal only, key-based renewal) | client certificate | as above |

The three CES addresses are published on `Example-Sub-CA2`'s Enrollment Services object (`msPKI-Enrollment-Servers`), where
Windows clients that use a CEP find them; the CEP addresses go into the clients' enrolment policy (Group Policy, or the local
policy of a single computer). Exact paths are confirmed after installation (9.4).

### 9.4 How it was built (repeatable; every step was run and verified in the lab)

Before anything: pre-checks on `cepces01` (BUILD-3 B1): PowerShell remoting with Kerberos works; the clock is within a millisecond of the
domain controller (the domain hierarchy is its time source); forward and reverse DNS records exist; the offline root is in the computer's
trusted roots and `Example-Sub-CA2` in its intermediate store (both arrive by Group Policy from AD); both CRLs and both CA certificates
download anonymously over HTTP from `pki.corp.example.test` with the right content types; `certutil -verify -urlfetch` of the sub CA
certificate builds and checks the chain. Nothing needed fixing. (Inside a remoting session the LDAP AIA fetch fails with "user name or
password is incorrect": a remoting session cannot pass your sign-in on to LDAP, the "second hop". It is not a fault of the server.)

1. **Service account** (a domain admin, on any management computer). An organisational unit for it (the lab puts it next to the NDES
   service account), then the account and its one SPN:
   ```
   New-ADUser -Name 'CEP CES Service' -SamAccountName svc-cepces -Path <OU> -AccountPassword <long random password> -Enabled $true `
       -PasswordNeverExpires $true -CannotChangePassword $true -Description 'Application pool identity of CEP and CES on cepces01'
   Set-ADUser svc-cepces -ServicePrincipalNames @{ Add = 'HTTP/enroll.corp.example.test' }
   setspn -Q HTTP/enroll.corp.example.test        # exactly one owner
   ```
   *Why not a group managed service account?* It would be better (Windows changes its password). The CES setup cmdlet takes a user name and
   password, and the lab keeps the style of its other service accounts; a production build should test a gMSA. *Never* add the SPN to the
   computer account as well: two owners of one SPN break Kerberos for both.
2. **DNS** (on the DNS server): an **A record** `enroll` → the address of `cepces01` (not a CNAME: some HTTP clients build the Kerberos
   service name from the canonical name of a CNAME, and the ticket would then be asked for `HTTP/cepces01`, which has no owner).
3. **TLS certificate** on `cepces01`, in the computer's store. The request is made **as the computer** (a temporary scheduled task as
   SYSTEM), because over remoting your own sign-in cannot reach the CA (second hop), and because the template grants Enroll to Domain
   Computers. INF file: `Subject = "CN=enroll.corp.example.test"`, `MachineKeySet = TRUE`, `Exportable = FALSE`, `KeyLength = 2048`,
   `ProviderName = "Microsoft RSA SChannel Cryptographic Provider"`, `ProviderType = 12`, a SAN extension with both names
   (`dns=enroll.corp.example.test&dns=cepces01.corp.example.test`) and `CertificateTemplate = Example-TLSWebServer`; then
   `certreq -new`, `certreq -submit -config "<CA host>\Example-Sub-CA2"`. The request waits (CA manager approval); a CA manager checks the
   two names (`certutil -view -restrict "RequestId=<n>"`) and issues it (`certutil -resubmit <n>`); `certreq -retrieve` and
   `certreq -accept -machine` install it. *What surprised us:* the template's provider list (copied from the legacy Web Server template) refused
   a key storage provider with `NTE_PROV_TYPE_NOT_DEF`; the SChannel provider is the one the template allows.
4. **Roles** on `cepces01`: `Install-WindowsFeature ADCS-Enroll-Web-Pol, ADCS-Enroll-Web-Svc -IncludeManagementTools` (adds IIS; no restart).
   Back up IIS first and after each stage: `appcmd add backup <name>`.
5. **The policy service, three times** (an Enterprise Admin's credential, because setup reads the forest's configuration):
   `Install-AdcsEnrollmentPolicyWebService -AuthenticationType Kerberos -SSLCertThumbprint <TLS thumbprint> -Credential <EA>`, the same with
   `-AuthenticationType UserName`, and with `-AuthenticationType Certificate -KeyBasedRenewal`. The three applications are
   `ADPolicyProvider_CEP_Kerberos`, `ADPolicyProvider_CEP_UsernamePassword` and `KeyBasedRenewal_ADPolicyProvider_CEP_Certificate`, all in
   the application pool `WSEnrollmentPolicyServer`.
6. **The enrolment service, three times.** First add `svc-cepces` to the local group **IIS_IUSRS** on `cepces01` (setup refuses otherwise:
   "the account is not a member of the local machine's IIS_IUSRS group"). Then
   `Install-AdcsEnrollmentWebService -CAConfig "sub-ca02.corp.example.test\Example-Sub-CA2" -AuthenticationType Kerberos -SSLCertThumbprint <t> -ServiceAccountName CORP\svc-cepces -ServiceAccountPassword <p> -Credential <EA>`.
   The next two (`-AuthenticationType UserName`, and `-AuthenticationType Certificate -RenewalOnly -AllowKeyBasedRenewal`) must be run
   **without** the service-account parameters: they join the existing pool `WSEnrollmentServer` (with them setup fails: "the application pool
   already exists"). Setup also **publishes** each CES address on the CA's Enrollment Services object (`msPKI-Enrollment-Servers`).
7. **One identity for both pools.** Setup leaves the policy pool on the built-in identity; set `WSEnrollmentPolicyServer` to
   `CORP\svc-cepces` too (IIS Manager > Application Pools > Advanced Settings > Identity, or `Set-ItemProperty IIS:\AppPools\WSEnrollmentPolicyServer -Name processModel -Value @{ userName = ...; password = ...; identityType = 3 }`).
8. **Addresses on the alias.** Setup writes the server's own name into every address. Change the `URI` value in the six `web.config`
   files under `%windir%\SystemData\CEP\` and `\CES\` (keep a copy of each), and rewrite the three `msPKI-Enrollment-Servers` values of the
   CA's Enrollment Services object with the alias (each value is: priority, authentication type 2 = Kerberos / 4 = user name / 8 = client
   certificate, renewal only 0/1, URL, key-based renewal 0/1, one per line).
9. **Delegation** (a domain admin): on `svc-cepces`, Delegation tab > "Trust this user for delegation to specified services only" > "Use any
   authentication protocol" > add the CA's computer `sub-ca02` > services **HOST** and **rpcss** (PowerShell: `msDS-AllowedToDelegateTo` with
   `HOST/sub-ca02`, `HOST/sub-ca02.corp.example.test`, `rpcss/sub-ca02`, `rpcss/sub-ca02.corp.example.test`, and
   `Set-ADAccountControl svc-cepces -TrustedToAuthForDelegation $true`). Nothing else: no unconstrained delegation, no other service.
10. **Hardening** (9.5).
11. **The cross-forest template and its account** (9.6), then the **key-based renewal** settings on the CA:
    `certutil -setreg policy\EditFlags +EDITF_ENABLERENEWONBEHALFOF` and a restart of Certificate Services (back up the policy module key first),
    and **Read + Request certificates** for `svc-cepces` in the CA's security (CA console > Properties > Security). Then **recycle**
    `WSEnrollmentServer`: the renewal-only service reads the CA's configuration **as itself** and remembers the failure until it restarts
    (event 8 in `Microsoft-Windows-EnrollmentWebService/Admin`: "cannot read the version or the configuration flags ... grant Read permission").

### 9.5 Hardening: every setting and why

| Setting | Value | Why | Without it |
|---|---|---|---|
| Site bindings | HTTPS 443 only, with the TLS certificate; the port 80 binding removed | Nothing here may be reached without TLS: the user-name endpoint receives passwords | A plain HTTP binding exposes passwords and Windows sign-in to relay |
| Require SSL on every application | set by setup (`sslFlags` Ssl, Ssl128; the two certificate applications also `SslNegotiateCert, SslRequireCert`) | Without it Extended Protection has no effect (KB5005413) | The relay protection is switched off without anyone noticing |
| Extended Protection on the two Kerberos applications | `extendedProtection tokenChecking="Require"` in IIS **and** `extendedProtectionPolicy policyEnforcement="Always"` in their `web.config` binding | Binds the Windows sign-in to this TLS connection, so a sign-in captured elsewhere cannot be replayed here (ESC8-style relay) | A relayed sign-in can enrol a certificate as its victim |
| Windows authentication providers on the Kerberos applications | `Negotiate:Kerberos` only (setup writes `Negotiate`, which falls back to NTLM) | NTLM is the relay protocol; computers and users of this forest can always use Kerberos | NTLM fallback hides a broken SPN and reopens relay |
| Kernel-mode authentication | off on the Kerberos applications (setup's default on Windows Server 2025) | The ticket is then decrypted by the pool identity (`svc-cepces`), which owns the SPN | With kernel mode on, the computer account decrypts and the alias's tickets (made for `svc-cepces`) fail |
| Windows Firewall | "World Wide Web Services (HTTPS Traffic-In)" on; "(HTTP Traffic-In)" and "(QUIC Traffic-In)" off; remote management unchanged | Only TCP 443 is a service | An HTTP rule left on invites a plain binding later |
| TLS versions | TLS 1.2 and 1.3 only (Windows Server 2025's default; TLS 1.0 and 1.1 are refused) | Measured with a handshake per version; nothing had to be changed | |
| Logs | IIS W3C logs in `C:\CEP_CES\Logs\IIS` with host, sub-status, Win32 status, time taken and protocol version; failed-request logs in `C:\CEP_CES\Logs\FailedReq`; the CAPI2 operational log on (20 MB); the two service logs `Microsoft-Windows-EnrollmentWebService/Admin` and `...EnrollmentPolicyWebService/Admin` (on by default) | `cs-username` shows who enrolled, `sc-win32-status` why a request failed; CAPI2 explains chain and revocation failures | A failed enrolment leaves no trace an engineer can follow |
| Auditing | "Logon" and "Special Logon" success and failure, "Account Lockout" failure (`auditpol`, backup in `C:\CEP_CES\Backup\auditpol-before.csv`) | Every sign-in at the user-name endpoint is a logon on this host; a guessing attack shows as failures and lockouts | Password guessing against the enrolment account goes unseen |
| Directory browsing | off (explicit) | | |

### 9.6 The cross-forest template and its account

`Example-CrossForestAuth` ("Cross-Forest Authentication"): a **new** schema 2 template (the settings of the Workstation Authentication
template copied into a new object with its own OID; nothing pre-existing was changed), published on `Example-Sub-CA2` only.

| Setting | Value | Why |
|---|---|---|
| Purpose | Client Authentication and Server Authentication; key usage digital signature + key encipherment | An outside computer proves itself to services here and can serve TLS |
| Subject | **supplied in the request** (`msPKI-Certificate-Name-Flag` 0x1), and a renewal re-uses the subject of the existing certificate (0x8) | The outside computer's names are not in this directory, so they cannot be built from AD |
| Issuance | **CA certificate manager approval** (`msPKI-Enrollment-Flag` 0x2); re-enrolment approved by a **valid existing certificate** (0x40); **key-based renewal allowed** (0x10000) | A person checks every first request's names. Microsoft requires the approval for key-based renewal; a renewal can only keep the approved subject |
| Who may enrol | **Read + Enroll for `Example-CrossForest-Enrollers` only**, a group with one member, `enroll-xforest` | The supplied subject plus client authentication would be ESC1 with a broad group; here it is guarded twice (approval and a one-member group) |
| `enroll-xforest` | a user account, password never expires, **may sign in only on `cepces01`** (`userWorkstations`) | Its password is shared with outside clients; it is worthless anywhere but at the enrolment endpoint |
| Key | not exportable, at least 2048 bits; 1 year, renewal in the last 6 weeks | |

The product's template review reports nothing for this template (no ESC pattern), see Part C of `docs/SCENARIOS.md` §3.6.

### 9.7 How it was proven (2026-12-01)

| Proof | How | Result |
|---|---|---|
| Kerberos, user | `Get-Certificate -Template Example-UserAuth -Url <CEP Kerberos> -CertStoreLocation Cert:\CurrentUser\My` on `web01` | Issued in 6 s. IIS log: CEP POST 200 and CES POST 200 as `CORP\pki-admin`; the CA's requester is `CORP\pki-admin` (the delegation works: CES acted as the user) |
| Kerberos, computer | the same with `Example-ComputerAuth` into `Cert:\LocalMachine\My` | Issued; requester `CORP\web01$` |
| User name and password | `Get-Certificate -Template Example-CrossForestAuth -Url <CEP user name> -Credential CORP\enroll-xforest -SubjectName CN=<outside name> -DnsName <outside name>` | **Pending**; the CA manager checked and issued it; `Get-Certificate -Request <request> -Credential ...` collected it. Requester `CORP\enroll-xforest` |
| Key-based renewal | a renewal request signed with the old key (`certreq -new` with `RenewalCert = <thumbprint>`), sent straight to the CES certificate address with the old certificate as the TLS client certificate (`CertificateAuthority.Request` `SetCredential` with X.509 authentication, then `Submit` to the CES URL) | **Issued without approval**; requester `CORP\svc-cepces` (the service renews on behalf of the key holder); the new certificate replaced the old one in the store |
| Event logs | Application, System and both service logs on `cepces01`; Application on `sub-ca02` | No error after the build steps (expected noise: when CES tries to map an outside certificate to an account, Kerberos logs `KDC_ERR_WRONG_REALM` for the outside realm) |
| Publication | the three CES addresses on the CA's Enrollment Services object | Present, on the alias. The CEP addresses **cannot** be put into the enrolment policy of a computer **inside** this forest: its policy ID is the forest's own AD policy ID, and Windows refuses the duplicate ("the CEPId conflicts with group policy"). Computers of this forest use the AD policy; the CEP addresses belong in the policy of outside computers |

*What surprised us.* (1) On a computer of this forest, `certreq -enroll -PolicyServer <key-based renewal CEP>` did not use CES at all: the
client went straight to the CA over RPC, authenticated as its computer account, and the CA refused it (the computer may not enrol on the
template). A domain-joined client always prefers its own forest's direct path; the CES certificate address is for computers that have none.
(2) The renewal-only CES needs Read on the CA for its own account and a pool recycle after the right is granted (step 11).

### 9.8 How to verify it later

| Check | Expected |
|---|---|
| Anonymous `GET` of each address | CEP/CES Kerberos: 401 with `WWW-Authenticate: Negotiate`; user name: 400 (the service's own answer to a bare GET); certificate: 403 (no client certificate) |
| `http://enroll.corp.example.test/` | no connection (no binding, firewall closed) |
| TLS handshake per version | 1.0 and 1.1 refused, 1.2 and 1.3 accepted; the certificate names the alias and the host |
| `setspn -Q HTTP/enroll.corp.example.test` | exactly one owner, `svc-cepces` |
| `Get-ADUser svc-cepces -Properties msDS-AllowedToDelegateTo,TrustedToAuthForDelegation,TrustedForDelegation` | HOST and rpcss of `sub-ca02` only; `TrustedToAuthForDelegation` true; `TrustedForDelegation` **false** |
| A Kerberos enrolment from a domain computer (proof table) | Issued; CA requester = the user |
| `Microsoft-Windows-EnrollmentWebService/Admin` | event 11 "enabled for key based renewal" at start, no event 8 |

### 9.9 How to undo it

1. On `cepces01`: `Uninstall-AdcsEnrollmentWebService -CAConfig "<CA host>\Example-Sub-CA2" -AuthenticationType Kerberos -Force` (and
   `UserName`, `Certificate`), `Uninstall-AdcsEnrollmentPolicyWebService -AuthenticationType Kerberos -Force` (and `UserName`, `Certificate
   -KeyBasedRenewal`), `Uninstall-WindowsFeature ADCS-Enroll-Web-Pol, ADCS-Enroll-Web-Svc, Web-Server -IncludeManagementTools`; remove
   `svc-cepces` from IIS_IUSRS; `auditpol /restore /file:C:\CEP_CES\Backup\auditpol-before.csv`; delete the TLS certificate and revoke it.
2. In AD: clear the three `msPKI-Enrollment-Servers` values of `Example-Sub-CA2` (uninstall does not always remove them: a value left behind
   is exactly the stale reference of scenario D8); delete `svc-cepces` (its SPN and delegation go with it), `enroll-xforest` and the group;
   unpublish and delete `Example-CrossForestAuth` and its OID object.
3. On `sub-ca02`: `certutil -setreg policy\EditFlags -EDITF_ENABLERENEWONBEHALFOF`, remove `svc-cepces` from the CA's security, restart
   Certificate Services.
4. DNS: remove the `enroll` A record.

## 10. The ground under a CA in the second tree: DNS, time, DHCP, sites (session BUILD-4, 2026-12-02)

Owner-approved repair before the third sub CA was built (BUILD-4 Part B). Generic names: the forest root domain `corp.example.test` with
its domain controller `dc01` (the forest root's PDC emulator, the time master) on `192.0.2.0/24`; the **second tree** of the same forest,
`branch.example.test` (NetBIOS `BRANCH`), with `branch-dc01` (`198.51.100.100`, domain controller, DNS and DHCP server) and the new member
server `sub-ca03` (`198.51.100.105`, Windows only, no roles) on `198.51.100.0/24`, behind a router; the trusted outside forest
`partner.example.test` (`partner-dc01`, `203.0.113.100`), never touched. Every fault below was **silent**: the server joined the domain,
policy applied and a quick check looked fine. Each one would have surfaced later as a CA that cannot fetch a CRL, a request refused
for clock skew, or a client that cannot find its CA. That is why the ground is checked before AD CS is installed.

### 10.1 How the faults were found (read only first)

1. **A connectivity map** from four machines (the computer the tool runs on, both domain controllers, the new server): name resolution of
   both domains, the PKI alias and an internet name; TCP connects to the ports a domain member and a CA need (53, 88, 135, 389, 445, 464,
   636, 3268, 5985, 80/443 of the PKI web server and the enrolment hosts). A port that does not answer from the **same** subnet is the
   server's own Windows Firewall; one that answers on the same subnet but not across it is the router.
2. **Ask each DNS server directly** (`Resolve-DnsName <name> -Server <IP>`) instead of trusting a client: a client with two DNS servers
   hides a broken first server by falling back to the second.
3. **Ask each machine where its time comes from** (`w32tm /query /source`, `/status`, `/configuration`) and measure the offsets
   (`w32tm /stripchart /computer:<DC> /dataonly`). Compare clocks in UTC, never on the taskbar.
4. **Read the DHCP server's own audit log** (`%windir%\System32\dhcp\DhcpSrvLog-*.log`): it shows every offer, lease and release.
5. **Replication and sites**: `repadmin /replsummary` and `/showrepl` from a workstation (inside a remoting session they fail with
   "access denied": that is the second hop, not a replication fault), and the subnet objects under `CN=Subnets,CN=Sites`.

### 10.2 What was wrong, why, and the fix

| Fault | How it showed | Cause | Fix (and why it is the right one) |
|---|---|---|---|
| Members of the second tree could not resolve internet names through their own DC | The owner had to point `sub-ca03` at the forest root DC to reach the internet; a query sent to `branch-dc01` timed out after about 11 s | `branch-dc01`'s DNS server had **one global forwarder: the forest root DC's address from an earlier addressing plan**, which no longer exists. Each query waited for it, and the root-hint fallback did not finish inside the client's time-out | Forwarders replaced with the resolvers the forest root DC uses, root hints kept as the fallback, cache cleared. Fixing the **server** is right: every member of that domain uses it (through DHCP too); pointing members at another domain's DC only hides the fault and makes them depend on the router |
| `sub-ca03` used only the other tree's DC for DNS | Its own domain resolved through a router hop | The owner's workaround above | DNS client: its own DC first, the forest root DC second. A member asks its own domain's DC first (its zone, its SRV records); the second server covers an outage |
| Clock "did not adjust to the DC after joining" | Taskbar clock 3 hours behind the DC | `sub-ca03` was in **another time zone**. In UTC it agreed with the DC to the millisecond | Time zone set to the lab's. A time zone is display only: Kerberos, CRL validity and certificate dates are all UTC |
| Every machine took its time from the **Hyper-V host**, not from the domain | `w32tm /query /source` said "VM IC Time Synchronization Provider" on both DCs, the new server and every member | The Hyper-V time provider was enabled everywhere and wins over the domain hierarchy. It hides drift while the host is right, but a DC restored from a checkpoint or a host with a wrong clock moves every machine at once, and the forest has no reliable time source of its own | As Microsoft documents for virtualised domain controllers: the forest root PDC takes **external NTP servers and is marked reliable** (`w32tm /config /manualpeerlist:"<NTP servers>" /syncfromflags:manual /reliable:yes /update`); every other DC and member follows the domain hierarchy (`/syncfromflags:domhier`); the host provider is **partially disabled** in each guest (`HKLM\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider`, `Enabled` = 0, then restart Windows Time). The partial disable keeps the host's correction when a VM resumes from a saved state. One machine at a time, each verified. The offline root (workgroup, no gateway) keeps host time: it can reach nothing else |
| "DHCP does not work on that subnet" | New machines had no internet | Not DHCP: the audit log shows the server handed out leases with router, DNS server and domain name. The lease named `branch-dc01` as the only DNS server, whose forwarder was dead (first row) | Fixed by the first row. Two real DHCP faults were found on the way: the **pool contained the static address of `sub-ca03`** (only the DC's address was excluded; a client could have been given the CA's address) and only one DNS server was handed out. Exclusion for the whole server block, and both DNS servers in option 006 |
| No AD subnets at all | Nothing failed yet | With a single site every client lands in it anyway | Both subnets created and assigned to the existing site (no new site, no link, no replication change). A second site added later would otherwise send clients of the second tree to any domain controller in the forest. The change reached `branch-dc01` within 20 s, which also proved that the Configuration partition replicates between the trees |
| Members of this forest cannot use the forest trust to `partner.example.test` | `nltest /dsgetdc:partner.example.test` fails everywhere except on `dc01`; names of the partner forest resolve from the second tree only after a 1-2 s fallback | The router lets only `dc01` reach `partner-dc01`. A forest trust is used by clients: after a referral from its own DC, a client talks to a KDC of the other forest itself | Router rules (owner). The forest-wide conditional forwarder for the partner zone stays as it is: both DCs share it and it is right for the root |

### 10.3 How to verify (what the lab measured after the fix)

| Check | Result |
|---|---|
| `Resolve-DnsName` on `sub-ca03`: its own domain, the forest root domain, the PKI alias, an internet name; SRV `_ldap._tcp.dc._msdcs` of both trees, `_gc`, `_kerberos` | all answered by `branch-dc01` |
| `w32tm /query /source` | root PDC: the external NTP server (reliable, AnnounceFlags 5); `branch-dc01`: `dc01`; `sub-ca03`: `branch-dc01` (offset 7 ms some minutes later); members of the root: `dc01` |
| One **DHCPINFORM** from `sub-ca03` (RFC 2131: a computer with a static address asks only for options; nothing is leased) | DHCPACK: mask /24, router, both DNS servers, the domain name; 0 leases afterwards; the server kept its static address |
| `repadmin /replsummary`, `/showrepl` | 0 failures; Configuration, Schema, the forest DNS partition and each other's global catalogue data replicate both ways |
| `nltest /sc_verify:<domain>`, `Test-ComputerSecureChannel`, `gpresult /r` on `sub-ca03` | secure channel to `branch-dc01` (Kerberos), Default Domain Policy applied, site resolved |
| HTTP GET of the offline root's CRL through the PKI alias from `sub-ca03` | 200 |

### 10.4 How to undo it

Every change has its "before" exported (DNS server objects, Windows Time registry exports, the DHCP export with leases): forwarders back
with `Set-DnsServerForwarder`, the DNS client order with `Set-DnsClientServerAddress`, `VMICTimeProvider` `Enabled` = 1 plus
`w32tm /config /syncfromflags:domhier /reliable:no /update` and a Windows Time restart on the root PDC, the time zone with `Set-TimeZone`,
the DHCP exclusion with `Remove-DhcpServerv4ExclusionRange` and option 006 with `Set-DhcpServerv4OptionValue`, the two subnet objects
deleted. Nothing here restarts a domain controller or changes FSMO roles, the schema, the replication topology or the trust.

### 10.5 Sources (read 2026-12-02; paraphrased)

- Microsoft Learn, "Virtualizing domain controllers using Hyper-V": a virtual DC should not take its time from the host; it follows the
  domain hierarchy (https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/virtual-dc/virtualized-domain-controllers-hyper-v).
- Microsoft Learn, "Windows Time service tools and settings" and the Windows Time technical reference: `w32tm /config` options, the
  partial disable of the Hyper-V provider, a PDC in a VM configured like a physical one
  (https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings).
- Microsoft Learn, "Time accuracy improvements for Windows Server 2016" (how a guest chooses between the host provider and NTP)
  (https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-server-2016-improvements).
- RFC 2131 (DHCP), the DHCPINFORM message.

## 11. A sub CA in the second tree, for devices and NDES (session BUILD-4, 2026-12-02)

Owner-approved build (BUILD-4 Part C). `Example-Sub-CA3` on `sub-ca03.branch.example.test`: the second sub CA under the offline root
`Example-Root-CA2`, and the first CA whose computer account lives in the **other tree** of the forest. Purpose in the design: device
certificates and NDES (it takes over NDES from the legacy `Example-Sub-CA` in migration stage 1, Part D). This section was written
**before** the installation (the design, 11.1 to 11.3), then completed with what the build showed.

### 11.1 Sources (read 2026-12-02; paraphrased, not copied)

- Microsoft Learn (troubleshooting), "CA doesn't publish certificates in trusted domain"
  (https://learn.microsoft.com/en-us/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/cannot-publish-certificate-trusted-domain):
  setup adds the CA's computer account to the Cert Publishers group **of its own domain only**; to publish certificates to user objects of
  another domain, add the CA's computer account to that domain's Cert Publishers group (a domain local group, which may hold computers from
  any domain of the forest).
- Microsoft Learn, "Securing PKI: Appendix C: Delegating Active Directory PKI Permissions" (each domain has its own Cert Publishers; the
  write permission on user certificates must be granted per domain) and "Delegated Installation for an Enterprise Certification
  Authority" (an Enterprise CA writes to the forest's Configuration partition: Enrollment Services, AIA, NTAuth, its CDP container;
  Enterprise Admins, or a delegation on exactly those containers, is needed for setup).
- Microsoft Learn, "Active Directory security groups" (Cert Publishers: domain local; Domain Computers / Domain Users: global, one per
  domain).
- The first sub CA's sources in section 7 (two-tier hierarchy test lab guide, CAPolicy.inf, path length, CRL publication).

### 11.2 What is different when the CA lives in another domain of the forest

| Topic | What changes | Design |
|---|---|---|
| Who installs it | The CA's objects live in the forest-wide Configuration partition, so setup needs **Enterprise Admins** (or the delegation above) **and** local administrator rights on the host. The forest's Enterprise Admin is not a local administrator of a member server of the other tree | `BRANCH\branch-admin` (a Domain Admin of the second tree, so a local administrator) runs setup and hands the Enterprise Admin credential to the cmdlet's own `-Credential` parameter. No change to the host's local groups. **The build showed this does not work; see 11.5, item 1** |
| Cert Publishers | Setup joins `BRANCH\Cert Publishers` only. Without `CORP\Cert Publishers` the CA can issue to users of `corp` but cannot publish their certificates to their user objects (event 80 on the CA, "access denied" for the user object) | Add `BRANCH\sub-ca03$` to `CORP\Cert Publishers`, nothing wider (no Enterprise group, no other group) |
| Template permissions | Templates are forest-wide objects, but `Domain Computers` and `Domain Users` exist once **per domain**. A template that grants only `CORP\Domain Computers` silently refuses every computer of `branch` | The device template grants Enroll/Autoenroll to **both** domains' `Domain Computers` explicitly; the NDES templates grant only the NDES service account |
| Publication to the directory | CRL and CA certificate objects go to the Configuration partition, replicated to every DC of both trees; the CA's computer account gets rights on its own CDP container at setup | LDAP entries as for the first sub CA (second in the list, after HTTP) |
| Publication to the web (HTTP) | The PKI web server is on the other subnet, behind the router. The connectivity map (section 10) shows SMB (TCP 445) from `sub-ca03` to `web01` open | Same as `sub-ca02`: the CA writes its CRLs to the hidden share `PKI$` on `web01`, share and NTFS write **only** for `BRANCH\sub-ca03$`. A production design would rather put a publication web server (or a DFS-replicated folder) next to each CA, or let the web servers pull, so that CRL publication does not depend on a routed SMB path |
| Enrolment from both domains | Clients find every Enterprise CA in Enrollment Services (forest-wide) and talk DCOM/RPC to the CA host; Kerberos works across the two trees (two-way, transitive within the forest). The CA role opens its own firewall rules (RPC endpoint mapper and the CA's dynamic port) | Proof from one computer of each domain (C8). Normal users of both domains reach the CA through the "Certificate Service DCOM Access" group (Authenticated Users) |
| Trust of the chain | `Example-Root-CA2` is already in Certification Authorities (forest-wide) and every computer of both trees trusts it; NTAuth is forest-wide | Nothing to add; setup adds `Example-Sub-CA3` to AIA and NTAuth |
| The offline root | It has no default gateway: it cannot answer the second subnet. The request and the certificate travel through `web01` (in a real company: removable media) | Ceremony exactly as in section 7.3 |
| OCSP | The responder on `root-ca01` (root domain) must enrol its signing certificate from a CA in the other tree, over RPC across the router | Revocation configuration added as in section 8 if it works across the domains (C7) |

### 11.3 The CA (same choices as `Example-Sub-CA2`, section 7.2, and why they still hold)

Enterprise Subordinate CA, RSA 4096 in the Software KSP, SHA-256, PKCS#1 v1.5, certificate 10 years from `Example-Root-CA2` with
**path length 0** (CAPolicy.inf), `LoadDefaultTemplates=0`, base CRL weekly + 48 h overlap, delta daily + 12 h, issued certificates at most
2 years, `AuditFilter` 127 plus the "Certification Services" audit subcategory, CDP and AIA HTTP first on `pki.corp.example.test`, then
LDAP. Templates (C6): copies made for this CA only, never a change to an existing template; the built-in templates NDES needs (the
registration-authority pair) published as they are.

### 11.4 How it was built (2026-12-02; every step was run and verified, write-ahead ledger kept privately)

1. **Ground first** (section 10): DNS forwarder, DNS client order, time hierarchy, subnets. Without them the request to the root would have
   been signed with the wrong clock and the CA would not have found its domain controller reliably.
2. **CAPolicy.inf** on `sub-ca03` (as section 7.2: `LoadDefaultTemplates=0`, path length 0 for anything it would sign, no renewal
   settings), then the role (`Install-WindowsFeature ADCS-Cert-Authority`).
3. **Setup** as an Enterprise Admin who is, for the duration of setup only, a local administrator of `sub-ca03` (see 11.5, item 1).
   `Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA` with RSA 4096, SHA-256, the CA name `Example-Sub-CA3`, and an
   output request file. Setup ends "incomplete" by design: it waits for the certificate.
4. **Ceremony** exactly as section 7.3: the request goes through `web01` to the offline root `root-ca02` (it has no gateway), is submitted,
   approved by its administrator, retrieved, and carried back. Result: a 10-year certificate, RSA 4096, path length 0, with HTTP first and
   LDAP second in its CDP and AIA.
5. **Install the certificate** with `certutil -installcert` in a temporary scheduled task that runs as the Enterprise Admin (see 11.5,
   item 2), then start Certificate Services. The CA starts without a revocation error, because the root's CRL is already on HTTP.
6. **Remove the temporary local administrator** at once.
7. **Publication** (section 7.4 pattern): `CRLPublicationURLs` and `CACertPublicationURLs` written as **multi-string** values (local
   folder; `\\web01\PKI$`; `http://pki.corp.example.test/pki/` marked for the certificates; LDAP marked for the certificates); base CRL 1 week +
   48 h overlap, delta 1 day + 12 h; issued certificates at most 2 years; `AuditFilter` 127 and the "Certification Services" audit
   subcategory (success and failure). On `web01`: share `PKI$` Change and NTFS Modify for `BRANCH\sub-ca03$` only, and a firewall rule that
   allows SMB from the CA's address only (same as `sub-ca02`). The CA then writes its base and delta CRL **across the router** into the web
   folder; the DER CA certificate is copied there once.
8. **Cert Publishers of the root domain**: `BRANCH\sub-ca03$` added to `CORP\Cert Publishers` (11.2).
9. **Templates** (C6), both new copies; no existing template was changed:

   | Template | Copy of | Subject | Who may enrol | Why |
   |---|---|---|---|---|
   | `Example-DeviceAuth` | Workstation Authentication | built from AD (DNS name in subject and SAN) | Enroll + Autoenroll: `Domain Computers` of **both** domains, granted by SID | device certificates for every computer of the forest |
   | `Example-SCEPDevice` | IPSec (Offline request) | supplied in the request | Enroll: the NDES computer account only | the template NDES will use (Part D); NDES checks the one-time challenge, the CA cannot ask AD about a device |

   Both: client authentication only, key usage critical, key not exportable, at least 2048 bits, 1 year, schema 2, no manager approval
   (NDES cannot wait for one). Published on `Example-Sub-CA3` together with the built-in registration-authority templates NDES needs
   (`EnrollmentAgentOffline`, `CEPEncryption`) **as they are**, and the existing `Example-OCSPResponseSigning` (section 8). Each template
   also gets its OID object in `CN=OID`, as the console's "Duplicate Template" writes it.
10. **Online Responder** (section 8 pattern): revocation configuration `Example-Sub-CA3` on `root-ca01` with the HTTP base and delta CRL
    addresses, refresh 15 minutes; `32:http://root-ca01.corp.example.test/ocsp` added to the CA's AIA list. The responder enrolled its
    signing certificate from the CA in the other tree by itself (as its computer account, over RPC across the router); one recycle of
    `OCSPISAPIAppPool` was needed before the web proxy answered (section 8, item 2, again).
11. **The offline root goes offline again** (section 7.9): no pending request, `Stop-Computer` from inside Windows.

### 11.5 What surprised us (now in the record)

1. **`-Credential` on `Install-AdcsCertificationAuthority` is not enough** when the Enterprise Admin is not a local administrator. Run by a
   local administrator of the other tree with an Enterprise Admin credential, setup fails at once with `CCertSrvSetup::InitializeDefaults:
   Access is denied 0x80070005`: the cmdlet runs setup **as** the credential, so that account needs local administrator rights too. The
   documented way (Microsoft's own requirement: Enterprise Admin and local administrator) was used: the Enterprise Admin joined the local
   Administrators group of `sub-ca03` for setup and the certificate install, then was removed. A company that keeps Enterprise Admins off
   member servers would use the delegated installation (11.1) instead.
2. **`certreq -accept` refused the CA certificate** (`CERTSRV_E_PROPERTY_EMPTY`, 0x80094004): it accepts end-entity responses, not the
   certificate of a pending CA setup. `certutil -installcert` (the documented command for a subordinate CA certificate) worked. Over
   PowerShell remoting it would have hit the second hop (it reads AD and the root's CRL as the user), so it ran in a temporary scheduled
   task with the account's own credential, the method this lab uses instead of CredSSP or delegation.
3. **Event 44 at the first start** ("Windows default policy module ... Cannot find object or property"): the CA had no template yet.
   It stopped after the templates were published.
4. **Event 128 for the responder's signing request** ("An Authority Key Identifier was passed as part of the certificate request ... not
   enabled"): the Online Responder names the CA key it wants a signing certificate for. The CA ignores the hint and issues the
   certificate under its current key, which is what the responder needs. Harmless while the CA has one key; nothing was changed.
5. Remote `certutil -ping` from `root-ca01` failed ("RPC server is unavailable") while the same command run as the computer account (a
   temporary task as SYSTEM) answered at once: the failure was the remoting second hop, not the network or the CA.

### 11.6 How it was proven (2026-12-02)

| Proof | Result |
|---|---|
| AD objects | `Example-Sub-CA3` in Enrollment Services, AIA, KRA and its CDP container; the CA certificate in NTAuth |
| Web | `http://pki.corp.example.test/pki/` answers 200 for the CA certificate (`application/pkix-cert`) and the base and delta CRL (`application/pkix-crl`, also with `+` written as `%2B`); the AD CRL objects hold the same bytes as the files |
| Enrolment from the root domain | `web01` (a computer of `corp`) received an `Example-DeviceAuth` certificate |
| Enrolment from the second tree | `sub-ca03` itself (a computer of `branch`, as the computer account) received one |
| Chain and revocation (`certutil -verify -urlfetch`, URL cache emptied first, on each computer) | AIA and CDP (base and delta) verified over HTTP, OCSP "Verified", the root's CRL verified, "Leaf certificate revocation check passed" |
| Auditing | the security log records 4886 (request received) and 4887 (issued) for every request |
| Event logs | no warning or error after the templates were published except event 128 (item 4 above) |

Both test certificates are **kept** (the product's issued-certificate views and Part D need real data).

### 11.7 How to verify it later

- `certutil -config "sub-ca03.branch.example.test\Example-Sub-CA3" -ping` from any computer of either domain.
- `certutil -verify -urlfetch` on any certificate it issued: every URL "Verified", OCSP "Verified".
- The base CRL of `Example-Sub-CA3` on the web server is younger than a week; the delta younger than a day. If they stop changing, check
  the SMB path from `sub-ca03` to `web01` first (section 10: it crosses the router).
- `CORP\Cert Publishers` still lists `BRANCH\sub-ca03$`; both templates still grant both domains' `Domain Computers`.

### 11.8 How to undo it

In this order: remove the revocation configuration `Example-Sub-CA3` from the responder (section 8 undo) and recycle its application pool;
unpublish the five templates from `Example-Sub-CA3` and delete the two new templates with their OID objects; uninstall the CA role
(`Uninstall-AdcsCertificationAuthority`), then remove its objects from Enrollment Services, AIA, KRA, CDP and NTAuth (`certutil -dsdel`
or ADSI Edit); remove `BRANCH\sub-ca03$` from `CORP\Cert Publishers`; on `web01` remove its share and NTFS entries, its firewall rule and
its files in `C:\PKI`; revoke its certificate on `root-ca02` at the next ceremony and publish the root's CRL. Delete the kept test
certificates with their keys.

## 12. NDES moved onto the new hierarchy (migration stage 1; session BUILD-4 Part D, 2026-12-02; owner-approved)

The existing NDES server `ndes01` (root domain) now enrols devices from `Example-Sub-CA3` in the second tree instead of the legacy
`Example-Sub-CA`. Same host, same service account (`svc-ndes`, an ordinary user account with the HTTP SPNs of the host), same HTTPS
certificate and binding. Downtime of the SCEP service: 6 minutes.

### 12.1 Sources (read 2026-12-02; paraphrased)
- Microsoft Learn, `Install-AdcsNetworkDeviceEnrollmentService` and `Uninstall-AdcsNetworkDeviceEnrollmentService` (ADCSDeployment):
  `-CAConfig "<host>\<CA name>"` for a CA on another computer; a service account or the application pool identity.
- Microsoft Learn, "Configure Network Device Enrollment Service to use a domain user account", and the Intune SCEP infrastructure page:
  the account's rights (IIS_IUSRS, Enroll on the device template, Request Certificates on the CA); after a change to NDES or to its
  templates, restart IIS (and the CA if its template list changed).
- Microsoft Learn (Intune troubleshooting), "SCEP deployment fails after CA renewal": the RA certificates are bound to the CA that issued
  them; reinstalling the role issues new ones. RA keys must use a CryptoAPI provider (CNG is not supported).
- Microsoft Learn, "Use certificates to enable SSO for Microsoft Entra join devices": NDES may run as a gMSA, but the Intune connector is
  not supported with one (reason to keep the existing user account here).

### 12.2 Steps (each verified; write-ahead ledger kept privately)
1. **Before**: product runs as both accounts; full backup on the NDES host's own disk: the `MSCEP` registry key, an IIS configuration
   backup and a copy of `applicationHost.config`, the certificate list with public certificates (no private keys), the private-key ACLs,
   the user-rights export, `IIS_IUSRS`, the installed features. The service account's password was checked by a directory bind.
2. **Remove the role configuration** (`Uninstall-AdcsNetworkDeviceEnrollmentService`). The old RA certificates stay in the store.
3. **Install it against the new CA**: `Install-AdcsNetworkDeviceEnrollmentService -CAConfig "sub-ca03.branch.example.test\Example-Sub-CA3"`
   with the same service account, the same RA name, company and country, Microsoft Strong Cryptographic Provider 2048 bits for both RA keys,
   run **on the NDES host** as an Enterprise Admin (see 12.3 for why each condition matters).
4. **Templates**: `SignatureTemplate`, `EncryptionTemplate` and `GeneralPurposeTemplate` under `HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP`
   set to `Example-SCEPDevice` (section 11.4, item 9); `iisreset`.

### 12.3 What went wrong on the way, and the fix (all three are now in the record)
1. **`Failed to add the web virtual directory ... 0x80070003`** (`CMSCEPSetup::Install`, path `/LM/W3svc/1/ROOT/CertSrv/mscep_admin`). The
   uninstall had left an **empty IIS 6 metabase key `LM/W3SVC/1/ROOT/CertSrv`** and the two `<location>` sections of the old virtual
   directories in `applicationHost.config` (the original install had no `CertSrv` key at all). Setup cannot create a virtual directory under
   a key without a type. Running setup locally instead of over remoting changed nothing. Fix: back up the file, remove the empty key and the
   two orphaned sections, uninstall once more (a failed install leaves the role marked as installed), install.
2. **`Access is denied 0x80070005`** after the virtual directories were created. No request reached the CA; its security log showed network
   logons of the installing account at that second. Setup works on the **CA host** as the installing account, so that account needs local
   administrator rights there too (for a CA in the same domain an Enterprise Admin usually has them through Domain Admins; across trees it
   does not). Fix: the Enterprise Admin joined the CA host's local Administrators for the setup run only and was removed at once.
3. **Setup published `IPSECIntermediateOffline`** (its default device template) on `Example-Sub-CA3` by itself. It was kept (a built-in
   template, unchanged); NDES does not use it after step 4.

### 12.4 How it was proven (2026-12-02)
- Anonymous `GetCACaps` (HTTP and HTTPS): 200, `POSTPKIOperation, Renewal, SHA-512, SHA-256, SHA-1, DES3` (as before).
- Anonymous `GetCACert` (HTTP and HTTPS): 200, `application/x-x509-ca-ra-cert`, four certificates: the **new** RA pair issued by
  `Example-Sub-CA3`, `Example-Sub-CA3`, and `Example-Root-CA2`.
- The administration page, opened on the NDES host by an administrator: 200, one challenge password (never used; it expires after
  60 minutes), and the MD5 thumbprint of `Example-Root-CA2` (NDES shows the top of the chain it serves). From another computer, a .NET
  client gets only the first 401 challenge and does not retry with credentials (the page requires Extended Protection; unchanged since
  before the move): use a browser on a management computer or on the host.
- Event logs: NDES events 1, 47 and 48 (service started, RA certificates loaded), Information only; no error or warning from NDES or IIS.
- Not proven here: a real SCEP enrolment (`PKIOperation`). Windows has no in-box SCEP client; a network device or an MDM service is needed
  (open item in `private\LAB-NEEDS.md`).

### 12.5 How to undo it
On `ndes01`: `Uninstall-AdcsNetworkDeviceEnrollmentService`; check `applicationHost.config` for the leftovers of 12.3 item 1 and remove
them; import the saved `MSCEP` key and restore the saved IIS backup; `iisreset`. The old RA certificates are still in the store and valid
until 2028. If the application pool is missing, install the role against `Example-Sub-CA` with the same account instead and import the
saved key afterwards. Delete the new RA certificates from the computer store, and remove `IPSECIntermediateOffline` from the template list
of `Example-Sub-CA3` if it is not wanted.

## 13. A forest trust through a router: what the network must allow (session TRUST-FW, 2026-12-05)

A one-time owner authorisation allowed the session to ADD router rules (pfSense) so that the existing forest trust works, and nothing
else. **The rules are applied and proven** (2026-12-05, session TRUST-FW-5; the method and the results are in §13.9). It took five
sessions: no sign-in (TRUST-FW), a rule saved in the wrong place and taken out again (TRUST-FW-2, §13.8), a duplicated rule list taken
out again (TRUST-FW-3), a method that worked but was taken out by that session's own stop rule (TRUST-FW-4), and the rules loaded and
kept (TRUST-FW-5). Generic names and
documentation addresses: `corp.example.test` (`dc01`, 192.0.2.100, router 192.0.2.1), the second tree `branch.example.test`
(`branch-dc01`, 198.51.100.100, router 198.51.100.1), and the trusted outside forest with **two trees**, `partner.example.test`
(`partner-dc01`, 203.0.113.100) and `partner2.example.test` (`partner2-dc01`, 203.0.113.200). Nothing in the partner forest was touched.

### 13.1 The trust as it is (read from this forest's AD only)
- Direction **inbound** on our side: the partner forest trusts ours. Our users may use partner resources; partner users never sign in
  here (the BUILD-3 design, §9). Forest-transitive; no TGT delegation across the trust. Our side's object shows no selective authentication,
  but that says nothing about the partner side: the proof later showed that the partner forest does use it (§13.9).
- The partner's **second tree** was found in our own trusted domain object (`msDS-TrustForestTrustInfo` lists both name suffixes), not by
  probing the partner. A forest trust covers every tree, so a user may need a KDC in either tree.
- The trust password is changed by the trusting side every 30 days. Our root DC logged it (Security 4716, "Trusted domain information was
  modified", by ANONYMOUS LOGON over Netlogon) the same morning: proof that partner-to-root Netlogon works, without touching the partner.
- `msDS-SupportedEncryptionTypes` is not set on the trusted domain object, yet the referral ticket `krbtgt/PARTNER.EXAMPLE.TEST` that our
  KDC issued was AES-256 (`klist get krbtgt/<PARTNER REALM>` shows it; it asks only our own KDC).

### 13.2 Who must reach whom, and why each port is there
The router filters a packet on the interface where it ENTERS; the reply is passed by the state table, so each conversation needs one
rule, on the side that starts it.
| Conversation | Ports (destination) | Why |
|---|---|---|
| Our forest **root** DC -> partner **root** DC, and the reverse | TCP 53, 88, 135, 389, 445, 3268, 49152-65535; UDP 53, 88, 389 | The trust lives between the two forest roots. The trusting side keeps a Netlogon secure channel to our root DC (NTLM pass-through for our users, name and SID lookups, the 30-day password change); creating, validating and refreshing the trust also runs root to root. 135 finds the Netlogon/LSA endpoint, which then listens on a dynamic port (Windows Server 2008 and later: 49152-65535). 3268 serves the object picker. 445 is used to create and validate a trust, not for day-to-day use |
| Every DC that holds the forest-wide conditional forwarders -> every partner DC | TCP and UDP 53 | Forest-wide forwarders replicate to **every** DC with the DNS role, so every one of them must reach the partner's DNS servers. Here `branch-dc01` could not: it answered nothing for the partner zones, and its clients only got answers through their second DNS server |
| Our members (every subnet with users) -> every partner DC | UDP 389, TCP and UDP 88 | After its own KDC hands out a referral, the **client itself** asks a KDC of the partner forest for the service ticket (UDP first, TCP for large answers). To find that KDC its DC locator gets the names from DNS (through its own DNS server: no direct DNS needed) and sends an LDAP "ping" over UDP 389. A resource in the second tree adds one more referral and one more KDC |
| Not opened, on purpose | 464, 636, 3269, 123, 137-139, ICMP, dynamic RPC for members, anything from partner members | Password changes happen in the user's own forest; no trust operation uses LDAPS; each forest keeps its own time; the trust uses DNS names (a measured trust ping worked with 139 silent); a one-way trust gives partner users nothing here |
Opening a server in the partner forest to our users (a file share, a web application) is a separate rule per server: the trust lets a
user authenticate, it does not open the path to the server.

### 13.3 How to write the rules well (pfSense)
1. **Back up the whole configuration first** (Diagnostics > Backup & Restore, area All, encrypted) and keep the file out of any repository.
2. **Aliases for every group**, one name prefix: host groups (`TRUST_ROOT_DC_HERE`, `TRUST_DCS_HERE`, `TRUST_NETS_HERE`,
   `TRUST_ROOT_DC_PARTNER`, `TRUST_DCS_PARTNER`) and port groups (`TRUST_PORTS_ROOT_TCP`/`_UDP`, `TRUST_PORTS_DNS`, `TRUST_PORTS_USE_TCP`/
   `_UDP`), each row with its own description. The rule then reads like the design, and a change of address is made once.
3. **Specific source, destination and destination port** on every rule; no "any" there. The source port stays any: Windows clients pick
   ephemeral ports, and a DNS server uses its own port pool, so pinning them breaks real traffic.
4. **Wide RPC only between the two root DCs.** Members get Kerberos and the locator ping, nothing else.
5. **One description prefix** for every new rule (`TRUST-FW ...`, at most 52 characters) and **logging on**, so the trust's traffic can be
   filtered in the firewall log and the rules found again in one search.
6. **Place them where they take effect:** floating rules are read first (a floating rule with Quick ends the search), then interface
   groups, then the interface tab top to bottom, first match wins; the default deny is last. Add the new rules at the top of the tab
   (the anti-lockout rule stays above them) and check the floating tab for a Quick block toward the partner first.
7. **Add, never edit.** Existing rules and aliases stay as they are; anything about them is reported. One item at a time, read back,
   then the next; at the end download the configuration again and compare it with the backup: only the new aliases and rules may differ.
8. **Read the rule base before you design** (§13.8): the first design, made from outside, assumed a broad rule that did not exist and
   would have duplicated two correct ones.
The corrected design for this lab: 5 aliases and 6 rules (3 on the root subnet's interface, 3 on the second tree's interface, none on the
partner's side), listed with every value in the owner's private steps.

### 13.4 How the fault was found, and how to prove the rules
| Step | What it shows | Measured before (2026-12-05) |
|---|---|---|
| `tracert -d -h 2 <partner DC>` | A router that **passes** a packet answers a TTL=1 probe with "time exceeded"; one that **filters** it on the way in stays silent. Compare with a target the router does pass | Silent from every machine toward both partner DCs; answered toward `branch-dc01`. So: the router's filter, not routing and not the partner hosts |
| `nltest /dsgetdc:<partner domain> /force` | DNS SRV lookup plus the UDP 389 ping | `dc01`: found both partner DCs in under 0.2 s. `branch-dc01`, two member servers, the tool's computer: `ERROR_NO_SUCH_DOMAIN` after 15 s |
| `Resolve-DnsName <name> -Server <each DNS server>` | Asking each server directly (a client with two DNS servers hides a dead first one) | `dc01`'s DNS: every partner name in 0-3 ms. `branch-dc01`'s DNS: time-out or "server failure" for both partner zones |
| TCP connects to the design's ports | Which conversations the router passes | `dc01`: every trust port open to both partner DCs (ICMP not). Everyone else: nothing |
| `klist get <service>/<partner DC>` from a member | **The end-to-end proof**: a service ticket that a partner KDC issued after our referral | Today: `0x51f` "no logon servers" (no partner KDC reachable) |
| Firewall log filtered on `TRUST-FW` during the checks | Each rule fires; any remaining block names its port | With the rules in: the new rules passed members' TCP 88 and UDP 389; no block on 88, UDP 389 or the DCs' DNS |
| On the partner root DC (its owner): `nltest /sc_verify:corp.example.test`, the trust's "Validate" | The trusting side's secure channel and the trust itself | (owner side) |
One read-only script runs all of it from five machines (both DCs, three members in both subnets) and scores it against the design:
before 8 pass / 22 fail; with the rules in 28 pass / 2 fail. All 24 network checks passed, and so did the 4 checks that members still
reach no RPC, SMB, LDAP-TCP or global catalogue port on the partner DCs. The 2 failures are the service tickets from the partner KDCs,
refused by the partner forest's selective authentication (§13.9): expected, and not a router matter.

### 13.5 Mistakes to avoid
- **Opening the trust for the DC only.** The trust works between DCs, but it is **used by clients**: every member must reach the partner
  KDCs and be able to locate them. A DC-only rule leaves the trust "in place" and useless.
- **Forgetting the second tree** of the other forest. Read the namespaces from your own trusted domain object; a resource in that tree
  needs its KDC.
- **Forgetting forest-wide DNS forwarders on every DNS server.** They replicate everywhere; a DC that cannot reach the target answers
  nothing, and clients with a second DNS server hide it.
- **"Allow the subnet to anything"** or a wide RPC range for members: both work and both are far wider than a trust needs.
- **A pass rule under a block rule**, or under a floating Quick block: it never fires. Read the order before adding.
- **Taking "no ping" as "no connectivity"** (here ICMP was not passed even where every trust port was), and taking a time-out as the
  partner's firewall without the TTL=1 check.
- **NetBIOS by habit.** A trust between DNS-named forests does not need 137-139.
- **Changing the trust to make a test pass.** Direction, selective authentication and encryption are trust settings for their owners on
  both sides; the network is a separate change.

### 13.6 Sources (read 2026-12-05; paraphrased, not copied)
- Microsoft Learn, "How to configure a firewall for Active Directory domains and trusts" (ports for Windows Server 2008 and later, the
  49152-65535 RPC range, not every port in every scenario, SMB 445 for trust creation only, W32Time only when time is synced across):
  https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/config-firewall-for-ad-domains-and-trusts
- Microsoft Learn, "Service overview and network port requirements for Windows" (UDP 389 as the DC locator port):
  https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/service-overview-and-network-port-requirements
- Microsoft, "How Domain and Forest Trusts Work" (Windows Server 2003 technical reference; the per-task "network ports used by trusts"
  table): https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2003/cc773178(v=ws.10)
- Microsoft Learn, "How trusts work for Microsoft Entra Domain Services" (Kerberos referrals over a forest trust; name suffixes in the
  trusted domain object): https://learn.microsoft.com/en-us/entra/identity/domain-services/concepts-forest-trust
- Microsoft Learn, "Domain join log analysis" (DC locator: DNS, then the LDAP ping over UDP 389):
  https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/domain-join-log-analysis
- Microsoft Learn, "Detect and remediate RC4 usage in Kerberos" (and the Windows Server blog post "Beyond RC4 for Windows authentication",
  December 2025: the RC4 retirement plan): https://learn.microsoft.com/en-us/windows-server/security/kerberos/detect-remediate-rc4-kerberos
- Netgate's pfSense documentation (the manual's Firewall and Backup chapters), pages "Firewall Rule Best Practices" (default deny, least
  traffic, aliases, descriptions, logging), "Rule Methodology" and "Ordering of NAT and Firewall Processing" (floating, then groups, then
  the interface tab; first match; Quick), "Floating Rules", "Making Backups in the GUI"

### 13.7 How to undo it
Delete every rule whose description starts with `TRUST-FW` (each interface tab), then every alias whose name starts with `TRUST_` (an alias
in use cannot be deleted), apply; or, as the rules were in fact loaded (§13.9), restore the saved "Firewall Rules" and "Aliases" areas
taken before the change. The proof script must then score the "before"
again. Nothing on a domain controller, the trust or the partner forest is part of this change.

### 13.8 What the real rule base showed, and what was proven (session TRUST-FW-2, 2026-12-05)
**The rule base, read from the router's own configuration backup** (pfSense 2.8.1; one interface per subnet: root subnet, second tree,
each partner tree, plus a separate management LAN):
- The owner had already segmented the forests well: on each of our interfaces a logged **"boundary" block rule** (our subnets -> partner
  subnets), and above it **narrow trust rules root DC -> partner root DC** (and the reverse on the partner side) using port aliases close to
  §13.2's root-to-root list, plus rules for other purposes (directory sync to the second partner tree's DC, one file server, the web
  service of the directory). No floating rules, no interface groups.
- So the outside inference "the root DC passes on every port" was **wrong**: the silent ports seen from `dc01` toward `partner2-dc01`
  (464, 636, 3269, 9389) are simply not in the sync rule's alias. And the drop was an **explicit, logged block**, not the default deny.

**The design was corrected before any change** (the rule: correct the design first, say what changed and why):
| First design (from outside) | Corrected | Why |
|---|---|---|
| Root DC <-> partner root DC rules on both sides | **Dropped** | The owner's narrow trust rules already do exactly that: a copy would be a second source of truth |
| Member source = a new alias of both our subnets | **The tab's own subnet** ("<interface> subnets") | An identical alias already existed; the interface subnet is exact and follows the interface |
| "Top of the tab" | **Directly above the boundary block rule** | Above the block is what takes effect; below the existing pass rules keeps their traffic on the rules that pass it today |
| DNS forwarder rule for the root DC | **Kept** | Today the root DC reaches the second partner tree's DNS only through a rule made for directory sync; the trust must not depend on it |
Result: 5 aliases (our DNS servers, the partner DCs, ports 53 / 88 / 88+389) and 6 pass rules, 3 per interface: DNS forwarders, members'
Kerberos over TCP, members' Kerberos and locator ping over UDP. Nothing for the partner side.

**What happened when it was applied by script, and the lessons:**
1. Each alias was added, read back from a fresh configuration download, and checked with a strong invariant: *configuration minus the new
   items == the backup*. All five passed.
2. The first rule was saved with "insert after the root DC's UDP trust rule", and the read-back found it **at the bottom of the tab, below
   the block rule** (harmless there, but useless). The router had also **re-sorted its stored rule list by interface** on that save. The
   stored list had been interleaved before (its last change was not made through the web pages), while the pages number rules in display
   order: the likely cause, not proven. Lesson: **always read back the position**, not only the values; a pass rule below the block
   never fires.
3. A read-back mismatch is a stop condition, so the session removed the rule and the five aliases (each confirmed on its own edit page
   first, highest index first so nothing shifts), applied, and took a second backup.
4. Comparing the two backups proved it: aliases identical; every interface's rules identical in content and order; the only differences
   were the stored order (grouped by interface: pf evaluates each interface's rules on their own, so the behaviour is the same), one
   empty "separator" list that pfSense adds when a rule is deleted, and the revision stamp. Compare per interface, not the raw file order.
5. Script pitfalls met on the way (Windows PowerShell 5.1): a one-element list of pairs `@(@('name','value'))` collapses into a flat list,
   so the form got single characters (write `@(,@('name','value'))`); variable names ignore case, so `$r` overwrote `$R`. Each was caught by
   the read-back, which is why the read-back must never be skipped.

**Proven after the undo** (same read-only script, five machines): 8 pass / 22 fail, identical to before; members still reach no RPC, SMB,
LDAP-TCP or global catalogue port on the partner DCs. The router's firewall log for the run: every member's attempt and `branch-dc01`'s
DNS forwarding (UDP 53) stopped by the boundary block rule; the root DC passed on the owner's rules; nothing arrived from the partner. Those
blocks name exactly the ports the corrected design opens (53 for the forwarders; 88 TCP/UDP and UDP 389 for members). The product, run as
an administrator and as a normal user, showed the same trust view as before (as expected: the router was unchanged).

### 13.9 What was applied, and what was proven (sessions TRUST-FW-3 to TRUST-FW-5, 2026-12-05)
**Applied and kept:** 6 pass rules (3 on the root subnet's interface, 3 on the second tree's, directly above the boundary block) and 2
new address aliases, beside 3 port aliases the owner had already created by hand. No existing rule or alias changed; nothing was added
on the partner side; no reboot.

**The method that works on pfSense 2.8.1** (the web forms did not: an inserted rule landed at the bottom of its tab, and "Save rule
order" sent by a script stored rules two or three times):
1. Back up the "Aliases" and "Firewall Rules" areas (Diagnostics > Backup & Restore).
2. Build the new area files offline by inserting text only, and prove that the new file minus the inserts equals the backup, with the
   expected rule count and order on each interface.
3. Restore the aliases area, then the firewall rules area. The router reloads its filter by itself.
4. Compare the whole configuration with the backup: only the 2 aliases, the 6 rules and the revision stamp may differ.
The undo is the same restore with the area files from step 1. Never press Apply on a rule list you have not read back and counted.

**Proven:** 28 pass / 2 fail from five machines (network 24 of 24, closed ports 4 of 4).

**Two errors that look alike and are not** (the lesson of the 2 failures):
| `klist get` error | What it means | Where to look |
|---|---|---|
| `0x51f` / `0xC000005E`, "no logon servers" | No partner KDC could be reached | The network: DNS, UDP 389, port 88 |
| `0x78f` / `0xC0000413`, "authentication firewall failed" | The partner KDC was reached and refused this user | The trusting side's policy: selective authentication and "Allowed to Authenticate". Not the firewall |

Selective authentication on the partner side is that forest's deliberate design and was left alone.
