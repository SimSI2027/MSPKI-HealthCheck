# Lab build: the second, clean hierarchy (offline standalone root)

Built in session NIGHT-1 (2026-11-29/30) under owner decision D7. Generic names from `docs/NAMING.md`: `root-ca02` (the offline root
host), `Example-Root-CA2` (its CA name), `web01` (the PKI web server, also the computer the tool runs on), `pki.corp.example.test`
(the publication alias), `dc01`, `corp.example.test`. The legacy hierarchy (`Example-Root-CA`, `Example-Sub-CA`) is not touched by
this build and keeps its LDAP-only AIA/CDP as a permanent real fault. Real names, logs and copies are kept outside the repository.

## 1. What was built

| Piece | State |
|---|---|
| `root-ca02` | Windows Server 2025, workgroup (not domain-joined), no default gateway, no DNS server. Reached only from `web01` with PowerShell remoting (WinRM over HTTP with Negotiate, the host's local Administrator; `web01` lists its IP address in the WinRM client's TrustedHosts). Left running. |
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
5. Restart the CA service and publish a CRL (`certutil -crl`).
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

- **Back up the root's key and database** and take the VM offline (switched off) between ceremonies. A key export is a secret and is the
  owner's step, not an unattended one.
- Build the new issuing CA (`sub-ca02`), have `Example-Root-CA2` sign its certificate, publish it (plan in the private build notes).
- Once a subordinate certificate names the HTTP addresses, the product checks them, and the Part D web scenarios (alias removed, file
  missing, wrong MIME type) become testable.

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
certificate was then revoked and the CRLs published (both base and delta CRL in AD list it). **Open:** ten minutes later, after two
restarts of the responder and a chain-cache resync on its host, the responder still answered "good" for it; the cause (most likely
the responder's CRL cache, which the 15-minute refresh setting should bound) is not yet found. Recheck before relying on the responder
for revocation. The test certificate and its key were deleted.

**How to undo it.** On `root-ca01`: delete the revocation configuration (Online Responder Management, or `OCSPAdmin`
`DeleteCAConfiguration` + `SetConfiguration`), then delete the OCSP signing certificate from the computer store (or import the saved
registry key and restart the responder). On `sub-ca01`: remove the `32:http://.../ocsp` entry from `CACertPublicationURLs` (or import
the saved configuration key) and restart Certificate Services. In AD: unpublish `Example-OCSPResponseSigning` from `Example-Sub-CA`,
delete the template object, and revoke the signing certificates it issued. Certificates issued while the entry was there keep naming
the responder; clients fall back to the CRL when it does not answer.
