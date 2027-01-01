# MSPKI Health Check diagnosis knowledge base, topics: Network. DATA ONLY. Format and rules: see Diagnosis.psd1.
@{
        # ===== Network and web protocol =====
        'DNS_NO_ANSWER' = @{
            Title = 'A host name does not resolve'
            What = 'This computer asked DNS for the address of a name that came from AD, a certificate or a CA setting, and got no usable answer. Everything that needs that name (a CRL, a CA certificate, an enrollment service) cannot be reached by clients that use the same DNS.'
            Sources = @('S14', 'S42')
            Causes = @(
                @{ Id = 'no-record'; ConfirmedBy = @('dns-alias-missing'); Cause = 'The DNS record was never created, or was removed (a decommissioned server, a renamed host or a CNAME that was not added).'
                   Confirm = @('Resolve-DnsName <Host> -DnsOnly -Type A', 'nslookup <Host>  (try a second DNS server of the domain to rule out one stale server)')
                   Fix = @('Create or restore the A/AAAA (or CNAME) record in the DNS zone that serves this name, or change the PKI setting (CDP/AIA/OCSP URL, CA setting) that still points at the old name.')
                   Signals = @(@{ When = 'No addresses returned'; Weight = 10; Because = 'DNS answered, but with no address for the name' }
                               @{ When = 'say that the name \S+ does not exist'; Weight = 40; Because = 'the DNS servers of this forest, asked directly, answered that the name does not exist' }
                               @{ When = 'asked directly, resolve the name'; Weight = -30; Because = 'the DNS servers of this forest, asked directly, resolve the name, so the record exists' }) }
                @{ Id = 'wrong-dns-server'; Cause = 'This computer cannot reach DNS for the name: it uses a DNS server, search suffix or local name rule that does not know the zone (split-brain DNS, a VPN, a workgroup, a different network or a name-resolution policy entry).'
                   Confirm = @('Get-DnsClientServerAddress', 'Get-DnsClientNrptPolicy', 'Resolve-DnsName <Host> -DnsOnly -Server <DnsServerOfTheDomain>')
                   Fix = @('Point the computer at the domain DNS servers, or add a conditional forwarder for the zone on the DNS server it uses, or remove the local name rule that sends the name elsewhere.')
                   Signals = @(@{ When = 'No DNS answer within|Timeout'; Weight = 25; Because = 'DNS did not answer in time, so the DNS server itself may be wrong or unreachable' }
                               @{ When = 'no DNS server of this forest answered a direct question'; Weight = 30; Because = 'no DNS server of this forest answered a direct question about the name, so this computer could not reach DNS for it' }
                               @{ When = 'asked directly, resolve the name'; Weight = 40; Because = 'the DNS servers of this forest, asked directly, resolve the name: only this computer cannot' }) }
                @{ Id = 'typo-or-stale-url'; Cause = 'The name is wrong in the certificate extension or CA setting (a typo, or a host that was replaced years ago). Certificates already issued keep the old URL.'
                   Confirm = @('Look at the URL in the finding evidence and compare it with the real PKI web server name.')
                   Fix = @('Fix the CDP/AIA/OCSP setting for new certificates and publish a DNS alias for the old name until the certificates that carry it have expired.')
                   Signals = @(@{ When = 'Category=(AIA|CDP|OCSP)'; Weight = 10; Because = 'the name comes from a certificate or CA URL setting' }) }
            ) }

        'NAME_DEAD_ADDRESS' = @{
            Title = 'One of the addresses behind a name does not answer'
            What = 'DNS gives several addresses for this name, and at least one of them has nothing behind it. Which one a computer takes is chance, so downloads are slow or fail now and then, and nobody can repeat the problem.'
            Sources = @('S42', 'S14')
            Causes = @(
                @{ Id = 'old-record'; Cause = 'The address belongs to a server that is gone or got another address, and its DNS record was left behind.'
                   Confirm = @('DNS console (view only): the A records of the name: which server does each address belong to?')
                   Fix = @('Delete the record of the address that is no longer in use.') }
                @{ Id = 'server-off'; Cause = 'The address belongs to one of several servers that share the work, and that server is switched off or cut off.'
                   Confirm = @('Test-Connection <Address>, and Test-NetConnection <Address> -Port 445: does the server answer on anything?')
                   Fix = @('Start the server, or take its address out of DNS until it is back.') }
                @{ Id = 'web-service-off'; Cause = 'The server of that address runs, and its web site is stopped or does not listen on this address.'
                   Confirm = @('On that server (view only): IIS Manager > Sites: is the site started, and does its binding cover this address?')
                   Fix = @('Start the site, or correct its binding.') }
                @{ Id = 'firewall-one'; Cause = 'A firewall blocks the port on that one server.'
                   Confirm = @('On that server (view only): Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True.')
                   Fix = @('Open the port as on the other servers.') }
            ) }

        'TCP_UNREACHABLE' = @{
            Title = 'A host does not accept connections on a port'
            What = 'The name resolved, but opening a TCP connection to the port failed. Either nothing listens there, or something on the path refuses it.'
            Sources = @('S42', 'S14')
            Causes = @(
                @{ Id = 'service-stopped'; Cause = 'The service that should listen (web server, Online Responder, Certificate Services endpoint mapper) is stopped or not installed on that host. The host answers, so it actively refuses the connection.'
                   Confirm = @('Test-NetConnection <Host> -Port <Port>', 'On the host (owner): Get-Service W3SVC, CertSvc')
                   Fix = @('Start the service or remove the stale URL/role reference; if the role was never meant to be there, remove it from the CA extension or AD object that names it.')
                   Signals = @(@{ When = 'actively refused'; Weight = 40; Because = 'the host answered with a refusal, so it is up and nothing listens on the port' }
                               @{ When = 'No TCP connection within|Timeout'; Weight = -25; Because = 'there was no answer at all, which fits a firewall better than a stopped service' }
                               @{ When = 'Certificate Services runs on the CA host'; Weight = -60; Because = 'the state of Certificate Services was read on the CA host in this run: it is running' }) }
                @{ Id = 'firewall'; Cause = 'A host or network firewall drops the traffic, so the connection attempt gets no answer.'
                   Confirm = @('Test-NetConnection <Host> -Port <Port> -InformationLevel Detailed  (a silent timeout points to a drop rule)', 'Compare with a computer on the same network as the server.')
                   Fix = @('Allow the port from client networks (80 for CRL/AIA over HTTP, 443 for HTTPS services, 135 plus the dynamic RPC range for CA management).')
                   Signals = @(@{ When = 'No TCP connection within|Timeout'; Weight = 30; Because = 'the connection attempt timed out without any answer' }
                               @{ When = 'Certificate Services runs on the CA host'; Weight = 40; Because = 'the CA host''s service manager answered over TCP 445 and Certificate Services runs, so only the RPC path from this computer is refused or filtered' }) }
                @{ Id = 'host-down'; Cause = 'The host is switched off, was retired, or the address in DNS is stale.'
                   Confirm = @('Test-Connection <Host> -Count 2', 'Check the address in DNS against the real server address.')
                   Fix = @('Restore or replace the host, or remove the references to it.')
                   Signals = @(@{ When = 'unreachable (host|network)|No route'; Weight = 35; Because = 'the network reported the host or network as unreachable' }) }
            ) }

        'NETWORK_TIMEOUT' = @{
            Title = 'A network request timed out'
            What = 'The tool waited its time limit for an answer and got none. A timeout is different from a refusal: nobody said no, nobody answered.'
            Sources = @('S42', 'S06')
            Causes = @(
                @{ Id = 'firewall-drop'; Cause = 'A firewall silently drops the traffic between this computer and the target.'
                   Confirm = @('Test-NetConnection <Host> -Port <Port>', 'Repeat from a computer in the server network: if it works there, the path is filtered.')
                   Fix = @('Open the needed port from the client network, or move the check to a network that is allowed.')
                   Signals = @(@{ When = 'TcpStatus=Timeout|No TCP connection within'; Weight = 20; Because = 'the TCP connection itself timed out' }
                               @{ When = 'Certificate Services runs on the CA host'; Weight = 30; Because = 'the CA host''s service manager answered over TCP 445 and Certificate Services runs, so only the RPC path from this computer is filtered' }) }
                @{ Id = 'slow-server'; Cause = 'The server is overloaded or slow to answer (an application pool that is recycling, a CA under load, a slow DC).'
                   Confirm = @('Run the tool again; compare the time with another request to the same host.', 'On the server (owner): check CPU, memory and the web server application pool.')
                   Fix = @('Reduce the load or fix the slow component; raise -TimeoutSeconds only to learn whether the server answers eventually.')
                   Signals = @(@{ When = 'TcpStatus=Pass'; Weight = 25; Because = 'the TCP connection worked, so the server is up but slow to answer' }) }
                @{ Id = 'host-off'; Cause = 'No computer answers at this address: the server is switched off, or its name leads to an address that it no longer has (an old DNS record).'
                   Confirm = @('Is the server on? Sign in to it, or look at it in the virtual machine console.', 'Resolve-DnsName <Host>: is this still the address of that server?', 'If it is on and the address is right, test from a computer in its own network: if it answers there, a firewall is in between.')
                   Fix = @('Start the server, or correct its DNS record. Then run the check again.')
                   Signals = @(@{ When = 'nothing answered at '; Weight = 60; Because = 'nothing in this run got an answer from this host, on any port that was tried' }) }
                @{ Id = 'dns-slow'; Cause = 'DNS did not answer in time (an unreachable DNS server in the list).'
                   Confirm = @('Resolve-DnsName <Host> -DnsOnly', 'Get-DnsClientServerAddress')
                   Fix = @('Remove or repair the dead DNS server entry.')
                   Signals = @(@{ When = 'No DNS answer within|DnsStatus=Timeout'; Weight = 40; Because = 'the DNS step is the one that timed out' }) }
                @{ Id = 'web-stopped'; ConfirmedBy = @('web-site-stopped'); Cause = 'The web service or the web site on the server is stopped. With the Windows firewall on, that looks from outside exactly like a blocked port: no refusal, no answer.'
                   Confirm = @('On the web server (view only): Get-Service W3SVC, and Get-Website for the state of the sites.')
                   Fix = @('Start the web service or the web site, and find out who or what stopped it.')
                   Signals = @(@{ When = 'the web service \(W3SVC\) is |the web site that binds [^\n]*'' is Stopped'; Weight = 90; Because = 'the web service or the web site was read as stopped on the server in this run' }) }
            ) }

        # LAB-7: a CA host that answers on none of the ports the run tried (src/Analyzers/Correlation.ps1 gives the finding this rule name).
        'PKI_HOST_SILENT' = @{
            Title = 'A server of the PKI does not answer at all'
            Verdict = 'Act now'
            VerdictWhy = 'Everything on this server is out of reach at once, and what depends on it fails or soon will: start here.'
            What = 'This computer found the address of a CA server in DNS and got no answer from it on any port it tried. When a CA is down, other faults follow within days: its CRLs run out, then CAs below it refuse to start and clients reject certificates. Repair the server first; the findings that name this one usually go away with it.'
            Sources = @('S42', 'S06', 'S16', 'S55')
            Causes = @(
                @{ Id = 'host-off'; Cause = 'The server is switched off, has crashed or hangs, or has lost its network connection.'
                   FixOwner = 'Server owner'
                   Confirm = @('Look in the virtualization console or at the server itself: is <Host> on, and can somebody sign in there?', 'From another computer in the same network as the server: Test-NetConnection <Host> -Port 135')
                   Fix = @('Start the server or restore its network connection. When Certificate Services starts there it publishes a CRL that is overdue by itself; check the CRL dates with the next run.', 'Then look at the CAs below this one: Certificate Services that stopped because this CA''s CRL had run out does not start again by itself. Start it on each of those CA hosts.')
                   Signals = @(@{ When = 'Linked: a CRL of this CA (has expired|is past its next-publish time)'; Weight = 40; Because = 'a CRL of this CA was not renewed on time: a firewall in front of this computer does not stop a CA from publishing, a server that is off does' }) }
                @{ Id = 'path-filtered'; Cause = 'The server works, but a firewall or a network fault blocks every path from this computer to it.'
                   FixOwner = 'Network owner'
                   Confirm = @('Run the health check from a computer in the server''s own network: if the CA answers there, the path is blocked.', 'Test-NetConnection <Host> -Port 135')
                   Fix = @('Open the ports the CA needs (TCP 135 and the dynamic RPC ports, and TCP 80 or 443 when it also serves web addresses) from the networks that use it, or run the health check from a network that is allowed.')
                   Signals = @(@{ When = 'Linked: the CRLs of this CA are current'; Weight = 40; Because = 'this CA has published its CRLs on time, so it was working although this computer cannot reach it' }) }
                @{ Id = 'host-gone'; Cause = 'The server was retired, renamed or given another address, and its old DNS record was left behind.'
                   Confirm = @('Resolve-DnsName <Host>  (is this still the address of the CA server?)', 'Ask the PKI owner whether this CA is still in use.')
                   Fix = @('Correct the DNS record. If the CA really was retired, follow Microsoft''s guide for decommissioning an enterprise CA; never remove its entries only because it did not answer.') }
            ) }

        'HTTP_REDIRECT' = @{
            Title = 'A URL answers with a redirect'
            What = 'A CRL, CA certificate or service URL redirects to another address. Windows revocation checking does not follow redirects to another host in every case, and a redirect to a login page never returns a CRL.'
            Sources = @('S14', 'S15')
            Causes = @(
                @{ Id = 'http-to-https'; Cause = 'The web server redirects HTTP to HTTPS. CRL and AIA must be reachable over plain HTTP: a client cannot check the revocation of the web server certificate that protects its own CRL.'
                   Confirm = @('Invoke the URL in a browser with developer tools or run certutil -URL <Url> and look at the first response.')
                   Fix = @('Exclude the CRL/AIA virtual directory from the HTTPS redirect (keep it on port 80).')
                   Signals = @(@{ When = 'https://'; Weight = 15; Because = 'the redirect target is an HTTPS address' }) }
                @{ Id = 'redirect-loop'; Cause = 'The redirect leads back to an address that redirects again, so no client ever reaches the file: a redirect rule on the site also catches its own target.'
                   Confirm = @('On the web server (owner): read the HTTP Redirect setting and the URL rewrite rules of the site and of the CRL folder.')
                   Fix = @('Remove the redirect from the CRL/AIA virtual directory, or exclude the target address from the rule.')
                   Signals = @(@{ When = 'More than \d+ redirect'; Weight = 60; Because = 'the web server sent one redirect after another and never the file' }) }
                @{ Id = 'moved-content'; Cause = 'The web server sends the request on to another server or path: the files were moved there, or the redirect was left behind and that server is gone.'
                   Confirm = @('Resolve-DnsName <host of the target address>  (no answer: that server is gone).', 'Open the target address: it must return the CRL or the certificate.')
                   Fix = @('The target is gone: remove the redirect from the publication folder and put the files at the address itself.', 'The files were moved on purpose: write the final address into the CDP/AIA extension for new certificates, and keep the redirect only while old certificates exist.') }
                @{ Id = 'sign-in-page'; Cause = 'A proxy, captive portal or web application firewall redirects anonymous requests to a sign-in page.'
                   Confirm = @('Request the URL from the client network without credentials and look at the page returned.')
                   Fix = @('Exempt the CRL/AIA URLs from authentication and inspection.') }
            ) }

        'HTTP_BAD_REQUEST' = @{
            Title = 'A URL answers HTTP 400 (bad request)'
            What = 'The web server refused the request as malformed. For CRL URLs the usual reason is a character the server will not accept in the file name.'
            Sources = @('S03', 'S14')
            Causes = @(
                @{ Id = 'double-escaping'; Cause = 'A delta CRL file name contains a plus sign (CRL names such as Name+.crl) and IIS request filtering rejects it because double escaping is not allowed.'
                   Confirm = @('Request the delta CRL URL (the one ending in +.crl) and compare it with the base CRL URL.')
                   Fix = @('On the CDP web site allow double escaping in request filtering, or stop publishing delta CRLs if clients do not need them.')
                   Signals = @(@{ When = '\+\.crl|\+%'; Weight = 40; Because = 'the URL ends in a delta CRL name with a plus sign' }) }
                @{ Id = 'bad-url'; Cause = 'The URL in the certificate has a typo, a space or an unfilled placeholder.'
                   Confirm = @('Read the URL character by character in the finding evidence.')
                   Fix = @('Correct the URL in the CA extension for new certificates.') }
            ) }

        'HTTP_AUTH_REFUSED' = @{
            Title = 'A URL answers HTTP 401 or 403 (sign-in required or forbidden)'
            What = 'The server understood the request and refused it. CRL, CA certificate and SCEP URLs must answer anonymously. For some paths a 403 is the normal answer to an anonymous request (the page exists but the site requires TLS or a client certificate).'
            Sources = @('S14', 'S06', 'S15')
            Causes = @(
                @{ Id = 'anonymous-blocked'; Cause = 'Anonymous access is disabled for the CRL/AIA directory, or the file permissions do not allow the web server to read the files (IIS_IUSRS or the anonymous account).'
                   Confirm = @('Request the URL from a computer that is not signed in, or run certutil -URL <Url>.', 'On the web server (owner): check the NTFS permissions of the CRL folder and the authentication settings of the virtual directory.')
                   Fix = @('Enable anonymous authentication for the CRL/AIA virtual directory and grant read access on the folder.')
                   Signals = @(@{ When = 'Category=(CRL|AIA|CDP)'; Weight = 20; Because = 'a CRL or CA certificate must be served anonymously' }
                               @{ When = '(?s)Category=(CRL|AIA|CDP).*HTTP 401'; Weight = 25; Because = 'the web server answered 401: it asks for a sign-in' }) }
                @{ Id = 'ssl-required'; Cause = 'The path requires TLS (HTTP 403.4) or a client certificate, which is normal for Web Enrollment and enrollment services but wrong for CRL and AIA.'
                   Confirm = @('Request the same path over https:// and compare the answer.')
                   Fix = @('For CRL/AIA: serve the directory over plain HTTP without "Require SSL". For enrollment pages a 403 over HTTP is expected and not a fault.')
                   Signals = @(@{ When = '(?s)Category=(CRL|AIA|CDP).*HTTP 403'; Weight = 45; Because = 'the web server answered 403, not 401: it does not ask for a sign-in, it refuses the plain HTTP request' }
                               @{ When = 'Category=(WebEnrollment|CES|CEP|NDES)'; Weight = 25; Because = 'the failing address is an enrollment service, where a 401 or 403 to an anonymous request is the normal answer' }) }
                @{ Id = 'proxy-or-waf'; Cause = 'A reverse proxy or web application firewall in front of the server blocks the request or the tool user agent.'
                   Confirm = @('Compare the answer from a computer inside the server network with the answer from here.')
                   Fix = @('Add a rule that lets the PKI paths through without authentication.') }
            ) }

        'HTTP_NOT_FOUND' = @{
            Title = 'A URL answers HTTP 404 (not found)'
            What = 'The web server is up but has no file at that address. For a CRL or CA certificate that means clients cannot download it, so revocation checks or chain building fail for everyone who needs this URL.'
            Sources = @('S14', 'S15', 'S03')
            Causes = @(
                @{ Id = 'not-published'; ConfirmedBy = @('crl-file-missing-on-web'); Cause = 'The CRL or CA certificate was never copied to the web server, or the CA writes to a different folder than the web server serves (an HTTP CDP needs a publish step or a manual copy).'
                   Confirm = @('Compare the file name in the URL with the files in the CRL folder on the web server (owner).', 'On a CA: look at the CDP extension "Publish CRLs to this location" setting.')
                   Fix = @('Publish a new CRL and make sure the CA writes into the folder the web site serves; copy offline root files by hand.')
                   Signals = @(@{ When = 'Category=(CRL|CDP)'; Weight = 15; Because = 'the missing file is a CRL' }) }
                @{ Id = 'double-escaping'; ConfirmedBy = @('web-double-escaping-off'); Cause = 'The file is a delta CRL whose name contains a plus sign (Name+.crl) and IIS request filtering refuses it because double escaping is not allowed for that folder. IIS answers 404 (substatus 404.11), not 400, so it looks like a missing file.'
                   Confirm = @('Request the base CRL in the same folder (the same name without the plus sign): if it downloads and the delta does not, the file name is the problem.', 'On the web server (owner): read the requestFiltering allowDoubleEscaping setting of the CRL folder, or look for substatus 11 next to the 404 in the IIS log.')
                   Fix = @('On the CDP web site allow double escaping in request filtering for the CRL folder only, or stop publishing delta CRLs if clients do not need them.')
                   Signals = @(@{ When = '(?m)^Endpoint: .*(\+|%2B)\.crl'; Weight = 45; Because = 'the URL ends in a delta CRL name with a plus sign' }) }
                @{ Id = 'name-mismatch'; Cause = 'The file name differs from the name in the extension (renewal suffix such as (1) in the CA certificate name, spaces or case). The name must match exactly.'
                   Confirm = @('List the web folder and compare each character of the file name with the URL in the certificate.')
                   Fix = @('Copy the file under the exact name the URL uses, or correct the extension for new certificates.')
                   Signals = @(@{ When = 'Category=AIA'; Weight = 15; Because = 'CA certificate file names change after a renewal with a new key' }) }
                @{ Id = 'type-not-known'; Cause = 'The file is there, but IIS does not send it, because the MIME list of the site or the folder has no entry for its file type (.crl or .crt). IIS names this 404.3.'
                   Confirm = @('On the web server (view only): the newest IIS log shows 404 3 for the request.', 'On the web server (view only): IIS Manager, MIME Types of the publication folder: is .crl (or .crt) in the list?')
                   Fix = @('Add the file type to the MIME list of the publication folder: .crl as application/pkix-crl, .crt and .cer as application/pkix-cert.') }
                @{ Id = 'wrong-virtual-dir'; Cause = 'The name leads to the wrong web server, or the virtual directory of the CRL folder is missing there, or the site does not serve that host name (a retired web server answers for the name).'
                   Confirm = @('Resolve-DnsName <Host>: is this the address of the web server that holds the CRL folder?', 'On that web server (owner): is there a virtual directory with the first part of the path, and does it point to the CRL folder?')
                   Fix = @('Correct the DNS record or the alias, or create the virtual directory again, so that the name and the path lead to the CRL folder.')
                   Signals = @(@{ When = 'not one PKI file came from this host'; Weight = 90; Because = 'every CRL and CA certificate address on this host answered 404, so it is not about one lost file' }) }
            ) }

        'HTTP_SERVER_ERROR' = @{
            Title = 'A URL answers HTTP 500 or another server error'
            What = 'The web server accepted the request but failed while handling it. The server is reachable; its software or configuration is broken.'
            Sources = @('S06', 'S39', 'S25', 'S40')
            Causes = @(
                @{ Id = 'app-pool-identity'; Cause = 'The application pool identity cannot read what it needs (the IIS_IUSRS group lacks rights, the account is locked, or a certificate private key is unreadable).'
                   Confirm = @('On the server (owner): read the IIS log line for the request and the Application event log at that time.')
                   Fix = @('Give the application pool identity the permissions the service documents; for NDES see the NDES topics.')
                   Signals = @(@{ When = 'Category=NDES'; Weight = 20; Because = 'the failing address is an NDES server, whose usual cause of an HTTP 500 is an application pool that cannot read its RA certificates' }) }
                @{ Id = 'role-half-installed'; Cause = 'A role such as the Online Responder is installed but not configured, so its web path exists and fails.'
                   Confirm = @('On the server (owner): open the Online Responder console and check the array and revocation configuration state.')
                   Fix = @('Finish configuring the role, or remove the role and the URL that points to it.')
                   Signals = @(@{ When = 'Category=OCSP|ocsp'; Weight = 30; Because = 'the failing path belongs to an Online Responder' }) }
                @{ Id = 'expired-or-broken-cert'; Cause = 'A certificate the service depends on is expired, revoked or fails its own revocation check, so the service cannot start.'
                   Confirm = @('On the server (owner): Get-ChildItem Cert:\LocalMachine\My | Select Subject, NotAfter')
                   Fix = @('Renew the certificate and make sure its CRL is reachable from that server.') }
                @{ Id = 'folder-configuration'; Cause = 'The web.config of the publication folder, or of the site above it, is damaged or uses a setting this server does not allow (HTTP 500.19). IIS then fails for every file in the folder, although the files are fine.'
                   Confirm = @('On the web server (owner): open the address in a browser on the server itself; the detailed error page names the file and the line.', 'Look for a web.config in the CRL folder and in the folders above it: was it changed lately?')
                   Fix = @('Restore or correct the web.config. A folder that only serves CRLs and CA certificates needs none, or only the setting that allows the plus sign of delta CRL names.')
                   Signals = @(@{ When = 'Category=(CRL|AIA|CDP)'; Weight = 45; Because = 'the address serves a plain file: no service account or program is involved' }) }
                @{ Id = 'service-unavailable'; Cause = 'HTTP 503: the application pool of the web site is stopped, or the server refuses new requests because it is overloaded.'
                   Confirm = @('On the web server (owner): Get-WebAppPoolState; the System event log names a pool that Windows stopped after repeated failures.')
                   Fix = @('Start the application pool, and first repair what stopped it (its account, a broken web.config, a crash).')
                   Signals = @(@{ When = 'HTTP 503'; Weight = 90; Because = 'the web server answered 503 (service unavailable): the request never reached the files or the program' }) }
            ) }

        'HTTP_OTHER' = @{
            Title = 'A URL answers an unexpected HTTP status'
            What = 'The server answered with a status this tool does not treat as success or as a known failure (for example 405, 410 or 503). The finding message shows the exact status.'
            Sources = @('S06', 'S39')
            Causes = @(
                @{ Id = 'service-unavailable'; Cause = 'HTTP 503: the application pool is stopped or the site is being recycled, often because a dependency (an expired certificate, a blocked CRL URL) made the pool crash.'
                   Confirm = @('On the server (owner): check the application pool state in IIS and the System and Application logs.')
                   Fix = @('Start the pool after fixing what stopped it; do not only restart it.')
                   Signals = @(@{ When = '503'; Weight = 40; Because = 'the server answered 503 (service unavailable)' }) }
                @{ Id = 'method-or-gone'; Cause = 'HTTP 405 or 410: the path exists but does not accept this request, or the file was deliberately removed.'
                   Confirm = @('Request the URL with a browser and read the status line.')
                   Fix = @('If the file was removed on purpose, remove the URL from the CA extension; otherwise restore the content.')
                   Signals = @(@{ When = '40[5-9]|410'; Weight = 40; Because = 'the status is 405 or 410' }) }
            ) }

        'TLS_HANDSHAKE' = @{
            Title = 'The TLS handshake failed'
            What = 'A TCP connection opened, but the encrypted session could not be set up. The service behind the port is not usable over TLS from this computer.'
            Sources = @('S34', 'S06')
            Causes = @(
                @{ Id = 'no-certificate-bound'; Cause = 'The web site has an HTTPS binding without a usable certificate (none selected, expired, or its private key unreadable), so the server cannot answer the handshake.'
                   Confirm = @('On the server (owner): in IIS, open the site bindings and look at the HTTPS certificate; check the System log for Schannel events 36874 and 36888.')
                   Fix = @('Bind a valid certificate whose subject name matches the host name used by clients, or remove the HTTPS binding if the site is HTTP only.')
                   Signals = @(@{ When = 'closes every TLS|before sending a certificate|reset'; Weight = 25; Because = 'the server closed the connection before it sent a certificate' }) }
                @{ Id = 'protocol-mismatch'; Cause = 'Client and server share no TLS version or cipher suite (an old server limited to TLS 1.0 or a hardened server that allows only TLS 1.2 and above).'
                   Confirm = @('On the server (owner): read the Schannel events in the System log; compare the enabled protocols with what this computer offers.')
                   Fix = @('Enable TLS 1.2 on both sides, or update the old server.') }
                @{ Id = 'middlebox'; Cause = 'A firewall or load balancer in the path closes or inspects the connection.'
                   Confirm = @('Test from a computer in the server network; if it works there, the path is the cause.')
                   Fix = @('Pass the traffic through, or terminate TLS on a device that presents a valid certificate.') }
            ) }

        'TLS_CLOSED_BY_SERVER' = @{
            Title = 'A host accepts the connection and then closes every TLS handshake'
            What = 'Port 443 is open, but the server hangs up before it sends its certificate, with every TLS version. This is typical for a web site whose HTTPS binding has no working certificate.'
            Sources = @('S34', 'S01')
            Causes = @(
                @{ Id = 'https-binding-without-cert'; Cause = 'The HTTPS binding exists but has no certificate, or the selected certificate was deleted, expired, or lost its private key. A role installer can create the binding before a certificate is chosen.'
                   Confirm = @('On the host (owner): IIS Manager > Sites > Bindings > https > the selected certificate; netsh http show sslcert lists the binding and its certificate hash.', 'System log: Schannel errors 36874 / 36888 at the time of a run.')
                   Fix = @('Select a valid server certificate for the binding (a certificate for the host name, with a reachable CRL), or delete the HTTPS binding if HTTPS is not wanted.')
                   Signals = @(@{ When = 'closes every TLS handshake'; Weight = 20; Because = 'every TLS version was closed before a certificate was sent' }) }
                @{ Id = 'client-certificate-or-policy'; Cause = 'The server requires something this client cannot offer (a protocol it does not allow, or a rule on the server that rejects the client).'
                   Confirm = @('On the host (owner): look for Schannel events that name the alert sent to the client.')
                   Fix = @('Align the TLS settings with the clients that must connect.') }
                @{ Id = 'not-a-pki-need'; Cause = 'Nobody needs HTTPS on this host: the PKI uses plain HTTP for CRL and AIA. The failing HTTPS port is then only a leftover.'
                   Confirm = @('Check whether any certificate or enrollment setting names an https:// URL on this host.')
                   Fix = @('Leave it, or remove the unused binding so scanners stop reporting it.')
                   Signals = @(@{ When = 'Category=CA'; Weight = 5; Because = 'the host is a CA host, where HTTPS is optional' }) }
            ) }

        'TLS_UNTRUSTED' = @{
            Title = 'The server certificate chains to a root that this computer does not trust'
            What = 'The server presents a certificate, but the chain ends at a root that is not in the Trusted Root store of the computer that ran the check. Other computers may trust it; this one does not.'
            Sources = @('S41', 'S24')
            Causes = @(
                @{ Id = 'root-not-distributed'; Cause = 'The enterprise root is not in this computer''s Trusted Root store (a workgroup computer, or Group Policy has not applied yet).'
                   Confirm = @('Get-ChildItem Cert:\LocalMachine\Root | Select Subject, Thumbprint', 'gpresult /r  (is the computer in the domain and are policies applied?)')
                   Fix = @('Let the domain distribute the root (Certification Authorities container in AD) or install it with Group Policy on computers that need it.')
                   Signals = @(@{ When = 'not trusted by this computer'; Weight = 15; Because = 'only this computer was asked' }) }
                @{ Id = 'private-or-self-signed'; Cause = 'The service uses a self-signed or third-party certificate from outside the enterprise PKI.'
                   Confirm = @('Read the issuer of the certificate shown in the finding evidence.')
                   Fix = @('Replace it with a certificate from the enterprise CA, or add the issuing root to the stores that need it.') }
            ) }

        'TLS_PARTIAL' = @{
            Title = 'The server certificate chain is incomplete'
            What = 'The certificate was accepted only partly: an intermediate CA certificate is missing and could not be fetched, so the chain cannot be built to a trusted root.'
            Sources = @('S14', 'S15')
            Causes = @(
                @{ Id = 'aia-not-reachable'; Cause = 'The certificate''s AIA extension points to a URL that is down, or only to LDAP, which this computer cannot reach.'
                   Confirm = @('certutil -verify -urlfetch <CertificateFile>  (shows each AIA and CDP URL tried)')
                   Fix = @('Publish the issuing CA certificate to a reachable HTTP URL and put it in the AIA extension.')
                   Signals = @(@{ When = 'Category=(AIA|CDP)'; Weight = 10; Because = 'the chain depends on AIA publication' }) }
                @{ Id = 'server-sends-no-intermediate'; Cause = 'The server only sends its own certificate and not the intermediate. Clients that already have the intermediate cached build the chain; others fail.'
                   Confirm = @('Compare the chain shown by a browser from a fresh computer with one that has visited the site before.')
                   Fix = @('Install the intermediate CA certificate in the server certificate chain (the Intermediate store of the server) so it is sent.') }
            ) }

        'TLS_NAME' = @{
            Title = 'The server certificate does not cover the host name used'
            What = 'The certificate is valid, but none of its names (Subject Alternative Name) matches the name clients type or find in AD. Clients that check the name reject the connection.'
            Sources = @('S11', 'S06')
            Causes = @(
                @{ Id = 'alias-not-in-san'; Cause = 'Clients use an alias (a CNAME or load-balancer name) that was not put into the certificate when it was requested.'
                   Confirm = @('Compare the name in the URL with the DNS names in the certificate (finding evidence lists them).')
                   Fix = @('Request a new certificate that lists every name clients use, or make clients use the name in the certificate.')
                   Signals = @(@{ When = 'alias|CNAME'; Weight = 25; Because = 'the name used is an alias for another host' }) }
                @{ Id = 'wrong-certificate-bound'; Cause = 'A different certificate (for another service or host) is bound to the site.'
                   Confirm = @('On the server (owner): IIS Manager > Bindings > the HTTPS certificate subject and SAN.')
                   Fix = @('Bind the certificate that was issued for this host name.') }
            ) }

        'TLS_NAME_ALIAS' = @{
            Title = 'An alias leads to a host whose certificate does not name the alias'
            What = 'A DNS alias points at a server, but the TLS certificate that server presents does not cover the alias name. Clients that use the alias see a name warning or fail.'
            Sources = @('S11', 'S14')
            Causes = @(
                @{ Id = 'san-missing-alias'; Cause = 'The certificate was issued for the server name only; the alias was added to DNS afterwards.'
                   Confirm = @('Compare the alias with the DNS names listed in the certificate evidence.')
                   Fix = @('Re-issue the certificate with the alias in its Subject Alternative Name, or stop using the alias for HTTPS.') }
                @{ Id = 'alias-leftover'; Cause = 'The alias is a leftover from an older design that nobody uses any more.'
                   Confirm = @('Search the PKI settings and certificates for the alias name.')
                   Fix = @('Remove the alias from DNS if nothing uses it.') }
            ) }

        'HTTP_CONTENT_LABEL' = @{
            Title = 'A CRL or CA certificate is served with the wrong label or encoding'
            What = 'The file downloads and is valid, but the web server labels it with a Content-Type other than the one RFC 5280 and RFC 2585 ask for, or serves a CA certificate as Base64 text instead of DER. Windows ignores both; other clients and devices (appliances, Java or OpenSSL-based software) may refuse the file, so their revocation or chain checks fail.'
            Sources = @('S52', 'S53', 'S15')
            Causes = @(
                @{ Id = 'mime-map-changed'; ConfirmedBy = @('http-content-type-wrong'); Cause = 'The MIME map of the web site or of the publication folder was changed (or the folder sits on a server whose MIME map was customised), so .crl or .crt files get another type.'
                   Confirm = @('Request the file in a browser with its developer tools open and read the Content-Type header of the answer.', 'On the web server (owner): read the staticContent mimeMap for .crl and .crt at the folder, the site and the server level.')
                   Fix = @('Map .crl to application/pkix-crl and .crt to application/pkix-cert at the publication folder (IIS: staticContent mimeMap). The tested fix script RP-21 does this; the window offers it when a run confirms the cause.')
                   Signals = @(@{ When = 'is served with Content-Type'; Weight = 20; Because = 'the received Content-Type is not one of the accepted types' }) }
                @{ Id = 'base64-copied'; Cause = 'The CA certificate was copied to the web folder from a Base64 file (for example the .crt that certreq -retrieve writes, or an export in Base64 format) instead of the DER file the CA writes to its CertEnroll folder.'
                   Confirm = @('Look at the first bytes in the finding evidence: a DER certificate starts with 0x30; Base64 text starts with "-----BEGIN" or letters.', 'Compare the file size with the copy in %windir%\System32\CertSrv\CertEnroll on the CA.')
                   Fix = @('Replace the file with the DER copy from the CA''s CertEnroll folder (or export it again in DER format), under the same name.')
                   Signals = @(@{ When = 'is Base64 text, not DER'; Weight = 40; Because = 'the downloaded certificate is Base64 text' }) }
                @{ Id = 'other-server'; Cause = 'Another web server, a proxy or a content filter answers for the address and labels the file itself.'
                   Confirm = @('Check that the address resolves to the intended web server and that no proxy rewrites the answer.')
                   Fix = @('Serve the publication folder from the intended server directly, or exempt it from rewriting.') }
            ) }

        'CONTENT_WRONG_TYPE' = @{
            Title = 'A location returns data of the wrong kind'
            What = 'The answer is not what the URL promises (for example an HTML page where a CRL or certificate was expected, or an AD object without the expected attribute).'
            Sources = @('S14', 'S15')
            Causes = @(
                @{ Id = 'error-page'; Cause = 'A proxy, captive portal or web server default page answers instead of the file.'
                   Confirm = @('Open the URL in a browser and read what is returned; run certutil -URL <Url>.')
                   Fix = @('Fix the site or exempt the path from inspection so the real file is served.')
                   Signals = @(@{ When = 'the answer is a web page'; Weight = 40; Because = 'the answer starts like a web page' }) }
                @{ Id = 'file-damaged'; Cause = 'The file on the web server is damaged: a copy was cut off or left empty (a full disk, a copy job that was interrupted, or a client that read the file while it was being written).'
                   Confirm = @('Compare the size of the file on the web server with the copy in %windir%\System32\CertSrv\CertEnroll on the CA.', 'On the web server (owner): check the free disk space and the log of the job that copies the files.')
                   Fix = @('Copy the file again from the CA, or publish the CRL again, and make the job copy to a temporary name first and rename the file afterwards.')
                   Signals = @(@{ When = 'the file is cut off'; Weight = 45; Because = 'the file says how long it is, and less arrived' }
                               @{ When = 'the file is empty'; Weight = 45; Because = 'the web server answered with a file of 0 bytes' }) }
                @{ Id = 'text-copy'; Cause = 'The file on the web server was saved as Base64 text (it begins with "-----BEGIN"). Clients expect the binary form (DER) at a CRL address.'
                   Confirm = @('Open the file in a text editor: readable text that begins with "-----BEGIN" is this cause.')
                   Fix = @('Copy the original file from %windir%\System32\CertSrv\CertEnroll on the CA, or turn the text back: certutil -decode <TextFile> <NewFile>. Then correct the job that saves the file.')
                   Signals = @(@{ When = 'the file is Base64 text'; Weight = 45; Because = 'the answer is Base64 text' }) }
                @{ Id = 'ad-attribute-wrong'; Cause = 'An AD PKI container object holds a value that is not a readable certificate or CRL (corrupted or published by another tool).'
                   Confirm = @('Read the object named in the finding with ADSI Edit (view only) and check the attribute.')
                   Fix = @('Republish the certificate or CRL from the CA that owns the object.')
                   Signals = @(@{ When = 'Category=ADContainer|AD:'; Weight = 25; Because = 'the finding is about an AD container object' }) }
            ) }

        'CONTENT_MISMATCH' = @{
            Title = 'A location returns a different certificate or CRL than expected'
            What = 'The file at the URL is valid, but it is not the one the URL is supposed to hold (another CA, an older generation, or a different key).'
            Sources = @('S14', 'S26')
            Causes = @(
                @{ Id = 'renewal-not-published'; Cause = 'The CA certificate was renewed (new key) but the AIA or CDP location still holds the old file, or the new file was published under another name.'
                   Confirm = @('Compare the thumbprint and key of the file at the URL with the CA certificate in AD (finding evidence).')
                   Fix = @('Publish the current CA certificate under the exact file name the AIA URL uses.')
                   Signals = @(@{ When = 'not the key that signed|not the expected issuer'; Weight = 20; Because = 'the file belongs to a different CA or key' }) }
                @{ Id = 'other-ca-file'; Cause = 'The file of another CA lies at this address: it was copied to the wrong place or under the wrong name.'
                   Confirm = @('Read the issuer named in the finding, and compare the file with the one in %windir%\System32\CertSrv\CertEnroll on the CA that this address belongs to.')
                   Fix = @('Copy the right file to the address, and correct the copy job or the publication path that puts the other CA''s file there.')
                   Signals = @(@{ When = 'is issued by .*, not by the expected CA'; Weight = 45; Because = 'the CRL names another CA as its issuer' }) }
                @{ Id = 'shared-path'; Cause = 'Two CAs write to the same file name, so the last one overwrites the other.'
                   Confirm = @('Check the CDP/AIA file name templates of both CAs for a CA name variable.')
                   Fix = @('Give each CA its own file name (use the CA name and key suffix variables in the extension).') }
            ) }

        'CRL_KIND_SWAPPED' = @{
            Title = 'The address of one kind of CRL returns the other kind'
            What = 'A CA publishes two files: the base CRL (the complete list) and the delta CRL (only the changes since a base). Here the address of one of them returns the other. A client that gets a delta CRL at the address of the base CRL has no complete list, so its revocation check fails, although the file itself is valid and signed by the right CA.'
            Sources = @('S14', 'S26')
            Causes = @(
                @{ Id = 'one-name-for-both'; Cause = 'The CA gives both files one name, so the file written last overwrites the other: the publication address has no variable for the delta CRL (<DeltaCRLAllowed> in the CA console, %9 in the setting).'
                   Confirm = @('On the CA host: certutil -getreg CA\CRLPublicationURLs  (every file name must hold %9 before .crl).')
                   Fix = @('Add <DeltaCRLAllowed> to the file name of that address in the CA''s properties (Extensions), restart Certificate Services, wait until the CA answers, and publish both CRLs again.') }
                @{ Id = 'copied-to-wrong-name'; Cause = 'The CA gives the files two names, but a copy job or a person stored one of them under the name of the other.'
                   Confirm = @('Compare the folder of the web server with %windir%\System32\CertSrv\CertEnroll on the CA host: the delta CRL has a plus sign (+) at the end of its name, the base CRL has none.')
                   Fix = @('Copy both files from the CA again, each under its own name, and correct the copy job.') }
            ) }

        'SIZE_LIMIT' = @{
            Title = 'A download was larger than this tool''s limit'
            What = 'The tool refuses to read huge answers. A CA certificate is a few kilobytes and a normal CRL is small, so a very large answer is not a certificate or an ordinary CRL.'
            Sources = @('S14')
            Causes = @(
                @{ Id = 'not-the-file'; Cause = 'The URL returns something else (a web page, a large file, a download portal).'
                   Confirm = @('Open the URL in a browser and look at the size and content type.')
                   Fix = @('Serve only the CRL or certificate at that URL.') }
                @{ Id = 'huge-crl'; Cause = 'The CRL is genuinely very large (a CA that has revoked a very large number of certificates).'
                   Confirm = @('Check the file size on the web server (owner).')
                   Fix = @('Consider shorter-lived certificates, delta CRLs, or an Online Responder for large CAs.')
                   Signals = @(@{ When = 'Category=CRL|CDP'; Weight = 15; Because = 'the oversized item is a CRL' }) }
            ) }

        'RETRIEVAL_FAIL' = @{
            Title = 'A read failed and the reason is not specific'
            What = 'The tool could not get data from a source and the error did not say clearly why. The message and evidence of the finding hold the exact error.'
            Sources = @('S42', 'S01')
            Causes = @(
                @{ Id = 'network-path'; Cause = 'A network problem between this computer and the source (firewall, routing, name resolution).'
                   Confirm = @('Test-NetConnection <Host> -Port <Port>', 'Resolve-DnsName <Host>')
                   Fix = @('Fix the path, then run the check again.') }
                @{ Id = 'service-state'; Cause = 'The service on the other side is stopped or restarting.'
                   Confirm = @('Ask the owner to check the service state and its event logs.')
                   Fix = @('Start or repair the service.') }
                @{ Id = 'permissions'; Cause = 'The account running the tool is not allowed to read the source. The tool keeps permission failures separate when it can tell; this one it could not.'
                   Confirm = @('Run the tool as an account with read access to the PKI and compare.')
                   Fix = @('Grant read access (never more) to the account that runs the health check.') }
            ) }

        'RETRIEVAL_ORDER' = @{
            Title = 'A failing URL sits before a working one in the CDP or AIA list'
            What = 'Windows tries the URLs of a CDP or AIA extension in the order they are listed. A dead URL placed first costs every client a timeout before it reaches the working one.'
            Sources = @('S14', 'S15')
            Causes = @(
                @{ Id = 'dead-url-first'; Cause = 'An old or unreachable URL (often LDAP or a retired web server) is still listed before the working HTTP URL.'
                   Confirm = @('Look at the CDP/AIA order in the CA properties > Extensions tab, or the order shown in the finding evidence.')
                   Fix = @('Put the working HTTP URL first and remove URLs that no longer answer. Existing certificates keep their old order until re-issued.')
                   Signals = @(@{ When = 'time-out|timeout'; Weight = 10; Because = 'each failing URL costs a timeout' }) }
                @{ Id = 'ldap-from-outside'; Cause = 'The first URL is LDAP, which computers outside the domain network cannot use, so they always wait for it to fail.'
                   Confirm = @('Check whether the failing URL starts with ldap://.')
                   Fix = @('List the HTTP URL first.')
                   Signals = @(@{ When = 'Evidence: \d+\. ldaps?://[^\r\n]*-> Failed'; Weight = 30; Because = 'the failing URL is an LDAP URL' }) }
                @{ Id = 'first-url-broken'; Cause = 'The order is right: the HTTP address listed first normally works and has just stopped answering (its DNS record, web site or file is gone), so clients fall back to the later address. Repair the first address; do not reorder the list.'
                   Confirm = @('Read the finding of the failing address itself (DNS, TCP or HTTP status) in the same run.', 'Request the failing HTTP address from another computer.')
                   Fix = @('Repair what the failing address''s own finding names (the DNS alias, the web site, the file, the folder settings).')
                   Signals = @(@{ When = 'Evidence: 1\. https?://[^\r\n]*-> Failed'; Weight = 40; Because = 'the failing URL is the HTTP address listed first' }) }
            ) }
        # LAB-7: no address of the list worked (often there is only one). The order is not the fault, so it has a topic of its own.
        'NO_ADDRESS_WORKS' = @{
            Title = 'No address in the list returned a usable CRL or CA certificate'
            What = 'A certificate lists the addresses where Windows can fetch the CRL or the CA certificate. In this run every address of the list that was tested failed, so a client without a cached copy gets nothing. Each address has a finding of its own that says why; repair that one, and this finding goes away with it.'
            Sources = @('S14', 'S15', 'S52')
            Causes = @(
                @{ Id = 'object-expired'; Cause = 'The address answers, but what it holds has expired: the CA has not put a new CRL there in time.'
                   Confirm = @('Open the finding of the address (its number is in the evidence) and read the Next Update date.', 'certutil -URL <Url>')
                   Fix = @('Repair what that finding names: get the CA working again so that it publishes a new CRL.')
                   Signals = @(@{ When = 'Linked: the address in place \d+ fails because of its own finding \S+ \(OBJECT_EXPIRED\)'; Weight = 40; Because = 'the finding of the address says that what it returns has expired' }) }
                @{ Id = 'address-down'; Cause = 'The address itself does not answer: its DNS record, its server, its web site or the file is gone.'
                   Confirm = @('Open the finding of the address: it says which step failed (DNS, connection or HTTP answer).', 'Request the address from another computer.')
                   Fix = @('Repair what that finding names (the DNS record, the server, the web site, the file or its permissions).')
                   Signals = @(@{ When = 'Linked: the address in place \d+ fails because of its own finding \S+ \((DNS_FAIL|TCP_FAIL|TIMEOUT|HTTP_\w+|RETRIEVAL_FAIL|DIRECTORY_\w+|NETWORK_PATH_FAIL|TLS_\w+)\)'; Weight = 40; Because = 'the finding of the address says at which step it failed' }) }
                @{ Id = 'wrong-object'; Cause = 'The address returns something that clients reject: another CA''s file, a web page, or a damaged file.'
                   Confirm = @('Open the finding of the address: it says what came back.', 'certutil -URL <Url>')
                   Fix = @('Put the right file at the address (the one the CA itself wrote), then run the check again.')
                   Signals = @(@{ When = 'Linked: the address in place \d+ fails because of its own finding \S+ \((CONTENT_\w+|SIGNATURE_INVALID|SIZE_LIMIT)\)'; Weight = 40; Because = 'the finding of the address says that what came back is not the right object' }) }
            ) }
        # ===== LAB-5: the watch-list (addresses the user listed) =====
        'WATCHED_CERT_EXPIRY' = @{
            Title = 'The certificate of a watched address has expired or expires soon'
            What = 'An address you listed presents a certificate (or a CA certificate in its chain) that has expired or is inside its warning window: 30 days for the server certificate, the CA thresholds for the CAs. When it expires, browsers and other clients refuse the connection.'
            Sources = @('S52', 'S56')
            Causes = @(
                @{ Id = 'not-renewed'; Cause = 'The server certificate was never renewed: it was installed by hand (a router, an appliance, a web server outside autoenrollment), so nothing renews it automatically. The owner of that device must renew it.'
                   Confirm = @('Open the address in a browser and look at the certificate''s Valid to date.', 'On a Windows web server: Get-ChildItem Cert:\LocalMachine\My | Where-Object NotAfter -lt (Get-Date).AddDays(30)')
                   Fix = @('Request a new certificate for the same names (create the key and request on the device itself), have the CA issue it, install it and select it for the service; keep the old one until the new one is proven.')
                   Signals = @(@{ When = 'the server certificate expire'; Weight = 30; Because = 'the server certificate itself is the one that expires' }) }
                @{ Id = 'renewed-not-bound'; Cause = 'A renewed certificate exists on the device but the service still presents the old one: the new certificate was installed and never selected for the web interface or the site binding.'
                   Confirm = @('On the device, list its certificates and compare their thumbprints with the thumbprint in the evidence.', 'On IIS: Get-WebBinding -Protocol https, then compare its certificate hash with the evidence.')
                   Fix = @('Select the new certificate for the service (web interface setting or site binding) and check the address again.')
                   Signals = @(@{ When = 'the server certificate expire'; Weight = 10; Because = 'the presented server certificate is the one that expires' }) }
                @{ Id = 'ca-expiring'; Cause = 'A CA certificate in the chain expires soon. Every certificate under that CA stops working when the CA certificate expires, whatever its own end date.'
                   Confirm = @('Read the Chain lines in the evidence: each shows the days left of that CA certificate.')
                   Fix = @('Renew the CA certificate (a planned CA renewal, see the CA certificate findings of the run), then reissue the server certificates under it before the old CA certificate ends.')
                   Signals = @(@{ When = 'CA certificate of .* in the chain'; Weight = 50; Because = 'the problem names a CA certificate in the chain, not the server certificate' }) }
            ) }

        'WATCHED_CERT_UNTRUSTED' = @{
            Title = 'The certificate of a watched address is not trusted on this computer'
            What = 'An address you listed presents a certificate whose chain does not build to a root this computer trusts, or cannot be completed. Clients with the same trusted roots (such as this computer) warn or refuse the connection.'
            Sources = @('S57', 'S58', 'S52')
            Causes = @(
                @{ Id = 'self-signed-or-private-root'; Cause = 'The address presents a self-signed certificate (many devices make one at first start) or one from a root CA that is not in this computer''s Trusted Root Certification Authorities store.'
                   Confirm = @('Read the Chain lines in the evidence: the last one is the root the chain ends at.', 'Get-ChildItem Cert:\LocalMachine\Root | Where-Object Subject -like ''*<RootName>*''')
                   Fix = @('Give the device a certificate from your own CA (create the key and request on the device), or, if the root is yours and meant to be trusted, distribute it to computers by Group Policy (Trusted Root Certification Authorities).')
                   Signals = @(@{ When = 'a root this computer does not trust'; Weight = 40; Because = 'the chain ends at a root this computer does not trust' }) }
                @{ Id = 'missing-intermediate'; Cause = 'The server sends only its own certificate, without the CA certificate between it and the root, and this computer cannot find that CA certificate itself. TLS servers should send their chain (RFC 8446 4.4.2).'
                   Confirm = @('Read the Chain lines in the evidence: the chain stops at a CA that is not a root.', 'certutil -verify -urlfetch <the server certificate saved as a file>')
                   Fix = @('Import the issuing CA certificate on the device so it sends the whole chain (for a web server, into its Intermediate store; for an appliance, into its certificate manager), or publish the CA certificate where the server certificate''s AIA points.')
                   Signals = @(@{ When = 'could not be completed'; Weight = 40; Because = 'the chain could not be completed above a CA certificate' }) }
                @{ Id = 'other-chain-error'; Cause = 'The chain builds, but Windows reports another error for it (for example a CA certificate that is not valid for this use, or a broken signature).'
                   Confirm = @('Read the chain errors in the evidence.', 'certutil -verify <the server certificate saved as a file>')
                   Fix = @('Repair the CA certificate or the server certificate the error names, then check the address again.')
                   Signals = @(@{ When = 'StatusCode=CHAIN_INVALID'; Weight = 40; Because = 'Windows reported a chain error other than an untrusted root or a missing CA' }) }
            ) }

        'WATCHED_CERT_NAME' = @{
            Title = 'The name used for a watched address is not in its certificate'
            What = 'An address you listed was reached by a name (or IP address) that the presented certificate does not hold in its alternative names. Browsers and other TLS clients check that name and refuse the connection when it is missing; the subject common name is not used for this.'
            Sources = @('S56')
            Causes = @(
                @{ Id = 'name-not-requested'; Cause = 'The certificate was requested without this name: an alias, the short name or an IP address that people use was left out of the subject alternative names.'
                   Confirm = @('Compare the name used with the names the certificate holds (both are in the message).')
                   Fix = @('Request a new certificate that lists every name and IP address clients use (DNS entries for names, IP entries for addresses), then install and select it.')
                   Signals = @(@{ When = 'is not in the certificate, which holds'; Weight = 20; Because = 'the certificate holds other names than the one used' }) }
                @{ Id = 'wrong-address'; Cause = 'The name or address points at another service than intended (a DNS record or alias that names the wrong host), so a certificate for another name answers.'
                   Confirm = @('Resolve-DnsName <Host> -DnsOnly', 'Compare the certificate subject in the evidence with the service you meant to reach.')
                   Fix = @('Correct the DNS record or use the name the service''s certificate is made for.')
                   Signals = @(@{ When = 'no alternative names'; Weight = 10; Because = 'the certificate holds no alternative names at all' }) }
            ) }

        'WATCHED_ADDRESS_UNREADABLE' = @{
            Title = 'The certificate of a watched address could not be read'
            What = 'For an address you listed, this computer could not complete a TLS handshake, so its certificate was not read. Nothing is known about the certificate from this run.'
            Sources = @('S42', 'S58')
            Causes = @(
                @{ Id = 'not-reachable'; Cause = 'The address cannot be reached from this computer: the name does not resolve (or its name server is too slow), nothing listens on the port, or a firewall between the networks drops the traffic.'
                   Confirm = @('Resolve-DnsName <Host> -DnsOnly', 'Test-NetConnection <Host> -Port <Port>', 'Try from a computer on the same network as the address.')
                   Fix = @('Check the address and port you listed; if a firewall is meant to block this path, run the check from a computer that may reach the address.')
                   Signals = @(@{ When = 'StatusCode=(DNS_FAIL|TCP_FAIL|TIMEOUT)'; Weight = 40; Because = 'the name did not resolve or no TCP connection was made' }) }
                @{ Id = 'not-tls'; Cause = 'Something answers on the port but it does not speak TLS, or it only accepts protocol versions or ciphers this computer does not offer.'
                   Confirm = @('Test-NetConnection <Host> -Port <Port>', 'Open https://<Host>:<Port>/ in a browser on this computer.')
                   Fix = @('List the port where the TLS service runs, or enable TLS 1.2 or later on the service.')
                   Signals = @(@{ When = 'StatusCode=TLS_HANDSHAKE_FAIL'; Weight = 40; Because = 'TCP worked but the TLS handshake did not complete' }) }
            ) }
}
