# Knowledge sources

Every cause, check and fix in `src/Knowledge/Diagnosis*.psd1` ("Probable causes and next steps") rests on the sources below. The knowledge base is paraphrased
from them: no text and no code was copied (quotes are not used at all). Sources are only cited by address; the report never links to them (it is one offline file), and the
window shows the address as text.

**How far each source was read.** Research was done on 2026-11-22 with web search and page fetches. "Read" means the page was fetched and the parts the advice relies on
were read. "Fetched, read in part" means the page was fetched but only names, headings or a section were used. "Search summary only" means the claim comes from a search
result summary: before you act on a fix that cites such a source alone, read the page. Several pages are old TechNet articles (Windows Server 2008 era); the steps are
still valid in principle but screens and names may differ on a current Windows Server. Community and vendor pages (GitHub projects, security research) are cited for the
attack technique only; the fixes for them follow Microsoft guidance where Microsoft gave any.

The date in the last column is the day the source was read. `tests/Diagnosis.Tests.ps1` checks that every source in the knowledge base is listed here with its address
and a date, and that every source is used by at least one topic.

| Id | Title | Publisher | Address | How read | Used by (topics) | Date read |
|---|---|---|---|---|---|---|
| S01 | Error 0x800706ba "The RPC server is unavailable" when you enroll a certificate | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/error-0x800706ba-certificate-enrollment` | Read (the page was fetched and the relevant parts read) | 7 | 2026-11-22 |
| S02 | CertUtil -ping fails: RPC server unavailable (community thread) | Microsoft Q&A | `https://learn.microsoft.com/en-us/answers/questions/1136418/certutil-ping-fails-rpc-server-unavailable` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S03 | Error 0x80092013 (CRYPT_E_REVOCATION_OFFLINE): causes and resolution | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/windows-client/networking/directaccess-clients-unable-connect-error-0x80092013` | Read (the page was fetched and the relevant parts read) | 6 | 2026-11-22 |
| S04 | Common NDES configuration wizard failures | Microsoft Tech Community (Ask the Directory Services Team) | `https://techcommunity.microsoft.com/blog/askds/common-network-device-enrollment-service-ndes-configuration-wizard-failures/3879101` | Read (the page was fetched and the relevant parts read) | 8 | 2026-11-22 |
| S05 | NDES and the dreaded 2 / 10 event IDs: "The parameter is incorrect" | Microsoft Tech Community (Ask the Directory Services Team) | `https://techcommunity.microsoft.com/blog/askds/ndes-and-the-dreaded-2--10-event-ids-stating-%E2%80%9Cthe-parameter-is-incorrect/3906775` | Read (the page was fetched and the relevant parts read) | 3 | 2026-11-22 |
| S06 | Troubleshooting device to NDES server communication for SCEP certificate profiles in Microsoft Intune | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/troubleshoot-scep-certificate-device-to-ndes` | Read (the page was fetched and the relevant parts read) | 11 | 2026-11-22 |
| S07 | Troubleshooting the NDES policy module in Microsoft Intune | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/troubleshoot-scep-certificate-ndes-policy-module` | Fetched, read in part or only for names and headings | 1 | 2026-11-22 |
| S08 | You cannot assign SCEP certificates to devices in Intune after a certificate renewal | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/cannot-assign-scep-certificates` | Fetched, read in part or only for names and headings | 1 | 2026-11-22 |
| S09 | NDES Connector sign-in error 80004003 | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/ndes-connector-signin-error-80004003` | Fetched, read in part or only for names and headings | 1 | 2026-11-22 |
| S10 | Certificate Connector for Microsoft Intune: overview | Microsoft Learn | `https://learn.microsoft.com/en-us/mem/intune/protect/certificate-connector-overview` | Fetched, read in part or only for names and headings | 4 | 2026-11-22 |
| S11 | Configure Certificate Enrollment Web Service (CES) | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-enrollment-web-service` | Fetched, read in part or only for names and headings | 7 | 2026-11-22 |
| S12 | Certificate enrollment web services and certificate key based renewal | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-enrollment-certificate-key-based-renewal` | Fetched, read in part or only for names and headings | 13 | 2026-11-22 |
| S13 | Event ID 66: AD CS Certificate Revocation List (CRL) Publishing | Microsoft TechNet (archive) | `https://technet.microsoft.com/library/dd300123.aspx` | Read (the page was fetched and the relevant parts read) | 5 | 2026-11-22 |
| S14 | CRL and AIA publishing guidance (Practical PKI, part 2) | Microsoft Tech Community (Core Infrastructure and Security Blog) | `https://techcommunity.microsoft.com/blog/coreinfrastructureandsecurityblog/crl--aia-publishing-guidance-practical-pki-part-2/4485713` | Read (the page was fetched and the relevant parts read) | 39 | 2026-11-22 |
| S15 | Configure the CDP and AIA extensions on a CA | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-the-cdp-and-aia-extensions-on-ca1` | Fetched, read in part or only for names and headings | 10 | 2026-11-22 |
| S16 | Certificate Authority disaster recovery steps when no valid CRL can be published | Microsoft Learn (Ask the Directory Services Team archive) | `https://learn.microsoft.com/en-us/archive/blogs/askds/certificate-authority-disaster-recovery-steps-when-smartcard-logon-is-required-but-no-valid-crl-can-be-published` | Fetched, read in part or only for names and headings | 6 | 2026-11-22 |
| S17 | certutil command reference | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certutil` | Fetched, read in part or only for names and headings | 3 | 2026-11-22 |
| S18 | Certificate security posture assessments (ESC4, ESC7, ESC8, ESC11) | Microsoft Learn (Defender for Identity) | `https://learn.microsoft.com/en-us/defender-for-identity/security-posture-assessments/certificates` | Read (the page was fetched and the relevant parts read) | 7 | 2026-11-22 |
| S19 | KB5014754: Certificate-based authentication changes on Windows domain controllers | Microsoft Support | `https://support.microsoft.com/en-us/topic/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers-ad2c23b0-15d8-4340-a468-4d4f3b188f16` | Read (the page was fetched and the relevant parts read) | 4 | 2026-11-22 |
| S20 | ADCS ESC13 abuse technique | SpecterOps | `https://posts.specterops.io/adcs-esc13-abuse-technique-fda4272fbd53` | Fetched, read in part or only for names and headings | 2 | 2026-11-22 |
| S21 | Certipy wiki: privilege escalation (ESC1 to ESC16 explained) | GitHub (Certipy project) | `https://github.com/ly4k/Certipy/wiki/06-%E2%80%90-Privilege-Escalation` | Read (the page was fetched and the relevant parts read) | 18 | 2026-11-22 |
| S22 | Certified Pre-Owned: abusing Active Directory Certificate Services | SpecterOps | `https://specterops.io/research/certified-pre-owned/` | Search summary only (the page itself was not read) | 4 | 2026-11-22 |
| S23 | Maximum tolerance for computer clock synchronization (Kerberos) | Microsoft Learn | `https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/maximum-tolerance-for-computer-clock-synchronization` | Read (the page was fetched and the relevant parts read) | 1 | 2026-11-22 |
| S24 | How to import third-party CA certificates into the Enterprise NTAuth store | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/import-third-party-ca-to-enterprise-ntauth-store` | Search summary only (the page itself was not read) | 7 | 2026-11-22 |
| S25 | Troubleshoot Online Responders | Microsoft TechNet (archive) | `https://technet.microsoft.com/de-de/library/cc725774.aspx` | Search summary only (the page itself was not read) | 3 | 2026-11-22 |
| S26 | Renew a root CA certificate | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/renew-root-ca-certificate` | Search summary only (the page itself was not read) | 12 | 2026-11-22 |
| S27 | Certificate template concepts | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts` | Fetched, read in part or only for names and headings | 7 | 2026-11-22 |
| S28 | Locksmith: AD CS misconfiguration finder and fixer (project page) | GitHub (Trimarc) | `https://github.com/TrimarcJake/Locksmith` | Fetched, read in part or only for names and headings | 6 | 2026-11-22 |
| S29 | PSPKIAudit: PowerShell toolkit for auditing AD CS (project page) | GitHub (GhostPack) | `https://github.com/GhostPack/PSPKIAudit` | Fetched, read in part or only for names and headings | 1 | 2026-11-22 |
| S30 | KB5005413: Mitigating NTLM relay attacks on Active Directory Certificate Services | Microsoft Support | `https://support.microsoft.com/help/5005413` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S31 | Security assessment: edit vulnerable Certificate Authority setting (ESC6) | Microsoft Learn (Defender for Identity) | `https://learn.microsoft.com/en-gb/defender-for-identity/security-assessment-edit-vulnerable-ca-setting` | Search summary only (the page itself was not read) | 1 | 2026-11-22 |
| S32 | Basic CRL checking with certutil | Microsoft Learn (PKI blog archive) | `https://learn.microsoft.com/en-gb/archive/blogs/pki/basic-crl-checking-with-certutil` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S33 | Decommissioning an old certification authority without affecting previously issued certificates | Microsoft Learn (PKI blog archive) | `https://docs.microsoft.com/en-us/archive/blogs/pki/decommissioning-an-old-certification-authority-without-affecting-previously-issued-certificates-and-then-switching-operations-to-a-new-one` | Search summary only (the page itself was not read) | 10 | 2026-11-22 |
| S34 | SSL/TLS alert protocol and the alert codes | Microsoft Learn (blog archive) | `https://learn.microsoft.com/en-nz/archive/blogs/kaushal/ssltls-alert-protocol-the-alert-codes` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S35 | How to configure the Windows Time service against a large time offset | Microsoft Support | `https://support.microsoft.com/kb/884776` | Search summary only (the page itself was not read) | 1 | 2026-11-22 |
| S36 | Event ID 17: AD CS Online Responder Service | Microsoft TechNet (archive) | `https://technet.microsoft.com/library/cc774551(v=ws.10)` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S37 | Event ID 74: AD CS Certificate Revocation List (CRL) Publishing | Microsoft Learn (archive) | `https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2008-R2-and-2008/cc726336(v=ws.10)` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S38 | Certification Authority configuration to publish certificates in Active Directory of a trusted domain | Microsoft Support | `https://support.microsoft.com/kb/281271` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S39 | HTTP error 500 internal server error (certificate services web pages) | Microsoft Learn | `https://learn.microsoft.com/en-US/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/http-error-500-internal-server-error` | Search summary only (the page itself was not read) | 2 | 2026-11-22 |
| S40 | HTTP 500 errors on CertificateRegistrationSvc verify request in Intune | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/certificateregistrationsvc-verify-request-error` | Search summary only (the page itself was not read) | 1 | 2026-11-22 |
| S41 | Understanding and managing the certificate stores used for smart card logon (NTAuth) | Microsoft Learn (blog archive) | `https://docs.microsoft.com/en-us/archive/blogs/muaddib/understanding-and-managing-the-certificate-stores-used-for-smart-card-logon` | Search summary only (the page itself was not read) | 5 | 2026-11-22 |
| S42 | Service overview and network port requirements for Windows | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/service-overview-and-network-port-requirements` | Read (the page was fetched and the relevant parts read) | 17 | 2026-11-22 |
| S43 | Configure certificate auto-enrollment for Network Policy Server (Group Policy: Certificate Services Client - Auto-Enrollment) | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-server-certificate-autoenrollment` | Read (the page was fetched and the relevant parts read) | 1 | 2026-11-28 |
| S44 | Troubleshoot domain controller location issues in Windows | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-domain-controller-location-issues` | Read (the page was fetched and the relevant parts read) | 2 | 2026-11-28 |
| S45 | The RPC server is unavailable 0x800706ba (community thread: updating the DCOM security settings of a CA by resetting its setup flag) | Microsoft Q&A | `https://learn.microsoft.com/en-us/answers/questions/743186/the-rpc-server-is-unavailable-0x800706ba-win32-172` | Search summary only (the page itself was not read) | 1 | 2026-11-29 |
| S46 | Prepare the CAPolicy.inf file (LoadDefaultTemplates and the other setup settings) | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/prepare-the-capolicy-inf-file` | Search summary (session NIGHT-1): LoadDefaultTemplates applies only when an Enterprise CA is installed; with it off the CA issues nothing until templates are added | 1 | 2026-11-30 |
| S47 | Securing PKI: Appendix B: Certification Authority Audit Filter | Microsoft Learn (previous versions) | `https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn786422(v=ws.11)` | Search summary (session FIX-2): the CA audit filter is a bit mask of seven event categories set with certutil CA\AuditFilter and a service restart; every category on is the value 127 | 1 | 2026-11-30 |
| S48 | Audit Certification Services (Windows audit policy subcategory) | Microsoft Learn (previous versions) | `https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-certification-services` | Search summary (session FIX-2): the CA writes its events only when this Object Access subcategory is on for the CA host, in addition to the CA's own filter | 1 | 2026-11-30 |
| S49 | GetDWORDValue method of the StdRegProv class (WMI registry provider) | Microsoft Learn (previous versions) | `https://learn.microsoft.com/en-us/previous-versions/windows/desktop/regprov/getdwordvalue-method-in-class-stdregprov` | Search summary (session FIX-2): StdRegProv in root\default reads registry values by type (GetDWORDValue, GetStringValue, GetBinaryValue, GetMultiStringValue); 0 means success; PowerShell uses Invoke-CimMethod | 1 | 2026-11-30 |
| S50 | CVE-2024-49019: Active Directory Certificate Services elevation of privilege vulnerability | Microsoft Security Response Center | `https://msrc.microsoft.com/update-guide/vulnerability/CVE-2024-49019` | Search summary (session FIX-2): fixed in the November 12, 2024 security updates; affects certificates issued from schema version 1 templates | 2 | 2026-11-30 |
| S52 | RFC 5280: Internet X.509 PKI Certificate and CRL Profile | IETF | `https://www.rfc-editor.org/rfc/rfc5280` | Read 2026-11-30 (session BUILD-2), the sections on CRL distribution points and authority information access: an HTTP CRL server SHOULD label CRLs application/pkix-crl; an HTTP AIA address serves a single DER certificate or a certs-only CMS bundle |
| S53 | RFC 2585: PKI Operational Protocols: FTP and HTTP | IETF | `https://www.rfc-editor.org/rfc/rfc2585` | Read 2026-11-30 (BUILD-2): registers application/pkix-cert and application/pkix-crl |
| S54 | RFC 6960: X.509 Internet PKI Online Certificate Status Protocol (OCSP) | IETF | `https://www.rfc-editor.org/rfc/rfc6960` | Read 2026-11-30 (BUILD-2): request and response syntax (4.1, 4.2), GET form (Appendix A.1), responseStatus values (malformedRequest, internalError, tryLater, sigRequired, unauthorized), CertID with SHA-1 hashes of the issuer name and key |
| S55 | How to decommission a Windows enterprise certification authority and remove all related objects | Microsoft Learn | `https://learn.microsoft.com/en-us/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/decommission-enterprise-certification-authority-and-remove-objects` | Search summary only (the page itself was not read): uninstalling removes only the Enrollment Services object; AIA, CDP, Certification Authorities, KRA and NTAuth entries stay; keep AIA and CDP while issued certificates are still processed | 5 | 2026-12-02 |
| S56 | RFC 9525: Service Identity in TLS | IETF | `https://www.rfc-editor.org/rfc/rfc9525` | Search summary (session LAB-5): obsoletes RFC 6125; DNS names are checked only through dNSName subject alternative names and IP addresses through iPAddress entries (IP-ID); the common name is not used | 2 | 2026-12-06 |
| S57 | Distribute certificates to Windows devices by using Group Policy | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/distribute-certificates-group-policy` | Search summary (session LAB-5): root certificates are distributed to domain computers through Public Key Policies, Trusted Root Certification Authorities, by a Domain Admin or Enterprise Admin | 1 | 2026-12-06 |
| S58 | RFC 8446: The Transport Layer Security (TLS) Protocol Version 1.3 | IETF | `https://www.rfc-editor.org/rfc/rfc8446` | Known standard, cited for section 4.4.2 (session LAB-5): the server sends its certificate first and each following certificate should certify the one before it, so a server should send its intermediate CA certificates | 1 | 2026-12-06 |
| S59 | Baseline Requirements for the Issuance and Management of Publicly-Trusted TLS Server Certificates (version 2.3.2) | CA/Browser Forum | `https://cabforum.org/working-groups/server/baseline-requirements/requirements/` | Read (session NIGHT-4, PQC-2): section 6.1.5 requires an RSA modulus of at least 2048 bits and an ECDSA key on P-256, P-384 or P-521, "no other algorithms or key sizes"; the change table sunsets all remaining SHA-1 in certificates and CRLs (section 7.1.3.2.1, 2026-09-15). Cited for the weak-today health check (D81) | 1 | 2026-12-10 |
| S60 | NIST SP 800-131A Rev. 2: Transitioning the Use of Cryptographic Algorithms and Key Lengths | NIST | `https://csrc.nist.gov/pubs/sp/800/131/a/r2/final` | Landing page read (session NIGHT-4, PQC-2): final, March 2019 (Rev. 3 in draft). Known standard: SHA-1 is disallowed for generating digital signatures and keys under 112 bits of security (RSA under 2048 bits) are disallowed. Cited for the weak-today health check (D81) | 1 | 2026-12-10 |
| S61 | FIPS 186-5: Digital Signature Standard | NIST | `https://csrc.nist.gov/pubs/fips/186-5/final` | Search result text read (session NIGHT-5): DSA is no longer approved for digital signature generation and may only verify signatures made earlier. Cited for DSA keys in the weak-today health check (D83) | 1 | 2026-12-13 |
| S62 | AD CS: The CRL publication interval for a stand-alone root CA should be at least 30 days | Microsoft Learn | `https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2008-R2-and-2008/dd379541(v=ws.10)` | Page read (session LAB-7): the Best Practices Analyzer asks for a CRL publication interval of 30 days or longer on a stand-alone root. The 30 days of the check of a root's CRL | 1 | 2026-12-24 |
| S63 | How EffectiveDate (thisupdate), NextUpdate and NextCRLPublish are calculated | Microsoft Learn (Windows PKI blog archive) | `https://learn.microsoft.com/en-us/archive/blogs/pki/how-effectivedate-thisupdate-nextupdate-and-nextcrlpublish-are-calculated` | Page read (session LAB-7): how the overlap is calculated and that it is 12 hours at most without own settings | 1 | 2026-12-24 |
| S51 | EKUwu: not just another AD CS ESC (ESC15) | TrustedSec | `https://trustedsec.com/blog/ekuwu-not-just-another-ad-cs-esc` | Search summary (session FIX-2, via several write-ups that cite it): a requester can add an Application Policies extension to a request for a schema version 1 template that takes the subject from the request; an unpatched CA copies it into the certificate, and Windows prefers application policies over the EKU | 2 | 2026-11-30 |

### Lab evidence behind the FIX-1 changes (2026-11-29)

Some advice added in session FIX-1 rests on what Lab Batch 1A proved by repair (`docs/SCENARIOS.md` §2.2 and §3.0, `docs/REMEDIATION-PLAYBOOK.md` RP-01 and
RP-05), in addition to the sources above. It is marked as lab-proven in the text of the cause ("in the lab"), and nothing was copied:

- **A quick 0x800706BA from a CA host has two causes that look alike**: Certificate Services stopped, or a DCOM refusal of the account (topics `CA_NO_ANSWER`,
  `CA_SERVICE_STOPPED`, `RPC_ACCESS_DENIED`). Lab: both seen on the same day for the same account. Sources for the error itself: S01, S42.
- **The DCOM refusal that was proven**: the machine-wide DCOM limits lacked the entry of "Certificate Service DCOM Access" while the group was intact
  (`RPC_ACCESS_DENIED`, cause `com-security-limits`). S01 names the missing entry and the Edit Limits dialogs as the documented repair. The flag method
  (`certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG`, then a restart of the CA service) is community advice (S02, a search summary) that worked in
  the lab; S45 (a second community thread, search summary) gives the same two steps. Re-read on 2026-11-29 by web search: S01 does **not** mention the flag. The DCOM events the
  earlier text promised were not written in the lab, so the confirm step no longer relies on them.
- **A CA that stopped itself at start-up** with 0x80092013 because the CRL of its own CA certificate is published over LDAP only and the directory was not ready
  (`CA_SERVICE_STOPPED`, `CDP_LDAP_ONLY`, `CRL_PUBLICATION_OVERDUE`). Source for the error: S03.
- **NDES answers HTTP 500 when its CA is down** and recovers by itself when the CA is started (`NDES_SERVER_ERROR`, cause `ca-not-available`): lab only
  (NDES events 8 and 2); S04 and S06 describe the event sources.

## Subjects and the sources behind them

| Subject | Topics (ids in the knowledge base) | Main sources |
|---|---|---|
| RPC / DCOM errors (0x800706BA, access denied), CA service state | RPC_ACCESS_DENIED, RPC_NO_ANSWER, CA_NO_ANSWER, CA_SERVICE_STOPPED, PERMISSION_DENIED, NETWORK_PATH_FAIL | S01, S02, S03, S04, S16, S17, S42, S45 |
| CRL and AIA publication, expiry, offline root | CRL_EXPIRED, CRL_EXPIRING, CRL_STALE, CRL_PUBLICATION_FAIL, CRL_PUBLICATION_OVERDUE, OFFLINE_ROOT_CRL_*, ROOT_CRL_DEPENDENCE, AIA_WRONG_CERT | S03, S13, S14, S16, S37, S38, S62, S63 |
| LDAP versus HTTP CDP/AIA, retrieval order | CDP_LDAP_ONLY, RETRIEVAL_ORDER, HTTP_* topics | S14, S15 |
| Delta CRLs | HTTP_BAD_REQUEST, CRL_NUMBER_MISMATCH, OFFLINE_ROOT_CRL_SHORT | S03, S13, S14 |
| OCSP / Online Responder | OCSP_UNUSED, OCSP_ENDPOINT_FAIL | S25, S36 |
| CES / CEP and Web Enrollment | CES_*, CEP_NOT_CONFIGURED, WEB_ENROLLMENT_NOT_FOUND | S11, S12, S18, S30 |
| NDES / SCEP | NDES_* (NDES_SERVER_ERROR also S40; search summary 2026-11-29 of S05, S06, S40 for the causes of HTTP 500) | S04, S05, S06, S40 |
| Intune Certificate Connector | INTUNE_* | S07, S08, S09, S10, S40 |
| TLS problems | TLS_* | S34, S06, S41 |
| Watched addresses (LAB-5) | WATCHED_CERT_EXPIRY, WATCHED_CERT_UNTRUSTED, WATCHED_CERT_NAME, WATCHED_ADDRESS_UNREADABLE | S56, S57, S58, S52, S42 |
| Weak-today cryptography (PQC-2, D81; NIGHT-5, D83) | WEAK_TODAY_CRYPTO | S59, S60, S61, S27 |
| The hash a CA signs with not read (NIGHT-5, D83) | CA_SIGNING_HASH_NOT_READ | S60, S17 |
| NTAuth and AD containers | NTAUTH_*, AD_CA_CERT_NOT_PUBLISHED, CA_GENERATION_UNKNOWN, TEMPLATE_LIST_MISMATCH | S24, S41, S33 |
| Template security, ESC1 to ESC16 | ESC1 to ESC16, TEMPLATE_*, KRA_*, OID_LINK_BROKEN | S18, S19, S20, S21, S22, S28, S29, S31, S50, S51 |
| CA certificate renewal and decommissioning | CA_CERT_EXPIRED, CA_CERT_EXPIRING, CA_CERT_WEAK, CHAIN_*, STALE_CA_OBJECT, CA_LEFTOVER_* | S26, S33, S12, S55 |
| Time skew | CLOCK_SKEW | S23, S35 |
| CA-side settings read on the CA hosts (FIX-2) | CA_AUDIT_OFF, CA_SETTINGS_NEEDS_RIGHTS, CA_SETTINGS_NOT_READ, CA_URLS_NOT_JUDGED (ESC6, ESC7, ESC11, ESC16 above) | S47, S48, S49, S15, S14, S42 |
| Enrollment services found by their answer (FIX-2) | CES_CEP_SIGNIN_REQUIRED, NDES_UNREACHABLE | S11, S12, S30, S04, S06 |

## Limits of this knowledge

- Causes are **probable**, never proven. A cause is ranked from what this run observed (the facts listed under it) on top of how common it is in the sources;
  with no separating observation the finding says so ("Typical").
- The "how to confirm" steps are read-only checks; a test refuses a write verb in them. The "how to fix" steps change things on servers the tool never touches: they are marked
  as actions for the PKI owner.
- Some patterns (ESC5, ESC10, ESC12, ESC14) cannot be detected without rights or reads this tool does not use (AD object permissions, domain controller registry); their entries are
  review guidance only. ESC6, ESC7, ESC11, ESC16 and CA auditing are read from the CA hosts when the account may (FIX-2); ESC15 is a template
  condition whose CA update level cannot be read (Inferred).
- Security research cited here (SpecterOps, Certipy) explains how a weakness works. It is not a recommendation to test it. Use the Microsoft guidance in the fixes.
- Add new sources to `Diagnosis.psd1` (Sources) and to this table together; run the Pester tests.

## Quantum Readiness sources (`src/Knowledge/QuantumReadiness.psd1`, session PQC-1)

The Quantum Readiness section (`docs/PQC-DESIGN.md`) has its own knowledge file and its own source ids (Q1 to Q13). Paraphrased; nothing copied.

| Id | Title | Publisher | Address | How read | Date read |
|---|---|---|---|---|---|
| Q1 | Transition to Post-Quantum Cryptography Standards (NIST IR 8547, final, October 2026) | NIST | `https://csrc.nist.gov/pubs/ir/8547/final` | Read: quantum-vulnerable algorithms deprecated after 2030, disallowed after 2035 | 2026-12-08 |
| Q2 | What is ML-DSA support in AD CS? | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/ml-dsa-overview` | Read | 2026-12-08 |
| Q3 | Configure a certification authority to use ML-DSA | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-ml-dsa-certification-authority` | Read: new installation, CNG key storage provider | 2026-12-08 |
| Q4 | Configure certificate templates for ML-DSA | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-ml-dsa-certificate-templates` | Read: Windows Server 2008 compatibility, key storage provider, Signature purpose | 2026-12-08 |
| Q5 | Configure Online Responders (OCSP) to use ML-DSA | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-ml-dsa-online-responder` | Read | 2026-12-08 |
| Q6 | Post-quantum cryptography in AD CS overview | Microsoft Learn | `https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/post-quantum-cryptography-overview` | Read | 2026-12-08 |
| Q7 | May 12, 2026: KB5087539 (OS Build 26100.32860) | Microsoft Support | `https://support.microsoft.com/en-us/servicing/os/windows-server/2026/05/may-12-2026-kb5087539-os-build-26100-32860` | Read: the build number and that it adds ML-DSA to AD CS | 2026-12-08 |
| Q8 | Post-Quantum Cryptography APIs Now Generally Available on Microsoft Platforms | Microsoft Security Community blog | `https://techcommunity.microsoft.com/blog/microsoft-security-blog/post-quantum-cryptography-apis-now-generally-available-on-microsoft-platforms/4469093` | Search summary | 2026-12-08 |
| Q9 | FIPS 204, Module-Lattice-Based Digital Signature Standard (ML-DSA) | NIST | `https://csrc.nist.gov/pubs/fips/204/final` | Known standard (parameter sets, security categories) | 2026-12-08 |
| Q10 | FIPS 205, Stateless Hash-Based Digital Signature Standard (SLH-DSA) | NIST | `https://csrc.nist.gov/pubs/fips/205/final` | Known standard | 2026-12-08 |
| Q11 | FIPS 203, Module-Lattice-Based Key-Encapsulation Mechanism Standard (ML-KEM) | NIST | `https://csrc.nist.gov/pubs/fips/203/final` | Known standard | 2026-12-08 |
| Q12 | RFC 10073: Composite ML-DSA for use in X.509 Public Key Infrastructure | IETF | `https://www.rfc-editor.org/rfc/rfc10073` | Read (identifiers and test vectors) | 2026-12-08 |
| Q13 | Computer Security Objects Register (algorithm object identifiers) | NIST | `https://csrc.nist.gov/projects/computer-security-objects-register/algorithm-registration` | Read (object identifiers) | 2026-12-08 |
