# MSPKI Health Check diagnosis knowledge base, topics: Services. DATA ONLY. Format and rules: see Diagnosis.psd1.
@{
        # ===== NDES / SCEP, Intune Certificate Connector, CES / CEP, Web Enrollment, identity and local evidence =====
        'NDES_NOT_DISCOVERED' = @{
            Title = 'No NDES / SCEP server was found'
            What = 'The tool looked for a Network Device Enrollment Service (the Windows SCEP server used by network devices and by Intune SCEP profiles) through the CA database, the permissions on the NDES templates and references in AD. It found none. That does not prove there is none: an NDES server leaves few traces in AD.'
            Sources = @('S04', 'S06', 'S10')
            Causes = @(
                @{ Id = 'none-exists'; Cause = 'This environment has no NDES server (certificates reach devices another way: autoenrollment, PKCS through Intune, a cloud PKI).'
                   Confirm = @('Ask the PKI and device-management owners whether SCEP profiles or network devices request certificates.')
                   Fix = @('Nothing to do if there is none.') }
                @{ Id = 'invisible-to-this-account'; Cause = 'An NDES server exists but leaves no trace this account can read: the CA database reader is not installed here, the CA refused the account, and the template permissions name an account the tool cannot resolve.'
                   Confirm = @('Look for a CA database finding above (reader not installed, or permission denied).', 'In IIS logs of a suspected host: requests to the SCEP path (the Microsoft article on device to NDES communication shows the pattern).')
                   Fix = @('Run the check once from a computer that has the AD CS management tools and an account that may read the CA database, or ask the PKI owner to list the NDES servers.')
                   Signals = @(@{ When = 'not installed|permission|did not answer'; Weight = 15; Because = 'the CA database route was not available in this run' }) }
                @{ Id = 'other-forest-or-vendor'; Cause = 'SCEP is provided by another product or in another forest.'
                   Confirm = @('Check the SCEP URLs in the device-management profiles.')
                   Fix = @('Run the check in that forest or against that product.') }
            ) }

        'NDES_CA_NO_ANSWER' = @{
            Title = 'NDES answers, but the CA it issues from does not'
            Verdict = 'Act now'
            VerdictWhy = 'Devices that enrol through NDES get no certificate until the CA answers again.'
            What = 'NDES answers the two anonymous SCEP requests (GetCACaps, GetCACert) from its own configuration and its RA certificates, so it looks healthy from outside. Every enrolment request, however, is passed on to the CA that issued its RA certificates. When that CA is stopped or does not answer this computer, the devices'' requests fail at NDES (Intune and other MDM report SCEP errors) although the SCEP address answers.'
            Sources = @('S04', 'S06')
            Causes = @(
                @{ Id = 'ca-down'; Cause = 'The CA is stopped or its host is down: the CA''s own finding in this run says which.'
                   Confirm = @('The CA finding of the same run (Certificate Services stopped, or no RPC answer).', 'On the NDES server (owner, view only): Event Viewer > Application shows NDES errors when a device enrols.')
                   Fix = @('Fix the CA first (start Certificate Services; its own finding offers the proven script). NDES needs no change.') }
                @{ Id = 'ca-blocked-for-this-computer'; Cause = 'The CA answers NDES but not this computer (a firewall between this computer and the CA): then NDES itself may be fine.'
                   Confirm = @('From the NDES server (view only): certutil -config "<CA host>\<CA name>" -ping answers.')
                   Fix = @('Nothing on NDES. Review the firewall between this computer and the CA if the check should see it.') }
            ) }

        'NDES_RA_EXPIRED' = @{
            Title = 'A registration authority certificate returned by an NDES server has expired'
            What = 'NDES uses two registration authority certificates (an enrollment agent signing certificate and an encryption certificate). If one expires or fails its revocation check, NDES stops answering correctly, usually with HTTP 500 or event IDs 2 and 10 ("The parameter is incorrect"), and no device can enroll.'
            Sources = @('S05', 'S04', 'S06')
            Causes = @(
                @{ Id = 'ra-not-renewed'; Cause = 'The RA certificates were never renewed (NDES does not renew them by itself unless they were enrolled for it).'
                   Confirm = @('On the NDES server (owner): certlm.msc > Personal > Certificates: look at the two certificates issued from the NDES templates and their Valid to dates.')
                   Fix = @('Request new RA certificates from the same templates, give the SCEP application pool identity access to their private keys, and select them again in the NDES configuration (the Microsoft article describes the registry values), then restart IIS.')
                   Signals = @(@{ When = 'has expired'; Weight = 10; Because = 'a certificate returned by the server is past its end date' }) }
                @{ Id = 'revocation-failing'; Cause = 'The RA certificates (or the CA chain) fail revocation checks because a CRL is expired or unreachable from the NDES server.'
                   Confirm = @('On the NDES server (owner): certutil -verify -urlfetch <RaCertificateFile> (read only).')
                   Fix = @('Fix the CRL publication or the access from the NDES server to the CDP.') }
                @{ Id = 'app-pool-key-access'; Cause = 'After renewal the application pool identity has no permission to the new private key.'
                   Confirm = @('certlm.msc > the certificate > All Tasks > Manage Private Keys: is the application pool identity listed?')
                   Fix = @('Grant the application pool identity read access to both RA certificates'' private keys.') }
            ) }

        'NDES_SERVER_ERROR' = @{
            Title = 'NDES answers every SCEP request with a server error'
            Verdict = 'Act now'
            VerdictWhy = 'It is failing now: phones and network devices cannot get or renew certificates through NDES.'
            What = 'The NDES site and its SCEP path exist (a missing path answers 404, a protected one 401 or 403), but the NDES application fails while handling the request and IIS answers HTTP 500. Every device that enrolls through this server (network devices, and phones and laptops with Intune SCEP profiles) fails until it is fixed. NDES needs its certification authority for every request, so a CA that is down or refuses the NDES service account gives the same answer as a fault on the NDES server itself. The causes below are most common first; one is called likely only when this run saw something that points at it.'
            Sources = @('S06', 'S05', 'S04', 'S40')
            Causes = @(
                @{ Id = 'ra-key-access'; Cause = 'The SCEP application pool identity (the NDES service account) cannot read the private key of one or both registration authority (RA) certificates, typically after the RA certificates were renewed or the service account was changed.'
                   Confirm = @('On the NDES server (owner): Application event log, source NetworkDeviceEnrollmentService: event IDs 2 and 10 ("The parameter is incorrect") at the time of the request.', 'certlm.msc > Personal > the two RA certificates > All Tasks > Manage Private Keys: is the application pool identity listed with Read?')
                   Fix = @('Grant the application pool identity read access to both RA certificates'' private keys, then recycle the SCEP application pool (Microsoft article on event IDs 2 and 10).') }
                @{ Id = 'ca-not-available'; Cause = 'The certification authority that NDES is configured for is not available to the NDES server: Certificate Services is not running on the CA host, the CA host refuses the NDES service account, or the NDES server cannot reach it. NDES then cannot get the CA''s information and answers every request, also GetCACaps and GetCACert, with HTTP 500. Nothing is wrong on the NDES server itself.'
                   Confirm = @('On the CA host (owner): Get-Service CertSvc  (it must be Running).', 'On the NDES server (owner): certutil -config "<CAHost>\<CAName>" -ping  (it must answer from there, as the NDES service account).', 'On the NDES server (owner): Application event log, source NetworkDeviceEnrollmentService: event 8 (it cannot retrieve information about the certification authority) together with event 2, one pair per request.')
                   Fix = @('Repair the CA first (see the finding about that CA): start Certificate Services, or give the service account access again. NDES recovers by itself on the next request; no change on the NDES server and no recycle of its application pool should be needed.')
                   FixOwner = 'PKI owner (on the CA host, not on the NDES server)'
                   Signals = @(@{ When = '(?m)^Evidence: Linked: the CA that this NDES server enrolls through, [^\n]* is not running'; Weight = 40; Because = 'the CA that this NDES server enrolls through is not running in this run (its service state was read on the CA host)' }
                               @{ When = '(?m)^Evidence: Linked: the CA that this NDES server enrolls through, [^\n]* could not be (read|reached)'; Weight = 20; Because = 'the CA that this NDES server enrolls through could not be read in this same run' }
                               @{ When = '(?m)^Evidence: Linked: the CA that this NDES server enrolls through, [^\n]* refused the account'; Weight = 15; Because = 'the CA that this NDES server enrolls through refused the account running the tool in this run; a host that refuses ordinary accounts refuses the NDES service account too' }) }
                @{ Id = 'ra-expired-or-revocation'; Cause = 'An RA certificate has expired, was not issued by the CA NDES sends requests to, or fails its revocation check because a CRL in its chain (often the root CA''s) is expired or unreachable from the NDES server.'
                   Confirm = @('On the NDES server (owner): certlm.msc > Personal: the Valid to dates of the two RA certificates.', 'certutil -verify -urlfetch <RaCertificateFile> on the NDES server (read only): every CRL must be fetched and current.')
                   Fix = @('Renew the RA certificates from the NDES templates on the CA that NDES uses, or fix the CRL publication; then restart IIS so NDES loads them again.')
                   Signals = @(@{ When = 'has expired|EXPIRED'; Weight = 20; Because = 'a certificate returned by this NDES server or in its chain is past its end date' }) }
                @{ Id = 'service-account'; Cause = 'The NDES service account is locked out, its password expired or was changed without updating the application pool, so the application pool stops (System event 5009) and every request answers HTTP 500.'
                   Confirm = @('On the NDES server (owner): IIS Manager > Application Pools: is the SCEP pool Started? System event log: event 5009 (WAS) at the time of the request.', 'In AD (read only): the service account''s lockoutTime and pwdLastSet.')
                   Fix = @('Unlock the account or set the new password in the application pool identity, then start the pool.') }
                @{ Id = 'iis-rights'; Cause = 'IIS_IUSRS lacks the "Impersonate a client after authentication" user right on the NDES server (Microsoft names this for an HTTP 500 on GetCACert), or the Intune policy module or connector is broken after an update.'
                   Confirm = @('On the NDES server (owner): secpol.msc > Local Policies > User Rights Assignment > Impersonate a client after authentication: is IIS_IUSRS listed? (or gpresult /h for the policy that sets it)', 'Application event 1310 or the Intune connector logs at the time of the request.')
                   Fix = @('Give IIS_IUSRS the user right (through the GPO that manages it), or repair or reinstall the Intune Certificate Connector.') }
                @{ Id = 'pool-stopped'; ConfirmedBy = @('ndes-pool-stopped'); Cause = 'The SCEP application pool (or the web site) on the NDES server is stopped: IIS answers HTTP 503 (Service Unavailable) for every request before NDES runs. It was stopped by hand, or IIS stopped it after repeated worker-process failures (rapid-fail protection), often because the pool identity''s password changed or the account was locked out.'
                   Confirm = @('On the NDES server (read-only): Get-WebAppPoolState -Name SCEP; Get-WebsiteState -Name "Default Web Site".', 'System log, source WAS: events 5002 (pool disabled after failures), 5021 or 5057/5059 (identity invalid) at the time it stopped.')
                   Fix = @('Start the pool (Start-WebAppPool -Name SCEP) and the site if needed; if the pool stops again, correct its identity (password, lockout) first.')
                   Signals = @(@{ When = 'HTTP 503'; Weight = 80; Because = 'the NDES server answered HTTP 503 (Service Unavailable), which IIS sends when the application pool is stopped' }) }
            ) }

        'SERVICE_NOT_TESTED' = @{
            Title = 'A service could not be tested (this is not "not found")'
            Verdict = 'Ask the PKI owner'
            VerdictWhy = 'The tool could not ask; the owner of the host knows which role services it carries.'
            What = 'The tool tries the standard Microsoft addresses of enrollment web services on the hosts of Enterprise CAs. On this host the port for HTTPS accepts connections, but the TLS handshake fails, so no request could be sent. The services answer over HTTPS only, so the tool cannot say whether they are installed. This is a gap in what was checked, kept apart from "asked and nothing answered".'
            Sources = @('S11', 'S12', 'S34')
            Causes = @(
                @{ Id = 'https-broken'; Cause = 'HTTPS on the host is broken for every site: the HTTPS binding names a certificate that is no longer in the computer store (or none at all), so the server closes every handshake. Role services installed on the host that require SSL are then unusable as well.'
                   Confirm = @('In this report: the TLS finding for port 443 of this host.', 'On the host (owner): netsh http show sslcert  (read only) and compare the certificate hash with the certificates in the computer store.', 'On the host (owner): Get-WindowsFeature ADCS-*  (read only) lists the AD CS role services that are installed.')
                   Fix = @('Bind a valid web server certificate to port 443, or remove the binding and the role services the host should not carry (a decision for the PKI owner, in particular on a root CA).') }
                @{ Id = 'tls-not-accepted-here'; Cause = 'HTTPS works for other clients, but this computer cannot complete the handshake (no common protocol version or cipher, or a device in between ends it).'
                   Confirm = @('From another computer: open https://<Host>/ in a browser, or Test-NetConnection <Host> -Port 443 followed by a TLS test.')
                   Fix = @('Align the TLS settings of client and server; run the tool again from a computer that can connect.')
                   FixOwner = 'Server owner' }
            ) }

        'NDES_ADMIN_OPEN' = @{
            Title = 'The NDES admin page answers an anonymous request'
            What = 'The NDES administration page is meant for the NDES administrator, because it can generate enrollment challenge passwords. An open page lets anyone who can reach it obtain a challenge and request certificates.'
            Sources = @('S06', 'S04')
            Causes = @(
                @{ Id = 'anonymous-enabled'; Cause = 'Anonymous authentication is enabled on the admin application, or the site allows everyone.'
                   Confirm = @('On the NDES server (owner): IIS > the NDES admin application > Authentication.')
                   Fix = @('Require Windows authentication and limit the path to administrators; if Intune is used, the admin page is not needed at all and can be blocked.') }
                @{ Id = 'exposed-by-proxy'; Cause = 'A reverse proxy publishes the whole site, including the admin path, to a wider network.'
                   Confirm = @('Check the proxy''s publishing rules.')
                   Fix = @('Publish only the SCEP service path, not the admin path.') }
            ) }

        'NDES_RA_TEMPLATE_MISSING' = @{
            Title = 'No certificate template for the NDES registration authority exists'
            What = 'NDES needs templates for its two registration authority certificates (CEP Encryption and Exchange Enrollment Agent (Offline request), or copies of them). None exists in AD, so no NDES server can be set up or renew its certificates.'
            Sources = @('S04', 'S05')
            Causes = @(
                @{ Id = 'no-ndes-planned'; Cause = 'NDES was never installed in this forest.'
                   Confirm = @('Check with the PKI owner.')
                   Fix = @('Nothing to do if NDES is not wanted.') }
                @{ Id = 'templates-deleted'; Cause = 'The templates were deleted or renamed after an NDES server was set up.'
                   Confirm = @('Look for NDES RA template names in the NDES server configuration (registry, owner).')
                   Fix = @('Recreate the templates (copies of the two built-ins) and publish them.') }
            ) }

        'OCSP_ANSWER_REJECTED' = @{
            Title = 'The OCSP responder answers, but clients reject the answer'
            What = 'The responder sent a successful answer to one anonymous, valid request, and the tool checked it the way a client does (RFC 6960, section 4.2.2): the signature must verify with the CA''s key or with a signing certificate the answer carries, that certificate must be issued by the CA, hold the OCSP Signing purpose and be valid now, and the revocation data must not be past its next update. One of those checks failed, so clients treat the answer as no answer: they wait, then fall back to the CRLs or fail the revocation check.'
            Sources = @('S54', 'S25', 'S36')
            Causes = @(
                @{ Id = 'signing-cert-expired'; Cause = 'The responder''s OCSP signing certificate expired and was not renewed (auto-enrollment of the OCSP Response Signing template stopped, or the template is no longer published).'
                   Confirm = @('Online Responder Management on the responder host: the signing certificate of the revocation configuration and its expiry.', 'certutil -store MY on the responder host (read-only) lists its OCSP signing certificates.')
                   Fix = @('Renew or re-enroll the OCSP signing certificate (OCSP Response Signing template, published on the CA) and select it in the revocation configuration.', 'If it ran out while the CA was off: once the CA is back, restart the Online Responder service (OCSPSvc) on that host. It can keep failing until then.')
                   Signals = @(@{ When = 'signing certificate .* expired on'; Weight = 60; Because = 'the signing certificate in the answer is expired' }) }
                @{ Id = 'wrong-signing-cert'; Cause = 'The revocation configuration signs with a certificate that is not an OCSP signing certificate of this CA (another template, or a certificate issued by another CA or an earlier CA key).'
                   Confirm = @('Online Responder Management: the signing certificate of the revocation configuration, its issuer and its purposes.')
                   Fix = @('Select a signing certificate issued by this CA from the OCSP Response Signing template in the revocation configuration.')
                   Signals = @(@{ When = 'does not hold the OCSP Signing purpose|was not issued by'; Weight = 60; Because = 'the signing certificate in the answer is not an OCSP signing certificate of this CA' }) }
                @{ Id = 'crl-not-refreshed'; Cause = 'The responder''s revocation data is past its next update: it could not download the CA''s newer CRL (its CRL addresses in the revocation configuration do not answer), or the CA did not publish one.'
                   Confirm = @('Online Responder Management: the revocation configuration''s status and its CRL locations.', 'The CRL findings of this run for the same CA.')
                   Fix = @('Make the CRL addresses of the revocation configuration answer (or point them at the CA''s working addresses) and publish a new CRL on the CA.')
                   Signals = @(@{ When = 'revocation data for .* expired on'; Weight = 60; Because = 'the answer''s revocation data is past its next update' }) }
                @{ Id = 'signer-not-sent'; Cause = 'The answer is signed by a certificate the responder does not send with it, or by a key the tool does not know (a third-party responder trusted by local configuration on its clients).'
                   Confirm = @('certutil -url on a certificate that names this responder, OCSP retrieval (read-only): a Windows client shows whether it accepts the answer.')
                   Fix = @('Configure the responder to include its signing certificate in its answers, or sign with a delegated OCSP signing certificate of the CA.')
                   Signals = @(@{ When = 'signer could not be identified'; Weight = 60; Because = 'no key the tool holds verifies the signature of the answer' }) }
            ) }
        # CHECK-5 C5-19: a known NDES server that takes the connection and never answers a SCEP request.
        'NDES_NO_SCEP_ANSWER' = @{
            Title = 'The NDES server takes the connection, but its SCEP service does not answer'
            What = 'The web server of a known NDES host works, and a SCEP request to it gets no answer. Phones, routers and Intune devices that enroll through it get no certificate while this lasts.'
            Sources = @('S06', 'S05', 'S04', 'S40')
            Causes = @(
                @{ Id = 'ca-not-reachable-from-ndes'; Cause = 'NDES cannot reach its CA, so every request waits: the CA is stopped, or a firewall between the two servers blocks the way. The CA can work for every other computer at the same time.'
                   Confirm = @('On the NDES server (read only): certutil -ping -config "<CAHost>\<CAName>": no answer there is this cause.', 'On the CA host (view only): Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True.')
                   Fix = @('Start the CA, or let the NDES server reach TCP 135 and the dynamic RPC ports of the CA. Then recycle the application pool SCEP.') }
                @{ Id = 'application-hangs'; Cause = 'The NDES application itself hangs: it is still starting, waits for a revocation check that needs the network, or the server is overloaded.'
                   Confirm = @('On the NDES server (view only): Application log, source NetworkDeviceEnrollmentService.', 'Run the health check again after five minutes: an answer then means that it was still starting.')
                   Fix = @('Recycle the application pool SCEP. If it hangs again, repair what its log names (most often an address of a CRL that this server cannot reach).') }
            ) }

        'OCSP_ERROR_STATUS' = @{
            Title = 'The OCSP responder answers a valid request with an error'
            What = 'The tool sent the responder one anonymous, valid OCSP request for a certificate of the CA that names it, and got an error instead of a signed answer. Every client that asks this responder gets the same: it waits, then falls back to the CRLs (when the certificate names them) or fails the revocation check.'
            Sources = @('S54', 'S25', 'S36')
            Causes = @(
                @{ Id = 'service-stopped'; ConfirmedBy = @('ocsp-service-stopped'); Cause = 'The Online Responder service (OCSPSvc) is stopped. IIS and the /ocsp application still run, so the address answers, but every request fails: HTTP 500 or an empty HTTP 200 answer (both have been seen). The same answers come from a broken revocation configuration or signing certificate, so the answer alone does not tell them apart.'
                   Confirm = @('On the responder host: Get-Service OCSPSvc (read-only).', 'Look for Online Responder service stop events in the System log.', 'A good answer does not prove that the service runs: the web part in IIS keeps answers in memory and goes on giving them for a while after the service stopped.')
                   Fix = @('Start the Online Responder service and set it to start automatically. The tested fix script RP-18 does this; the window offers it when a run confirms the cause.')
                   # FIX-6 (AUDIT-6B A6B-21): an HTTP status is not evidence of a service state. Only the state read on the host in this run
                   # (Add-MspkiOcspServiceState) moves this cause.
                   Signals = @(@{ When = 'OCSPSvc\) on \S+: Stopped'; Weight = 60; Because = 'the state of the Online Responder service was read on its host in this run: Stopped' }) }
                @{ Id = 'no-revocation-config'; Cause = 'The responder has no revocation configuration for this CA (answer "unauthorized"): it was never added, was deleted, or names another CA certificate (for example after the CA was renewed with a new key).'
                   Confirm = @('Online Responder Management on the responder host: Revocation Configuration lists this CA and its current certificate.')
                   Fix = @('Add (or update) the revocation configuration for this CA certificate in Online Responder Management.')
                   Signals = @(@{ When = 'unauthorized'; Weight = 50; Because = 'the responder answered "unauthorized"' }) }
                @{ Id = 'config-broken'; Cause = 'The revocation configuration for this CA exists but cannot answer: its OCSP signing certificate is missing, expired or its key is not usable, or it cannot download the CA''s CRL (answer "tryLater", "internalError" or HTTP 500). A common reason after an outage: the responder started while the CA was off, could not get its signing certificate, and does not ask again at once when the CA is back.'
                   Confirm = @('Online Responder Management: the status of the revocation configuration and of its signing certificate.', 'The Application log of the responder host (source Microsoft-Windows-OnlineResponder*).')
                   Fix = @('After an outage of the CA: when the CA answers again, restart the Online Responder service on its host. It then asks for its signing certificate again.', 'Otherwise renew or re-enroll the OCSP signing certificate and make sure the CA''s CRL addresses in the revocation configuration answer.')
                   Signals = @(@{ When = 'tryLater|internalError'; Weight = 40; Because = 'the responder answered "tryLater" or "internalError"' }, @{ When = 'OCSPSvc\) on \S+: Running'; Weight = 30; Because = 'the Online Responder service was read on its host in this run as running, so the fault is in what it serves' }) }
                @{ Id = 'https-required'; Cause = 'The web server refuses plain HTTP for the address of the responder (IIS: "Require SSL" on the site or on the application ocsp; HTTP 403). An OCSP address must work over plain HTTP: a client cannot check the certificate of an HTTPS site before it has the answer.'
                   Confirm = @('On the responder (view only): IIS Manager > the application ocsp > SSL Settings: is "Require SSL" on?', 'Open the same address with https: an answer there means that plain HTTP is refused on purpose.')
                   Fix = @('Switch "Require SSL" off for the application ocsp.') }
                @{ Id = 'access-rule'; Cause = 'An address rule, a sign-in setting or a device in front of the web server (a firewall, a proxy) refuses the request (HTTP 401 or 403).'
                   Confirm = @('On the responder (view only): IIS Manager > the application ocsp > IP Address and Domain Restrictions, and Authentication: is Anonymous on?', 'The newest IIS log: no line for the request means that a device in front answered.')
                   Fix = @('Allow anonymous access and all client addresses for the application ocsp, or correct the rule in the device in front.') }
                @{ Id = 'site-not-serving-name'; Cause = 'The web server answers, but no site of it serves this host name (its bindings name another one), so the address gives "not found" (HTTP 404).'
                   Confirm = @('On the responder (view only): IIS Manager > the site > Bindings: does one of them have this host name, or none at all?')
                   Fix = @('Add a binding for the host name of the address to the site that holds the application ocsp.') }
                @{ Id = 'application-missing'; Cause = 'The site answers, and it has no application ocsp: the web part of the Online Responder was never installed or was removed, or the address has another path (HTTP 404).'
                   Confirm = @('On the responder (view only): IIS Manager > the site: is there an application ocsp?')
                   Fix = @('Install the web part again (certutil -vocsproot on the responder), or correct the address on the CA for new certificates.') }
                @{ Id = 'request-refused'; Cause = 'The responder refuses this kind of request (answer "malformedRequest" or "sigRequired"): it may not accept the GET form or a SHA-1 CertID, or it demands signed requests.'
                   Confirm = @('Run certutil -url <a certificate that names this responder> and choose OCSP: a working Windows client request succeeds where this one fails.')
                   Fix = @('Allow unsigned requests in the responder settings; for a third-party responder check its request policy.')
                   Signals = @(@{ When = 'malformedRequest|sigRequired'; Weight = 50; Because = 'the responder refused the request itself' }) }
            ) }
        'OCSP_CACHED_ANSWER' = @{
            Title = 'The OCSP responder answers from its response cache'
            What = 'A Windows Online Responder signs an answer once and keeps it in a response cache (inside the IIS worker process of the /ocsp application) until the answer''s next update, which is the next update of the CA''s base CRL. It does not drop cached answers when it loads a newer CRL, and restarting the Online Responder service does not clear them. After a certificate is revoked, everyone who asked about it before keeps getting "good" from the responder until the cached answer expires (two weeks in one test), while the CRLs already list it. Clients also cache OCSP answers until their next update.'
            Sources = @('S54', 'S25', 'S36')
            Causes = @(
                @{ Id = 'response-cache'; Cause = 'Normal response caching of the Windows Online Responder: the answer was produced earlier and is reused for identical requests. Harmless until a certificate is revoked; then the revocation reaches OCSP clients only when the cache entry expires or the responder''s IIS application pool is recycled (proven in a lab).'
                   Confirm = @('Ask the responder about a recently revoked certificate (certutil -url <certificate>, OCSP): a "good" answer whose producedAt time is before the revocation is a cached answer.', 'Compare with a certificate nobody asked about before: its answer is produced now and uses the newest CRL.')
                   Fix = @('After an urgent revocation: publish the CRLs, wait for the responder''s CRL refresh (its revocation configuration setting), then recycle the responder''s IIS application pool (OCSPISAPIAppPool) on every responder in the array. A client that already asked keeps the old answer until it expires: wait, or restart that computer. Its services have a memory of their own; certutil -urlcache * delete empties only the one of the person who runs it.', 'For a shorter window in general: a shorter base CRL period on the CA (the cached answers live until its next update).')
                   Signals = @(@{ When = 'answered from its response cache'; Weight = 10; Because = 'the answer was produced well before it was received' }) }
            ) }
        'OCSP_REVOKED_ANSWERED_GOOD' = @{
            Title = 'The OCSP responder answers "good" for a certificate its CA has revoked'
            What = 'The tool asked the responder (one anonymous, valid OCSP request) about the most recent revocation on the CA''s own CRL, whose signature it verified. The responder did not answer "revoked". Clients that check revocation through this responder (Windows asks OCSP first when the certificate names a responder) accept that revoked certificate, while the CRLs already list it.'
            Sources = @('S54', 'S25', 'S36')
            Causes = @(
                @{ Id = 'response-cache'; ConfirmedBy = @('ocsp-response-cache-stale'); Cause = 'The Windows Online Responder answers from its response cache: it signed a "good" answer for this certificate before the revocation and reuses it for identical requests until the answer''s next update, also after it has loaded the CRL that lists the revocation. The cache lives in the IIS worker process of /ocsp, so restarting the Online Responder service does not clear it (proven in a lab).'
                   Confirm = @('Ask the responder about the same certificate: certutil -url <certificate>, choose OCSP (read-only); a "good" answer whose produced-at time is before the revocation date is a cached answer.', 'Ask about a certificate nobody asked about before: its answer is produced now and carries the newest CRL''s this-update time (the tool did this; see the evidence).')
                   Fix = @('On the OCSP host: recycle the responder''s IIS application pool (OCSPISAPIAppPool) on every member of the responder array. A client that already asked keeps the old answer until it expires: wait, or restart that computer. Its services have a memory of their own; certutil -urlcache * delete empties only the one of the person who runs it.')
                   Signals = @(@{ When = 'comes from its response cache'; Weight = 50; Because = 'the responder already holds the CRL that revokes the certificate, yet answers "good"' }) }
                @{ Id = 'crl-not-loaded'; Cause = 'The responder has not loaded the CRL that lists the revocation yet: it downloads the CA''s CRLs at the refresh interval of its revocation configuration (or at the CRL''s next update), so for a short time after a revocation it still answers from the older CRL.'
                   Confirm = @('Online Responder Management on the OCSP host: the revocation configuration''s CRL refresh setting and the time of the last CRL it loaded (view only).', 'Run the tool again after the refresh interval: the answer turns "revoked" without any change.')
                   Fix = @('Wait for the refresh interval, or, after an urgent revocation, refresh the revocation configuration in Online Responder Management; a shorter refresh interval narrows this window.')
                   Signals = @(@{ When = 'has not loaded the CRL yet'; Weight = 50; Because = 'the responder''s revocation data is older than the CRL that lists the revocation' }) }
                @{ Id = 'old-crl-source'; Cause = 'The revocation configuration downloads the CRL from an address that serves an older copy (a publication location that is no longer updated), or names another CA certificate, so the responder never sees the revocation.'
                   Confirm = @('Online Responder Management: the CRL addresses in the revocation configuration; compare the CRL number they serve with the CA''s current CRL (the tool reports stale CRL copies per address).')
                   Fix = @('Point the revocation configuration at the addresses the CA publishes to now, or repair publication to the address it uses.')
                   Signals = @(@{ When = 'answers "unknown"'; Weight = 30; Because = 'the responder does not answer for this CA''s revoked certificate at all' }) }
            ) }
        'OCSP_UNAVAILABLE' = @{
            Title = 'The OCSP responder that certificates name answers "service unavailable"'
            What = 'Certificates (or the CA''s URL settings) name this Online Responder, so clients ask it first. Its address answers HTTP 503: IIS has no running application behind /ocsp. Every client then waits for the request to fail and falls back to the CRLs, which is slower and fails where the CRLs are not reachable (for example LDAP-only CRLs outside the domain).'
            Sources = @('S25', 'S36')
            Causes = @(
                @{ Id = 'pool-stopped'; ConfirmedBy = @('ocsp-pool-stopped'); Cause = 'The IIS application pool of the responder (OCSPISAPIAppPool) is stopped: by hand, during maintenance, or by rapid-fail protection after repeated crashes.'
                   Confirm = @('On the OCSP host (owner): Get-WebAppPoolState OCSPISAPIAppPool (view only); System log, source WAS, events 5002 and 5021 (rapid-fail protection).')
                   Fix = @('Start the pool (Start-WebAppPool OCSPISAPIAppPool); if rapid-fail protection stopped it, find the crash in the Application log first.') }
                @{ Id = 'site-stopped'; Cause = 'The web site that hosts /ocsp (normally Default Web Site) is stopped, or IIS itself (W3SVC, WAS) is stopped.'
                   Confirm = @('On the OCSP host (owner): Get-Website, Get-Service W3SVC, WAS (view only).')
                   Fix = @('Start the web site and the IIS services.') }
            ) }

        'NDES_UNREACHABLE' = @{
            Title = 'A known NDES server does not answer: SCEP enrollment through it is down'
            What = 'The host is named as an NDES server by evidence in AD (the accounts allowed to enroll for the NDES RA certificates, or certificates the CA issued to it) and resolves in DNS, but neither HTTP nor HTTPS answered. Devices and Intune that enroll through this server get no certificates until it answers again. The tool sent no SCEP request.'
            Sources = @('S04', 'S06')
            Causes = @(
                @{ Id = 'site-or-iis-stopped'; Cause = 'The web site, IIS (World Wide Web Publishing Service) or the SCEP application pool on the NDES host is stopped, for example after maintenance, a failed update or a manual stop.'
                   Confirm = @('On the NDES host (owner): Get-Website and Get-WebAppPoolState SCEP (view only), or IIS Manager; Get-Service W3SVC, WAS (view only).', 'From this computer: Test-NetConnection <NDES host> -Port 443 and -Port 80 (read only).')
                   Fix = @('Start the web site and the SCEP application pool (and W3SVC/WAS if stopped); then check GetCACaps answers HTTP 200.') }
                @{ Id = 'host-down'; Cause = 'The NDES server itself is shut down or not reachable on the network.'
                   Confirm = @('Ask the owner whether the server is running (Hyper-V or the console); Test-NetConnection <NDES host> (read only).')
                   Fix = @('Start the server; if it was retired on purpose, remove its accounts and SPNs and its RA template permissions so it is not found as an NDES server.') }
                @{ Id = 'firewall'; Cause = 'A firewall between this computer and the NDES host (or the host''s own firewall) blocks TCP 80 and 443.'
                   Confirm = @('Compare with a test from a device network that uses SCEP; the host''s inbound rules for World Wide Web Services (view only).')
                   Fix = @('Allow HTTPS (and HTTP if the design uses it) from the device networks and from this computer.') }
                @{ Id = 'retired'; Cause = 'NDES was moved or retired, but its account and SPN still name this host.'
                   Confirm = @('Ask the PKI owner; the RA certificates and the NDES service account''s last logon (view only).')
                   Fix = @('Clean up the leftover account, SPN and RA template permissions.') }
            ) }

        'NDES_RA_TEMPLATE_UNPUBLISHED' = @{
            Title = 'NDES registration authority templates exist but no CA publishes them'
            What = 'The templates for the NDES RA certificates are in AD, but no Enterprise CA issues them. An NDES server can then not enroll for or renew its RA certificates, so it will stop when the current ones expire.'
            Sources = @('S04', 'S05')
            Causes = @(
                @{ Id = 'unpublished-after-setup'; Cause = 'The templates were unpublished after the NDES server got its certificates (often in a template clean-up that did not know NDES renews from them).'
                   Confirm = @('CA console > Certificate Templates: are the NDES RA templates in the list?', 'The NDES finding of the named server: the RA certificates it returns and when they expire.')
                   Fix = @('Publish them again on the CA that issues the NDES RA certificates before the certificates expire.')
                   Signals = @(@{ When = 'still name the NDES server'; Weight = 20; Because = 'the template permissions still name an NDES server (read from AD)' }) }
                @{ Id = 'ndes-retired'; Cause = 'NDES is no longer used, and the templates were unpublished on purpose; the permissions and accounts are leftovers.'
                   Confirm = @('Ask the PKI owner; whether the named server still answers SCEP requests (see its NDES finding).')
                   Fix = @('If NDES is retired: remove its service account, SPN and the RA template permissions so it is not found again.') }
            ) }

        'NDES_TEMPLATES_NOT_READ' = @{
            Title = 'The templates an NDES server uses could not be read'
            What = 'An administrator''s run reads the three template names NDES asks its CA for, from the NDES server''s registry over remote management (WinRM). The read did not answer or found no NDES settings, so whether the CA publishes those templates was not judged.'
            Sources = @('S04', 'S49')
            Causes = @(
                @{ Id = 'winrm-closed'; Cause = 'WinRM is turned off on the NDES server, or a firewall between this computer and it blocks TCP 5985.'
                   Confirm = @('From this computer: Test-NetConnection <NDES host> -Port 5985 (read only).')
                   Fix = @('Allow remote management from administration computers if your design permits it, or run the tool on the NDES server.')
                   Signals = @(@{ When = 'did not answer'; Weight = 20; Because = 'remote management on the host did not answer' }) }
                @{ Id = 'ndes-not-configured'; Cause = 'The host holds no NDES template settings: NDES was removed, or the SCEP answers come from another product.'
                   Confirm = @('On the NDES host (owner): reg query HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP (read only).')
                   Fix = @('Nothing to repair if NDES is no longer used here; otherwise reconfigure NDES.')
                   Signals = @(@{ When = 'holds no NDES template names'; Weight = 40; Because = 'the host answered and holds no NDES template names' }) }
            ) }
        'NDES_TEMPLATE_MISSING' = @{
            Title = 'NDES asks its CA for a template that does not exist'
            What = 'An NDES server names, in its registry, the template it requests device certificates with. No certificate template in Active Directory has that name, so the CA refuses every request and devices that enrol through NDES get no certificate. The product read the names on the NDES server and the template list of the directory in this run.'
            Sources = @('S04', 'S05')
            Causes = @(
                @{ Id = 'wrong-name'; Cause = 'The name in the NDES registry is not the template name: a typing error, or the display name (with spaces) instead of the template name.'
                   Confirm = @('On the NDES server (owner): reg query HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP shows the three names.', 'Certificate Templates console > the template > General: compare with "Template name", not "Template display name".')
                   Fix = @('Write the exact template name into the NDES registry values, then restart IIS on the NDES server (iisreset) in a change window.') }
                @{ Id = 'template-deleted'; Cause = 'The template was deleted or replaced by one with another name (a clean-up, a migration to a new template version), and NDES was not told.'
                   Confirm = @('Ask who manages the templates which one replaced it; the list of published templates of the CA is in the evidence.')
                   Fix = @('Point NDES at a template that exists and that its CA publishes, then restart IIS on the NDES server; or create the template again with the same name, publish it, and give the NDES service account Read and Enroll.') }
            ) }
        'NDES_TEMPLATE_UNPUBLISHED' = @{
            Title = 'NDES asks its CA for a template the CA does not publish'
            What = 'An NDES server names, in its registry, the template it requests device certificates with (one per purpose: encryption, signature, both). Its CA refuses every request for a template it does not publish, so devices that enrol through NDES get no certificate. The product read the names on the NDES server and the CA''s published list in this run.'
            Sources = @('S04', 'S05')
            Causes = @(
                @{ Id = 'unpublished-in-cleanup'; Cause = 'The template was unpublished from the CA (often in a template clean-up that did not know NDES uses it).'
                   Confirm = @('On the CA (owner): certutil -CATemplates lists the published templates; is the one NDES names there?', 'On the NDES server (owner): reg query HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP shows the three template names.')
                   Fix = @('Publish the template on the CA that NDES issues from (Certificate Templates > New > Certificate Template to Issue).') }
                @{ Id = 'ndes-points-at-wrong-template'; Cause = 'NDES was pointed at a new or renamed template that was never published on this CA.'
                   Confirm = @('Compare the template names in the NDES registry with the templates the device profiles expect.')
                   Fix = @('Either publish that template, or set the NDES registry values to a template the CA publishes and restart IIS on the NDES server (iisreset), in a change window.') }
            ) }
        'NDES_CANDIDATE_UNCONFIRMED' = @{
            Title = 'A possible NDES host was found from evidence but not confirmed'
            What = 'Certificates issued from NDES templates, or accounts allowed to enroll for them, name a host, but no name could be built or it does not resolve, so no SCEP request was sent to it. It is a lead, not a finding.'
            Sources = @('S04', 'S06')
            Causes = @(
                @{ Id = 'host-renamed-or-retired'; Cause = 'The NDES server was renamed, retired or is registered under a different DNS name.'
                   Confirm = @('Ask the PKI owner for the NDES server list; Resolve-DnsName <Host>.')
                   Fix = @('Remove the stale evidence (old certificates, account permissions) once the old server is gone.') }
                @{ Id = 'dns-gap'; Cause = 'The host exists but its DNS record is missing from the zone this computer uses.'
                   Confirm = @('Resolve-DnsName <Host> -DnsOnly from another network.')
                   Fix = @('Create the DNS record.') }
            ) }

        'INTUNE_REMOTE_NOT_CHECKED' = @{
            Title = 'The Intune Certificate Connector on an NDES host was not checked'
            What = 'The Certificate Connector for Microsoft Intune runs on the NDES server. This tool reads only the computer it runs on, because checking a remote server''s services and software reliably needs local Administrators on that server. So whether the connector there is healthy is unknown, not "fine".'
            Sources = @('S10', 'S07', 'S08', 'S09')
            Causes = @(
                @{ Id = 'remote-not-possible'; Cause = 'The tool does not check other computers.'
                   Confirm = @('On the NDES host (owner): Event Viewer > Applications and Services Logs > Microsoft > Intune > CertificateConnectors (Admin and Operational); Get-Service for the connector services.', 'The Intune admin center shows the connector status and the last check-in time.')
                   Fix = @('Run this tool on the NDES server itself, or check the connector status in the Intune admin center.') }
                @{ Id = 'connector-certificate-expired'; Cause = 'If SCEP profiles fail on devices, a common connector problem is an expired or stale client authentication certificate that the policy module keeps using after renewal.'
                   Confirm = @('On the NDES host (owner): look for errors in the connector logs and the policy module log (CertificateRegistrationPoint log).')
                   Fix = @('Reinstall or re-sign in the connector so it picks the renewed certificate, then restart the connector service and the web publishing service (see the Microsoft article).') }
            ) }

        'INTUNE_NOT_FOUND' = @{
            Title = 'No Intune Certificate Connector was found on this computer'
            What = 'On the computer that ran the check there are no connector services, products or certificates. That is normal on a client or on a CA host. It says nothing about the NDES server.'
            Sources = @('S10')
            Causes = @(
                @{ Id = 'not-here'; Cause = 'The connector is not installed on this computer, which is expected unless this is the NDES server.'
                   Confirm = @('If this is the NDES server: Get-Service | Where Name -like ''*Intune*'' and Event Viewer > Microsoft > Intune.')
                   Fix = @('Nothing to do when this is not the NDES server.') }
            ) }

        'INTUNE_WEAK_MATCH' = @{
            Title = 'Possible Intune Certificate Connector parts were found'
            What = 'Some names look like connector parts, but none matches a documented service or product name, so the connector is not confirmed.'
            Sources = @('S10')
            Causes = @(
                @{ Id = 'leftover-or-lookalike'; Cause = 'A leftover of an older connector (the separate PFX and SCEP connectors, retired in 2021) or an unrelated component with a similar name.'
                   Confirm = @('List what the finding names and compare with the product list on the connector server (owner).')
                   Fix = @('Remove the retired connectors and install the current Certificate Connector for Microsoft Intune.') }
            ) }

        'CEP_NOT_CONFIGURED' = @{
            Title = 'No enrollment policy web service (CEP) is configured on this computer'
            What = 'This computer gets its enrollment policy from AD, not from a Certificate Enrollment Policy web service. That is the normal state for a domain computer.'
            Sources = @('S11', 'S12')
            Causes = @(
                @{ Id = 'ad-policy'; Cause = 'The domain uses the AD enrollment policy only.'
                   Confirm = @('certutil -v -enrollmentServerURL (read only) lists configured policy servers.')
                   Fix = @('Nothing to do unless this computer must enroll over the internet or from another forest, which needs CEP and CES.') }
            ) }

        'CES_NOT_PUBLISHED' = @{
            Title = 'No Certificate Enrollment Web Service (CES) URL is published on the CAs'
            What = 'None of the Enterprise CAs lists a CES URL in its Enrollment Services object (msPKI-Enrollment-Servers). The enrollment web services are not in use.'
            Sources = @('S11', 'S12')
            Causes = @(
                @{ Id = 'not-deployed'; Cause = 'CES and CEP are not deployed; all clients enroll over DCOM/RPC.'
                   Confirm = @('Ask whether non-domain or internet clients need to enroll.')
                   Fix = @('Nothing to do if not needed; deploy CES and CEP only for clients that cannot reach the CA over RPC.') }
            ) }

        'CES_CEP_SIGNIN_REQUIRED' = @{
            Title = 'Enrollment web services answer on a CA host but nothing publishes them'
            What = 'The standard CES or CEP address on the host of an Enterprise CA asks for sign-in (HTTP 401): the services are very likely installed and answering there. The tool does not sign in to them, so it does not test them further. No Active Directory object (msPKI-Enrollment-Servers) and no enrollment policy on this computer names these addresses, so clients do not use them. Installed but unused enrollment services add attack surface (they accept Windows sign-in) and are easy to forget when the PKI changes.'
            Sources = @('S11', 'S12', 'S30')
            Causes = @(
                @{ Id = 'installed-not-published'; Cause = 'The CES and CEP role services were installed on the CA host (often during setup, a pilot or a lab) and never published or used.'
                   Confirm = @('On the CA host (owner): Get-WindowsFeature ADCS-Enroll-Web-Svc, ADCS-Enroll-Web-Pol (view only); IIS Manager shows the <CA>_CES_<auth> and ADPolicyProvider_CEP_<auth> applications.', 'The CA''s Enrollment Services object in AD (view only): msPKI-Enrollment-Servers is empty or names other addresses.')
                   Fix = @('Decide: remove the role services if nobody needs them (Server Manager, an action for the PKI owner), or publish them for the clients that need them (Set the CES URL on the CA, and a CEP policy for the clients) with HTTPS and Extended Protection.')
                   Signals = @(@{ When = 'specific to the paths above'; Weight = 15; Because = 'other standard paths on the host answered differently, so the services themselves ask for sign-in' }) }
                @{ Id = 'site-wide-signin'; Cause = 'The web site on that host asks for sign-in for every path (a site-wide Windows authentication rule), so the 401 does not prove that CES or CEP is there.'
                   Confirm = @('From this computer: request any other path on the same host (view only, anonymous); if it also answers 401, the rule is site-wide.')
                   Fix = @('Nothing to fix for the PKI; the finding is then about the web site, not the enrollment services.')
                   Signals = @(@{ When = 'cannot be told apart'; Weight = 5; Because = 'no other path on the host answered differently' }) }
                @{ Id = 'published-elsewhere'; Cause = 'The services are used, but clients reach them through an address that is not on this host or is configured only in their own policy (for example a load-balanced name).'
                   Confirm = @('On a client that uses them: certutil -v -enrollmentServerURL (read only), or the Group Policy "Certificate Services Client - Certificate Enrollment Policy".')
                   Fix = @('Publish the address that clients use in the CA''s Enrollment Services object so tools and clients can find it.') }
            ) }

        'CES_CEP_CANDIDATES_SILENT' = @{
            Title = 'Standard enrollment web service addresses on CA hosts did not answer'
            What = 'The tool tried the standard Microsoft CES and CEP paths on the hosts of the Enterprise CAs and none answered as a service. Nothing in AD names such a service, so this is the expected result when CES/CEP is not used.'
            Sources = @('S11')
            Causes = @(
                @{ Id = 'not-installed'; Cause = 'CES and CEP are not installed on the CA hosts.'
                   Confirm = @('Ask the PKI owner; IIS on a CA host (owner) shows the CES and CEP applications if they exist.')
                   Fix = @('Nothing to do if they are not used.') }
                @{ Id = 'other-host'; Cause = 'CES and CEP run on separate servers, which the tool cannot know unless AD or a certificate names them.'
                   Confirm = @('Look at the enrollment service URLs in Group Policy or on a client (certutil -v -enrollmentServerURL).')
                   Fix = @('Register the service URL in the CA''s Enrollment Services object so tools and clients can discover it.') }
            ) }

        'CES_CEP_NOT_A_SERVICE' = @{
            Title = 'An enrollment web service address answers, but not as the service'
            What = 'A request returned HTTP 200, but the answer is not the WSDL, SOAP or enrollment XML that proves a real service. It may be a default page, a removed service behind a site-wide rule or a proxy page.'
            Sources = @('S11', 'S12')
            Causes = @(
                @{ Id = 'wrong-site-or-removed'; Cause = 'The service application was removed but the site still answers, or the address belongs to another site or a proxy.'
                   Confirm = @('Open the URL with ?wsdl added in a browser and read what is returned.')
                   Fix = @('Remove the stale URL from the Enrollment Services object, or repair the service.') }
            ) }

        'CES_SPN_MISSING' = @{
            Title = 'Nobody owns the Kerberos service name of the enrollment web service'
            What = 'Clients that use the Kerberos address of a CES (or of the policy service next to it) ask a domain controller for a ticket to HTTP/<host name in the address>. No account in the forest holds that name, so the domain controller has no ticket to give: Kerberos fails, and clients either fall back to NTLM (where it is allowed, which reopens the relay risk that Extended Protection and Kerberos-only were meant to close) or cannot enrol at all.'
            Sources = @('S11', 'S30')
            Causes = @(
                @{ Id = 'spn-removed'; Cause = 'The SPN was never registered on the account that runs the application pools, or it was removed (for example by a clean-up of "unused" SPNs, or when the account was recreated).'
                   Confirm = @('setspn -Q HTTP/<host> (read only): "No such SPN found".', 'setspn -L <service account> (read only): the HTTP/ name is not listed.')
                   Fix = @('Register it once on the account that runs the CES and CEP application pools: setspn -S HTTP/<host> <DOMAIN>\<service account> (an action for a domain administrator; -S refuses a duplicate).') }
                @{ Id = 'alias-changed'; Cause = 'The address uses a new DNS name (an alias) and nobody registered the SPN for it; the old name still has one.'
                   Confirm = @('Compare the host name in the published CES address with the SPNs of the service account (setspn -L, read only).')
                   Fix = @('Register HTTP/<new name> on the service account, and remove the SPN of a name that no address uses any more.') }
                @{ Id = 'pool-is-computer'; Cause = 'The application pools run as the built-in identity (the computer account) and the address uses a name that is not the computer''s own name, so the computer''s HOST/ name does not cover it.'
                   Confirm = @('IIS Manager on the CES server (owner, view only): Application Pools > WSEnrollmentServer > Identity.')
                   Fix = @('Use the computer''s own name in the address, or run the pools as a domain service account that holds HTTP/<alias>.') }
            ) }

        'CES_SPN_DUPLICATE' = @{
            Title = 'The Kerberos service name of the enrollment web service belongs to two accounts'
            Verdict = 'Act now'
            VerdictWhy = 'Kerberos to this address fails for every client until one registration is removed.'
            What = 'A service principal name must be unique in the forest. HTTP/<host> of this CES is registered on more than one account, so a domain controller cannot decide whose key to encrypt the ticket with and refuses it (KDC_ERR_PRINCIPAL_NOT_UNIQUE). Kerberos sign-in to the CES fails; clients fall back to NTLM where allowed, or fail.'
            Sources = @('S11')
            Causes = @(
                @{ Id = 'second-registration'; Cause = 'Someone registered the SPN again on another account (a test account, a new service account, or the computer account) without removing it from the first one; setspn -A does not check for duplicates.'
                   Confirm = @('setspn -X -F (read only) lists every duplicate SPN in the forest; setspn -Q HTTP/<host> shows both owners.')
                   Fix = @('Keep the SPN only on the account that runs the CES and CEP application pools: setspn -D HTTP/<host> <the other account> (an action for a domain administrator; export the other account first).') }
                @{ Id = 'account-replaced'; Cause = 'The service account was replaced and the old account kept its SPN.'
                   Confirm = @('Compare the two owners'' descriptions and the application pool identities on the CES server (view only).')
                   Fix = @('Remove the SPN from the old account (or disable and delete the old account after an export).') }
            ) }

        'CES_ACCOUNT_DISABLED' = @{
            Title = 'The account that runs the enrollment web service is disabled or locked out'
            Verdict = 'Act now'
            VerdictWhy = 'The service stops working for every client until the account can sign in again.'
            What = 'The account that holds the service name of the CES (and so, very likely, runs its application pools) is disabled or locked out. IIS cannot start a pool whose identity cannot sign in, so the addresses answer HTTP 503, and domain controllers refuse Kerberos tickets for a disabled account. A policy service (CEP) under the same account stops too.'
            Sources = @('S11')
            Causes = @(
                @{ Id = 'disabled-by-cleanup'; Cause = 'The account was disabled on purpose or by a clean-up of accounts that "never sign in" (service accounts sign in only as application pools).'
                   Confirm = @('Active Directory Users and Computers > the account (view): "Account is disabled"; its description names the CES/CEP pools.')
                   Fix = @('Enable the account (an action for a domain administrator), then start the WSEnrollmentServer and WSEnrollmentPolicyServer application pools on the CES server.') }
                @{ Id = 'locked-out'; Cause = 'The account is locked out: something keeps trying an old password, very often an application pool whose stored password is out of step after a password change.'
                   Confirm = @('Active Directory Users and Computers (view): "Account is locked out"; the PDC emulator''s Security log, event 4740, names the computer the bad attempts came from.')
                   Fix = @('Set the new password in every place that stores it (IIS > Application Pools > Advanced Settings > Identity, for both pools), then unlock the account and start the pools.') }
            ) }

        'CES_DELEGATION_MISSING' = @{
            Title = 'The enrollment web service may not act for clients at the CA'
            Verdict = 'Act now'
            VerdictWhy = 'Every new enrolment through this CES fails at the CA; renewals by key-based renewal still work.'
            What = 'CES passes each request to the CA in the name of the client (the CA checks the client''s template rights, not the web service''s). When the CA is on another host, the account that runs CES needs Kerberos constrained delegation to the CA host''s HOST and rpcss services: "Kerberos only" for Windows sign-in, "use any authentication protocol" for client certificates. Without it the addresses still answer, but the CA refuses every request ("access denied", or the request never reaches the CA).'
            Sources = @('S11', 'S12')
            Causes = @(
                @{ Id = 'never-configured'; Cause = 'The delegation was never set, or it was removed (for example by a review that removes delegation rights it does not recognise).'
                   Confirm = @('Active Directory Users and Computers > the service account > Delegation tab (view): "Do not trust this user for delegation", or the CA host is not in the list.', 'On the CES server (owner, view only): Event Viewer > EnrollmentWebService > Admin shows the CA refusing the request.')
                   Fix = @('Delegation tab > "Trust this user for delegation to specified services only" > "Use any authentication protocol" (needed for client-certificate endpoints; "Kerberos only" is enough for Windows sign-in only) > Add > the CA computer > HOST and rpcss. An action for a domain administrator.') }
                @{ Id = 'wrong-ca-host'; Cause = 'The delegation names the old CA host (the CA was moved or rebuilt under another name) or only one of the two services.'
                   Confirm = @('Compare msDS-AllowedToDelegateTo of the service account (view) with the host of the CA in the CES address''s Enrollment Services object.')
                   Fix = @('Replace the entries with HOST and rpcss of the current CA host.') }
                @{ Id = 'protocol-transition'; Cause = 'Delegation is set to "Kerberos only" while a client-certificate endpoint that is not renewal-only is published: those requests need "use any authentication protocol".'
                   Confirm = @('Delegation tab (view): which of the two options is selected.')
                   Fix = @('Select "Use any authentication protocol" (protocol transition); keep the same two services.') }
            ) }

        'CES_ACCOUNT_NO_CA_READ' = @{
            Title = 'A renewal-only enrollment web service may not read its CA'
            Verdict = 'Act now'
            VerdictWhy = 'Every key-based renewal through this CES fails; enrolments through other endpoints are not affected.'
            What = 'A CES in key-based renewal mode does not pass the request on in the client''s name: it reads the CA''s configuration and submits the renewal itself, as the account that runs its application pool. That account therefore needs the Read right in the CA''s own security (Certification Authority console > CA properties > Security). Without it the CES logs that it cannot read the CA configuration and every renewal through it fails, although its address answers. The CES keeps what it read until its application pool is recycled, so a change on the CA shows only after a recycle.'
            Sources = @('S11', 'S12')
            Causes = @(
                @{ Id = 'never-granted'; Cause = 'The CES runs as a dedicated service account that was never given Read on the CA (the default CA security gives Read to administrators and enrolment to Authenticated Users, but a hardened CA may have removed broader entries).'
                   Confirm = @('On the CA (view only): certutil -getreg CA\Security lists every entry of the CA security with its rights; look for Read for the service account or a group it belongs to.', 'On the CES server (owner, view only): Event Viewer > Applications and Services Logs > Microsoft > Windows > EnrollmentWebService > Admin shows the CA configuration read failing.')
                   Fix = @('Certification Authority console > CA properties > Security > Add the service account (or a group that holds it) > allow Read; then recycle the CES application pool (an action for the PKI owner).') }
                @{ Id = 'denied'; Cause = 'A Deny entry for Read (on the account, a group in its token, or Everyone) overrides the allow.'
                   Confirm = @('certutil -getreg CA\Security (view): an entry "Deny" with Read that names the account or one of its groups.')
                   Fix = @('Remove the Deny entry or the account from that group; then recycle the CES application pool.') }
                @{ Id = 'not-recycled'; Cause = 'The right was given recently, but the CES has not been recycled since and still uses what it read before.'
                   Confirm = @('Compare the time of the last CA security change (Security audit event 4882 on the CA when auditing is on) with the last start of the CES application pool.')
                   Fix = @('Recycle the CES application pool on the CES server (Internet Information Services Manager > Application Pools > the CES pool > Recycle).') }
            ) }

        'CES_DELEGATION_UNCONSTRAINED' = @{
            Title = 'The enrollment web service account is trusted for unconstrained delegation'
            Verdict = 'Plan a fix'
            VerdictWhy = 'It works, but a compromise of this web-facing account becomes a forest-wide one.'
            What = 'Unconstrained delegation lets an account keep and reuse the Kerberos credentials of every user who signs in to it, against any service in the forest. On a service account that runs a web service reachable by clients (and, for the user-name endpoint, by outside clients), that turns any code-execution flaw in the web service into the ability to act as any user who enrols, including administrators.'
            Sources = @('S11')
            Causes = @(
                @{ Id = 'quick-fix'; Cause = 'Unconstrained delegation was set as a quick fix when constrained delegation seemed not to work.'
                   Confirm = @('Active Directory Users and Computers > the account > Delegation tab (view): "Trust this user for delegation to any service (Kerberos only)".')
                   Fix = @('Switch to "Trust this user for delegation to specified services only" with HOST and rpcss of the CA host (the Microsoft CES guide), test an enrolment, and mark administrator accounts "Account is sensitive and cannot be delegated".') }
            ) }

        'CES_CEP_SIGNIN_EXPECTED' = @{
            Title = 'An enrollment web service asks for sign-in, as it should'
            What = 'The address is published for Kerberos (or client certificate) authentication and answered an anonymous request with HTTP 401 and a Windows sign-in challenge (or HTTP 403: no client certificate was offered). That is the answer of a working service. The tool never signs in to an enrollment service, so it cannot see whether an enrolment itself succeeds; what can be checked without signing in (TLS, the service account, its SPN and its delegation to the CA) is reported in the other findings of this host.'
            Sources = @('S11', 'S12', 'S30')
            Causes = @(
                @{ Id = 'working'; Cause = 'The service works: this is its normal answer to a request without sign-in.'
                   Confirm = @('From a domain computer, enrol a test certificate through the policy service of this host (Get-Certificate -Template <a template you may use> -Url <the CEP address> -CertStoreLocation Cert:\CurrentUser\My); the request then appears on the CA with you as the requester.', 'On the server (owner, view only): Event Viewer > Applications and Services Logs > Microsoft > Windows > EnrollmentWebService > Admin shows the service starting and no errors.')
                   Fix = @('Nothing to fix.') }
                @{ Id = 'delegation-or-spn'; Cause = 'If clients still cannot enrol (access denied, or the CA never sees their request): the account that runs the service has no SPN for this host name, the SPN is registered twice, or the account may not act for clients at the CA (constrained delegation to HOST and rpcss of the CA host).'
                   Confirm = @('setspn -Q HTTP/<this host> (read only): exactly one account must own it.', 'Active Directory Users and Computers > that account > Delegation tab (view): "Trust this user for delegation to specified services only" with HOST and rpcss of the CA host.')
                   Fix = @('Register the SPN on the one account that runs the application pools and configure the constrained delegation as the Microsoft CES guide describes (an action for the PKI owner).') }
                @{ Id = 'site-wide-rule'; Cause = 'A rule for the whole web site (or a firewall, WAF or IP restriction) gives this answer for every path, so it does not prove that the service is behind it.'
                   Confirm = @('Compare with the other addresses on the same host in this run: the user-name address of a working CES answers HTTP 400, not 401.')
                   Fix = @('Nothing to fix for the PKI; if the service is really gone, remove its address from the CA''s Enrollment Services object.') }
            ) }

        'CES_REFUSES_SIGN_IN' = @{
            Title = 'An enrollment address refuses clients before they can sign in'
            What = 'Active Directory publishes this address for Windows sign-in. Such an address asks an anonymous visitor to sign in (HTTP 401). This one says no at once (HTTP 403), so a computer or user that wants to sign in with Windows gets no chance to.'
            Sources = @('S11', 'S12', 'S06')
            Causes = @(
                @{ Id = 'client-certificate-demanded'; Cause = 'The folder of the service demands a client certificate (IIS: SSL Settings, Client certificates, Require). A client that signs in with Windows has none to show, so IIS refuses it.'
                   Confirm = @('IIS Manager on the web server (view): SSL Settings of the application of this address.', 'The newest IIS log: the request with status 403 and substatus 7.')
                   Fix = @('Set Client certificates to Ignore for the application with Windows sign-in, and keep Require only for the application that is published for client certificates.') }
                @{ Id = 'address-rule'; Cause = 'A rule refuses this computer: an address rule in IIS, or a firewall or proxy in front of the server.'
                   Confirm = @('The newest IIS log: status 403 with substatus 6 is an address rule; no line for the request means that another device answered.', 'Open the address from a computer of another network.')
                   Fix = @('Allow the networks of the clients that enroll here in that rule.') }
                @{ Id = 'service-gone'; Cause = 'The service was removed from the server, and a general rule of the web site answers for every address.'
                   Confirm = @('IIS Manager on the web server (view): is there an application at this address?')
                   Fix = @('Install the web service again, or take the address out of Active Directory if the service is retired.') }
            ) }

        'CES_CEP_ENDPOINT_FAIL' = @{
            Title = 'An enrollment web service address does not work'
            What = 'A CES or CEP address referenced in AD or Group Policy did not answer correctly. Clients that use it cannot enroll.'
            Sources = @('S11', 'S12', 'S06')
            Causes = @(
                @{ Id = 'kerberos-delegation'; Cause = 'For CES (HTTP 401 on the service while the policy service answers): the CES service account is not trusted for constrained delegation to the CA host, or its SPN is missing or duplicated, so the service cannot pass the user''s identity to the CA.'
                   Confirm = @('setspn -L <CesServiceAccount> (read only) and check for duplicates: setspn -Q HTTP/<Host>', 'Active Directory Users and Computers > the account > Delegation tab (view).')
                   Fix = @('Register the SPN once, and set constrained delegation to the CA host''s services (the Microsoft CES guide lists the exact steps), or use renewal-only mode when only renewals are needed.')
                   Signals = @(@{ When = 'StatusCode=HTTP_401_403|HTTP 401'; Weight = 20; Because = 'the enrollment service answered 401 or 403, which is the typical sign of a delegation or SPN problem' }) }
                @{ Id = 'tls-binding'; Cause = 'The TLS certificate of the site is untrusted, expired or does not cover the name.'
                   Confirm = @('Open the URL in a browser from a domain computer.')
                   Fix = @('Bind a certificate from the enterprise CA that names the host.')
                   Signals = @(@{ When = 'TlsStatus=Fail|StatusCode=TLS_|TLS to .* failed'; Weight = 25; Because = 'the TLS step failed' }) }
                @{ Id = 'service-down'; ConfirmedBy = @('web-site-stopped'); Cause = 'The web server is not there to answer: its web service is stopped, or the server is off or was retired. When nothing answers at all, a firewall that blocks the port looks the same from outside.'
                   Confirm = @('Test-NetConnection <Host> -Port 443', 'On the server (view only): Get-Service W3SVC. If it runs, look at the firewall instead.')
                   Fix = @('Start the web service or the server, and find out why it stopped. If the server was retired, remove the address from the CA.')
                   Signals = @(@{ When = 'TcpStatus=Fail|DnsStatus=Fail|TIMEOUT'; Weight = 30; Because = 'the host does not answer at the network level' }
                               @{ When = 'the web service \(W3SVC\) is |the web site that binds [^\n]*'' is Stopped'; Weight = 90; Because = 'the web service or the web site was read as stopped on the server in this run' }) }
                @{ Id = 'app-pool-stopped'; ConfirmedBy = @('ces-pool-stopped'); Cause = 'The application pool behind the address is stopped (WSEnrollmentServer for CES, WSEnrollmentPolicyServer for CEP), or it stops at once because its identity cannot sign in (password out of step, account disabled or locked): IIS answers 503.'
                   Confirm = @('On the server (owner, view only): Get-WebAppPoolState WSEnrollmentServer, WSEnrollmentPolicyServer; the System log shows WAS events 5021 or 5057/5059 when the identity is invalid and the pool was disabled.')
                   Fix = @('Start the application pool. If it stops again, correct the identity''s password in IIS (Application Pools > Advanced Settings > Identity) or enable the account, then start it.')
                   Signals = @(@{ When = 'StatusCode=HTTP_500|HTTP 50[0-9]'; Weight = 35; Because = 'the address answered 5xx: a web server is there and the application behind it fails' }) }
                @{ Id = 'no-certificate'; Cause = 'The HTTPS port of the server has no usable certificate: the binding has none selected, or the selected one was deleted or lost its private key. The server then ends every connection before it shows a certificate.'
                   Confirm = @('On the server (view only): netsh http show sslcert, and compare the certificate hash with the certificates in Cert:\LocalMachine\My.', 'IIS Manager > the site > Bindings > https (view): is a certificate selected?')
                   Fix = @('Select a valid certificate that names the host in the https binding of the site.')
                   Signals = @(@{ When = 'before it presents a certificate'; Weight = 60; Because = 'the server ended the connection without showing any certificate' }) }
                @{ Id = 'tls-versions'; Cause = 'The server and this computer have no TLS version in common: the server offers only old versions (TLS 1.0, 1.1) that this computer has switched off, or only new ones that it does not know.'
                   Confirm = @('On the server (view only): netsh http show sslcert shows for the binding whether TLS 1.2 or 1.3 is switched off there.', 'On the server (view only): the keys under HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols, and the Schannel events in the System log.')
                   Fix = @('Allow TLS 1.2 (and 1.3 where the server has it) on the binding and in Windows on the server.')
                   Signals = @(@{ When = 'before it presents a certificate'; Weight = 45; Because = 'the server ended the connection before it showed a certificate, which it also does when no TLS version fits' }) }
                @{ Id = 'port-closed'; Cause = 'The server is on, but this one port does not answer: a firewall, on the server or on the way to it, blocks the port, or the web site behind it is stopped.'
                   Confirm = @('Test-NetConnection <Host> -Port 443, from here and from a computer in the server network.', 'On the server (view only): Get-Website shows the state of the sites; Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True shows rules that block.')
                   Fix = @('Remove the rule that blocks the port (or have the network team open it), or start the web site.')
                   Signals = @(@{ When = 'TCP: Timeout'; Weight = 55; Because = 'the port did not answer at all, which is also what a firewall that blocks it looks like' }
                               @{ When = 'accepted a connection in this run, port \d+ did not answer'; Weight = 75; Because = 'another web port of the same server answered in this run' }
                               @{ When = 'TIMEOUT[\s\S]*the web site that binds [^\n]*'' is Started'; Weight = 75; Because = 'the web site behind the address was read as started on the server in this run' }) }
            ) }

        'WEB_ENROLLMENT_UNUSABLE' = @{
            Title = 'Web Enrollment is installed on a CA host but nobody can use it'
            Verdict = 'Plan a fix'
            VerdictWhy = 'Nobody can use it as it is: remove the role if nobody needs it, or repair HTTPS in a planned change.'
            What = 'Something answers at the standard Web Enrollment path (/certsrv/), but over HTTP it refuses every request (403) or fails (500), and over HTTPS it does not work either (the TLS handshake fails, or it refuses too). Users cannot enroll with these pages. It is not an NTLM relay target in this state, but it is a half-configured role that tends to be "fixed" in a hurry later, often by allowing plain HTTP with Windows sign-in (ESC8).'
            Sources = @('S30', 'S34', 'S18')
            Causes = @(
                @{ Id = 'ssl-required-no-https'; Cause = 'The /certsrv application requires SSL (so HTTP answers 403), but the HTTPS binding of the site has no usable certificate, so every TLS handshake is closed.'
                   Confirm = @('On the CA host (owner): IIS Manager > Default Web Site > Bindings: is there an https binding, and which certificate does it use (valid, not expired, private key present)?', 'Look for a TLS finding on the same host in this run (for example "closes every TLS handshake").')
                   Fix = @('If the pages are needed: bind a valid server certificate to HTTPS and turn on Extended Protection for Authentication (KB5005413). If not: remove the Web Enrollment role service.')
                   Signals = @(@{ When = 'TLS handshake|TLS_'; Weight = 20; Because = 'HTTP refuses and the HTTPS handshake fails on the same host, which is what "SSL required" without a working HTTPS binding looks like' }) }
                @{ Id = 'left-over-role'; Cause = 'The role was meant to be removed (or was never finished) and what is left of the application only refuses or fails.'
                   Confirm = @('On the CA host (owner): Get-WindowsFeature ADCS-Web-Enrollment (read only).')
                   Fix = @('Remove the Web Enrollment role service, or finish its configuration if someone still needs it.') }
                @{ Id = 'ip-restriction'; Cause = 'An IP address restriction or a request filtering rule refuses this computer only; other networks may be able to use the pages.'
                   Confirm = @('On the CA host (owner): IIS Manager > the certsrv application > IP Address and Domain Restrictions.')
                   Fix = @('Nothing to do if the restriction is deliberate.') }
            ) }

        'WEB_ENROLLMENT_NOT_FOUND' = @{
            Title = 'No Web Enrollment (certsrv pages) was found on a CA host'
            What = 'The standard Certification Authority Web Enrollment pages were not found on this CA host. Most PKIs do not install them, and their absence removes an NTLM relay target (see ESC8).'
            Sources = @('S18', 'S30')
            Causes = @(
                @{ Id = 'role-not-installed'; Cause = 'The Web Enrollment role is not installed, or the host has no web server at all. This is the preferred state.'
                   Confirm = @('The finding says whether any web server answered on the host.')
                   Fix = @('Nothing to do unless you need the web pages; if so, protect them (HTTPS plus Extended Protection).')
                   Signals = @(@{ When = 'no web server answered at all'; Weight = 5; Because = 'no web server answered on this host at all (a missing role and a filtering firewall look the same from here; a refusal would point to a missing role)' }
                               @{ When = 'actively refused|refused'; Weight = 30; Because = 'the host refused the connection, which fits a missing web server role' }) }
                @{ Id = 'firewall'; Cause = 'The ports are filtered from this computer, so a web server may exist but cannot be seen.'
                   Confirm = @('Test-NetConnection <CAHost> -Port 443 from a computer in the CA network.')
                   Fix = @('Nothing is needed; the finding is only informational.')
                   Signals = @(@{ When = 'TIMEOUT'; Weight = 10; Because = 'both addresses timed out instead of refusing, which a filtering firewall also produces' }) }
            ) }

        'REVERSE_ZONE_MISSING' = @{
            Title = 'The DNS server has no reverse lookup zone for a subnet with PKI hosts'
            Verdict = 'Accept and document'
            VerdictWhy = 'Windows PKI does not need reverse DNS; create the zone when logs, audits or other systems need the names.'
            What = 'The tool asked the DNS server for the reverse lookup zone of the subnet (its SOA record, at the /24, /16 and /8 boundary) and the server answered that none of those names exists. With no zone there can be no PTR record, so every PKI host in that subnet lacks one. This is one cause for all of them, not one problem per host.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'zone-never-created'; Cause = 'The reverse lookup zone for this subnet was never created on the DNS server (forward zones are created with the domain, reverse zones are not), or it was removed.'
                   Confirm = @('On the DNS server (owner): Get-DnsServerZone  (read only) lists no reverse zone for the subnet.', 'Resolve-DnsName <IpAddress> -Type PTR -DnsOnly  fails for every host of the subnet.')
                   Fix = @('Create the reverse lookup zone for the subnet (directory-integrated, secure dynamic updates) and add the PTR records of the PKI hosts, or let the hosts register them. It is additive: nothing is restarted. One zone can clear a finding for every PKI host at once.')
                   FixOwner = 'DNS owner' }
                @{ Id = 'zone-elsewhere'; Cause = 'The reverse zone exists, but on DNS servers this computer does not use, or it is delegated on a boundary that is not a whole octet.'
                   Confirm = @('Ask the DNS owner where reverse lookups for this subnet are answered, and query that server: Resolve-DnsName <IpAddress> -Type PTR -Server <DnsServer>.')
                   Fix = @('Add a delegation, a stub zone or a conditional forwarder so that the DNS servers of this network can answer reverse lookups for the subnet.')
                   FixOwner = 'DNS owner' }
            ) }

        'PTR_MISSING' = @{
            Title = 'A host has no reverse DNS (PTR) record'
            What = 'DNS has no name for the host''s IP address. Many PKI functions do not need it, but some tools and Kerberos-related lookups do, and it makes servers harder to identify in logs. When the tool could show that the whole reverse zone is missing, it says so in one finding for the subnet; this finding means that was not shown (the zone exists, or the question got no answer).'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'record-missing'; Cause = 'The reverse lookup zone exists but holds no PTR record for this address: the host does not register it (dynamic registration of PTR records is off) and nobody added it by hand.'
                   Confirm = @('Resolve-DnsName <IpAddress> -Type PTR -DnsOnly', 'In this finding''s evidence: does it say that the reverse lookup zone exists?')
                   Fix = @('Let the host register its PTR record, or add the record by hand.')
                   Signals = @(@{ When = '(?m)^Evidence: The reverse lookup zone [^\n]* exists'; Weight = 30; Because = 'the DNS server answered for the reverse lookup zone of this address, so only the record is missing' }) }
                @{ Id = 'no-reverse-zone'; Cause = 'No reverse lookup zone exists for the subnet on the DNS servers this computer uses. The tool could not show this here (the question got no answer, or the lookup was not DNS-only).'
                   Confirm = @('Check the reverse zones of the DNS server (owner).')
                   Fix = @('Create the reverse zone and let the host register, or add the PTR record by hand.') }
            ) }

        'PTR_SHORT_NAME' = @{
            Title = 'Reverse DNS gives only the short name'
            What = 'The PTR record names the host without its DNS suffix, so a reverse lookup does not give the name that certificates and URLs use.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'registered-short'; Cause = 'The PTR was registered with the short name (a manual entry or an old client).'
                   Confirm = @('Resolve-DnsName <IpAddress> -Type PTR -DnsOnly')
                   Fix = @('Replace the record with the fully qualified name.') }
            ) }

        'PTR_OTHER_HOST' = @{
            Title = 'Reverse DNS names another host'
            What = 'The IP address of a PKI host has a PTR record for a different name. The address was reused or the record is stale.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'stale-ptr'; Cause = 'The address belonged to another server earlier and its PTR was never removed.'
                   Confirm = @('Resolve-DnsName <IpAddress> -Type PTR -DnsOnly and compare with the forward lookup.')
                   Fix = @('Delete the stale PTR and register the right one.') }
            ) }

        'CNAME_DANGLING' = @{
            Title = 'A DNS alias leads to a name with no address'
            What = 'A CNAME points to a name that has no A or AAAA record, so the alias resolves to nothing. Anything that uses the alias fails.'
            Sources = @('S14', 'S42')
            Causes = @(
                @{ Id = 'target-removed'; Cause = 'The server the alias pointed to was removed or renamed.'
                   Confirm = @('Resolve-DnsName <Alias> -DnsOnly (shows the chain) and Resolve-DnsName <Target> -DnsOnly.')
                   Fix = @('Point the alias at the current server, or delete the alias.') }
            ) }

        'SAN_NAME_OUTSIDE_FOREST' = @{
            Title = 'A certificate names a host outside this forest that this computer cannot resolve'
            What = 'A certificate on this computer or served to it lists a DNS name that lies outside the DNS domains of this forest, and the name does not resolve from here. That is normal for a name of a partner or of the other forest of a trust: it resolves only in its own DNS. Nothing is judged; it is listed so the name is known.'
            Sources = @('S14', 'S42')
            Causes = @(
                @{ Id = 'other-forest-name'; Cause = 'The name belongs to another forest or a partner and resolves only in its own DNS (normal; not a fault).'
                   Confirm = @('Resolve-DnsName <Name> -DnsOnly on a computer of that forest or partner.')
                   Fix = @('Nothing, while the certificate is used there.') }
                @{ Id = 'leftover-certificate'; Cause = 'A test or leftover certificate that names a computer of another domain.'
                   Confirm = @('Check who requested the certificate and whether anything on this computer uses it (its template and its issue date).')
                   Fix = @('Remove the certificate from this computer if nothing uses it, or reissue it without the name.') }
            ) }
        'SAN_NO_DNS' = @{
            Title = 'A certificate names a host that has no DNS record'
            What = 'A certificate lists a DNS name in its Subject Alternative Name that does not resolve. The name is an alias or a retired host. Clients that use the name fail before they ever see the certificate.'
            Sources = @('S14', 'S42')
            Causes = @(
                @{ Id = 'alias-never-created'; Cause = 'The certificate was requested with a name that was never added to DNS (a planned alias).'
                   Confirm = @('Resolve-DnsName <Name> -DnsOnly')
                   Fix = @('Create the DNS record, or reissue the certificate without the name.') }
                @{ Id = 'retired-name'; Cause = 'The name belonged to a retired host or service.'
                   Confirm = @('Check whether anything still uses the name.')
                   Fix = @('Leave it until the certificate expires, or reissue it.') }
            ) }

        'LOCAL_STORE_MISSING' = @{
            Title = 'Certificates that AD publishes have not reached this computer'
            What = 'AD publishes CA certificates, and Group Policy normally copies them into the Root, Intermediate and NTAuth stores of every domain computer. Some are missing here, so chains that depend on them may not build on this computer.'
            Sources = @('S41', 'S24')
            Causes = @(
                @{ Id = 'gpo-not-applied'; Cause = 'Group Policy has not applied (a recent join, no connection to the domain, a policy filter).'
                   Confirm = @('gpresult /r  (are the computer policies applied?)', 'Get-ChildItem Cert:\LocalMachine\Root | Select Subject, Thumbprint')
                   Fix = @('Fix policy application on this computer (gpupdate /force, then run the check again).') }
                @{ Id = 'recent-publication'; Cause = 'The certificate was published recently and has not arrived yet (it can take hours).'
                   Confirm = @('Look at the certificate''s publication time in AD and wait one refresh cycle.')
                   Fix = @('Nothing to fix: wait for the next refresh (about 8 hours), or run certutil -pulse (or gpupdate /force) on this computer to copy it now; then check again.')
                   Signals = @(@{ When = 'changed in AD \d+ (minutes|hours) ago'; Weight = 25; Because = 'the AD object changed less than one policy refresh cycle ago, so the copy may simply not have arrived yet' }) }
            ) }
}
