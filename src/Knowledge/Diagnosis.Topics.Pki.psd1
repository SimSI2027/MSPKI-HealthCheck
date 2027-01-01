# MSPKI Health Check diagnosis knowledge base, topics: Pki. DATA ONLY. Format and rules: see Diagnosis.psd1.
@{
        # ===== CRL, AIA, CDP, CA certificates, AD containers, OCSP =====
        'CRL_EXPIRED' = @{
            Title = 'A CRL has expired'
            What = 'A certificate revocation list is past its Next Update time. Clients cannot prove that certificates from this CA are not revoked, so revocation checks fail (error 0x80092013, "revocation server was offline") and logons, TLS connections or even the CA itself can stop working. An expired delta CRL does the same while the base CRL is still valid, because the base CRL names it and Windows needs both.'
            Sources = @('S03', 'S14', 'S16', 'S13', 'S32')
            Causes = @(
                @{ Id = 'publication-stopped'; Cause = 'The CA could not publish a new CRL on schedule (the CA service stopped, or publishing to a CDP location is failing: permissions on the AD container or the web folder, a dead share).'
                   Confirm = @('On the CA (owner): Application log, source CertificationAuthority, events 74 and 66 (the path and error are in the text).', 'certutil -URL <Url>  (shows what each CDP location returns)')
                   Fix = @('Fix the permission or path named in the event (the CA computer account needs write access to the AD CDP container and the web folder), then publish a new CRL from the CA console.')
                   Signals = @(@{ When = 'Category=CRL'; Weight = 5; Because = 'the finding is about a CRL' }) }
                @{ Id = 'offline-root-forgotten'; Cause = 'It is the CRL of an offline root CA, and nobody started the root before the CRL ran out.'
                   Confirm = @('Look at the CRL Next Update date against the CA validity period setting.')
                   Fix = @('Start the offline root, sign and publish a new CRL, copy it to every CDP location, then lengthen the CRL period to what the ceremony calendar can keep.')
                   Signals = @(@{ When = 'offline root|EnterpriseRoot|StandaloneRoot'; Weight = 30; Because = 'the CRL belongs to a root CA' }) }
                @{ Id = 'copy-not-refreshed'; Cause = 'The CA made a new CRL, but the copy at the HTTP location was not refreshed (a manual copy step), so clients still see the old file.'
                   Confirm = @('Compare the CRL number at the URL with the CRL number the CA reports (CA properties, or the CA''s own CRL in the findings).')
                   Fix = @('Copy the new CRL to the web folder, and automate the copy.')
                   Signals = @(@{ When = 'newer number|another location'; Weight = 40; Because = 'another location already serves a newer CRL' }
                       @{ When = '(?s)(?=.*\bEndpoint: https?:)(?=.*Linked: the CA itself holds the newer)'; Weight = 40; Because = 'the CA itself holds a newer CRL in this run, so only the copy on the web server is old' }) }
            ) }

        'CRL_PUBLICATION_OVERDUE' = @{
            Title = 'The CA has not published a new CRL on time'
            Verdict = 'Act now'
            VerdictWhy = 'A CA that stopped publishing is often down; when this CRL runs out, revocation checks fail for every certificate it issued.'
            What = 'Every CRL of a Microsoft CA names the time the CA plans to publish the next one (Next CRL Publish). That time has passed and this run saw no newer CRL of this CA, not at any address and not at the CA itself. The CRL is still valid until its Next Update, so nothing fails yet: the time between the two is the safety margin. A CA that is running publishes by itself at the planned time, so a late CRL is usually the first visible sign that the CA is down or cannot publish.'
            Sources = @('S14', 'S16', 'S13', 'S37', 'S03')
            Causes = @(
                @{ Id = 'ca-service-not-running'; Cause = 'Certificate Services on the CA host is not running (stopped, or it failed to start), so nothing publishes CRLs. Seen in practice: the service had stopped itself at a cold start, and one start of the service published the overdue delta CRL within seconds.'
                   Confirm = @('On the CA host (owner): Get-Service CertSvc  (it must be Running).', 'certutil -config "<CAHost>\<CAName>" -ping  (it fails for every account when the service is down).', 'In this report: the finding about reading this CA (a CA that could not be read in the same run points the same way).')
                   Fix = @('Start Certificate Services on the CA host after removing the reason it stopped (see the topic "Certificate Services is not running on the CA host"). A running CA publishes an overdue delta CRL by itself; publish a new base CRL from the CA console when the base is the late one.')
                   Signals = @(@{ When = '(?m)^Evidence: Linked: the CA that issues this CRL, [^\n]* is not running'; Weight = 40; Because = 'the CA that issues this CRL is not running in this run (its service state was read on the CA host)' }
                               @{ When = '(?m)^Evidence: Linked: the CA that issues this CRL, [^\n]* could not be (read|reached)'; Weight = 20; Because = 'the CA that issues this CRL could not be read in this same run' }) }
                @{ Id = 'publication-failing'; Cause = 'The CA is running and makes new CRLs, but publishing them fails: the CA computer account lost write access to the CDP object in Active Directory or to the web folder, or the path no longer exists.'
                   Confirm = @('On the CA host (owner): Application log, source CertificationAuthority, events 74 and 66 (the path and the error are in the text).', 'In this report: does the CA itself hold a newer CRL number than this address serves?')
                   Fix = @('Fix the permission or the path named in the event, then publish a new CRL from the CA console.')
                   Signals = @(@{ When = 'CA''s own CRL number|as the CA [^\n]* holds it'; Weight = -15; Because = 'the CA itself holds this same CRL, so it did not make a newer one' }) }
                @{ Id = 'published-by-hand'; Cause = 'It is the CRL of a CA that is published by hand (an offline or standalone CA, or a copy step to a web server), and the copy was not made after the planned time.'
                   Confirm = @('Ask the PKI owner how this CRL reaches this address, and when the next ceremony or copy is planned.')
                   Fix = @('Publish and copy the new CRL now; align the CRL period and overlap with what the manual process can keep.')
                   Signals = @(@{ When = 'offline root|StandaloneRoot'; Weight = 30; Because = 'the CRL belongs to an offline or standalone CA' }) }
                @{ Id = 'replication-delay'; Cause = 'The CA published on time to Active Directory, but the domain controller this computer read from has not received the change yet.'
                   Confirm = @('Read the same CRL object from the domain controller next to the CA (for example certutil -URL <Url> on the CA host) and compare the CRL numbers.')
                   Fix = @('Wait for, or repair, Active Directory replication between the sites.')
                   FixOwner = 'Directory team' }
            ) }

        'CRL_EXPIRING' = @{
            Title = 'A CRL is close to its expiry'
            What = 'A CRL will pass its Next Update soon. If nothing publishes a new one before then, revocation checks fail for everyone.'
            Sources = @('S14', 'S16')
            Causes = @(
                @{ Id = 'normal-cycle'; Cause = 'It is simply late in the CRL cycle. An online CA publishes a new CRL before it expires (at half the period for a base CRL, by default).'
                   Confirm = @('Check again after the scheduled publication time.')
                   Fix = @('Nothing if the next publication succeeds; otherwise see the publication topic.') }
                @{ Id = 'publication-broken'; Cause = 'The scheduled publication is failing and this is the first visible sign.'
                   Confirm = @('On the CA (owner): Application log events 74 / 66, and certutil -URL <Url>.')
                   Fix = @('Fix the publication problem now; do not wait for the expiry.') }
            ) }

        'CRL_STALE' = @{
            Title = 'A CRL or published data is older than it should be'
            What = 'A location serves a copy of a CRL that is out of date compared with what the CA itself has. Clients that use that location see old revocation data.'
            Sources = @('S14', 'S13', 'S03')
            Causes = @(
                @{ Id = 'one-location-not-updated'; Cause = 'The CA publishes to several locations; one failed (AD, an HTTP folder, a file share) and the others are current.'
                   Confirm = @('Compare the CRL number from each location in the finding evidence.')
                   Fix = @('Fix the failing location (permissions or path) and publish again.')
                   Signals = @(@{ When = 'newer number|another location'; Weight = 30; Because = 'another location has a newer CRL number' }) }
                @{ Id = 'web-copy-not-updated'; Cause = 'The web folder still holds the old file: the job that copies the CRLs there has stopped or failed, or the CA cannot write to the share it publishes to.'
                   Confirm = @('On the web server (owner): compare the date of the file with the copy in %windir%\System32\CertSrv\CertEnroll on the CA.', 'On the CA (owner): Application log events 65, 66 and 74 name a location the CA could not write to; for a copy job read its last result in Task Scheduler.')
                   Fix = @('Repair the copy job or the rights on the share and in the folder, then copy the file or publish the CRL again.')
                   Signals = @(@{ When = '(?m)^Endpoint: https?:'; Weight = 45; Because = 'the old copy is on a web server; the CA itself holds a newer one' }) }
                @{ Id = 'replication-delay'; Cause = 'The CRL object in AD has not replicated yet to the domain controller that was read.'
                   Confirm = @('Read the same object from another domain controller; repadmin /showrepl.')
                   Fix = @('Wait for replication or fix the replication that is stuck.')
                   Signals = @(@{ When = 'LDAP|ldap:'; Weight = 15; Because = 'the stale copy is in AD' }) }
                @{ Id = 'cache'; Cause = 'A proxy or the web server caches the old file.'
                   Confirm = @('Request the URL with a cache-busting query from the client network.')
                   Fix = @('Exclude CRL URLs from caching, or lower the cache time.') }
            ) }

        'CRL_NUMBER_MISMATCH' = @{
            Title = 'Two locations serve different CRL numbers'
            What = 'The same CA''s CRL has a lower number at one location than at another. Clients see different revocation data depending on which URL they use first.'
            Sources = @('S14', 'S13')
            Causes = @(
                @{ Id = 'publish-partly-failed'; Cause = 'The last publication reached some locations only (a failed write to the web folder or to AD).'
                   Confirm = @('Application log of the CA (owner): events 74 (base CRL) and 66 (delta CRL) name the failed path.')
                   Fix = @('Fix the failing path, then publish again so all locations match.') }
                @{ Id = 'manual-copy-lag'; Cause = 'An HTTP location is filled by a manual or scheduled copy that has not run yet.'
                   Confirm = @('Check the time of the file on the web server against the CA''s publication time.')
                   Fix = @('Automate the copy, or publish directly to the web folder.') }
            ) }

        'CRL_PUBLICATION_FAIL' = @{
            Title = 'A CRL or CA certificate is not published where the extension says'
            What = 'A CDP or AIA location was reached, but the object or file that should be there is missing or has no value, so clients that use this location get nothing.'
            Sources = @('S13', 'S37', 'S38', 'S14')
            Causes = @(
                @{ Id = 'ad-permissions'; Cause = 'The CA computer account cannot write to its CDP or AIA object in AD (it is not in Cert Publishers, or the container permissions were changed, or the CA is in another domain than the container).'
                   Confirm = @('On the CA (owner): Application log events 74 or 66; look for error 0x80072098 or 0x80070005.', 'Check that the CA computer account is a member of Cert Publishers in the domain that holds the container.')
                   Fix = @('Add the CA computer account to Cert Publishers (in every domain that hosts the containers) and fix the container permissions; then publish a new CRL.')
                   Signals = @(@{ When = 'ldap:|LDAP|does not match the URL filter|no .* value'; Weight = 20; Because = 'the missing object is in Active Directory' }) }
                @{ Id = 'never-published'; Cause = 'The CA never published to that location (the "Publish CRLs to this location" box is unticked), or a new CA key was never published there.'
                   Confirm = @('CA properties > Extensions > select CRL Distribution Point, and read the boxes for the location.')
                   Fix = @('Enable publishing for the location, or remove the location from the extension if it is not maintained.') }
                @{ Id = 'object-removed'; Cause = 'Someone cleaned up the AD PKI containers and removed the CRL or certificate object.'
                   Confirm = @('Check the container in ADSI Edit (view only).')
                   Fix = @('Publish again from the CA.') }
            ) }

        'CDP_LDAP_ONLY' = @{
            Title = 'Revocation and CA certificate data is published only over LDAP'
            Verdict = 'Accept and document'
            VerdictWhy = 'Fine when every client is a domain member that reaches a domain controller: record that decision; otherwise add an HTTP address.'
            What = 'The CA lists only LDAP URLs for its CDP or AIA. Only computers that can query this forest''s directory can fetch the CRL or the CA certificate. Computers outside the domain, non-Windows systems, devices and other forests cannot, so their revocation checks fail or are skipped. There is a second consequence inside the domain: a subordinate CA checks the revocation of its own CA certificate every time its service starts. When that certificate names only LDAP addresses, the CA needs a domain controller that already answers at that moment; after a cold start of the whole environment the directory may not be ready yet, the check fails (error 0x80092013, revocation server offline), Certificate Services stops itself and stays stopped until someone starts it. This has been seen in practice.'
            Sources = @('S14', 'S15', 'S03')
            Causes = @(
                @{ Id = 'ldap-only-by-choice'; Cause = 'It is a deliberate or inherited choice: an Enterprise CA can serve a domain-only audience with LDAP alone, and nobody added an HTTP location.'
                   Confirm = @('Ask which computers and devices need to check certificates from this CA (non-domain computers, Linux, network devices, other forests).')
                   Fix = @('If any such client exists, add an HTTP CDP and AIA location on a simple web server (port 80), publish the files there, and put the HTTP URLs first. This only affects certificates issued afterwards.', 'For a subordinate CA whose own certificate names only LDAP CRL addresses: until that certificate is renewed with an HTTP address, give Certificate Services the delayed automatic start on the CA host so that the directory is up first, and check after every cold start that the service is running.')
                   Signals = @(@{ When = 'no HTTP URL'; Weight = 10; Because = 'the extension lists no HTTP URL at all' }) }
                @{ Id = 'only-domain-clients'; Cause = 'All clients are domain members in this forest, so LDAP is enough for them. It then works, with the risk that outside clients fail.'
                   Confirm = @('Check whether any device or partner validates certificates from this CA.')
                   Fix = @('Accept it and document it, or add HTTP anyway for resilience (Microsoft recommends HTTP as the main method).') }
            ) }

        'OFFLINE_ROOT_CRL_SHORT' = @{
            Title = 'An offline root issues CRLs that last only a few days'
            What = 'An offline root must be started to sign each new CRL. A short validity means frequent ceremonies, and one missed date stops revocation checking for the whole hierarchy. A delta CRL counts too: when the base CRL names one, Windows needs both, so a base CRL of a year does not help once the delta CRL has run out.'
            Sources = @('S14', 'S16')
            Causes = @(
                @{ Id = 'default-period'; Cause = 'The root still uses a short default CRL period or was never tuned for an offline root.'
                   Confirm = @('CA properties > Revocation or certutil -getreg CA\CRLPeriod and CA\CRLPeriodUnits on the root (read only).')
                   Fix = @('Set the base CRL period for the root to months (Microsoft examples use 6 to 12 months) and disable delta CRLs on the root, then sign a new CRL.') }
            ) }

        'ROOT_CRL_DEPENDENCE' = @{
            Title = 'The CAs under this root stop working soon after the root is off'
            What = 'A CA checks the revocation of its own certificate every time its service starts, and clients check the certificate of the CA behind every certificate they look at. Both need a CRL of the root that is still valid; the root itself does not have to be on. When the base CRL names a delta CRL, both have to be valid: an expired delta CRL alone is enough to stop everything, also while the base CRL is good for days. With the settings Windows gives a new CA that is after a day and a half. This root signs CRLs that last only hours or days. When it is off for longer than that, everything under it stops: Certificate Services on the CA below does not start any more (error 0x80092013, revocation server offline) and stays stopped, nothing is issued, a responder of that CA has nothing to answer with, and clients reject certificates that are fine. It looks as if the whole PKI is broken, and the reason is one file that ran out. A root is made to be off most of the time, so its CRL has to last for months.'
            Verdict = 'Plan a fix'
            VerdictWhy = 'Nothing is broken while the root runs. The day it is off for longer than its CRL lasts, every CA under it is.'
            Sources = @('S62', 'S14', 'S63', 'S03')
            Causes = @(
                @{ Id = 'root-with-default-periods'; Cause = 'The root still has the settings Windows gives every new CA: a base CRL every week and a delta CRL every day. They are meant for a CA that issues every day and is always on.'
                   Confirm = @('On the root (read only): certutil -getreg CA\CRLPeriodUnits, CA\CRLPeriod, CA\CRLOverlapUnits, CA\CRLOverlapPeriod and CA\CRLDeltaPeriodUnits.', 'On a CA that did not start (owner): Application log, source CertificationAuthority, events 48 and 100 with error 0x80092013.')
                   Fix = @('If the root is off now and a CA under it does not start: switch the root on, run certutil -crl on it, look whether the new CRL has arrived at every address in the certificate of the CA below, then start Certificate Services on the CA below. Restart a responder (OCSP) that started in the meantime.', 'So that it does not come back, on the root: a base CRL that lasts 6 to 12 months, an overlap of some weeks and no delta CRL, for example certutil -setreg CA\CRLPeriodUnits 6, CA\CRLPeriod Months, CA\CRLOverlapUnits 4, CA\CRLOverlapPeriod Weeks and CA\CRLDeltaPeriodUnits 0. Then restart Certificate Services on the root, wait until certutil -ping answers (some seconds: before that, publishing fails and writes no CRL), run certutil -crl, and put the date of the next CRL in a calendar that more than one person reads.', 'Publish the CRL of the root on a web address too, not only in the directory, so that the CA below does not need a domain controller that is already up when it starts.', 'Only in an emergency, when the root cannot be switched on: certutil -setreg CA\CRLFlags +CRLF_REVCHECK_IGNORE_OFFLINE on the CA below lets it start without the check. Take it back (the same command with a minus sign) as soon as the root has published: with it, a revoked CA would start as well.') }
                @{ Id = 'root-issues-every-day'; Cause = 'The root is always on, because it also issues certificates to users and computers itself.'
                   Confirm = @('CAs and templates page: does the root publish templates and issue certificates?')
                   Fix = @('It works as long as the root runs. Watch its CRL like that of every CA, and plan a root that only signs CAs and is off, with a CRL that lasts for months.') }
            ) }

        'OFFLINE_ROOT_CRL_UNKNOWN' = @{
            Title = 'No CRL of an offline root could be read'
            What = 'The tool found no CRL of this root in any location, so it cannot judge its lifetime. Clients may not be able to check the issuing CAs for revocation.'
            Sources = @('S14', 'S15')
            Causes = @(
                @{ Id = 'never-published'; Cause = 'The root''s CRL was never published to AD or a web server (a manual step that nobody did).'
                   Confirm = @('On the root: look for the .crl file in the CertEnroll folder, and check the CDP extension of the issuing CAs.')
                   Fix = @('Publish the root CRL to the locations named in the CDP extension of its certificates.')
                   Signals = @(@{ When = 'No CRL .* was read from any location'; Weight = 10; Because = 'no location returned a CRL for this root' }) }
                @{ Id = 'urls-unreachable'; Cause = 'The root has no usable CDP URL, or every URL is unreachable from here.'
                   Confirm = @('Run: certutil -verify -urlfetch on an issuing CA certificate and read the CDP results.')
                   Fix = @('Add an HTTP CDP location and publish the CRL there.') }
            ) }

        'OFFLINE_ROOT_CRL_EXPIRED' = @{
            Title = 'The CRL of an offline root has expired'
            What = 'The last CRL signed by the root is past its Next Update. Chain validation for every certificate below the root, and the start-up of the issuing CAs, can fail.'
            Sources = @('S16', 'S14', 'S03')
            Causes = @(
                @{ Id = 'ceremony-missed'; Cause = 'The root was not started in time to sign a new CRL.'
                   Confirm = @('Compare the Next Update time in the finding with today.')
                   Fix = @('Start the offline root, sign a new CRL, copy it to every CDP location, and lengthen the CRL period. Keep the ceremony in a calendar.') }
                @{ Id = 'copy-missed'; Cause = 'A new CRL exists on the root but was never copied to the web server or AD.'
                   Confirm = @('Compare the CRL number on the root with the one at the URL.')
                   Fix = @('Copy it to every location named in the CDP extension.') }
            ) }

        'OFFLINE_ROOT_CRL_EXPIRING' = @{
            Title = 'The CRL of an offline root is close to expiry'
            What = 'The next CRL ceremony for the root is due soon. If it is missed, revocation checking for the whole hierarchy fails.'
            Sources = @('S14', 'S16')
            Causes = @(
                @{ Id = 'schedule'; Cause = 'The date is simply near; the ceremony may already be planned.'
                   Confirm = @('Check the ceremony calendar.')
                   Fix = @('Schedule it and start the root before the expiry.') }
            ) }

        'AIA_WRONG_CERT' = @{
            Title = 'The CA certificate at an AIA location is not the expected one'
            What = 'An AIA URL returns a certificate that is the wrong issuer, has a bad signature, or has the right name with a different key. Clients that follow this URL to build a chain get the wrong certificate and chain building fails.'
            Sources = @('S14', 'S26', 'S15')
            Causes = @(
                @{ Id = 'renewed-not-republished'; Cause = 'The CA certificate was renewed with a new key and the AIA file was not replaced, or was replaced under another name.'
                   Confirm = @('Compare the thumbprint of the file at the URL with the CA certificate generations in AD.')
                   Fix = @('Publish the current CA certificate to the exact file name the AIA URL uses.')
                   Signals = @(@{ When = 'not the key'; Weight = 15; Because = 'the file has the right name and a different key' }) }
                @{ Id = 'other-ca-file'; Cause = 'The certificate of another CA lies at this address: it was copied to the wrong place or under the wrong name.'
                   Confirm = @('Compare the subject and the thumbprint of the file at the URL with the CA certificate in AD.')
                   Fix = @('Copy the certificate of the right CA to the exact file name the AIA URL uses.')
                   Signals = @(@{ When = 'returns a certificate for .*, not the expected issuer'; Weight = 45; Because = 'the certificate names another CA' }) }
                @{ Id = 'tampered'; Cause = 'The file was replaced by something that is not a CA certificate of this hierarchy (a wrong file, or a malicious one).'
                   Confirm = @('Check whether the signature verifies; compare the file hash with the CA certificate in AD.')
                   Fix = @('Restore the right file from the CA and review who can write to the web folder.')
                   Signals = @(@{ When = 'signature does not verify|SIGNATURE_INVALID'; Weight = 35; Because = 'the signature of the file does not verify' }) }
            ) }

        'CA_CERT_EXPIRED' = @{
            Title = 'A CA certificate has expired'
            What = 'A CA certificate is past its end date. Every certificate chained to it is invalid, and the CA cannot issue valid certificates until it has a new certificate.'
            Sources = @('S26', 'S33')
            Causes = @(
                @{ Id = 'renewal-missed'; Cause = 'The CA certificate was not renewed in time.'
                   Confirm = @('certutil -verify <CaCertificateFile>', 'Look at the Valid to date in the finding.')
                   Fix = @('Renew the CA certificate (new key or same key, as the PKI design requires) and publish it to AD and the AIA location.') }
                @{ Id = 'old-generation'; Cause = 'It is an old generation from before a renewal, still listed in AD. Expired old generations are harmless unless certificates issued under them are still in use.'
                   Confirm = @('Check whether a newer generation of the same CA exists and is valid.')
                   Fix = @('Remove expired generations from AIA and NTAuth when no certificate that has not expired depends on them.')
                   Signals = @(@{ When = 'generation|Historical|historical'; Weight = 25; Because = 'the finding is about an older generation' }) }
            ) }

        'CA_CERT_EXPIRING' = @{
            Title = 'A CA certificate will expire soon'
            What = 'A CA certificate is near its end date. When it expires, everything it issued stops being valid. Renewal takes planning because the new certificate must reach every client.'
            Sources = @('S26', 'S12')
            Causes = @(
                @{ Id = 'lifecycle'; Cause = 'Normal end of the CA certificate lifetime.'
                   Confirm = @('Valid to date in the finding.')
                   Fix = @('Plan the renewal now: renew the CA certificate, publish it (AD, AIA), let clients receive it, then reissue or let autoenrollment replace what it issued.') }
            ) }

        'CA_CERT_WEAK' = @{
            Title = 'A CA certificate uses weak or short-lived cryptography'
            What = 'The CA certificate uses a short key, an outdated hash, an unusual validity, or does not chain to its issuer in the way expected. These settings are fixed when the CA certificate is made; changing them means renewing the CA.'
            Sources = @('S26', 'S14')
            Causes = @(
                @{ Id = 'old-defaults'; Cause = 'The CA was installed years ago with defaults that were acceptable then (SHA-1 signature, 1024-bit key).'
                   Confirm = @('The finding names the weak property; certutil -dump <CaCertificateFile> shows key length and signature algorithm.')
                   Fix = @('Renew the CA certificate with a new key (RSA 2048 or more, SHA-256 or better) and migrate issuance.') }
                @{ Id = 'validity-inside-issuer'; Cause = 'The validity of the CA certificate runs longer than that of its issuer, or begins before it.'
                   Confirm = @('Compare the validity dates of the CA and its issuer in the finding evidence.')
                   Fix = @('Renew the CA certificate with a validity that stays inside its issuer''s.') }
            ) }

        'CA_GENERATION_UNKNOWN' = @{
            Title = 'A CA has more than one certificate in AD and the tool cannot tell which one is old'
            What = 'AD holds more than one certificate for the same CA name. One is the current one; for the others the tool cannot tell whether they are older generations that belong to this CA (after a renewal) or belong to an earlier installation of a CA with the same name. The CA itself lists only its current signing certificate. Old generations are harmless unless certificates issued under them are still in use, but they widen what AD trusts for logon (NTAuth) and what clients try to build chains with.'
            Sources = @('S26', 'S33', 'S24')
            Causes = @(
                @{ Id = 'earlier-installation'; Cause = 'The CA was rebuilt or reinstalled with the same name (a new key), and the objects of the earlier installation were never cleaned out of AD.'
                   Confirm = @('Compare the validity dates and key of the "Unknown" certificate with the current one: an earlier installation has its own key and start date, not a renewal of the same key.', 'The CA''s own list of signing certificates (CA console > Properties > General > CA certificates) names only the current certificate.', 'certutil -viewstore -enterprise NTAuth lists which generations AD trusts for logon.')
                   Fix = @('If nothing issued under the earlier installation is still in use, remove the old certificate from the AD containers that hold it (Certification Authorities, AIA, NTAuth, Enrollment Services). If something still depends on it, keep it and note why. Both are actions for the PKI owner (Enterprise Admin rights).')
                   Signals = @(@{ When = '(?m)^Evidence:.*not among the CA''s own signing certificates'; Weight = 20; Because = 'the CA does not list this certificate among its own signing certificates' }) }
                @{ Id = 'renewal-generation'; Cause = 'It is an older generation from a renewal with a new key, and the CA no longer lists it as a signing certificate because it expired or was archived.'
                   Confirm = @('Check whether the certificate has the same subject and was signed by the same root, and whether its dates precede the current certificate.')
                   Fix = @('Keep it while certificates issued under it are valid; remove it afterwards.') }
                @{ Id = 'read-incomplete'; Cause = 'The CA could not be asked for its signing certificates in this run, so no certificate could be marked historical.'
                   Confirm = @('Look for a CA finding (permission denied or RPC) in the same run.')
                   Fix = @('Fix the CA connection and run again; the split is then usually clear.')
                   Signals = @(@{ When = 'could not be read|was not read'; Weight = 25; Because = 'the CA was not read in this run' }) }
            ) }
        # FIX-15 (owner decision D59, CHECK-3A C3-02): a certificate with a CA's subject but none of its keys.
        'CA_CERT_LOOKALIKE' = @{
            Title = 'A certificate has a CA''s name but none of that CA''s keys'
            Verdict = 'Ask the PKI owner'
            VerdictWhy = 'Only the PKI owner knows where the certificate came from and whether anything still depends on it.'
            What = 'A certificate in AD (NTAuth, AIA or Certification Authorities) carries the subject of an Enterprise CA, or only its common name, but it is not one of that CA''s certificates: it is not on the CA''s Enrollment Services object, it does not have the public key of any certificate the CA publishes, and no certificate of the CA names it as its previous CA certificate. Clients pick an issuer by its key, so it is not used to build chains for what the CA issues now. Where AD trusts it (NTAuth for logon, Certification Authorities as a root), it is trusted under a name it does not own. This product never counts it as a generation of the CA and never uses it to build an OCSP request.'
            Sources = @('S24', 'S26')
            Causes = @(
                @{ Id = 'earlier-installation'; Cause = 'The CA was rebuilt or reinstalled with the same name (a new key), and a certificate of the earlier installation stayed in AD.'
                   Confirm = @('Compare the key and start date of the certificate with the CA''s current one in the evidence: an earlier installation has its own key and an earlier start date.', 'The CA''s own list of signing certificates (CA console > Properties > General > View Certificate for each entry) does not hold it.', 'certutil -viewstore -enterprise NTAuth  (read only) lists what AD trusts for logon.')
                   Fix = @('If nothing issued under the earlier installation is still in use, keep a copy of the certificate and remove it from the AD containers that hold it. If something still depends on it, keep it and record why. Both are actions for the PKI owner (Enterprise Admin rights).')
                   Signals = @(@{ When = 'not among the CA''s own signing certificates'; Weight = 20; Because = 'this run read the CA, and the CA does not list this certificate among its own signing certificates' }) }
                @{ Id = 'copied-or-test'; Cause = 'A certificate made elsewhere with the same CA name was published by hand: a test certificate, a lab copy, or the certificate of a CA with the same name in another forest.'
                   Confirm = @('Look at its issuer in the evidence: an issuer that no discovered certificate matches means it was made outside this PKI.', 'Check the change history of the AD object that holds it (whenChanged, and the directory audit log if auditing is on).')
                   Fix = @('Confirm that nothing depends on it, keep a copy, then remove it from the containers that hold it (PKI owner, Enterprise Admin rights). Find out who published it and why.')
                   Signals = @(@{ When = 'Chain: no issuer certificate for'; Weight = 15; Because = 'its issuer is none of the certificates this run discovered, so it was not issued inside this PKI' }) }
            ) }
        # FIX-4C (CHECK-4B C4B-08): a certificate in NTAuth that no Enterprise CA of the forest has; and the same check when the Enterprise
        # CAs were not all read.
        'NTAUTH_CA_GONE' = @{
            Title = 'NTAuth trusts a CA certificate that no Enterprise CA of this forest has'
            Verdict = 'Ask the PKI owner'
            VerdictWhy = 'Only the PKI owner knows whether the CA is retired or was added to NTAuth on purpose, and whether anybody still signs in with certificates it issued.'
            What = 'NTAuthCertificates lists the CAs whose certificates domain controllers accept for sign-in (smart cards, Windows Hello for Business with certificates, some Wi-Fi and device sign-ins). This certificate is there, but no Enterprise CA of the forest has it. That is right when somebody added a CA from outside on purpose: a cloud CA, a third-party CA or a CA of another forest. It is a risk when the CA was uninstalled: that removes its Enrollment Services entry and leaves its certificate in NTAuth, so the forest still accepts sign-in certificates signed with the retired CA''s key, which may still exist in a backup.'
            Sources = @('S55', 'S41', 'S24')
            Causes = @(
                @{ Id = 'ca-uninstalled-ntauth-kept'; Cause = 'The CA was uninstalled (or its server removed and its entry deleted) and its certificate was left in NTAuth: uninstalling a CA does not remove it there.'
                   Confirm = @('Ask the PKI owner whether a CA of this name was retired, and when.', 'certutil -viewstore -enterprise NTAuth lists what NTAuth trusts (read-only); the Enterprise PKI console (pkiview.msc), Manage AD Containers, shows the same, view only.', 'The evidence lines say whether the AIA and CDP containers still hold entries of this CA, as an uninstall leaves them.')
                   Fix = @('Move every user and device that signs in with a certificate from this CA to the CA that stays, then remove only this certificate from NTAuth, after exporting it (PKI owner, Enterprise Admins: the Enterprise PKI console, Manage AD Containers > NTAuthCertificates). Clean up its AIA, CDP and Certification Authorities entries as Microsoft''s decommissioning guide describes.')
                   Signals = @(@{ When = 'Trace of a CA of this name in the directory: an? (AIA|CDP)'; Weight = 15; Because = 'the directory still holds an entry of this CA, as an uninstall leaves it' }) }
                @{ Id = 'ntauth-added-on-purpose'; Cause = 'The certificate was added to NTAuth on purpose: a cloud CA (for example one that issues certificates for Wi-Fi or VPN sign-in), a third-party smart-card CA or a CA of another forest, whose sign-in certificates this forest is meant to accept.'
                   Confirm = @('Ask the PKI owner or the identity team whether sign-in with certificates from this CA is intended (a cloud PKI, another forest, a partner, a smart-card vendor).', 'The issuer and subject in the evidence lines show where the CA belongs.')
                   Fix = @('Nothing to change if it is intended: record why it is there and who owns it, so the next review knows.')
                   Signals = @(@{ When = 'Trace of a CA of this name in the directory: none'; Weight = 15; Because = 'the directory holds no other entry of this CA, so nothing shows that it was ever installed in this forest' }) }
            ) }

        'NTAUTH_OWNER_NOT_CHECKED' = @{
            Title = 'Whose CA a certificate in NTAuth belongs to could not be checked'
            What = 'To say that a certificate in NTAuth belongs to no Enterprise CA of the forest, every Enterprise CA object and its certificate must be read from the Enrollment Services container. Some were not read in this run, so the check was not made.'
            Sources = @('S55', 'S41')
            Causes = @(
                @{ Id = 'enrollment-services-not-read'; Cause = 'The Enrollment Services container, or an Enterprise CA object in it, could not be read or decoded by this account from the domain controller this run used.'
                   Confirm = @('The evidence lines name what was not read; the finding names the right and the domain controller.', 'Run the check again from another computer or account of the domain, or when the domain controller answers.')
                   Fix = @('Nothing to repair in NTAuth: run the check again with an account that can read the Enrollment Services container (every domain user can by default).')
                   Signals = @(@{ When = 'Not read: '; Weight = 15; Because = 'the run could not read it' }) }
                @{ Id = 'ca-entry-damaged'; Cause = 'The Enrollment Services entry of an Enterprise CA is damaged or holds no certificate, so this run cannot know which certificate is that CA''s.'
                   Confirm = @('The evidence line "Damaged or incomplete" names the entry.', 'certutil -config <CAHost>\<CAName> -ping shows whether the CA itself answers (read-only).')
                   Fix = @('If the CA works, the PKI owner puts its current certificate, copied from the CA itself, back on the entry (attribute cACertificate). If there is no such CA any more, the PKI owner follows Microsoft''s decommissioning guide.')
                   Signals = @(@{ When = 'Damaged or incomplete: '; Weight = 20; Because = 'the entry was found but its certificate could not be read' }) }
            ) }

        'NTAUTH_AIA_MISMATCH' = @{
            Title = 'A CA certificate generation is in NTAuth but not in the AIA container'
            Verdict = 'Ask the PKI owner'
            VerdictWhy = 'Only the PKI owner knows whether anything issued under that older CA certificate is still in use, which decides the fix.'
            What = 'A generation of the CA''s certificate is listed in NTAuthCertificates (so AD trusts it for logon) but is missing from the AIA container (so clients cannot download it to build a chain). Certificates signed under that generation may fail chain building, or an old generation may stay trusted for logon longer than intended.'
            Sources = @('S24', 'S41', 'S26')
            Causes = @(
                @{ Id = 'renewal-leftover'; Cause = 'The CA certificate was renewed with a new key. Windows adds each new generation to NTAuth and AIA, but an old generation was removed from AIA (or never added), while it stayed in NTAuth.'
                   Confirm = @('certutil -viewstore -enterprise NTAuth  (lists the NTAuth certificates)', 'certutil -viewstore "ldap:///CN=AIA,CN=Public Key Services,CN=Services,CN=Configuration,<ForestDN>?cACertificate?one?objectClass=certificationAuthority"  (or ADSI Edit, view only)', 'Compare thumbprints and note which generation is missing from AIA.')
                   Fix = @('If certificates issued under the old generation are still in use: publish that generation to AIA again. If none are: remove the old generation from NTAuth so logon does not trust it any longer. Both are actions for the PKI owner (Enterprise Admin rights).')
                   Signals = @(
                       @{ When = 'lifecycle: Historical \(confirmed by the CA: CA signing certificate index'; Weight = 15; Because = 'the CA itself lists this generation as an older one of its own signing certificates (this run read the CA)' }
                       @{ When = 'the current one is a renewal of it'; Weight = 15; Because = 'the CA version read from the certificates is higher on the current generation, which is what a renewal does' }
                       # FIX-2 B5 (N1-12): an old generation is ruled out when the generation in question is the CA's current one.
                       @{ When = 'lifecycle: Current'; Weight = -25; Because = 'the generation missing from AIA is the CA''s current one, not an older generation' }
                   ) }
                @{ Id = 'current-not-in-aia'; Cause = 'The CA''s current certificate was never published to the AIA container (for example a manual install or a failed publication at renewal), or its value there was removed or overwritten later.'
                   Confirm = @('certutil -viewstore "ldap:///CN=<CA name>,CN=AIA,CN=Public Key Services,CN=Services,CN=Configuration,<ForestDN>?cACertificate?base?objectClass=certificationAuthority"  (read only): is the current certificate there?', 'The AD object''s change date (whenChanged) against the CA''s installation or renewal date.')
                   Fix = @('Publish the current CA certificate to AIA (owner, Enterprise Admins: certutil -dspublish -f <CA certificate file> SubCA, or RootCA for a root), then check that clients can build the chain.')
                   Signals = @(@{ When = 'lifecycle: Current'; Weight = 40; Because = 'this run identified the generation as the CA''s current certificate' }) }
                @{ Id = 'earlier-installation'; ConfirmedBy = @('ca-installation-retired'); Cause = 'The CA was rebuilt or reinstalled with the same name (a new key) and the certificate of the earlier installation stayed in NTAuth, but was never put into AIA. This is not a renewal: an earlier installation has its own key, and the CA''s own list of signing certificates does not hold its certificate (the check below; this run says so only when it read the CA).'
                   Confirm = @('Compare the key and start date of the certificate with the current one; an earlier installation has its own key, not a renewal of the same key.', 'The CA''s own list of signing certificates (CA console > Properties > General > CA certificates) names only the current certificate.', 'certutil -viewstore -enterprise NTAuth lists which generations AD trusts for logon.')
                   Fix = @('If nothing issued under the earlier installation is still in use, remove that certificate from NTAuth (and from the other AD containers that hold it), so logon no longer trusts it. If something still depends on it, publish it to AIA and note why. Both are actions for the PKI owner (Enterprise Admin rights).')
                   Signals = @(
                       @{ When = 'lifecycle: Historical \(confirmed by the CA: not among the CA''s own signing certificates'; Weight = 40; Because = 'this run read the CA, and the CA does not list this certificate among its own signing certificates: it is not a generation of this CA, which is what a leftover of an earlier installation looks like' }
                       @{ When = 'same version: fits a reinstall'; Weight = 25; Because = 'both generations carry the same CA version, read from the certificates in this run; a renewal raises the version, so this fits a CA that was rebuilt or reinstalled with the same name' }
                   ) }
                @{ Id = 'manual-ntauth-entry'; Cause = 'Someone added the certificate to NTAuth by hand (for a third-party or test CA) without publishing it to AIA.'
                   Confirm = @('Check which CA the certificate belongs to and who published it (the AD object change history, if auditing is on).')
                   Fix = @('Publish the CA''s certificate chain to AIA as well, or remove the NTAuth entry if the CA should not be trusted for logon.') }
            ) }

        'NTAUTH_MISSING' = @{
            Title = 'A CA certificate is not in NTAuthCertificates'
            What = 'Certificates from this CA are not accepted for smart card, Windows Hello for Business or domain controller logon until its certificate is in NTAuthCertificates. For a CA that does not issue sign-in certificates this is correct.'
            Sources = @('S24', 'S41')
            Causes = @(
                @{ Id = 'not-a-logon-ca'; Cause = 'The CA issues certificates that are not used to sign in to AD (web servers, code signing), so it does not need an NTAuth entry.'
                   Confirm = @('Check the templates the CA publishes: any smart card logon or domain controller template means it needs the entry.')
                   Fix = @('Nothing if it is not a logon CA.')
                   Signals = @(@{ When = 'publishes \d+ template\(s\) that can be used to sign in'; Weight = -30; Because = 'this CA publishes templates that can be used to sign in' }) }
                @{ Id = 'removed-or-not-added'; Cause = 'The certificate of this Enterprise CA was removed from NTAuthCertificates, or setup ran without Enterprise Admin rights and never added it. Sign-in with its certificates (smart card, Windows Hello for Business, certificate mapping) fails on domain controllers.'
                   Confirm = @('certutil -viewstore -enterprise NTAuth (read-only): the CA certificate is not listed.', 'Look at the templates this CA publishes in the finding evidence: client authentication or smart card logon means it needs the entry.')
                   Fix = @('An Enterprise Admin adds the CA certificate again: certutil -dspublish -f <CA certificate file> NTAuthCA; clients and domain controllers pick it up at their next policy refresh.')
                   Signals = @(@{ When = 'can be used to sign in: '; Weight = 50; Because = 'the evidence names templates of this CA that can be used to sign in' }) }
                @{ Id = 'standalone-or-third-party'; Cause = 'It is a standalone or third-party CA. These are not added automatically; only an Enterprise CA installed by an Enterprise Admin gets its certificate in NTAuth.'
                   Confirm = @('certutil -viewstore -enterprise NTAuth')
                   Fix = @('Publish the CA certificate to the NTAuth store (an Enterprise Admin action), then run gpupdate on clients.') }
            ) }

        'AD_CA_CERT_NOT_PUBLISHED' = @{
            Title = 'A CA certificate is missing in an AD PKI container'
            What = 'The current CA certificate (or its root) was not found where AD should publish it (Certification Authorities, AIA, Enrollment Services). Domain computers only learn about the CA from these containers.'
            Sources = @('S24', 'S33', 'S12')
            Causes = @(
                @{ Id = 'publish-never-done'; Cause = 'The CA certificate was never published to AD (an offline root that was only installed on the CA, or the CA was installed by an account that could not write to the containers).'
                   Confirm = @('Look for the certificate in ADSI Edit under CN=Public Key Services (view only).')
                   Fix = @('Publish it with an Enterprise Admin account (the AD CS documentation describes the dsPublish step).')
                   Signals = @(@{ When = 'Role=(EnterpriseRoot|StandaloneRoot)\b'; Weight = 10; Because = 'it is a root CA, whose certificate is published by hand' }) }
                @{ Id = 'cleaned-up'; Cause = 'An administrator removed the object or the value during cleanup (or a renewed certificate was never published by an account with the rights).'
                   Confirm = @('Check recent AD changes in the PKI containers (the object''s whenChanged, or the directory service changes audit).')
                   Fix = @('Publish the certificate again (certutil -dspublish with an Enterprise Admin account). The tested fix script RP-11 does this; the window offers it when a run confirms the cause.')
                   Signals = @(@{ When = 'Role=(EnterpriseSubordinate|IssuingCA|StandaloneSubordinate)\b'; Weight = 15; Because = 'a subordinate CA publishes its own certificate to AD at installation and renewal, so a missing value was usually removed later' }) }
            ) }

        'NO_ENTERPRISE_CA' = @{
            Title = 'No Enterprise CA is registered in Active Directory'
            What = 'The Enrollment Services container has no CA. Either the forest has no AD-integrated CA, or this account cannot read the container.'
            Sources = @('S12', 'S33')
            Causes = @(
                @{ Id = 'no-enterprise-ca'; Cause = 'The forest uses standalone or external CAs only, or has no PKI.'
                   Confirm = @('Ask the PKI owner; check for a standalone CA or a cloud PKI.')
                   Fix = @('Nothing to fix if it is intended.') }
                @{ Id = 'cannot-read'; Cause = 'The directory read failed earlier in the run (see the directory findings), so the container looked empty.'
                   Confirm = @('Look for DIRECTORY or DC findings in the same run.')
                   Fix = @('Fix the directory connection and run again.') }
            ) }

        'TEMPLATE_LIST_MISMATCH' = @{
            Title = 'The templates in AD and on the CA differ'
            What = 'The list of templates an Enterprise CA publishes in AD does not match the list the CA reports itself. Users see the AD list but the CA enforces its own, so a template may show up but fail on request, or the reverse.'
            Sources = @('S27', 'S12')
            Causes = @(
                @{ Id = 'replication-or-delay'; Cause = 'A recent change has not replicated, or the CA has not reloaded its template list.'
                   Confirm = @('Wait one replication cycle and run again; compare with certutil -CATemplates on a CA that allows it.')
                   Fix = @('Let replication finish; restart Certificate Services only if the lists still differ later.') }
                @{ Id = 'edited-one-side'; Cause = 'An administrator changed templates in the CA console on one CA while a second view (another DC) still shows the old state.'
                   Confirm = @('Read the template list from two domain controllers.')
                   Fix = @('Fix replication problems; avoid editing from different places.') }
            ) }

        'ENROLLMENT_OBJECT_CERT_MISMATCH' = @{
            Title = 'The Enrollment Services object does not carry every valid CA certificate'
            What = 'The CA reports valid signing certificates that the Enrollment Services object in AD does not contain, so domain computers may not know every certificate they can meet from this CA.'
            Sources = @('S26', 'S33')
            Causes = @(
                @{ Id = 'renewal-not-published'; Cause = 'The CA was renewed and the new certificate was not published to the Enrollment Services object.'
                   Confirm = @('Compare the certificates in the object with the CA''s signing certificates (finding evidence).')
                   Fix = @('Publish the CA certificates to AD from the CA (the PKI owner re-runs the publish step).') }
            ) }

        'OCSP_UNUSED' = @{
            Title = 'An Online Responder answers but nothing points to it'
            What = 'An OCSP responder exists on a host, but no certificate and no CA setting names it in an AIA OCSP URL, so no client will ever ask it. It does no harm, but it also does nothing, and it may be half configured.'
            Sources = @('S25', 'S36', 'S14')
            Causes = @(
                @{ Id = 'role-installed-not-published'; Cause = 'The Online Responder role was installed (often together with the CA) and the OCSP URL was never added to the CA''s AIA extension. A URL added later only appears on certificates issued afterwards.'
                   Confirm = @('CA properties > Extensions > Authority Information Access: look for an http URL that ends in /ocsp and is ticked "Include in the online certificate status protocol (OCSP) extension".')
                   Fix = @('Either finish it (add the OCSP URL to the AIA extension, create the revocation configuration on the responder, reissue certificates) or remove the unused role. HTTP CRLs alone are fine for most environments.')
                   Signals = @(@{ When = 'HTTP 5\d\d|answers HTTP 500|500'; Weight = 15; Because = 'the responder path returns a server error, which fits an unconfigured role' }) }
                @{ Id = 'leftover'; Cause = 'The responder belongs to an earlier design and was kept.'
                   Confirm = @('Ask the owner; check whether any certificate names this host in its AIA.')
                   Fix = @('Remove the role if nothing uses it.') }
            ) }

        'OCSP_ENDPOINT_FAIL' = @{
            Title = 'An OCSP URL does not answer'
            What = 'A certificate or CA names an OCSP URL, but the host or path does not answer as an Online Responder should. Clients that follow it get no revocation answer.'
            Sources = @('S25', 'S36')
            Causes = @(
                @{ Id = 'responder-down'; Cause = 'The Online Responder service or its web application is stopped or broken.'
                   Confirm = @('On the responder (owner): the Online Responder console shows the array and revocation configuration status; System and Application logs for OCSP events (17 means no CRL data, 23 a missing signing certificate, 26 an expired signing certificate).')
                   Fix = @('Refresh revocation data, assign or renew the signing certificate, or fix the web application.', 'When the signing certificate ran out while the CA was off: once the CA is back, restart the Online Responder service (OCSPSvc) on that host. It can keep answering with an error until then, although the new certificate is there.') }
                @{ Id = 'host-silent'; Cause = 'The server of the address does not answer at all: it is off, its web service is stopped, its name leads nowhere, or a firewall blocks the port.'
                   Confirm = @('Test-NetConnection <Host> -Port 80, from here and from a computer in the server network.')
                   Fix = @('Start the server or its web service, correct the DNS record, or open the port.') }
                @{ Id = 'path-or-binding'; Cause = 'The URL has the wrong path or host header.'
                   Confirm = @('Compare the URL with the one in the AIA extension; the usual path ends in /ocsp.')
                   Fix = @('Correct the extension for new certificates.') }
            ) }

        # NIGHT-5 (owner decision D83): no object signed by the CA was read, so its signing hash is not known.
        'CA_SIGNING_HASH_NOT_READ' = @{
            Title = 'The hash a CA signs with could not be checked'
            What = 'The check reads the hash from something the CA signed lately: its current CRL, or a certificate it issued. This run held neither for this CA, so it says nothing about the CA''s signatures. The reason the CA or its CRL was not read has its own finding, and that one decides the result of the run.'
            Sources = @('S60', 'S17')
            Causes = @(
                @{ Id = 'ca-not-read'; Cause = 'The CA did not answer this account and no published CRL of it could be read.'
                   Confirm = @('Look in this report for the findings about the same CA: whether the CA was read, and whether its CRL addresses answered.')
                   Fix = @('Fix those findings first, or run the check with an account that has the Read permission on that CA.') }
                @{ Id = 'no-current-crl'; Cause = 'The CA has no CRL that is still valid: its last one ran out, or it never published one.'
                   Confirm = @('On the CA host (owner): certutil -getreg ca\CRLPeriod*, and the date of the newest CRL in the CertEnroll folder (read-only).')
                   Fix = @('Publish a CRL on the CA (certutil -crl) and run the check again.') }
                @{ Id = 'no-network'; Cause = 'The check was run without network requests.'
                   Confirm = @('The run settings in the report name the option.')
                   Fix = @('Run the check again with network requests allowed.') }
            ) }

        # PQC-2 (owner decision D81): the weak-today cryptography health check (src/Analyzers/WeakCryptography.ps1).
        'WEAK_TODAY_CRYPTO' = @{
            Title = 'Weak-today cryptography in a CA certificate, a CA''s signatures or a published template'
            What = 'A CA certificate, the signatures a CA makes today, or a template that a CA publishes uses cryptography that is weak now, not only against a future quantum computer: a SHA-1 or MD5 signature, an RSA key under 2048 bits, an elliptic curve under 256 bits, or a DSA key (no longer approved for making signatures). Public PKI rules allow none of these (RSA 2048 bits or more; P-256, P-384 or P-521; no SHA-1 in certificates or CRLs), and Windows and browsers reject SHA-1 chains for TLS and code signing. Quantum Readiness lists the same items under PQ-03 and links here; this check is the one that counts in the score.'
            Sources = @('S59', 'S60', 'S61', 'S27')
            Causes = @(
                @{ Id = 'legacy-ca'; Cause = 'The CA certificate was made years ago with the defaults of the time (SHA-1, RSA 1024) and was renewed with the same key or settings.'
                   Confirm = @('certutil -dump on the CA certificate named in the finding (read-only): look at "Signature Algorithm" and "Public Key Length".', 'On the CA host (owner): certutil -getreg ca\CSP\CNGHashAlgorithm shows the hash the CA signs with now (read-only).')
                   Fix = @('Renew the CA certificate with a new key (RSA 2048 bits or more, or ECDSA P-256 or larger) and SHA-256 or stronger: set the hash with certutil -setreg ca\CSP\CNGHashAlgorithm SHA256 and renew with a new key; publish the new certificate to AD and the AIA locations; re-issue what depends on the old one.') }
                @{ Id = 'old-template'; Cause = 'A template allows small keys: a Windows Server 2003 template (schema version 1 or 2) copied from an old default, or a minimum key size set low for a device that could not do better.'
                   Confirm = @('Certificate Templates console (view only): the template''s Cryptography tab shows "Minimum key size", the provider list and, from Windows Server 2008 compatibility on, "Request hash".', 'The CAs and templates matrix of this report lists the minimum key size of every template.')
                   Fix = @('Raise the minimum key size to 2048 bits (RSA) or choose P-256 or larger (ECDSA) in a new version of the template, or duplicate it at a later compatibility level; re-enroll the certificate holders (Reenroll All Certificate Holders, or let autoenrollment renew).')
                   Signals = @(@{ When = 'published template .* allows (keys of|elliptic-curve keys)'; Weight = 70; Because = 'the finding is about a template and its smallest key, not about a CA certificate' }) }
                @{ Id = 'sha1-request-hash'; Cause = 'A template at Windows Server 2008 compatibility or later names SHA-1 (or MD5) as its request hash, often copied from an old OCSP Response Signing or device template.'
                   Confirm = @('Certificate Templates console (view only): Cryptography tab, "Request hash".')
                   Fix = @('Set the request hash to SHA256 or stronger in the template and let the holders renew.')
                   Signals = @(@{ When = 'published template .* asks for .* request signatures'; Weight = 70; Because = 'the finding is about the request hash of a template, not about a CA certificate' }) }
                @{ Id = 'ca-signing-hash'; Cause = 'The CA signs with SHA-1 (or MD5): it was installed with that hash and the setting was never changed, so every new certificate and CRL still gets it.'
                   Confirm = @('Open the CA''s newest CRL (the finding names it) and look at "Signature hash algorithm" (view only).', 'On the CA host (owner): certutil -getreg ca\CSP\CNGHashAlgorithm shows the hash the CA signs with now; certutil -getreg ca\CSP\Provider shows where its key is kept (both read-only).')
                   Fix = @('On the CA host: certutil -setreg ca\CSP\CNGHashAlgorithm SHA256, restart Certificate Services, wait until certutil -ping answers (some seconds: before that, publishing fails and writes no CRL), then certutil -crl to publish a CRL with the new signature. Test first that every device that uses these certificates accepts SHA-256.', 'If the CA''s key is kept in an older cryptographic service provider, the setting above has no effect until the key is moved to a key storage provider: back up the CA first and plan it as a change of its own.', 'Let the certificates signed with the old hash be renewed; they keep their signature until then.')
                   Signals = @(@{ When = 'Weak today: the CA .* signs with'; Weight = 70; Because = 'the signature of what the CA issues now was read' }) }
                @{ Id = 'dsa-key'; Cause = 'A CA certificate has a DSA key, or a template names DSA or lists a DSS provider with a minimum key size of 1024 bits or less.'
                   Confirm = @('certutil -dump on the CA certificate named in the finding (read-only): "Public Key Algorithm" says DSA.', 'Certificate Templates console (view only): the Cryptography tab lists the providers and the minimum key size; DSS providers stop at 1024 bits.')
                   Fix = @('Template: take the DSS providers off the list and set a minimum of 2048 bits, then re-enroll the holders. CA: build or renew the CA with an RSA (2048 bits or more) or ECDSA (P-256 or larger) key and replace what the old one signed.')
                   Signals = @(@{ When = 'Weak today: .*\bDSA keys? \('; Weight = 80; Because = 'the finding names a DSA key' }) }
                @{ Id = 'device-limit'; Cause = 'A device or application that enrolls cannot make larger keys or stronger hashes, so the template was weakened for it.'
                   Confirm = @('Ask the owner which devices use the template; check the requesters in the issued-certificate inventory (-IncludeIssuedCertificates).')
                   Fix = @('Give those devices their own template (published only to them) and plan their replacement; keep the general template strong.') }
            ) }
}
