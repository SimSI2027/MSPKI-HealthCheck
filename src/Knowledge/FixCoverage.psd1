# Fix coverage of every diagnosis topic (GUI-2; docs/FIX-MODE.md section 11 is the source, tests/Gui2.FixScript.Tests.ps1 keeps both equal).
# DATA ONLY, read with Import-PowerShellDataFile by src/Model/FixScriptView.ps1. Coverage: Offerable (the catalog holds an entry in the state
# Offerable for at least one cause of this topic; it is offered on a finding only when the run confirmed that cause, FINISH-1; When says for which cause,
# when it is not for all), Guided (guided steps only; Why says why no script is offered; it never names a withdrawn script),
# NothingYet (a safe script is possible but not built and proven), NothingToRepair (not a fault; Why says what it is).
# NotConfirmedHere (LAB-5): offerable entries that are ABOUT this topic but whose cause a finding of this topic never carries (the row stays Guided).
@{
    Topics = @{
        AD_CA_CERT_NOT_PUBLISHED = @{ Coverage = 'Offerable'; When = '' }
        AIA_WRONG_CERT = @{ Coverage = 'Guided'; Why = 'Which certificate belongs there is a decision; files are never copied between servers.' }
        CA_AUDIT_OFF = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        CA_CERT_EXPIRED = @{ Coverage = 'Guided'; Why = 'CA renewal is a key ceremony: never a script.' }
        CA_CERT_EXPIRING = @{ Coverage = 'Guided'; Why = 'CA renewal is a key ceremony: never a script.' }
        CA_CERT_WEAK = @{ Coverage = 'Guided'; Why = 'A new key is a ceremony and a hierarchy decision.' }
        CA_CERT_LOOKALIKE = @{ Coverage = 'Guided'; Why = 'A certificate that only copies a CA''s subject: the leftover''s own NTAuth or AIA finding carries any removal script; this topic explains that it is not the CA''s.' }
        CA_AUDIT_NOT_READ = @{ Coverage = 'NothingToRepair'; Why = 'A value that could not be read; the check was not made.' }
        CA_AUDIT_PARTLY_CHECKED = @{ Coverage = 'Guided'; Why = 'The half not read is the Windows audit policy, a Group Policy setting of the CA host: the guided steps say how to read it and turn it on; never a script.' }
        CERT_PUBLISHERS_NOT_CHECKED = @{ Coverage = 'NothingToRepair'; Why = 'A check that could not be made: the CA''s computer account was not found.' }
        NDES_TEMPLATES_NOT_READ = @{ Coverage = 'NothingToRepair'; Why = 'A read of the NDES server that could not be made.' }
        CA_COM_CLASS_MISSING = @{ Coverage = 'NothingToRepair'; Why = 'A component missing on the computer that runs the check.' }
        CA_DB_NOT_READ = @{ Coverage = 'NothingToRepair'; Why = 'An optional read that was not made.' }
        CA_GENERATION_UNKNOWN = @{ Coverage = 'NothingToRepair'; Why = 'A note that the generation could not be told apart; nothing is broken.' }
        CA_HOST_NOT_RESOLVED_HERE = @{ Coverage = 'Guided'; Why = 'The cause is on this computer or in DNS and is not known from here: check name resolution first. Nothing is removed because a name did not resolve.' }
        CA_NAME_NOT_ON_HOST = @{ Coverage = 'Guided'; Why = 'The repair is changing or deleting AD objects; the product never deletes and never recommends deletion.' }
        CA_SERVICE_PAUSED = @{ Coverage = 'Guided'; Why = 'One command on the CA host puts it back; who paused it, and why, must be asked first.' }
        CA_REQUEST_HANDLING = @{ Coverage = 'Guided'; Why = 'Some CAs hold or refuse requests on purpose: whether this one should is a decision.' }
        TEMPLATE_NOBODY_ENROLLS = @{ Coverage = 'Guided'; Why = 'Who may enroll, or whether the template is still needed, is a decision.' }
        NAME_DEAD_ADDRESS = @{ Coverage = 'Guided'; Why = 'Which address is out of use is known only to the owner of the servers; the product never deletes a DNS record.' }
        CA_REFUSES_REQUESTS = @{ Coverage = 'Guided'; Why = 'A setting or a permission of the CA that somebody may have chosen: who may enroll here is a decision.' }
        CA_NO_ANSWER = @{ Coverage = 'Guided'; Why = 'The cause is not known from here (service, firewall or host); a person must look on the CA host first.' }
        CA_NO_HOSTNAME = @{ Coverage = 'Guided'; Why = 'An AD object without its host name: which host is meant is a decision.' }
        CA_NO_TEMPLATES = @{ Coverage = 'Guided'; Why = 'Which templates a CA should publish is a decision.' }
        CA_SERVICE_STOPPED = @{ Coverage = 'Offerable'; When = '' }
        CA_SETTINGS_NEEDS_RIGHTS = @{ Coverage = 'NothingToRepair'; Why = 'The running account lacks the rights; run the check as an administrator of the CA host.' }
        WEAK_TODAY_CRYPTO = @{ Coverage = 'Guided'; Why = 'The change is a design choice: renewing a CA with a new key, its signing hash, or the key size a template asks for. Each needs a plan and a test with the devices that use the certificates.' }
        CA_SIGNING_HASH_NOT_READ = @{ Coverage = 'NothingToRepair'; Why = 'The CA or its CRL was not read; the reason has its own finding.' }
        LOCAL_ROOT_SETTINGS_NOT_READ = @{ Coverage = 'NothingToRepair'; Why = 'The account is not a local Administrator of this computer; run the check there as one.' }
        CA_SETTINGS_NOT_READ = @{ Coverage = 'NothingToRepair'; Why = 'An optional read that failed; the reason is in the finding.' }
        CA_URLS_NOT_JUDGED = @{ Coverage = 'NothingToRepair'; Why = 'A consequence of another finding (the CA was not read); fix that one.' }
        CDP_LDAP_ONLY = @{ Coverage = 'Guided'; Why = 'A design change (a web location, the CA''s extension list, a CA restart) that applies only to new certificates.' }
        CEP_NOT_CONFIGURED = @{ Coverage = 'NothingToRepair'; Why = 'Nothing configured is not a fault.' }
        CES_CEP_CANDIDATES_SILENT = @{ Coverage = 'NothingToRepair'; Why = 'Nothing found is not a fault.' }
        CES_CEP_ENDPOINT_FAIL = @{ Coverage = 'Offerable'; When = 'For a stopped CES/CEP application pool or web site (HTTP 503, or no connection on TCP 443); other causes are guided.' }
        CES_CEP_NOT_A_SERVICE = @{ Coverage = 'NothingToRepair'; Why = 'Nothing found is not a fault.' }
        CES_CEP_SIGNIN_REQUIRED = @{ Coverage = 'NothingToRepair'; Why = 'Found and answering; not tested further by design.' }
        CES_CEP_SIGNIN_EXPECTED = @{ Coverage = 'NothingToRepair'; Why = 'The normal answer of a working Kerberos or client-certificate endpoint.' }
        CES_REFUSES_SIGN_IN = @{ Coverage = 'Guided'; Why = 'The setting of the web folder, or the rule in front of it, may be there on purpose: a person must look which of them refuses.' }
        CES_SPN_MISSING = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        CES_SPN_DUPLICATE = @{ Coverage = 'NothingYet'; Why = 'RP-29 handles a duplicate (-RemoveFrom) but could not be proven: the directory refuses a second owner of an SPN (SPN uniqueness), so the fault could not be made to test it.' }
        CES_ACCOUNT_DISABLED = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        CES_DELEGATION_MISSING = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        CES_ACCOUNT_NO_CA_READ = @{ Coverage = 'NothingYet'; Why = 'A script that changes the CA security is possible (read, add one Read entry, write back, recycle the CES pool) but is not built and proven.' }
        LOCAL_CERT_TEMPLATE_UNPUBLISHED = @{ Coverage = 'Offerable'; When = '' }
        CA_KBR_FLAG_MISSING = @{ Coverage = 'Offerable'; When = '' }
        CA_NOT_CERT_PUBLISHER = @{ Coverage = 'Offerable'; When = '' }
        CES_DELEGATION_UNCONSTRAINED = @{ Coverage = 'Guided'; Why = 'Changing the kind of delegation needs a test enrolment and a decision about which services stay.' }
        CES_NOT_PUBLISHED = @{ Coverage = 'NothingToRepair'; Why = 'A note; publishing CES is a design decision.' }
        CHAIN_INVALID = @{ Coverage = 'Guided'; Why = 'A wrong or missing certificate somewhere: the product shows which, a person decides.' }
        CHAIN_PARTIAL = @{ Coverage = 'Guided'; Why = 'A missing CA certificate: the product shows which, a person decides.' }
        CHAIN_UNTRUSTED_ROOT = @{ Coverage = 'Guided'; Why = 'Trusting a root is High risk: a decision.' }
        CLOCK_SKEW = @{ Coverage = 'Guided'; Why = 'Which clock is wrong, and the time hierarchy, need a person.' }
        CNAME_DANGLING = @{ Coverage = 'Guided'; Why = 'An alias whose target is gone: retarget or delete is a decision.' }
        CONFIG_MISMATCH = @{ Coverage = 'Guided'; Why = 'The generic mismatch note; the specific topics carry the repairs.' }
        CONFIG_RISK = @{ Coverage = 'Guided'; Why = 'The generic risk note; the specific topics carry the repairs.' }
        CONTENT_MISMATCH = @{ Coverage = 'Guided'; Why = 'Which file is the right one is a decision; a script must never copy files between servers.' }
        CONTENT_WRONG_TYPE = @{ Coverage = 'Guided'; Why = 'The file at the address is not what it should be (for example an HTML page): a person must put the right file there.' }
        CRL_EXPIRED = @{ Coverage = 'NothingYet'; Why = '' }
        CRL_EXPIRING = @{ Coverage = 'NothingYet'; Why = '' }
        CRL_KIND_SWAPPED = @{ Coverage = 'Guided'; Why = 'The repair is a publication address of the CA or a file on a web server: a person must look first which of the two it is.' }
        CRL_NUMBER_MISMATCH = @{ Coverage = 'NothingYet'; Why = '' }
        CRL_PUBLICATION_FAIL = @{ Coverage = 'NothingYet'; Why = '' }
        CRL_PUBLICATION_OVERDUE = @{ Coverage = 'NothingYet'; Why = '' }
        CRL_STALE = @{ Coverage = 'Offerable'; When = 'For a stale copy in Active Directory, when the run read both CRLs; other causes are guided.' }
        DC_NOT_FOUND = @{ Coverage = 'Guided'; Why = 'A directory or network outage outside the PKI.' }
        DIRECTORY_ERROR = @{ Coverage = 'Guided'; Why = 'A directory error outside the PKI.' }
        DIRECTORY_UNAVAILABLE = @{ Coverage = 'Guided'; Why = 'A directory outage outside the PKI.' }
        DNS_NO_ANSWER = @{ Coverage = 'Offerable'; When = 'For a missing alias of a CRL or CA certificate address; a host that is really gone is guided.' }
        ENROLLMENT_FAIL = @{ Coverage = 'Guided'; Why = 'Enrollment creates keys: never a script.' }
        ENROLLMENT_OBJECT_CERT_MISMATCH = @{ Coverage = 'NothingYet'; Why = '' }
        ESC1 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        ESC10 = @{ Coverage = 'Guided'; Why = 'Certificate mapping settings on the domain controllers: outside the PKI and not read by this tool.' }
        ESC11 = @{ Coverage = 'Offerable'; When = '' }
        ESC12 = @{ Coverage = 'Guided'; Why = 'A hardware key store on the CA host: outside this tool.' }
        ESC13 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        ESC14 = @{ Coverage = 'Guided'; Why = 'Explicit certificate mappings on accounts: an identity decision.' }
        ESC15 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        ESC16 = @{ Coverage = 'Offerable'; When = '' }
        ESC2 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        ESC3 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        ESC4 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        ESC5 = @{ Coverage = 'Guided'; Why = 'Permissions on PKI containers in AD: whom to remove is a decision; never a wholesale write.' }
        ESC6 = @{ Coverage = 'Offerable'; When = '' }
        ESC7 = @{ Coverage = 'Offerable'; When = '' }
        ESC8 = @{ Coverage = 'Offerable'; When = 'For the enrollment web services (CES and CEP) and Web Enrollment (/certsrv) reachable over HTTP or without Extended Protection.' }
        ESC9 = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        EXPECTED_OFFLINE = @{ Coverage = 'NothingToRepair'; Why = 'An offline root is meant to be off.' }
        HTTP_AUTH_REFUSED = @{ Coverage = 'Guided'; Why = 'IIS authentication settings: removing sign-in from an address can expose it; a decision.' }
        HTTP_BAD_REQUEST = @{ Coverage = 'Guided'; Why = 'Several IIS causes; needs a person.' }
        HTTP_CONTENT_LABEL = @{ Coverage = 'Offerable'; When = '' }
        HTTP_NOT_FOUND = @{ Coverage = 'Offerable'; When = 'For a CRL file missing from the web folder, or a delta CRL that IIS refuses because double escaping is off; a missing CA certificate file is guided.' }
        HTTP_OTHER = @{ Coverage = 'Guided'; Why = 'An unexpected answer; needs a person.' }
        HTTP_REDIRECT = @{ Coverage = 'Guided'; Why = 'A redirect is a web server design decision.' }
        HTTP_SERVER_ERROR = @{ Coverage = 'Guided'; Why = 'Several causes on another host (often a service behind IIS).' }
        INTERNAL_ERROR = @{ Coverage = 'NothingToRepair'; Why = 'A fault of the tool, not of the PKI.' }
        INTUNE_NOT_FOUND = @{ Coverage = 'NothingToRepair'; Why = 'Nothing found is not a fault.' }
        INTUNE_REMOTE_NOT_CHECKED = @{ Coverage = 'NothingToRepair'; Why = 'Skipped by design.' }
        INTUNE_WEAK_MATCH = @{ Coverage = 'NothingToRepair'; Why = 'A note about weak evidence.' }
        ISSUED_READ_DENIED = @{ Coverage = 'NothingToRepair'; Why = 'A right of the running account (optional inventory).' }
        ISSUED_TRUNCATED = @{ Coverage = 'NothingToRepair'; Why = 'A limit of the optional inventory.' }
        ISSUED_VIEW_MISSING = @{ Coverage = 'NothingToRepair'; Why = 'A component missing on the computer that runs the check.' }
        KRA_EMPTY = @{ Coverage = 'Guided'; Why = 'Key archival is a sensitive decision.' }
        KRA_EXPIRED = @{ Coverage = 'Guided'; Why = 'KRA certificates hold keys: renewal is never a script.' }
        KRA_PARTIAL = @{ Coverage = 'Guided'; Why = 'Key archival is a sensitive decision.' }
        LOCAL_CERT_CHAIN = @{ Coverage = 'Guided'; Why = 'A trust or chain problem on this computer: a policy refresh or a person.' }
        LOCAL_CERT_EXPIRING = @{ Coverage = 'Guided'; Why = 'Renewal creates keys: never a script.' }
        LOCAL_STORE_MISSING = @{ Coverage = 'NothingYet'; Why = '' }
        NDES_ADMIN_OPEN = @{ Coverage = 'Guided'; Why = 'IIS authentication of the NDES admin page: a security setting a person must choose.' }
        NDES_NO_SCEP_ANSWER = @{ Coverage = 'Guided'; Why = 'The cause lies between the NDES server and its CA, or in the NDES application: a person must look on the NDES server first.' }
        NDES_CA_NO_ANSWER = @{ Coverage = 'Guided'; Why = 'The fix is the CA''s (its own finding offers the script); NDES needs no change.' }
        NDES_CANDIDATE_UNCONFIRMED = @{ Coverage = 'NothingToRepair'; Why = 'A note about weak evidence.' }
        NDES_NOT_DISCOVERED = @{ Coverage = 'NothingToRepair'; Why = 'Nothing found is not a fault.' }
        NDES_RA_EXPIRED = @{ Coverage = 'Guided'; Why = 'RA certificates hold keys: renewal is never a script.' }
        NDES_RA_TEMPLATE_MISSING = @{ Coverage = 'Guided'; Why = 'Creating templates is a design decision.' }
        NDES_RA_TEMPLATE_UNPUBLISHED = @{ Coverage = 'Guided'; NotConfirmedHere = @('RP-17'); Why = 'A proven script fits, but this finding cannot confirm the cause it repairs: it does not read which NDES server still needs these templates or which CA it uses; use the guided steps. On the NDES server''s own finding (a template it uses that its CA does not publish) the script is offered.' }
        NDES_TEMPLATE_UNPUBLISHED = @{ Coverage = 'Offerable'; When = '' }
        NDES_TEMPLATE_MISSING = @{ Coverage = 'Guided'; Why = 'Which template the devices need is a choice that only a person can make; the guided steps say how to set it.' }
        NDES_SERVER_ERROR = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        NDES_UNREACHABLE = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        NETWORK_PATH_FAIL = @{ Coverage = 'Guided'; Why = 'A network path outside the PKI.' }
        NETWORK_TIMEOUT = @{ Coverage = 'Guided'; Why = 'The cause is not known from here (a firewall on the host, a firewall on the network or a switched-off host); a person must look first.' }
        NO_ENTERPRISE_CA = @{ Coverage = 'NothingToRepair'; Why = 'Nothing to repair: there is no Enterprise CA.' }
        NOT_APPLICABLE = @{ Coverage = 'NothingToRepair'; Why = 'Nothing to check.' }
        NOT_CONFIGURED = @{ Coverage = 'NothingToRepair'; Why = 'The generic "not configured" note; specific topics carry the repairs.' }
        NOT_DISCOVERED = @{ Coverage = 'NothingToRepair'; Why = 'The generic "not found" note; specific topics carry the repairs.' }
        NTAUTH_AIA_MISMATCH = @{ Coverage = 'Offerable'; When = 'For a leftover of an earlier installation that the CA itself does not list; a current certificate missing from AIA is guided.' }
        NTAUTH_MISSING = @{ Coverage = 'Offerable'; When = '' }
        OBJECT_EXPIRED = @{ Coverage = 'Guided'; Why = 'Renewal creates keys: never a script.' }
        OBJECT_EXPIRING = @{ Coverage = 'Guided'; Why = 'Renewal creates keys: never a script.' }
        OCSP_ANSWER_REJECTED = @{ Coverage = 'Guided'; Why = 'The signing certificate is renewed or the revocation configuration repaired in Online Responder Management on the responder host: steps, no script yet.' }
        OCSP_CACHED_ANSWER = @{ Coverage = 'NothingToRepair'; Why = 'A note that the responder answered from its response cache; a "good" answer for a revoked certificate is its own finding.' }
        OCSP_ENDPOINT_FAIL = @{ Coverage = 'Guided'; Why = 'Several causes on the responder host.' }
        OCSP_ERROR_STATUS = @{ Coverage = 'Offerable'; When = '' }
        OCSP_REVOKED_ANSWERED_GOOD = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        OCSP_UNAVAILABLE = @{ Coverage = 'Offerable'; When = '' }
        OCSP_UNUSED = @{ Coverage = 'Guided'; Why = 'Two opposite repairs (configure it, or remove the role): a decision.' }
        OFFLINE_ROOT_CRL_EXPIRED = @{ Coverage = 'Guided'; Why = 'Needs the offline root and a manual ceremony.' }
        OFFLINE_ROOT_CRL_EXPIRING = @{ Coverage = 'Guided'; Why = 'Needs the offline root and a manual ceremony.' }
        OFFLINE_ROOT_CRL_SHORT = @{ Coverage = 'Guided'; Why = 'A CRL period decision on the offline root.' }
        OFFLINE_ROOT_CRL_UNKNOWN = @{ Coverage = 'Guided'; Why = 'The offline root''s CRL must be found and published by a person.' }
        ROOT_CRL_DEPENDENCE = @{ Coverage = 'Guided'; Why = 'The CRL period of a root CA is a decision of the PKI owner, made on the root.' }
        OID_LINK_BROKEN = @{ Coverage = 'Guided'; Why = 'Issuance-policy links to groups are an identity decision.' }
        OK = @{ Coverage = 'NothingToRepair'; Why = 'Healthy.' }
        PERMISSION_DENIED = @{ Coverage = 'NothingToRepair'; Why = 'A right of the running account; the finding says what to ask for.' }
        PTR_MISSING = @{ Coverage = 'NothingYet'; Why = '' }
        PTR_OTHER_HOST = @{ Coverage = 'NothingYet'; Why = '' }
        PTR_SHORT_NAME = @{ Coverage = 'Guided'; Why = 'A short-name PTR usually comes from another DNS source (WINS, a static record): a person checks which.' }
        PUBLICATION_FAIL = @{ Coverage = 'Guided'; Why = 'The generic publication note; the specific topics carry the repairs.' }
        RETRIEVAL_FAIL = @{ Coverage = 'Guided'; Why = 'No address works: the repair depends on which address should work.' }
        NO_ADDRESS_WORKS = @{ Coverage = 'Guided'; Why = 'The finding of each failing address carries its own repair; this one goes away with it.' }
        PKI_HOST_SILENT = @{ Coverage = 'Guided'; Why = 'A server that does not answer must be looked at where it stands; nothing can be repaired from here.' }
        RETRIEVAL_ORDER = @{ Coverage = 'Guided'; Why = 'The order is in the CA''s extension list and applies only to new certificates: a design change.' }
        REVERSE_ZONE_MISSING = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        RPC_ACCESS_DENIED = @{ Coverage = 'Guided'; Why = 'A proven script for this problem is being revised; use the guided steps until it is offered again.' }
        RPC_NO_ANSWER = @{ Coverage = 'Guided'; Why = 'Dynamic RPC ports or a firewall between the hosts: owned by the network or server team.' }
        SAN_NAME_OUTSIDE_FOREST = @{ Coverage = 'NothingToRepair'; Why = 'A name of another forest or partner that resolves only there; not a fault in this forest.' }
        SAN_NO_DNS = @{ Coverage = 'Offerable'; When = '' }
        SERVICE_NOT_TESTED = @{ Coverage = 'NothingToRepair'; Why = 'Could not be tested; the finding names what blocked it.' }
        SIGNATURE_INVALID = @{ Coverage = 'Guided'; Why = 'A wrong file or a wrong key: a person must find which.' }
        SIZE_LIMIT = @{ Coverage = 'Guided'; Why = 'A large CRL is a revocation or partitioning decision.' }
        STALE_CA_OBJECT = @{ Coverage = 'Offerable'; When = 'Only with positive proof that the CA host no longer exists (its own domain''s DNS servers and the directory, never this computer''s view), and only after you confirm in words that the CA is retired; never one-click. It goes last: it refuses while the CA still has other entries or a certificate in NTAuth.' }
        # BUILD-3 F4: the directory entries a retired CA leaves behind.
        CA_LEFTOVER_AIA = @{ Coverage = 'Offerable'; When = 'Only with positive proof that the CA host no longer exists (its own domain''s DNS servers and the directory, never this computer''s view), and only after you confirm in words that the CA is retired; never one-click.' }
        CA_LEFTOVER_CDP = @{ Coverage = 'Offerable'; When = 'Only with positive proof that the CA host no longer exists (its own domain''s DNS servers and the directory, never this computer''s view), and only after you confirm in words that the CA is retired; never one-click. It removes every CDP object of the CA in that host container (the earlier keys'' too).' }
        CA_LEFTOVER_KRA = @{ Coverage = 'Offerable'; When = 'Only with positive proof that the CA host no longer exists (its own domain''s DNS servers and the directory, never this computer''s view), and only after you confirm in words that the CA is retired; never one-click.' }
        NTAUTH_CA_GONE = @{ Coverage = 'Guided'; Why = 'Removing a CA certificate from NTAuth ends the sign-in trust of everything that CA issued, and it may be there on purpose: the PKI owner decides and does it.' }
        NTAUTH_OWNER_NOT_CHECKED = @{ Coverage = 'NothingToRepair'; Why = 'A check that could not be made: the Enterprise CAs were not all read.' }
        CA_LEFTOVER_NTAUTH = @{ Coverage = 'Offerable'; When = 'Only with positive proof that the CA host no longer exists (its own domain''s DNS servers and the directory, never this computer''s view), and only after you confirm in words that the CA is retired; never one-click. It ends sign-in with everything that CA issued, so it refuses while the CA certificate is valid unless you say that nothing it issued is still valid.' }
        CA_LEFTOVER_ROOT = @{ Coverage = 'Guided'; Why = 'Removing a trusted root changes the trust of every computer of the forest; it is the last, attended step of retiring a hierarchy.' }
        STALE_DC_OBJECT = @{ Coverage = 'Guided'; Why = 'Server objects of the Configuration partition belong to the directory team; deletion is never automated.' }
        STALE_REFERENCE = @{ Coverage = 'Guided'; Why = 'Removing a reference changes CA, policy or template settings: which reference is still needed is a decision.' }
        STALE_URL_REFERENCE = @{ Coverage = 'Guided'; Why = 'A URL in a CA extension changes only for new certificates; editing the list is a design decision.' }
        TCP_UNREACHABLE = @{ Coverage = 'Offerable'; When = 'For a stopped web site on the publication server; a firewall or a switched-off host is guided.' }
        TEMPLATE_ACL_UNREADABLE = @{ Coverage = 'NothingToRepair'; Why = 'A right of the running account.' }
        TEMPLATE_LIST_MISMATCH = @{ Coverage = 'Guided'; Why = 'Which list is right (AD or the CA) is a decision.' }
        TEMPLATE_OBJECT_MISSING = @{ Coverage = 'Offerable'; When = '' }
        TEMPLATE_UNPUBLISHED = @{ Coverage = 'NothingToRepair'; Why = 'A note: a template that no CA publishes issues nothing.' }
        TLS_CLOSED_BY_SERVER = @{ Coverage = 'Guided'; Why = 'The repair is a certificate or binding: never a script (keys are involved).' }
        TLS_HANDSHAKE = @{ Coverage = 'Guided'; Why = 'The repair is a certificate or binding: never a script (keys are involved).' }
        TLS_NAME = @{ Coverage = 'Guided'; Why = 'The repair is a new certificate: never a script.' }
        TLS_NAME_ALIAS = @{ Coverage = 'Guided'; Why = 'The repair is a new certificate or an alias decision.' }
        TLS_PARTIAL = @{ Coverage = 'Guided'; Why = 'The repair is publishing a CA certificate or fixing a chain: a person checks which.' }
        TLS_UNTRUSTED = @{ Coverage = 'Guided'; Why = 'Changing trust is High risk; the normal repair is a policy refresh or the right root.' }
        WATCHED_CERT_EXPIRY = @{ Coverage = 'Guided'; Why = 'The repair is a new certificate on a device you listed (keys are involved): never a script.' }
        WATCHED_CERT_UNTRUSTED = @{ Coverage = 'Guided'; Why = 'The repair is another certificate on the device or a trust decision: never a script.' }
        WATCHED_CERT_NAME = @{ Coverage = 'Guided'; Why = 'The repair is a new certificate with the right names, or a DNS decision.' }
        WATCHED_ADDRESS_UNREADABLE = @{ Coverage = 'Guided'; Why = 'The cause is the address or the network path; a person checks which first.' }
        UNSUPPORTED = @{ Coverage = 'NothingToRepair'; Why = 'A limit of this computer or of the tool.' }
        WEB_ENROLLMENT_NOT_FOUND = @{ Coverage = 'NothingToRepair'; Why = 'Nothing found is not a fault.' }
        WEB_ENROLLMENT_UNUSABLE = @{ Coverage = 'Guided'; Why = 'Usually the HTTPS certificate or binding: never a script.' }
    }
}
