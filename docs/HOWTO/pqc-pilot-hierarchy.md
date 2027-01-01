# How to build a post-quantum (ML-DSA) pilot hierarchy in AD CS

> **Status: built and verified in the lab** (session LAB-6, run 2, 2026-12-08; record `docs/LAB-6.md`). Every step below is what was
> actually done, with the values that worked and the traps that were hit.
>
> **Platform note.** The lab pilot runs on the **Windows Server 2028 Datacenter preview** (build 29706), by owner decision D46, because
> that is what the lab servers run. A preview build expires (this one on 2027-10-15) and is not supported in production.
> **In production use Windows Server 2025 with the May 2026 security update (KB5087539) or a later cumulative update**: that is the
> platform Microsoft documents for ML-DSA in AD CS.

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
| New web subfolder for this hierarchy | `C:\PKI\pqc` = `http://pki.corp.example.test/pki/pqc/`, share `PKIPQC$` |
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
  certificates are several times larger than classical ones (in the lab: root certificate 7,476 bytes, sub CA certificate 7,125 bytes,
  an empty root CRL 4,824 bytes; a classical RSA root certificate is about 1,300). Plain web files are the simplest way to serve them.
  LDAP addresses only help domain members and would tie the new hierarchy to the directory.

## What you need

| Machine | Requirement |
|---|---|
| `pqc-root01`, `pqc-sub01` | Production: Windows Server 2025 with KB5087539 (2026-05) or a later cumulative update. Lab: Windows Server 2028 preview build 29706 (D46). `pqc-sub01` joined to the domain; `pqc-root01` in a workgroup. |
| Clients that must check the new chain | Windows 11 24H2 or 25H2 with the 2025-10 non-security update (KB5067036) or later, or Windows Server 2025 at the level above. Older Windows cannot check an ML-DSA signature. |
| `web01` | The existing `/pki` virtual directory (anonymous, plain HTTP, `.crt` and `.crl` MIME types). |

Key lengths that setup expects (Microsoft's sizes table: public key bytes x 8): ML-DSA-44 **10496**, ML-DSA-65 **15616**, ML-DSA-87 **20736**.

## Steps

### A. Check the platform (both servers, local Administrator)

1. **On `pqc-root01` and `pqc-sub01`:** `Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'` (product name, build) and
   `Get-HotFix`. Production: Windows Server 2025 with KB5087539 or later. Write the build down; for a preview also its expiry date
   (shown by `winver`, and in the build's announcement).
   *Why:* without that update level the ML-DSA providers are not offered by AD CS setup. A preview must be moved to a supported release
   before it expires (plan a CA backup and restore).
2. **On both:** `certutil -oid 2.16.840.1.101.3.4.3.19` answers "ML-DSA-87" with the CNG name `ML-DSA:87`, and
   `certutil -csplist -v` lists the algorithm `ML-DSA` under **Microsoft Software Key Storage Provider**.
   *Why:* a quick read-only sign that Windows itself knows the algorithm. It does not prove AD CS support; step 5 does.
3. **On `pqc-root01`:** point its clock at the domain controller:
   `w32tm /config /manualpeerlist:"dc01.corp.example.test,0x8" /syncfromflags:manual /update`, then `w32tm /resync` and
   `w32tm /query /source`.
   *Why:* the root certificate's start date and every CRL date come from this clock. A workgroup computer does not follow the domain by
   itself (the lab root pointed at an internet time server).

### B. The offline root CA (`pqc-root01`, local Administrator)

4. Write `C:\Windows\CAPolicy.inf` **before** setup:
   ```
   [Version]
   Signature="$Windows NT$"

   [Certsrv_Server]
   RenewalKeyLength=20736
   RenewalValidityPeriod=Years
   RenewalValidityPeriodUnits=20
   CRLPeriod=Days
   CRLPeriodUnits=170
   CRLDeltaPeriod=Days
   CRLDeltaPeriodUnits=0
   LoadDefaultTemplates=0
   AlternateSignatureAlgorithm=0

   [CRLDistributionPoint]

   [AuthorityInformationAccess]
   ```
   *Why:* setup reads this file only while installing. The two empty sections keep addresses out of the root's own certificate (nothing
   checks a root's revocation, and a dead link would live for 20 years). No delta CRL: it would expire while the root is switched off.
   `CRLPeriodUnits=170` days is only for the first CRL (step 7); the renewal key length matches ML-DSA-87.
5. `Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`, then
   `Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName 'Example-PQC-Root-CA' -CryptoProviderName 'ML-DSA:87#Microsoft Software Key Storage Provider' -KeyLength 20736 -HashAlgorithmName NoHash -ValidityPeriod Years -ValidityPeriodUnits 20`.
   Tip: run it once with `-WhatIf` first; it shows the settings setup will use.
   *Why:* the provider name picks ML-DSA and the parameter set; ML-DSA hashes internally, so the hash setting is `NoHash`. The Microsoft
   Software Key Storage Provider is the in-box CNG provider (legacy CSPs cannot do ML-DSA). Without `-KeyLength` setup fills in 2048,
   which means nothing for ML-DSA: give the real size.
   *Check:* `certutil -dump C:\Windows\System32\CertSrv\CertEnroll\*.crt`: signature and public key algorithm `2.16.840.1.101.3.4.3.19
   ML-DSA-87`, public key length 20736 bits, 20 years, no CDP or AIA extension.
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
   Issued CA certificates last 10 years, half the root's life. Auditing needs both the CA filter and the Windows audit policy. Setup's
   defaults (LDAP, `file://`, `http://<host>/CertEnroll`) are all replaced.
7. **Make the first CRL end close to the classical offline root's, so both roots share one maintenance day.** The classical offline root's
   next CRL is due before 30 May 2027. `Restart-Service CertSvc`, wait until `certutil -ping` answers (some seconds; before that the next
   command fails with 0x800706ba and writes nothing), `certutil -crl`, then
   `certutil -dump C:\Windows\System32\CertSrv\CertEnroll\Example-PQC-Root-CA.crl`: in the lab "Next CRL Publish" 2027-05-27 and
   "NextUpdate" 2027-05-28, signed ML-DSA-87. Then set the regular period for later ceremonies:
   `certutil -setreg CA\CRLPeriod Weeks`, `certutil -setreg CA\CRLPeriodUnits 26`, `Restart-Service CertSvc` (the CRL already published
   keeps its dates).
   *Why:* one ceremony day for both roots is easier to remember and to staff. In the lab, 170 days counted from 8 December (plus the CA's
   small automatic overlap) landed two days before the date wanted. Count the days from your own ceremony date.

### C. Publish the root (`web01` and AD, `CORP\pki-admin`)

8. **On `web01`:** create `C:\PKI\pqc` (it inherits the `/pki` settings: anonymous, plain HTTP, MIME types). Copy the root's certificate
   from `C:\Windows\System32\CertSrv\CertEnroll` (a DER file named `pqc-root01_Example-PQC-Root-CA.crt`) there as
   `Example-PQC-Root-CA.crt`, and its CRL as `Example-PQC-Root-CA.crl`.
   In a real company the files travel on removable media kept with the root; the root has no network.
   *Check:* an anonymous GET of both URLs answers 200 with `application/pkix-cert` / `application/pkix-crl`.
9. **On `web01` as an Enterprise Admin:** `certutil -dspublish -f Example-PQC-Root-CA.crt RootCA` (Certification Authorities and AIA)
   and `certutil -dspublish -f Example-PQC-Root-CA.crl pqc-root01` (its CRL under CDP, in a container named after the host).
   *Why:* domain members trust a root that is in Certification Authorities, through AD, with no GPO change. `certutil -pulse` (or the next
   policy refresh) puts it into each member's enterprise Root store; do it on `pqc-sub01` before step 13.

### D. The enterprise sub CA (`pqc-sub01`, `CORP\pki-admin`)

10. Write `C:\Windows\CAPolicy.inf`:
    ```
    [Version]
    Signature="$Windows NT$"

    [BasicConstraintsExtension]
    PathLength=0
    Critical=Yes

    [Certsrv_Server]
    RenewalKeyLength=15616
    LoadDefaultTemplates=0
    CRLPeriod=Weeks
    CRLPeriodUnits=1
    CRLDeltaPeriod=Days
    CRLDeltaPeriodUnits=1
    AlternateSignatureAlgorithm=0
    ```
    *Why:* path length 0 means this CA may issue only end-entity certificates; no default templates means nothing is issued until you
    publish a template on purpose.
11. `Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools`, then
    `Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName 'Example-PQC-Sub-CA' -CryptoProviderName 'ML-DSA:65#Microsoft Software Key Storage Provider' -KeyLength 15616 -HashAlgorithmName NoHash -OutputCertRequestFile C:\LabCA\Example-PQC-Sub-CA.req`.
    Over PowerShell remoting add `-Credential` of an Enterprise Admin: setup writes to AD and a remote session cannot pass your sign-in on.
    Setup ends with a warning that the installation is incomplete: expected, the certificate comes from the root.
12. **The ceremony (on `pqc-root01`):** start the root, carry the `.req` file to it, then
    `certreq -submit -config "pqc-root01\Example-PQC-Root-CA" Example-PQC-Sub-CA.req` (held as pending),
    `certutil -resubmit <RequestId>`, `certreq -retrieve -config "pqc-root01\Example-PQC-Root-CA" <RequestId> Example-PQC-Sub-CA.crt`.
    *Check:* `certutil -dump`: issuer `Example-PQC-Root-CA`, 10 years, ML-DSA-65 key (15616 bits), ML-DSA-87 signature, path length 0,
    CDP and AIA on `http://pki.corp.example.test/pki/pqc/` only.
    *Trap:* `certreq -retrieve` writes the certificate as **Base64 text**. Do not publish that file on the web; publish the DER copy the
    CA writes to its own `CertEnroll` folder in step 13.
13. **On `pqc-sub01`:** install the certificate. In the lab `certreq -accept` refused it (0x80094004, "the requested property value is
    empty": the request was made by CA setup, not by `certreq`). What worked:
    `certutil -addstore My Example-PQC-Sub-CA.crt`, then `certutil -repairstore My <thumbprint>` (links the CA's ML-DSA key to the
    certificate; it ends with "Signature test passed"), then `Uninstall-AdcsCertificationAuthority -Force` (removes only the incomplete
    configuration) and setup again with `-CertificateID <thumbprint>` (and `-Credential`).
    The CA starts and, as AD CS always does, writes itself to **Enrollment Services**, **AIA**, **KRA** and **NTAuth**, adds its computer
    account to **Cert Publishers**, and publishes its first CRL to a **CDP** container in AD. Note the NTAuth addition: from now on
    certificates of this CA can be used for smart-card style domain sign-in if a template allows it.
14. **On `web01`:** let the CA publish its own CRLs. Create the share and give the CA's computer account write rights on the subfolder only:
    `icacls C:\PKI\pqc /grant "CORP\pqc-sub01$:(OI)(CI)M"` and
    `New-SmbShare -Name 'PKIPQC$' -Path C:\PKI\pqc -ChangeAccess 'CORP\pqc-sub01$','BUILTIN\Administrators'`.
    Check the firewall before adding a rule: in the lab the built-in rule "File and Printer Sharing (Restrictive) (SMB-In)" already allowed
    port 445 on the domain profile, so no new rule was needed. Otherwise add one inbound rule for TCP 445 from the sub CA's address only.
    *Why:* the CA copies each new CRL itself, so nobody has to copy CRLs by hand every week. The share reaches only the new subfolder.
15. **On `pqc-sub01`:** set the addresses, HTTP only:
    ```powershell
    $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\Example-PQC-Sub-CA'
    Set-ItemProperty $k CRLPublicationURLs -Type MultiString -Value @(
      '65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl',
      '65:\\web01.corp.example.test\PKIPQC$\%3%8%9.crl',
      '6:http://pki.corp.example.test/pki/pqc/%3%8%9.crl')
    Set-ItemProperty $k CACertPublicationURLs -Type MultiString -Value @(
      '1:C:\Windows\system32\CertSrv\CertEnroll\%1_%3%4.crt',
      '1:\\web01.corp.example.test\PKIPQC$\%3%4.crt',
      '2:http://pki.corp.example.test/pki/pqc/%3%4.crt')
    certutil -setreg CA\CRLOverlapPeriod Hours;      certutil -setreg CA\CRLOverlapUnits 48
    certutil -setreg CA\CRLDeltaOverlapPeriod Hours; certutil -setreg CA\CRLDeltaOverlapUnits 12
    certutil -setreg CA\ValidityPeriod Years;        certutil -setreg CA\ValidityPeriodUnits 2
    certutil -setreg CA\AuditFilter 127
    auditpol /set /subcategory:"Certification Services" /success:enable /failure:enable
    Restart-Service CertSvc
    # Wait until the CA answers: before that the next command fails and writes no CRL.
    $n = 0; do { Start-Sleep 2; $n++; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30)
    certutil -crl
    ```
    Copy the sub CA's DER certificate from its `CertEnroll` folder to `C:\PKI\pqc\Example-PQC-Sub-CA.crt` once by hand (the CA writes
    certificate files only at install and renewal).
    *Why:* flag 65 = publish base and delta CRLs to that location; 6 = put the address in issued certificates (2) and in the CRL's
    "freshest CRL" (4). In the lab `certutil -crl` wrote the base and delta CRLs (3,642 and 3,575 bytes, signed ML-DSA-65) to the share by
    itself. The CA's event "no valid certificate templates" (event 44) is normal until step 18.
16. **In AD (as an Enterprise Admin): remove the CRL object setup left behind.** Setup published the first CRL to
    `CN=Example-PQC-Sub-CA,CN=pqc-sub01,CN=CDP,...` before step 15 switched to HTTP only. Nothing points to it and the CA never updates it
    again, so it goes stale and expires a week later (the health check reported it as an outdated CRL in AD). Export it, then delete the
    `CN=pqc-sub01` container under CDP.
17. **Shut the root down** (`Stop-Computer`) once the sub CA runs and both CRLs are published. It stays off until its next CRL ceremony.

### E. Templates (any computer with the Certificate Templates console, `CORP\pki-admin`)

18. In `certtmpl.msc`, duplicate **Web Server**. Compatibility: Certification Authority **Windows Server 2008** or later, Certificate
    recipient **Windows Vista / Server 2008** or later. Name it `Example-PQC-WebServer`.
    Cryptography: Provider Category **Key Storage Provider**, Algorithm name **ML-DSA:65**. Request Handling: Purpose **Signature**
    (the Web Server template starts as "Signature and encryption"; ML-DSA cannot encrypt); key usage digital signature only. Subject
    Name: supplied in the request, so require **CA certificate manager approval** (Issuance Requirements): someone checks the names.
    Security: Enroll only for Domain Admins and the computers that may request it; no Autoenroll.
    *Why signature only:* ML-DSA signs; it cannot encrypt or agree a key. Post-quantum key exchange (ML-KEM) is not in AD CS yet.
19. Duplicate **Workstation Authentication** the same way as `Example-PQC-ComputerAuth` (Client Authentication; subject and DNS name built
    from AD, so no approval is needed).
    What the console stores, and what the CA needs: the template's cryptography attribute (`msPKI-RA-Application-Policies`) holds
    `msPKI-Asymmetric-Algorithm` = `ML-DSA:65`, `msPKI-Hash-Algorithm` and `msPKI-Key-Usage` = 2 (signing). In the lab the templates were
    scripted first **without** the hash entry, and the CA refused to load them (event 77, "[msPKI-Hash-Algorithm] Element not found";
    requests denied with 0x80094800 "template not supported by this CA"). With `msPKI-Hash-Algorithm` = `SHA256` (the console's default
    value) the CA loaded them and issued ML-DSA certificates. Minimum key size 15616.
20. Publish both **on `Example-PQC-Sub-CA` only**: "Certificate Template to Issue" in `certsrv.msc`, or
    `certutil -config "pqc-sub01.corp.example.test\Example-PQC-Sub-CA" -SetCATemplates +Example-PQC-WebServer` (and the same for the
    second). Then `certutil -pulse` on the CA and `Restart-Service CertSvc` so the CA reads the new templates at once.

### F. First certificates and chain checks (`web01`, elevated, `CORP\pki-admin`)

21. Computer authentication: `Get-Certificate -Template Example-PQC-ComputerAuth -CertStoreLocation Cert:\LocalMachine\My` (issued at
    once: key ML-DSA-65, signature ML-DSA-65, key not exportable).
22. Web server (the name comes from the request):
    `Get-Certificate -Template Example-PQC-WebServer -SubjectName 'CN=web01.corp.example.test' -DnsName 'web01.corp.example.test' -CertStoreLocation Cert:\LocalMachine\My`
    answers **Pending**. A CA manager checks the names and approves it on the CA (`certutil -resubmit <RequestId>`, or "Issue" in
    `certsrv.msc`); then `Get-Certificate -Request (Get-Item Cert:\LocalMachine\Request\<thumbprint>)` installs it.
    Do not bind it to a web site in a pilot.
23. Export each certificate (`[IO.File]::WriteAllBytes('leaf.cer', (Get-Item Cert:\LocalMachine\My\<thumbprint>).RawData)`) and run
    `certutil -verify -urlfetch leaf.cer`. In the lab both chains passed: the sub CA certificate, the root's CRL and the sub CA's base and
    delta CRLs were all fetched from `http://pki.corp.example.test/pki/pqc/` and verified, and "Leaf certificate revocation check passed".
    The same check passed on `pqc-sub01`.
24. Try the same check on a client of each Windows version you run. A client below the levels in "What you need" fails the signature
    check: write down which and why; that is the list of relying parties to update before ML-DSA leaves the pilot.
    *In the lab:* the dev computer (Windows 11, a newer build than 25H2) and the sub CA passed. The other lab clients were not changed in
    LAB-6. AD lists Windows 11 24H2 and 25H2 clients whose update level is unknown (they need KB5067036 or later), and lab servers that
    AD calls "Windows Server 2025" report a preview build number: **the operating system name alone does not tell you whether a client
    can check ML-DSA.**

## Not in this pilot

- **OCSP.** Plan one dedicated Online Responder server on Windows Server 2025 at the ML-DSA update level: it can then serve all three
  hierarchies, including ML-DSA response signing (Microsoft Learn: "Configure Online Responders (OCSP) to use ML-DSA").
- **NDES** cannot enrol ML-DSA certificates yet (Microsoft Learn, ML-DSA overview).
- **Composite and ML-KEM certificates:** announced by Microsoft as a later phase (the preview's key storage provider already lists
  `Composite-ML-DSA` and `ML-KEM`; AD CS does not issue them).

## What the health check shows today

The product before PQC-1 finds the whole pilot and names the algorithms (ML-DSA-87, ML-DSA-65), but it cannot verify ML-DSA signatures
itself, so it reports each pilot chain as "could not be checked on this computer" and the run as incomplete. Details: `docs/LAB-6.md`
section 8; the fixes belong to PQC-1 (`docs/PQC-DESIGN.md`).

## How to undo it

Unpublish and delete the two templates; on `pqc-sub01` `Uninstall-AdcsCertificationAuthority -Force` and remove the role; in AD delete the
sub CA's Enrollment Services, AIA, KRA (and any CDP) objects, its NTAuth value and its Cert Publishers membership, and the root's
Certification Authorities, AIA and CDP objects; on `web01` delete the share `PKIPQC$`, the folder `C:\PKI\pqc` and any firewall rule you
added. The two servers can then be reinstalled.

## Sources (read 2026-12-08; paraphrased)

- Microsoft Learn: "What is ML-DSA support in AD CS?", "Post-quantum cryptography in AD CS overview", "Configure a certification
  authority to use ML-DSA in Windows Server", "Configure certificate templates for ML-DSA in Windows Server", "Configure Online
  Responders (OCSP) to use ML-DSA in Windows Server" (learn.microsoft.com, windows-server/identity/ad-cs/).
- Microsoft Tech Community: "Announcing Windows Server vNext Preview Build 29706" (the preview and its expiry).
- NIST FIPS 204 (ML-DSA parameter sets and sizes); NIST IR 8547 (transition dates).
- RFC 9881 (ML-DSA algorithm identifiers in X.509).
- This lab's classical builds: `docs/LAB-BUILD.md` sections 1 to 7.
