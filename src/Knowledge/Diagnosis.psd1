# MSPKI Health Check: diagnosis knowledge base. DATA ONLY (Import-PowerShellDataFile reads it; nothing in it is ever run).
# Every non-passing finding gets "Probable causes and next steps" built from the topic that matches it (Rules, then Codes),
# ranked with what the tool observed (Signals). See docs/KNOWLEDGE-SOURCES.md for the sources and docs/ROADMAP.md (Batch H).
#
# The topics themselves live in Diagnosis.Topics.<Area>.psd1 next to this file (Import-PowerShellDataFile refuses a data file
# above a node limit, so one file cannot hold them all; every topic id is unique across the files).
# Topic    : Title, What (plain-language explanation), Causes (ordered: the first is the most common one when nothing was observed),
#            Sources (ids from the Sources table below).
# Cause    : Id, Cause, Confirm (safe, read-only checks), Fix (actions for the PKI owner; this tool never changes anything),
#            Signals (optional: @{ When = regex on the finding text; Weight = score change; Because = what was observed }).
# The text a Signal sees holds what this run OBSERVED: Category, Status, StatusCode, Confidence, Role, Target, Endpoint, Message, each
# Evidence line (as "Evidence: ...") and the layer results (for example "TcpStatus=Pass"). Notes and Remediation are standing explanations
# written by the analyzers, not observations, so a Signal never sees them. A Because text must say what was seen.
# Placeholders in commands: <CAHost>, <CAName>, <Host>, <Url>, <Account>. Real names never appear here (docs/NAMING.md).
# Rules: the first matching rule wins; a rule may name Category, StatusCode (string or list) and Match (regex on Message, Target
# and Notes). Codes: the default topic of each StatusCode, so every code has an entry (tests/Diagnosis.Tests.ps1).
@{
    SchemaVersion = 1
    Updated       = '2026-11-29'

    Sources = @{
        'S01' = @{ Title = 'Error 0x800706ba "The RPC server is unavailable" when you enroll a certificate'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/error-0x800706ba-certificate-enrollment' }
        'S02' = @{ Title = 'CertUtil -ping fails: RPC server unavailable (community thread)'; Publisher = 'Microsoft Q&A'; Url = 'https://learn.microsoft.com/en-us/answers/questions/1136418/certutil-ping-fails-rpc-server-unavailable' }
        'S03' = @{ Title = 'Error 0x80092013 (CRYPT_E_REVOCATION_OFFLINE): causes and resolution'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/networking/directaccess-clients-unable-connect-error-0x80092013' }
        'S04' = @{ Title = 'Common NDES configuration wizard failures'; Publisher = 'Microsoft Tech Community (Ask the Directory Services Team)'; Url = 'https://techcommunity.microsoft.com/blog/askds/common-network-device-enrollment-service-ndes-configuration-wizard-failures/3879101' }
        'S05' = @{ Title = 'NDES and the dreaded 2 / 10 event IDs: "The parameter is incorrect"'; Publisher = 'Microsoft Tech Community (Ask the Directory Services Team)'; Url = 'https://techcommunity.microsoft.com/blog/askds/ndes-and-the-dreaded-2--10-event-ids-stating-%E2%80%9Cthe-parameter-is-incorrect/3906775' }
        'S06' = @{ Title = 'Troubleshooting device to NDES server communication for SCEP certificate profiles in Microsoft Intune'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/troubleshoot-scep-certificate-device-to-ndes' }
        'S07' = @{ Title = 'Troubleshooting the NDES policy module in Microsoft Intune'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/troubleshoot-scep-certificate-ndes-policy-module' }
        'S08' = @{ Title = 'You cannot assign SCEP certificates to devices in Intune after a certificate renewal'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/cannot-assign-scep-certificates' }
        'S09' = @{ Title = 'NDES Connector sign-in error 80004003'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/ndes-connector-signin-error-80004003' }
        'S10' = @{ Title = 'Certificate Connector for Microsoft Intune: overview'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/mem/intune/protect/certificate-connector-overview' }
        'S11' = @{ Title = 'Configure Certificate Enrollment Web Service (CES)'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-enrollment-web-service' }
        'S12' = @{ Title = 'Certificate enrollment web services and certificate key based renewal'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-enrollment-certificate-key-based-renewal' }
        'S13' = @{ Title = 'Event ID 66: AD CS Certificate Revocation List (CRL) Publishing'; Publisher = 'Microsoft TechNet (archive)'; Url = 'https://technet.microsoft.com/library/dd300123.aspx' }
        'S14' = @{ Title = 'CRL and AIA publishing guidance (Practical PKI, part 2)'; Publisher = 'Microsoft Tech Community (Core Infrastructure and Security Blog)'; Url = 'https://techcommunity.microsoft.com/blog/coreinfrastructureandsecurityblog/crl--aia-publishing-guidance-practical-pki-part-2/4485713' }
        'S15' = @{ Title = 'Configure the CDP and AIA extensions on a CA'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-the-cdp-and-aia-extensions-on-ca1' }
        'S16' = @{ Title = 'Certificate Authority disaster recovery steps when no valid CRL can be published'; Publisher = 'Microsoft Learn (Ask the Directory Services Team archive)'; Url = 'https://learn.microsoft.com/en-us/archive/blogs/askds/certificate-authority-disaster-recovery-steps-when-smartcard-logon-is-required-but-no-valid-crl-can-be-published' }
        'S17' = @{ Title = 'certutil command reference'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certutil' }
        'S18' = @{ Title = 'Certificate security posture assessments (ESC4, ESC7, ESC8, ESC11)'; Publisher = 'Microsoft Learn (Defender for Identity)'; Url = 'https://learn.microsoft.com/en-us/defender-for-identity/security-posture-assessments/certificates' }
        'S19' = @{ Title = 'KB5014754: Certificate-based authentication changes on Windows domain controllers'; Publisher = 'Microsoft Support'; Url = 'https://support.microsoft.com/en-us/topic/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers-ad2c23b0-15d8-4340-a468-4d4f3b188f16' }
        'S20' = @{ Title = 'ADCS ESC13 abuse technique'; Publisher = 'SpecterOps'; Url = 'https://posts.specterops.io/adcs-esc13-abuse-technique-fda4272fbd53' }
        'S21' = @{ Title = 'Certipy wiki: privilege escalation (ESC1 to ESC16 explained)'; Publisher = 'GitHub (Certipy project)'; Url = 'https://github.com/ly4k/Certipy/wiki/06-%E2%80%90-Privilege-Escalation' }
        'S22' = @{ Title = 'Certified Pre-Owned: abusing Active Directory Certificate Services'; Publisher = 'SpecterOps'; Url = 'https://specterops.io/research/certified-pre-owned/' }
        'S23' = @{ Title = 'Maximum tolerance for computer clock synchronization (Kerberos)'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/maximum-tolerance-for-computer-clock-synchronization' }
        'S24' = @{ Title = 'How to import third-party CA certificates into the Enterprise NTAuth store'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/import-third-party-ca-to-enterprise-ntauth-store' }
        'S25' = @{ Title = 'Troubleshoot Online Responders'; Publisher = 'Microsoft TechNet (archive)'; Url = 'https://technet.microsoft.com/de-de/library/cc725774.aspx' }
        'S26' = @{ Title = 'Renew a root CA certificate'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/renew-root-ca-certificate' }
        'S27' = @{ Title = 'Certificate template concepts'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts' }
        'S28' = @{ Title = 'Locksmith: AD CS misconfiguration finder and fixer (project page)'; Publisher = 'GitHub (Trimarc)'; Url = 'https://github.com/TrimarcJake/Locksmith' }
        'S29' = @{ Title = 'PSPKIAudit: PowerShell toolkit for auditing AD CS (project page)'; Publisher = 'GitHub (GhostPack)'; Url = 'https://github.com/GhostPack/PSPKIAudit' }
        'S30' = @{ Title = 'KB5005413: Mitigating NTLM relay attacks on Active Directory Certificate Services'; Publisher = 'Microsoft Support'; Url = 'https://support.microsoft.com/help/5005413' }
        'S31' = @{ Title = 'Security assessment: edit vulnerable Certificate Authority setting (ESC6)'; Publisher = 'Microsoft Learn (Defender for Identity)'; Url = 'https://learn.microsoft.com/en-gb/defender-for-identity/security-assessment-edit-vulnerable-ca-setting' }
        'S32' = @{ Title = 'Basic CRL checking with certutil'; Publisher = 'Microsoft Learn (PKI blog archive)'; Url = 'https://learn.microsoft.com/en-gb/archive/blogs/pki/basic-crl-checking-with-certutil' }
        'S33' = @{ Title = 'Decommissioning an old certification authority without affecting previously issued certificates'; Publisher = 'Microsoft Learn (PKI blog archive)'; Url = 'https://docs.microsoft.com/en-us/archive/blogs/pki/decommissioning-an-old-certification-authority-without-affecting-previously-issued-certificates-and-then-switching-operations-to-a-new-one' }
        'S34' = @{ Title = 'SSL/TLS alert protocol and the alert codes'; Publisher = 'Microsoft Learn (blog archive)'; Url = 'https://learn.microsoft.com/en-nz/archive/blogs/kaushal/ssltls-alert-protocol-the-alert-codes' }
        'S35' = @{ Title = 'How to configure the Windows Time service against a large time offset'; Publisher = 'Microsoft Support'; Url = 'https://support.microsoft.com/kb/884776' }
        'S36' = @{ Title = 'Event ID 17: AD CS Online Responder Service'; Publisher = 'Microsoft TechNet (archive)'; Url = 'https://technet.microsoft.com/library/cc774551(v=ws.10)' }
        'S37' = @{ Title = 'Event ID 74: AD CS Certificate Revocation List (CRL) Publishing'; Publisher = 'Microsoft Learn (archive)'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2008-R2-and-2008/cc726336(v=ws.10)' }
        'S38' = @{ Title = 'Certification Authority configuration to publish certificates in Active Directory of a trusted domain'; Publisher = 'Microsoft Support'; Url = 'https://support.microsoft.com/kb/281271' }
        'S39' = @{ Title = 'HTTP error 500 internal server error (certificate services web pages)'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-US/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/http-error-500-internal-server-error' }
        'S40' = @{ Title = 'HTTP 500 errors on CertificateRegistrationSvc verify request in Intune'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/mem/intune/certificates/certificateregistrationsvc-verify-request-error' }
        'S41' = @{ Title = 'Understanding and managing the certificate stores used for smart card logon (NTAuth)'; Publisher = 'Microsoft Learn (blog archive)'; Url = 'https://docs.microsoft.com/en-us/archive/blogs/muaddib/understanding-and-managing-the-certificate-stores-used-for-smart-card-logon' }
        'S42' = @{ Title = 'Service overview and network port requirements for Windows'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/service-overview-and-network-port-requirements' }
        'S43' = @{ Title = 'Configure certificate auto-enrollment for Network Policy Server (the Group Policy setting Certificate Services Client - Auto-Enrollment)'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-server-certificate-autoenrollment' }
        'S44' = @{ Title = 'Troubleshoot domain controller location issues in Windows'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-domain-controller-location-issues' }
        'S46' = @{ Title = 'Prepare the CAPolicy.inf file (LoadDefaultTemplates and the other setup settings)'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/prepare-the-capolicy-inf-file' }
        'S45' = @{ Title = 'The RPC server is unavailable 0x800706ba (community thread: updating the DCOM security settings of a CA by resetting its setup flag)'; Publisher = 'Microsoft Q&A'; Url = 'https://learn.microsoft.com/en-us/answers/questions/743186/the-rpc-server-is-unavailable-0x800706ba-win32-172' }
        'S47' = @{ Title = 'Securing PKI: Appendix B: Certification Authority Audit Filter'; Publisher = 'Microsoft Learn (previous versions)'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn786422(v=ws.11)' }
        'S48' = @{ Title = 'Audit Certification Services (Windows audit policy subcategory)'; Publisher = 'Microsoft Learn (previous versions)'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-certification-services' }
        'S49' = @{ Title = 'GetDWORDValue method of the StdRegProv class (WMI registry provider)'; Publisher = 'Microsoft Learn (previous versions)'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/desktop/regprov/getdwordvalue-method-in-class-stdregprov' }
        'S50' = @{ Title = 'CVE-2024-49019: Active Directory Certificate Services elevation of privilege vulnerability'; Publisher = 'Microsoft Security Response Center'; Url = 'https://msrc.microsoft.com/update-guide/vulnerability/CVE-2024-49019' }
        'S51' = @{ Title = 'EKUwu: not just another AD CS ESC (ESC15)'; Publisher = 'TrustedSec'; Url = 'https://trustedsec.com/blog/ekuwu-not-just-another-ad-cs-esc' }
        'S52' = @{ Title = 'RFC 5280: Internet X.509 Public Key Infrastructure Certificate and CRL Profile (CRL distribution points, authority information access)'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc5280' }
        'S53' = @{ Title = 'RFC 2585: Internet X.509 Public Key Infrastructure Operational Protocols: FTP and HTTP (application/pkix-cert, application/pkix-crl)'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc2585' }
        'S54' = @{ Title = 'RFC 6960: X.509 Internet Public Key Infrastructure Online Certificate Status Protocol (OCSP)'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc6960' }
        'S55' = @{ Title = 'How to decommission a Windows enterprise certification authority and remove all related objects'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/decommission-enterprise-certification-authority-and-remove-objects' }
        'S56' = @{ Title = 'RFC 9525: Service Identity in TLS (DNS-ID and IP-ID matching; the common name is not used)'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc9525' }
        'S57' = @{ Title = 'Distribute certificates to Windows devices by using Group Policy'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/distribute-certificates-group-policy' }
        'S58' = @{ Title = 'RFC 8446: The Transport Layer Security (TLS) Protocol Version 1.3 (section 4.4.2, the certificate list the server sends)'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc8446' }
        'S59' = @{ Title = 'Baseline Requirements for the Issuance and Management of Publicly-Trusted TLS Server Certificates (section 6.1.5 key sizes; 7.1.3 algorithms, SHA-1 sunset)'; Publisher = 'CA/Browser Forum'; Url = 'https://cabforum.org/working-groups/server/baseline-requirements/requirements/' }
        'S60' = @{ Title = 'NIST SP 800-131A Rev. 2: Transitioning the Use of Cryptographic Algorithms and Key Lengths'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/sp/800/131/a/r2/final' }
        'S61' = @{ Title = 'FIPS 186-5: Digital Signature Standard (DSA is no longer approved for making signatures)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/fips/186-5/final' }
        'S62' = @{ Title = 'AD CS: The CRL publication interval for a stand-alone root CA should be at least 30 days'; Publisher = 'Microsoft Learn (Best Practices Analyzer)'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2008-R2-and-2008/dd379541(v=ws.10)' }
        'S63' = @{ Title = 'How EffectiveDate (thisupdate), NextUpdate and NextCRLPublish are calculated'; Publisher = 'Microsoft Learn (Windows PKI blog archive)'; Url = 'https://learn.microsoft.com/en-us/archive/blogs/pki/how-effectivedate-thisupdate-nextupdate-and-nextcrlpublish-are-calculated' }
    }

    Codes = @{
        'DNS_FAIL' = 'DNS_NO_ANSWER'; 'TCP_FAIL' = 'TCP_UNREACHABLE'; 'TIMEOUT' = 'NETWORK_TIMEOUT'; 'HTTP_REDIRECT' = 'HTTP_REDIRECT'
        'HTTP_400' = 'HTTP_BAD_REQUEST'; 'HTTP_401_403' = 'HTTP_AUTH_REFUSED'; 'HTTP_404' = 'HTTP_NOT_FOUND'; 'HTTP_500' = 'HTTP_SERVER_ERROR'
        'HTTP_OTHER' = 'HTTP_OTHER'; 'TLS_HANDSHAKE_FAIL' = 'TLS_HANDSHAKE'; 'TLS_UNTRUSTED_ROOT' = 'TLS_UNTRUSTED'; 'TLS_PARTIAL_CHAIN' = 'TLS_PARTIAL'
        'TLS_NAME_MISMATCH' = 'TLS_NAME'; 'CONTENT_WRONG_TYPE' = 'CONTENT_WRONG_TYPE'; 'CONTENT_MISMATCH' = 'CONTENT_MISMATCH'; 'SIZE_LIMIT' = 'SIZE_LIMIT'
        'RPC_FAIL' = 'RPC_NO_ANSWER'; 'RETRIEVAL_ORDER' = 'RETRIEVAL_ORDER'; 'ENROLLMENT_FAIL' = 'ENROLLMENT_FAIL'; 'SIGNATURE_INVALID' = 'SIGNATURE_INVALID'
        'OBJECT_EXPIRED' = 'OBJECT_EXPIRED'; 'OBJECT_EXPIRING' = 'OBJECT_EXPIRING'; 'STALE_DATA' = 'CRL_STALE'; 'PUBLICATION_FAIL' = 'PUBLICATION_FAIL'
        'RETRIEVAL_FAIL' = 'RETRIEVAL_FAIL'; 'EXPECTED_OFFLINE' = 'EXPECTED_OFFLINE'; 'PERMISSION_DENIED' = 'PERMISSION_DENIED'; 'NOT_CONFIGURED' = 'NOT_CONFIGURED'
        'NOT_DISCOVERED' = 'NOT_DISCOVERED'; 'NOT_APPLICABLE' = 'NOT_APPLICABLE'; 'UNSUPPORTED' = 'UNSUPPORTED'; 'OK' = 'OK'
        'CHAIN_UNTRUSTED_ROOT' = 'CHAIN_UNTRUSTED_ROOT'; 'CHAIN_PARTIAL' = 'CHAIN_PARTIAL'; 'CHAIN_INVALID' = 'CHAIN_INVALID'; 'CONFIG_RISK' = 'CONFIG_RISK'
        'INTERNAL_ERROR' = 'INTERNAL_ERROR'; 'CLOCK_SKEW' = 'CLOCK_SKEW'; 'CONFIG_MISMATCH' = 'CONFIG_MISMATCH'; 'STALE_REFERENCE' = 'STALE_REFERENCE'
        'DIRECTORY_UNAVAILABLE' = 'DIRECTORY_UNAVAILABLE'; 'DIRECTORY_ERROR' = 'DIRECTORY_ERROR'; 'DC_NOT_FOUND' = 'DC_NOT_FOUND'; 'NETWORK_PATH_FAIL' = 'NETWORK_PATH_FAIL'
        'SERVICE_FAILING' = 'HTTP_SERVER_ERROR'; 'SERVICE_STOPPED' = 'CA_SERVICE_STOPPED'; 'CA_NO_ANSWER' = 'CA_NO_ANSWER'
        'PUBLICATION_OVERDUE' = 'CRL_PUBLICATION_OVERDUE'; 'NOT_TESTED' = 'SERVICE_NOT_TESTED'
    }

    # FIX-6 (AUDIT-6B ruling G1-3): rule names given where a finding is made (New-MspkiFinding -Rule), matched before the text rules
    # below. Every name here is used in src\ and every name used there is here (tests/Fix6.RuleNames.Tests.ps1). The text rules stay as
    # the fallback, for findings without a name and for results written by earlier builds.
    RuleTopics = @{
        'cert-publishers-not-checked' = 'CERT_PUBLISHERS_NOT_CHECKED'
        'ca-audit-not-read'           = 'CA_AUDIT_NOT_READ'
        'ca-refuses-requests'         = 'CA_REFUSES_REQUESTS'
        'ca-service-paused'           = 'CA_SERVICE_PAUSED'
        'ca-request-handling'         = 'CA_REQUEST_HANDLING'
        'template-nobody-enrolls'     = 'TEMPLATE_NOBODY_ENROLLS'
        'name-dead-address'           = 'NAME_DEAD_ADDRESS'
        'crl-kind-swapped'            = 'CRL_KIND_SWAPPED'
        'ces-refuses-sign-in'         = 'CES_REFUSES_SIGN_IN'
        'ndes-no-scep-answer'         = 'NDES_NO_SCEP_ANSWER'
        'ca-audit-partly-checked'     = 'CA_AUDIT_PARTLY_CHECKED'
        'ndes-templates-not-read'     = 'NDES_TEMPLATES_NOT_READ'
        'ndes-template-unpublished'   = 'NDES_TEMPLATE_UNPUBLISHED'
        'ndes-template-missing'       = 'NDES_TEMPLATE_MISSING'
        # LAB-7: a CA host that answers on no port (src/Analyzers/Correlation.ps1).
        'pki-host-silent'             = 'PKI_HOST_SILENT'
        # LAB-5: the watch-list (src/Analyzers/WatchList.ps1).
        'watch-cert-expiry'           = 'WATCHED_CERT_EXPIRY'
        'watch-cert-untrusted'        = 'WATCHED_CERT_UNTRUSTED'
        'watch-cert-name'             = 'WATCHED_CERT_NAME'
        'watch-address-unreadable'    = 'WATCHED_ADDRESS_UNREADABLE'
    }
    Rules = @(
        # LAB-5: the watch-list (src/Analyzers/WatchList.ps1); its findings also carry a rule name (RuleTopics above).
        @{ Category = 'Identity'; StatusCode = @('OBJECT_EXPIRED', 'OBJECT_EXPIRING'); Match = '^The watched address'; Topic = 'WATCHED_CERT_EXPIRY' }
        @{ Category = 'Identity'; StatusCode = @('TLS_UNTRUSTED_ROOT', 'TLS_PARTIAL_CHAIN', 'CHAIN_INVALID'); Match = '^The watched address'; Topic = 'WATCHED_CERT_UNTRUSTED' }
        @{ Category = 'Identity'; StatusCode = 'TLS_NAME_MISMATCH'; Match = '^The watched address'; Topic = 'WATCHED_CERT_NAME' }
        @{ Category = 'Identity'; StatusCode = @('DNS_FAIL', 'TCP_FAIL', 'TIMEOUT', 'TLS_HANDSHAKE_FAIL'); Match = '^The certificate of the watched address'; Topic = 'WATCHED_ADDRESS_UNREADABLE' }
        # PQC-2 (D81): the weak-today cryptography health check.
        @{ Category = 'Template'; StatusCode = 'CONFIG_RISK'; Match = '^Weak today:'; Topic = 'WEAK_TODAY_CRYPTO' }
        @{ Category = 'Hierarchy'; StatusCode = 'CONFIG_RISK'; Match = '^Weak today:'; Topic = 'WEAK_TODAY_CRYPTO' }
        # NIGHT-5 (D83): the hash a CA signs with, when this run holds nothing that CA signed.
        @{ Category = 'Hierarchy'; StatusCode = @('NOT_DISCOVERED', 'NOT_APPLICABLE'); Match = 'signing hash of the CA '; Topic = 'CA_SIGNING_HASH_NOT_READ' }
        # LAB-7: no address of an AIA or CDP list worked: not a question of the order.
        @{ StatusCode = 'RETRIEVAL_ORDER'; Match = '^The only (AIA|CDP) URL of|^None of the \d+ (AIA|CDP) URLs of|could be tested from here, and none of them returned'; Topic = 'NO_ADDRESS_WORKS' }
        @{ StatusCode = 'CONTENT_WRONG_TYPE'; Match = 'is served with Content-Type|is Base64 text, not DER'; Topic = 'HTTP_CONTENT_LABEL' }
        @{ Category = 'CA'; StatusCode = 'PERMISSION_DENIED'; Match = '^Needs rights: the CA-side settings'; Topic = 'CA_SETTINGS_NEEDS_RIGHTS' }
        # NIGHT-5 (D84): the CA on this computer, a standalone root.
        @{ Category = 'CA'; StatusCode = @('PERMISSION_DENIED', 'NOT_TESTED'); Match = '^Could not check the (settings of the standalone root CA|Certification Authority on this computer)'; Topic = 'LOCAL_ROOT_SETTINGS_NOT_READ' }
        @{ Category = 'CA'; StatusCode = 'NOT_TESTED'; Match = 'CA-side settings of .* could not be read'; Topic = 'CA_SETTINGS_NOT_READ' }
        @{ Category = 'CA'; StatusCode = 'NOT_TESTED'; Match = 'CA auditing on .* was not judged'; Topic = 'CA_AUDIT_NOT_READ' }
        @{ Category = 'CA'; StatusCode = 'NOT_TESTED'; Match = '^Partly checked: CA auditing on '; Topic = 'CA_AUDIT_PARTLY_CHECKED' }
        @{ Category = 'CA'; StatusCode = 'NOT_TESTED'; Match = 'member of the Cert Publishers group .* was not checked'; Topic = 'CERT_PUBLISHERS_NOT_CHECKED' }
        @{ Category = 'NDES'; StatusCode = 'NOT_TESTED'; Match = 'NDES on .* is configured to use were not read'; Topic = 'NDES_TEMPLATES_NOT_READ' }
        @{ Category = 'CA'; StatusCode = 'NOT_CONFIGURED'; Match = '^CA auditing'; Topic = 'CA_AUDIT_OFF' }
        @{ Category = 'CA'; StatusCode = 'CONFIG_MISMATCH'; Match = 'is not a member of the Cert Publishers group of'; Topic = 'CA_NOT_CERT_PUBLISHER' }
        @{ Category = 'CA'; StatusCode = 'CONFIG_MISMATCH'; Match = 'published for key-based renewal, but the CA does not accept renewals'; Topic = 'CA_KBR_FLAG_MISSING' }
        @{ Category = 'CA'; Match = 'review pattern ESC6\.'; Topic = 'ESC6' }
        @{ Category = 'CA'; Match = 'review pattern ESC7'; Topic = 'ESC7' }
        @{ Category = 'CA'; Match = 'review pattern ESC11\.'; Topic = 'ESC11' }
        @{ Category = 'CA'; Match = 'review pattern ESC16\.'; Topic = 'ESC16' }
        @{ Category = 'AIA'; StatusCode = 'NOT_TESTED'; Match = 'AIA and CDP design of .* was not judged'; Topic = 'CA_URLS_NOT_JUDGED' }
        @{ Category = 'CA'; StatusCode = 'UNSUPPORTED'; Match = 'certificates issued by .* were not read'; Topic = 'ISSUED_VIEW_MISSING' }
        @{ Category = 'CA'; StatusCode = 'PERMISSION_DENIED'; Match = 'refused to let this account read its database'; Topic = 'ISSUED_READ_DENIED' }
        @{ Category = 'CA'; StatusCode = 'SIZE_LIMIT'; Match = 'up to the cap of'; Topic = 'ISSUED_TRUNCATED' }
        @{ StatusCode = 'PERMISSION_DENIED'; Match = 'turned down this account'; Topic = 'RPC_ACCESS_DENIED' }
        @{ StatusCode = 'CONFIG_MISMATCH'; Match = 'no Certification Authority named'; Topic = 'CA_NAME_NOT_ON_HOST' }
        @{ Category = 'NDES'; StatusCode = 'UNSUPPORTED'; Match = 'CA database of .* was not read for NDES evidence'; Topic = 'CA_DB_NOT_READ' }
        @{ StatusCode = 'UNSUPPORTED'; Match = 'CertificateAuthority\.Request|not registered on this computer'; Topic = 'CA_COM_CLASS_MISSING' }
        @{ StatusCode = 'NOT_CONFIGURED'; Match = 'no dNSHostName'; Topic = 'CA_NO_HOSTNAME' }
        @{ StatusCode = 'NOT_APPLICABLE'; Match = 'CA database|CertificateAuthority\.View'; Topic = 'CA_DB_NOT_READ' }
        @{ StatusCode = 'TLS_HANDSHAKE_FAIL'; Match = 'closes every TLS handshake'; Topic = 'TLS_CLOSED_BY_SERVER' }
        @{ StatusCode = 'NOT_DISCOVERED'; Match = 'no clear current/historical split|marked Unknown'; Topic = 'CA_GENERATION_UNKNOWN' }
        @{ Category = 'Hierarchy'; StatusCode = 'CONFIG_MISMATCH'; Match = '^NTAuth (still )?trusts the certificate of .* but no Enterprise CA of this forest has it'; Topic = 'NTAUTH_CA_GONE' }
        @{ Category = 'Hierarchy'; StatusCode = 'NOT_TESTED'; Match = '^Could not check whether the certificate of .* which NTAuth trusts for sign-in'; Topic = 'NTAUTH_OWNER_NOT_CHECKED' }
        @{ StatusCode = 'CONFIG_MISMATCH'; Match = 'in NTAuth but not in the AIA'; Topic = 'NTAUTH_AIA_MISMATCH' }
        @{ Category = 'Hierarchy'; StatusCode = 'CONFIG_MISMATCH'; Match = 'a lookalike leftover, not a generation'; Topic = 'CA_CERT_LOOKALIKE' }
        @{ Match = 'is not in NTAuthCertificates'; Topic = 'NTAUTH_MISSING' }
        @{ Category = 'ADContainer'; StatusCode = 'NOT_DISCOVERED'; Match = 'was not found in NTAuthCertificates\.'; Topic = 'NTAUTH_MISSING' }
        @{ Category = 'CEP'; StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER' }
        @{ Category = 'CES'; StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER' }
        @{ Category = 'ADContainer'; StatusCode = 'NOT_DISCOVERED'; Match = 'No CA certificate was found|was not found in'; Topic = 'AD_CA_CERT_NOT_PUBLISHED' }
        @{ StatusCode = 'NOT_DISCOVERED'; Match = 'No Enterprise CA is registered'; Topic = 'NO_ENTERPRISE_CA' }
        @{ StatusCode = 'CONFIG_MISMATCH'; Match = 'templates published in AD for .* differ from the templates the CA reports'; Topic = 'TEMPLATE_LIST_MISMATCH' }
        @{ StatusCode = 'CONFIG_MISMATCH'; Match = 'does not carry'; Topic = 'ENROLLMENT_OBJECT_CERT_MISMATCH' }
        @{ StatusCode = 'NOT_DISCOVERED'; Match = 'no template object exists'; Topic = 'TEMPLATE_OBJECT_MISSING' }
        @{ Category = 'Template'; StatusCode = 'NOT_CONFIGURED'; Match = 'publishes no certificate template'; Topic = 'CA_NO_TEMPLATES' }
        @{ Category = 'LocalEvidence'; StatusCode = 'NOT_CONFIGURED'; Match = 'cannot be renewed: its template'; Topic = 'LOCAL_CERT_TEMPLATE_UNPUBLISHED' }
        @{ StatusCode = 'NOT_CONFIGURED'; Match = 'published by no Enterprise CA'; Topic = 'TEMPLATE_UNPUBLISHED' }
        @{ StatusCode = 'NOT_CONFIGURED'; Match = 'holds no key recovery agent'; Topic = 'KRA_EMPTY' }
        @{ StatusCode = 'OBJECT_EXPIRED'; Match = 'KRA object'; Topic = 'KRA_EXPIRED' }
        @{ StatusCode = 'NOT_DISCOVERED'; Match = 'key recovery agent certificate'; Topic = 'KRA_PARTIAL' }
        @{ StatusCode = 'NOT_DISCOVERED'; Match = 'OID .* linked to a group'; Topic = 'OID_LINK_BROKEN' }
        @{ Category = 'Template'; Match = 'review pattern ESC1:'; Topic = 'ESC1' }
        @{ Category = 'Template'; Match = 'review pattern ESC2:'; Topic = 'ESC2' }
        @{ Category = 'Template'; Match = 'review pattern ESC3:'; Topic = 'ESC3' }
        @{ Category = 'Template'; Match = 'review pattern ESC4:'; Topic = 'ESC4' }
        @{ Category = 'Template'; Match = 'review pattern ESC9:'; Topic = 'ESC9' }
        @{ Category = 'Template'; Match = 'review pattern ESC13:'; Topic = 'ESC13' }
        @{ Category = 'Template'; Match = 'review pattern ESC15:'; Topic = 'ESC15' }
        @{ Category = 'Template'; Match = 'could not be read|were not returned by the directory|review was not done'; Topic = 'TEMPLATE_ACL_UNREADABLE' }
        @{ Category = 'NDES'; Match = 'SCEP is not reachable on this NDES server'; Topic = 'NDES_UNREACHABLE' }
        @{ Category = 'OCSP'; Match = 'CRL number .* \(signature verified\) lists as revoked'; Topic = 'OCSP_REVOKED_ANSWERED_GOOD' }
        @{ Category = 'OCSP'; StatusCode = 'SERVICE_FAILING'; Match = 'answers HTTP 503'; Topic = 'OCSP_UNAVAILABLE' }
        @{ Category = 'OCSP'; Match = 'but clients reject the answer|whose signer could not be identified'; Topic = 'OCSP_ANSWER_REJECTED' }
        @{ Category = 'OCSP'; Match = 'to a valid OCSP request|a valid OCSP request for .* with the OCSP status'; Topic = 'OCSP_ERROR_STATUS' }
        @{ Category = 'OCSP'; StatusCode = 'STALE_DATA'; Match = 'answered from its response cache'; Topic = 'OCSP_CACHED_ANSWER' }
        @{ Category = 'NDES'; StatusCode = 'SERVICE_FAILING'; Topic = 'NDES_SERVER_ERROR' }
        @{ Category = 'NDES'; StatusCode = 'CA_NO_ANSWER'; Topic = 'NDES_CA_NO_ANSWER' }
        @{ Category = 'NDES'; StatusCode = 'OBJECT_EXPIRED'; Topic = 'NDES_RA_EXPIRED' }
        @{ Category = 'NDES'; StatusCode = 'CONFIG_RISK'; Match = 'admin page'; Topic = 'NDES_ADMIN_OPEN' }
        @{ Category = 'NDES'; Match = 'no NDES / SCEP server'; Topic = 'NDES_NOT_DISCOVERED' }
        @{ Category = 'NDES'; Match = 'No certificate template in AD has the NDES RA purpose'; Topic = 'NDES_RA_TEMPLATE_MISSING' }
        @{ Category = 'NDES'; Match = 'no Enterprise CA publishes them'; Topic = 'NDES_RA_TEMPLATE_UNPUBLISHED' }
        @{ Category = 'NDES'; StatusCode = 'NOT_CONFIGURED'; Match = 'is configured to use the template .* does not exist in Active Directory'; Topic = 'NDES_TEMPLATE_MISSING' }
        @{ Category = 'NDES'; StatusCode = 'NOT_CONFIGURED'; Match = 'is configured to use the template'; Topic = 'NDES_TEMPLATE_UNPUBLISHED' }
        @{ Category = 'NDES'; Match = 'UnconfirmedCandidate'; Topic = 'NDES_CANDIDATE_UNCONFIRMED' }
        @{ Category = 'IntuneConnector'; StatusCode = 'UNSUPPORTED'; Topic = 'INTUNE_REMOTE_NOT_CHECKED' }
        @{ Category = 'IntuneConnector'; StatusCode = 'NOT_APPLICABLE'; Match = 'was not checked'; Topic = 'INTUNE_REMOTE_NOT_CHECKED' }
        @{ Category = 'IntuneConnector'; Match = 'Possible Intune'; Topic = 'INTUNE_WEAK_MATCH' }
        @{ Category = 'IntuneConnector'; StatusCode = @('NOT_DISCOVERED', 'NOT_CONFIGURED'); Topic = 'INTUNE_NOT_FOUND' }
        @{ Category = 'CEP'; Match = 'No enrollment policy web service'; Topic = 'CEP_NOT_CONFIGURED' }
        @{ Category = 'CES'; Match = 'No Enrollment Web Service'; Topic = 'CES_NOT_PUBLISHED' }
        @{ Category = 'CES'; StatusCode = 'CONFIG_MISMATCH'; Match = 'is registered on \d+ accounts'; Topic = 'CES_SPN_DUPLICATE' }
        @{ Category = 'CES'; StatusCode = 'NOT_CONFIGURED'; Match = 'No account in Active Directory holds the service name'; Topic = 'CES_SPN_MISSING' }
        @{ Category = 'CES'; StatusCode = 'SERVICE_FAILING'; Match = 'that holds .* is (disabled|locked out)'; Topic = 'CES_ACCOUNT_DISABLED' }
        @{ Category = 'CES'; StatusCode = 'NOT_CONFIGURED'; Match = 'may not act for clients at the CA'; Topic = 'CES_DELEGATION_MISSING' }
        @{ Category = 'CES'; StatusCode = 'NOT_CONFIGURED'; Match = 'that runs the renewal-only CES on .+ has no Read right on'; Topic = 'CES_ACCOUNT_NO_CA_READ' }
        @{ Category = 'CES'; StatusCode = 'CONFIG_RISK'; Match = 'trusted for unconstrained delegation'; Topic = 'CES_DELEGATION_UNCONSTRAINED' }
        @{ Category = @('CES', 'CEP'); StatusCode = 'HTTP_401_403'; Match = 'found answering on the CA host .* ask for sign-in'; Topic = 'CES_CEP_SIGNIN_REQUIRED' }
        @{ Category = @('CES', 'CEP'); Match = 'constructed CEP/CES candidate'; Topic = 'CES_CEP_CANDIDATES_SILENT' }
        @{ Category = @('CES', 'CEP'); Match = 'served over HTTP, not HTTPS'; Topic = 'ESC8' }
        @{ Category = @('CES', 'CEP'); Match = 'not a valid service response'; Topic = 'CES_CEP_NOT_A_SERVICE' }
        @{ Category = @('CES', 'CEP'); StatusCode = 'HTTP_401_403'; Match = 'the expected answer of a .* endpoint'; Topic = 'CES_CEP_SIGNIN_EXPECTED' }
        @{ Category = @('CES', 'CEP'); StatusCode = @('HTTP_401_403', 'HTTP_500', 'TLS_HANDSHAKE_FAIL', 'TLS_UNTRUSTED_ROOT', 'TLS_NAME_MISMATCH', 'TCP_FAIL', 'TIMEOUT', 'DNS_FAIL'); Topic = 'CES_CEP_ENDPOINT_FAIL' }
        @{ Category = 'WebEnrollment'; StatusCode = 'NOT_DISCOVERED'; Topic = 'WEB_ENROLLMENT_NOT_FOUND' }
        @{ Category = 'WebEnrollment'; Match = 'but not usable'; Topic = 'WEB_ENROLLMENT_UNUSABLE' }
        @{ Category = 'WebEnrollment'; StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' }
        @{ StatusCode = 'CONFIG_RISK'; Match = 'NTLM relay target|offers Windows sign-in'; Topic = 'ESC8' }
        @{ Category = 'Identity'; StatusCode = 'NOT_CONFIGURED'; Match = 'no reverse lookup zone for the subnet'; Topic = 'REVERSE_ZONE_MISSING' }
        @{ Category = 'Identity'; StatusCode = 'NOT_CONFIGURED'; Match = 'No reverse DNS'; Topic = 'PTR_MISSING' }
        @{ Category = 'Identity'; StatusCode = 'CONFIG_MISMATCH'; Match = 'gives only the short name'; Topic = 'PTR_SHORT_NAME' }
        @{ Category = 'Identity'; StatusCode = 'CONFIG_MISMATCH'; Match = 'names another host'; Topic = 'PTR_OTHER_HOST' }
        @{ StatusCode = 'DNS_FAIL'; Match = 'alias \(CNAME\)|leads nowhere'; Topic = 'CNAME_DANGLING' }
        @{ StatusCode = 'DNS_FAIL'; Match = 'a name outside this forest''s DNS domains'; Topic = 'SAN_NAME_OUTSIDE_FOREST' }
        @{ StatusCode = 'DNS_FAIL'; Match = 'Subject Alternative Name'; Topic = 'SAN_NO_DNS' }
        @{ StatusCode = 'TLS_NAME_MISMATCH'; Match = 'alias'; Topic = 'TLS_NAME_ALIAS' }
        @{ Category = 'OCSP'; StatusCode = 'CONFIG_MISMATCH'; Match = 'no client will ever ask'; Topic = 'OCSP_UNUSED' }
        @{ Category = 'OCSP'; StatusCode = @('HTTP_401_403', 'HTTP_404', 'HTTP_500', 'HTTP_OTHER', 'TCP_FAIL', 'TIMEOUT', 'DNS_FAIL', 'TLS_HANDSHAKE_FAIL'); Topic = 'OCSP_ENDPOINT_FAIL' }
        @{ StatusCode = 'CONFIG_RISK'; Match = 'only over LDAP'; Topic = 'CDP_LDAP_ONLY' }
        @{ StatusCode = 'CONFIG_RISK'; Match = 'issues CRLs that last only'; Topic = 'OFFLINE_ROOT_CRL_SHORT' }
        @{ StatusCode = 'CONFIG_RISK'; Match = 'signs CRLs that last only'; Topic = 'ROOT_CRL_DEPENDENCE' }
        @{ StatusCode = 'CONFIG_RISK'; Match = 'CA certificate generation'; Topic = 'CA_CERT_WEAK' }
        @{ StatusCode = 'PUBLICATION_FAIL'; Match = 'No CRL of the offline root'; Topic = 'OFFLINE_ROOT_CRL_UNKNOWN' }
        @{ StatusCode = 'OBJECT_EXPIRED'; Match = 'offline root'; Topic = 'OFFLINE_ROOT_CRL_EXPIRED' }
        @{ StatusCode = 'OBJECT_EXPIRING'; Match = 'offline root'; Topic = 'OFFLINE_ROOT_CRL_EXPIRING' }
        @{ StatusCode = 'STALE_DATA'; Match = 'newer number'; Topic = 'CRL_NUMBER_MISMATCH' }
        @{ Category = 'AIA'; StatusCode = @('CONTENT_MISMATCH', 'SIGNATURE_INVALID'); Topic = 'AIA_WRONG_CERT' }
        @{ Category = @('CRL', 'CDP'); StatusCode = 'OBJECT_EXPIRED'; Topic = 'CRL_EXPIRED' }
        @{ Category = @('CRL', 'CDP'); StatusCode = 'OBJECT_EXPIRING'; Topic = 'CRL_EXPIRING' }
        @{ Category = 'CRL'; StatusCode = 'PUBLICATION_FAIL'; Match = 'https?://\S+ serves (base|delta) CRL number'; Topic = 'CRL_STALE' }
        @{ Category = @('CRL', 'CDP', 'AIA'); StatusCode = 'PUBLICATION_FAIL'; Topic = 'CRL_PUBLICATION_FAIL' }
        @{ Category = @('CA', 'Hierarchy', 'AIA'); StatusCode = 'OBJECT_EXPIRED'; Topic = 'CA_CERT_EXPIRED' }
        @{ Category = @('CA', 'Hierarchy', 'AIA'); StatusCode = 'OBJECT_EXPIRING'; Topic = 'CA_CERT_EXPIRING' }
        @{ Category = 'LocalEvidence'; StatusCode = 'PUBLICATION_FAIL'; Topic = 'LOCAL_STORE_MISSING' }
        @{ Category = 'LocalEvidence'; StatusCode = @('OBJECT_EXPIRING', 'OBJECT_EXPIRED'); Topic = 'LOCAL_CERT_EXPIRING' }
        @{ Category = 'LocalEvidence'; StatusCode = @('SIGNATURE_INVALID', 'CHAIN_UNTRUSTED_ROOT', 'CHAIN_PARTIAL', 'CHAIN_INVALID'); Topic = 'LOCAL_CERT_CHAIN' }
        # BUILD-3 F4 (C3-20, C3-21): the directory entries a retired CA leaves behind, and its Enrollment Services object when its host is gone.
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Match = '^The AIA object of'; Topic = 'CA_LEFTOVER_AIA' }
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Match = '^The CDP object of'; Topic = 'CA_LEFTOVER_CDP' }
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Match = '^The KRA object of'; Topic = 'CA_LEFTOVER_KRA' }
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Match = '^The NTAuth store still trusts'; Topic = 'CA_LEFTOVER_NTAUTH' }
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Match = '^The Certification Authorities entry'; Topic = 'CA_LEFTOVER_ROOT' }
        @{ Category = 'StaleRef'; StatusCode = 'DNS_FAIL'; Match = '^The Enterprise CA object .* this computer cannot resolve'; Topic = 'CA_HOST_NOT_RESOLVED_HERE' }
        @{ Category = 'StaleRef'; StatusCode = @('DNS_FAIL', 'TCP_FAIL', 'TIMEOUT'); Match = '^The Enterprise CA object .* is registered in AD, but its host does not answer'; Topic = 'STALE_CA_OBJECT' }
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Match = 'Enterprise CA object'; Topic = 'STALE_CA_OBJECT' }
        @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Topic = 'STALE_URL_REFERENCE' }
        @{ StatusCode = 'STALE_REFERENCE'; Match = 'server object|NTDS'; Topic = 'STALE_DC_OBJECT' }
    )

}
