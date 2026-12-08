# How to build a post-quantum (ML-DSA) pilot hierarchy in AD CS

> **Status: prepared, not yet run in the lab.** Session LAB-6 (2026-12-08, `docs/LAB-6.md`) stopped at step 1: the two new lab servers
> run a pre-release Windows Server build, not Windows Server 2025 with the May 2026 update, which is the platform Microsoft documents.
> The steps below follow Microsoft Learn and the way the lab's second (classical) hierarchy was built (`docs/LAB-BUILD.md`). Values
> marked **(confirm)** must be checked on the real build and this page corrected when the pilot is built.

This builds a **third, separate** PKI next to the ones you have: an offline root CA and one enterprise sub CA that sign with **ML-DSA**
(FIPS 204), the post-quantum signature algorithm AD CS supports. Nothing in the existing hierarchies changes.

Names used here (generic, see `docs/NAMING.md`):

| What | Name in this guide |
|---|---|
| Offline root CA host (workgroup, never joined to the domain) | `pqc-root01` |
| Its CA name | `Example-PQC-Root-CA` |
| Enterprise sub CA host (domain member) | `pqc-sub01.corp.example.test` |
| Its CA name | `Example-PQC-Sub-CA` |
| Domain controller (time source) | `dc01.corp.example.test` |
| PKI web server and its alias | `web01.corp.example.test`, alias `pki.corp.example.test`, folder `C:\PKI` served as `/pki` |
| New web subfolder for this hierarchy | `C:\PKI\pqc` = `http://pki.corp.example.test/pki/pqc/` |
| Templates | `Example-PQC-WebServer`, `Example-PQC-ComputerAuth` |
| Your admin account | `CORP\pki-admin` (Domain Admin and Enterprise Admin) |

## Background in five short answers

- **Why ML-DSA?** RSA and elliptic-curve signatures can be broken by a large quantum computer. NIST IR 8547 deprecates them after 2030
  and disallows them after 2035. ML-DSA is the NIST standard replacement for signatures. AD CS can issue it since the May 2026 update.
- **Why a parallel hierarchy, not an upgrade?** Microsoft supports ML-DSA only on **freshly installed** CAs: an existing RSA CA cannot be
  switched. A new hierarchy also lets clients that cannot yet check ML-DSA keep using the classical one undisturbed while you learn.
- **Why an offline root?** The root's key signs everything below it for 20 years. Kept switched off, it cannot be attacked over the
  network. It is started only to sign a sub CA certificate or a new CRL.
- **Why ML-DSA-87 at the root and ML-DSA-65 below?** The three sets are levels 2, 3 and 5 (44, 65, 87). The root key lives longest and
  signs rarely, so it gets the strongest set. The sub CA signs every certificate and CRL; ML-DSA-65 gives a strong level with smaller
  signatures (3,309 bytes instead of 4,627; an RSA-2048 signature is 256). Each CA may use its own set.
- **Why HTTP for CRLs and CA certificates (no LDAP)?** Every client, joined or not, can fetch over HTTP anonymously. Post-quantum CRLs and
  certificates are several times larger than classical ones, and plain web files are the simplest way to serve them. LDAP addresses
  only help domain members and would tie the new hierarchy to the directory.

## What you need

| Machine | Requirement |
|---|---|
| `pqc-root01`, `pqc-sub01` | Windows Server 2025 with the 2026-05 security update (KB5087539) or a later cumulative update. `pqc-sub01` joined to the domain; `pqc-root01` in a workgroup. |
| Clients that must check the new chain | Windows 11 24H2 or 25H2 with the 2025-10 non-security update (KB5067036) or later, or Windows Server 2025 at the level above. Older Windows cannot check an ML-DSA signature. |
| `web01` | The existing `/pki` virtual directory (anonymous, plain HTTP, `.crt` and `.crl` MIME types). |

## Steps

### A. Check the platform (both servers, local Administrator)

1. **On `pqc-root01` and `pqc-sub01`:** `Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'` (product name, build)
   and `Get-HotFix`. You want Windows Server 2025 with KB5087539 or a later cumulative update.
   *Why:* without that update the ML-DSA providers are not offered by AD CS setup. Stop here if it is missing.
2. **On both:** `certutil -oid 2.16.840.1.101.3.4.3.19` should answer "ML-DSA-87" with the CNG name `ML-DSA:87`.
   *Why:* a quick read-only sign that Windows itself knows the algorithm. It does **not** prove AD CS support (a pre-release build in the
   lab knew the name too); the update level in step 1 does.
3. **On `pqc-root01`:** point its clock at the domain controller:
   `w32tm /config /manualpeerlist:dc01.corp.example.test /syncfromflags:manual /update`, then `w32tm /resync` and `w32tm /query /status`.
   *Why:* the root certificate's start date and every CRL date come from this clock. A workgroup computer does not follow the domain by itself.

### B. The offline root CA (`pqc-root01`, local Administrator)

4. Write `C:\Windows\CAPolicy.inf` **before** setup:
   ```
   [Version]
   Signature="$Windows NT$"
   [Certsrv_Server]
   LoadDefaultTemplates=0
   CRLPeriod=Weeks
   CRLPeriodUnits=26
   CRLDeltaPeriodUnits=0
   [CRLDistributionPoint]
   [AuthorityInformationAccess]
   ```
   *Why:* setup reads this file only while installing. The two empty sections keep addresses out of the root's own certificate (nothing
   checks a root's revocation, and a dead link would live for 20 years). No delta CRL: it would expire while the root is switched off.
5. `Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`, then
   `Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName 'Example-PQC-Root-CA' -CryptoProviderName 'ML-DSA:87#Microsoft Software Key Storage Provider' -HashAlgorithmName NoHash -ValidityPeriod Years -ValidityPeriodUnits 20`
   (add the `-KeyLength` value Microsoft's page gives for ML-DSA-87 **(confirm)**).
   *Why:* the provider name picks ML-DSA and the parameter set; ML-DSA hashes internally, so the hash setting is `NoHash`. The Microsoft
   Software Key Storage Provider is the in-box CNG provider (legacy CSPs cannot do ML-DSA).
6. Set the CA's addresses and policy. Write the two address lists as **multi-string** values (one entry per line; `certutil -setreg`
   with line breaks stores one broken entry):
   ```powershell
   $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\Example-PQC-Root-CA'
   Set-ItemProperty $k CRLPublicationURLs -Type MultiString -Value @(
     '1:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl',
     '2:http://pki.corp.example.test/pki/pqc/%3%8%9.crl')
   Set-ItemProperty $k CACertPublicationURLs -Type MultiString -Value @(
     '1:C:\Windows\system32\CertSrv\CertEnroll\%1_%3%4.crt',
     '2:http://pki.corp.example.test/pki/pqc/%3%4.crt')
   certutil -setreg CA\ValidityPeriod Years
   certutil -setreg CA\ValidityPeriodUnits 10
   certutil -setreg CA\AuditFilter 127
   auditpol /set /subcategory:"Certification Services" /success:enable /failure:enable
   ```
   *Why:* flag 1 = the CA writes the file locally; flag 2 = the address goes into issued certificates. HTTP only, no LDAP (see above).
   Issued CA certificates last 10 years, half the root's life. Auditing needs both the CA filter and the Windows audit policy.
7. **Choose the first CRL's length so both offline roots share one maintenance day.** The classical offline root's next CRL publish is
   planned for 30 May 2027. Set `CRLPeriod Days` and `CRLPeriodUnits` = the number of days from today to about 29 May 2027, publish once,
   then set `CRLPeriod Weeks` / `CRLPeriodUnits 26` back.
   *Why:* one ceremony day for both roots is easier to remember and to staff. Check with `certutil -dump <crl>`: "Next CRL Publish" and
   "Next Update" must fall before 30 May 2027.
8. `Restart-Service CertSvc`; `certutil -crl`. Check the root certificate with `certutil -dump`: signature algorithm ML-DSA-87, public key
   ML-DSA-87, 20 years, no CDP or AIA extension.

### C. Publish the root (`web01` and AD, `CORP\pki-admin`)

9. **On `web01`:** create `C:\PKI\pqc` (it inherits the `/pki` settings: anonymous, plain HTTP, MIME types). Copy the root's `.crt`
   (the DER file from `C:\Windows\System32\CertSrv\CertEnroll`, renamed to `Example-PQC-Root-CA.crt`) and its `.crl` there.
   In a real company the files travel on removable media kept with the root; the root has no network.
   *Check:* an anonymous GET of both URLs answers 200 with `application/pkix-cert` / `application/pkix-crl`.
10. **On `web01` as an Enterprise Admin:** `certutil -dspublish -f Example-PQC-Root-CA.crt RootCA` (Certification Authorities and AIA)
    and `certutil -dspublish -f Example-PQC-Root-CA.crl pqc-root01` (its CRL under CDP).
    *Why:* domain members trust a root that is in Certification Authorities, through AD, with no GPO change. After `gpupdate /force` (or
    the next policy refresh) the root is in each member's enterprise Root store.

### D. The enterprise sub CA (`pqc-sub01`, `CORP\pki-admin`)

11. Write `C:\Windows\CAPolicy.inf`: `[BasicConstraintsExtension]` `PathLength=0`, `Critical=Yes`; `[Certsrv_Server]` `LoadDefaultTemplates=0`,
    `CRLPeriod=Weeks`, `CRLPeriodUnits=1`, `CRLDeltaPeriod=Days`, `CRLDeltaPeriodUnits=1`.
    *Why:* path length 0 means this CA may issue only end-entity certificates; no default templates means nothing is issued until you
    publish a template on purpose.
12. `Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`, then
    `Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName 'Example-PQC-Sub-CA' -CryptoProviderName 'ML-DSA:65#Microsoft Software Key Storage Provider' -HashAlgorithmName NoHash -OutputCertRequestFile C:\LabCA\Example-PQC-Sub-CA.req`
    (over PowerShell remoting add `-Credential` of an Enterprise Admin: setup writes to AD and a remote session cannot pass your sign-in on).
13. **The ceremony (on `pqc-root01`):** start the root, carry the `.req` file to it, then
    `certreq -submit -config "pqc-root01\Example-PQC-Root-CA" Example-PQC-Sub-CA.req` (held as pending),
    `certutil -resubmit <RequestId>`, `certreq -retrieve <RequestId> Example-PQC-Sub-CA.crt`.
    *Check:* `certutil -dump`: issuer `Example-PQC-Root-CA`, 10 years, ML-DSA-65 key, ML-DSA-87 signature, path length 0, CDP and AIA on
    `http://pki.corp.example.test/pki/pqc/`.
14. **On `pqc-sub01`:** install the certificate. The cleaner way the lab learned (`docs/LAB-BUILD.md` 7.3, step 4): import it into the
    computer store, `Uninstall-AdcsCertificationAuthority -Force`, then run setup again with
    `-CertificateID <thumbprint>` (and `-Credential`). The CA starts and, as AD CS always does, writes itself to **Enrollment Services**,
    **AIA** and **NTAuth**. Note the NTAuth addition: from now on certificates of this CA can be used for smart-card style domain sign-in
    if a template allows it.
15. Set the sub CA's addresses the same way as step 6, HTTP only:
    CRL `65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl`, `65:\\web01.corp.example.test\PKIPQC$\%3%8%9.crl`,
    `6:http://pki.corp.example.test/pki/pqc/%3%8%9.crl`; CA certificate `1:...\CertEnroll\%1_%3%4.crt`,
    `2:http://pki.corp.example.test/pki/pqc/%3%4.crt`; `CA\ValidityPeriodUnits 2` years; `AuditFilter 127` and the audit policy;
    `Restart-Service CertSvc`; `certutil -crl`. Copy the sub CA's DER `.crt` to `C:\PKI\pqc` once by hand.
    *Why:* flag 65 = publish base and delta CRLs to that location; 6 = put the address in issued certificates (2) and in the CRL's
    "freshest CRL" (4). The CA can copy its CRLs to the web folder itself only through a share it may write to: on `web01`, a share
    of `C:\PKI\pqc` (here `PKIPQC$`) with Change for the sub CA's computer account and a firewall rule for port 445 from its address.
16. **Shut the root down** (`Stop-Computer`) once the sub CA runs and both CRLs are published. It stays off until its next CRL ceremony.

### E. Templates (`pqc-sub01` or any computer with the Certificate Templates console, `CORP\pki-admin`)

17. In `certtmpl.msc`, duplicate **Web Server**. Compatibility: Certification Authority **Windows Server 2008** or later, Certificate
    recipient **Windows Vista / Server 2008** or later. Name it `Example-PQC-WebServer`.
    Cryptography: Provider Category **Key Storage Provider**, Algorithm name **ML-DSA:65**. Request Handling: Purpose **Signature**
    (the Web Server template starts as "Signature and encryption"; ML-DSA cannot encrypt). Security: remove the defaults you do not want;
    Enroll for Domain Admins and the computers that may request it.
    *Why signature only:* ML-DSA signs; it cannot encrypt or agree a key. Post-quantum key exchange (ML-KEM) is not in AD CS yet.
18. Duplicate **Workstation Authentication** the same way as `Example-PQC-ComputerAuth` (Client Authentication, subject built from AD).
19. Publish both **on `Example-PQC-Sub-CA` only**: `certutil -config "pqc-sub01.corp.example.test\Example-PQC-Sub-CA" -SetCATemplates +Example-PQC-WebServer`
    (and the same for the second), or "Certificate Template to Issue" in `certsrv.msc`.

### F. First certificates and chain checks (`web01`, elevated, `CORP\pki-admin`)

20. Computer authentication: `Get-Certificate -Template Example-PQC-ComputerAuth -CertStoreLocation Cert:\LocalMachine\My`.
21. Web server (the name comes from the request): an INF file for `certreq -new` with `KeyAlgorithm = "ML-DSA:65"`,
    `ProviderName = "Microsoft Software Key Storage Provider"`, `MachineKeySet = TRUE`, `KeyUsage = 0x80` (digital signature), the subject
    and DNS names, and `[RequestAttributes] CertificateTemplate = Example-PQC-WebServer`; then `certreq -submit` and `certreq -accept`.
    Do not bind it to a web site in a pilot.
22. Export each certificate and run `certutil -verify -urlfetch <file>.cer`: every element must be fetched from
    `http://pki.corp.example.test/pki/pqc/` and the leaf revocation check must pass.
23. Try the same check on a client of each Windows version you run. A client below the levels in "What you need" fails the signature
    check: write down which and why; that is the list of relying parties to update before ML-DSA leaves the pilot.

## Not in this pilot

- **OCSP.** Plan one dedicated Online Responder server on Windows Server 2025 at the ML-DSA update level: it can then serve all three
  hierarchies, including ML-DSA response signing (Microsoft Learn: "Configure Online Responders (OCSP) to use ML-DSA").
- **NDES** cannot enrol ML-DSA certificates yet (Microsoft Learn, ML-DSA overview).
- **Composite and ML-KEM certificates:** announced by Microsoft as a later phase.

## How to undo it

Unpublish and delete the two templates; on `pqc-sub01` `Uninstall-AdcsCertificationAuthority -Force` and remove the role; in AD delete the
sub CA's Enrollment Services, AIA, KRA and CDP objects and its NTAuth value, and the root's Certification Authorities, AIA and CDP
objects; on `web01` delete `C:\PKI\pqc`, the share and the firewall rule. The two servers can then be reinstalled.

## Sources (read 2026-12-08; paraphrased)

- Microsoft Learn: "What is ML-DSA support in AD CS?", "Post-quantum cryptography in AD CS overview", "Configure a certification
  authority to use ML-DSA in Windows Server", "Configure certificate templates for ML-DSA in Windows Server", "Configure Online
  Responders (OCSP) to use ML-DSA in Windows Server" (learn.microsoft.com, windows-server/identity/ad-cs/).
- NIST FIPS 204 (ML-DSA parameter sets and sizes); NIST IR 8547 (transition dates).
- RFC 9881 (ML-DSA algorithm identifiers in X.509).
- This lab's classical builds: `docs/LAB-BUILD.md` sections 1 to 7.
