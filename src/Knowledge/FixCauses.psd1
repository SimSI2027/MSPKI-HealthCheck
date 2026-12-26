# The causes a fix script may repair (docs/FIX-MODE.md section 12; owner decision D23). DATA only: read with Import-PowerShellDataFile.
# A catalog entry names one of these ids in its "Repairs" field, and a finding carries an id in "ConfirmedCauses" only when the engine
# held the evidence described here at the place where it read the fact (Add-MspkiConfirmedCause). A script is offered only when the two
# meet. Statement: the sentence shown first on the screen and in the report ("Repairs: ..."). Evidence: what the run must have observed.
# Alone: why no other cause that the product lists would give the same evidence and need another repair (owner decision D114).
# Class: Repair, or Retirement (the positive proof that a CA or an earlier installation is retired; only Get-MspkiCaRetirementProof
# can stamp it, and only a Retirement cause can unlock a removal script).
# A Retirement cause also says WHAT is retired (Retired; {0} is the CA's name) and what removing its data does (RemovalRisk): the user
# confirms exactly that in words before a removal script can be copied or saved (owner decision D25). The CA of an earlier installation
# runs today, so the screen must never ask anyone to confirm that "the CA is retired" for it.
# A cause is added here in the same change that makes the engine stamp it. A symptom (an HTTP status, a refused connection, a timeout,
# a name this computer cannot resolve) is never a cause.
@{
    Causes = @{
        'ca-service-stopped'            = @{
            Alone     = 'The exit code was read too: the service was stopped normally, or nobody has started it since the computer started. A service that ended with an error is not this cause, because it would stop again.'
            Class     = 'Repair'
            Statement = 'Certificate Services on the CA host is stopped.'
            Evidence  = 'The state of the Certificate Services service was read on the CA host in this run and is "Stopped".'
        }
        'reverse-zone-missing'          = @{
            Alone     = 'The servers of the domain were asked for the zone itself. A zone that only other DNS servers hold gives the same answer, so this entry stays under revision.'
            Class     = 'Repair'
            Statement = 'The DNS servers hold no reverse lookup zone for the subnet of the PKI hosts.'
            Evidence  = 'The DNS servers were asked for the zone of the address (SOA) in this run and no reverse zone holds it.'
        }
        'ntauth-missing-ca-certificate' = @{
            Alone     = 'Both objects were read. A certificate that was removed and one that was never added need the same repair.'
            Class     = 'Repair'
            Statement = 'The current certificate of an Enterprise CA is missing from the NTAuth store in Active Directory.'
            Evidence  = 'The NTAuth object and the CA''s Enrollment Services object were read in this run: the certificate the CA object carries is not among the NTAuth values.'
        }
        # FIX-6 (A6B-04): a subordinate CA only; a root's certificate decides forest-wide trust and stays on guided steps.
        'aia-missing-ca-certificate'    = @{
            Alone     = 'The CA itself calls the certificate its current one. A value that was removed and one that was never published need the same repair.'
            Class     = 'Repair'
            Statement = 'The current certificate of an Enterprise subordinate CA is missing from its object in the AIA container.'
            Evidence  = 'The AIA container answered in this run, the CA listed the certificate as current and its Enrollment Services object carries it, and no AIA object holds it.'
        }
        # FIX-6 (A6B-06): the answer itself is the fault (not a symptom of another cause); the script also sets Extended Protection on HTTPS.
        'web-enrollment-windows-signin-http' = @{
            Alone     = 'The answer itself is the fault: no other state of the server gives a Windows sign-in over plain HTTP.'
            Class     = 'Repair'
            Statement = 'Web Enrollment on a CA host accepts a Windows sign-in (NTLM or Negotiate) over plain HTTP, the NTLM relay target known as ESC8.'
            Evidence  = 'The standard Web Enrollment path on the CA host answered an anonymous request over plain HTTP with HTTP 401 and a Windows sign-in challenge in this run.'
        }
        # FIX-6 (A6B-08): as for Web Enrollment; the script requires SSL and Extended Protection on the Windows sign-in applications.
        'enrollment-web-windows-signin-http' = @{
            Alone     = 'The answer itself is the fault: no other state of the server gives a Windows sign-in over plain HTTP.'
            Class     = 'Repair'
            Statement = 'A certificate enrollment web service (CES or CEP) with Windows sign-in accepts that sign-in over plain HTTP, an NTLM relay target (ESC8).'
            Evidence  = 'The plain-HTTP variant of the service''s published HTTPS address answered an anonymous request with HTTP 401 and a Windows sign-in challenge in this run.'
        }
        # FIX-6 (A6B-10): an HTTP 500 alone is a symptom (seen with the service running); the state is read on Enterprise CA hosts only.
        'ocsp-service-stopped'          = @{
            Alone     = 'The state of the service was read. A broken configuration gives the same error, but not with a stopped service.'
            Class     = 'Repair'
            Statement = 'The Online Responder service (OCSPSvc) on the responder''s host is stopped.'
            Evidence  = 'The responder answered a valid OCSP request with an error in this run, and the state of its service was read on that host (an Enterprise CA host) as Stopped.'
        }
        # FIX-6 (RP-25): two answers of the responder in the same run (F4-05, owner decision D20).
        'ocsp-response-cache-stale'     = @{
            Alone     = 'A new question got the newer data in the same run, so the responder has loaded the CRL, and only the stored answer is old.'
            Class     = 'Repair'
            Statement = 'The Online Responder answers "good" from its response cache for a certificate that its CA has revoked since.'
            Evidence  = 'In this run the responder answered "good" for a serial number that a verified CRL of the CA lists as revoked, while a new question got revocation data that already holds that CRL.'
        }
        # FIX-6 (RP-29): the forest-wide SPN search of the CES check.
        'ces-spn-missing'               = @{
            Alone     = 'The whole forest was searched: an account that holds the name, whichever it is, would have been found.'
            Class     = 'Repair'
            Statement = 'No account in the forest holds the Kerberos service name (HTTP/<host>) of the enrollment web services.'
            Evidence  = 'The global catalog was searched in this run and no account holds HTTP/<host> or HOST/<host> of a CES address that offers Kerberos sign-in.'
        }
        # FIX-6 (RP-35): a certificate of this computer whose template exists in AD and that no Enterprise CA publishes (C3-14).
        'template-unpublished-in-use'   = @{
            Alone     = 'The templates that are published were read: none of them replaces this one, so it was not taken off for a successor.'
            Class     = 'Repair'
            Statement = 'A template that certificates in use were issued from exists in AD, but no Enterprise CA publishes it, so they cannot be renewed.'
            Evidence  = 'A valid certificate in a store of this computer names the template, the template object was read from AD, and the template lists of every Enterprise CA (Enrollment Services) were read in this run without it.'
        }
        # FIX-6 (RP-30, RP-31): not confirmable: the run infers the CES account from the SPN; which account runs the pools is read on the CES server.
        'ces-delegation-missing'        = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'The account that runs the CES may not act for clients at the CA (no constrained delegation to HOST and rpcss of the CA host).'
            Evidence    = 'The delegation list of the account that runs the CES application pools, read in this run, lacks HOST and rpcss of the CA host, and no resource-based delegation on the CA computer allows it.'
            Needs       = 'The identity of the CES application pools, read on the CES server with rights (the run only infers the account from the SPN it holds), and the resource-based delegation on the CA computer. The tool does not read the pools of the CES server today.'
        }
        'ces-account-disabled'          = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'The account that runs the CES application pools is disabled or locked out.'
            Evidence    = 'The account that runs the CES application pools, read in this run, is disabled or locked out.'
            Needs       = 'The identity of the CES application pools, read on the CES server with rights (the run only infers the account from the SPN it holds). The tool does not read the pools of the CES server today.'
        }
        # FIX-6 (RP-32): confirmable in principle from the run's own handshake; the CES TLS finding does not stamp it yet.
        'enrollment-web-tls-certificate-wrong' = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'The HTTPS binding of the enrollment web services serves a certificate that does not cover the name clients use, has expired or has no usable key.'
            Evidence    = 'The TLS handshake of this run to the CES or CEP address got a server certificate that does not cover the host name or has expired.'
            Needs       = 'A CES or CEP TLS finding graded Confirmed that names the server certificate the handshake got and the host name it does not cover (the handshake already reads both); the tool does not confirm this cause yet.'
        }
        # FIX-6 Part B (RP-33): not confirmable: the CES analyzer does not make the proof of retirement for the host of a published CES address.
        'ces-host-retired'              = @{
            Class       = 'Retirement'
            Confirmable = $false
            Statement   = 'The enrollment web service is retired: the host of its published address no longer exists.'
            Evidence    = 'Two independent facts of this run agree for the host of the published CES address: the DNS servers of its own domain, asked directly, say the name does not exist, and the directory holds no computer account with that DNS host name. "This computer could not resolve or reach it" is not one of them.'
            Retired     = 'the enrollment web service of {0} at that address'
            RemovalRisk = 'This script removes a published enrollment address of {0}. A service that is only switched off, behind a firewall or missing from DNS is not retired, and removing its address stops clients from using it. Copy and Save stay off until you confirm in words.'
            Needs       = 'The proof of retirement (Get-MspkiCaRetirementProof -Kind HostRetired) made by the CES analyzer for the host of a published CES address whose name does not resolve; today it is made for CA hosts only.'
        }
        # FIX-6 (RP-45): not confirmable: no check reads a member's time source yet (B4-17).
        'member-time-source-manual'     = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'A domain member takes its time from a manually set source instead of the domain hierarchy.'
            Evidence    = 'The member''s time service is set to a manual peer list (Type NTP) with no Group Policy setting it, and its source is not a domain controller.'
            Needs       = 'A read of the member''s time service settings and current source (an administrator read on a remote member, or a local read of this computer); the tool does not read them yet.'
        }
        # FIX-6 (RP-44): not confirmable: the run reads no NRPT rule of this computer.
        'local-nrpt-rule-wrong'         = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'A local name resolution policy rule (NRPT) of this computer sends the name to DNS servers that answer it differently from the domain''s DNS servers.'
            Evidence    = 'The domain''s DNS servers, asked directly, answer the name; this computer does not, or differently; a local NRPT rule covers the name and its servers, asked directly, answer differently.'
            Needs       = 'A read of this computer''s local NRPT rules (Get-DnsClientNrptRule, in-box, read-only) beside the direct query to the domain''s DNS servers, in the analyzer that reports a name this computer cannot resolve; the tool does not read them yet.'
        }
        # FIX-6 (A6B-11): CA-side settings read on the CA host (owner decision D11); the policy-module ones only for the Microsoft default module.
        'ca-audit-filter-incomplete'    = @{
            Alone     = 'The value itself was read. Why it is so does not change the repair.'
            Class     = 'Repair'
            Statement = 'The CA''s audit filter does not select every CA event category, so the CA records no audit events (or only some).'
            Evidence  = 'The audit filter (AuditFilter) was read in the CA''s configuration on the CA host in this run and is not 127.'
        }
        'ca-esc6-flag-set'              = @{
            Alone     = 'The flag itself was read. An application that needs it must change first; the script says so before it changes anything.'
            Class     = 'Repair'
            Statement = 'The CA accepts subject alternative names from request attributes (policy flag EDITF_ATTRIBUTESUBJECTALTNAME2, ESC6).'
            Evidence  = 'The policy flags of the Microsoft default policy module were read on the CA host in this run and the flag is set.'
        }
        'ca-kbr-flag-missing'           = @{
            Alone     = 'The flag was read, and the published service answered in this run, so the service was not retired.'
            Class     = 'Repair'
            Statement = 'A CES is published for key-based renewal, but the CA does not accept renewals on behalf of another subject (EDITF_ENABLERENEWONBEHALFOF).'
            Evidence  = 'The policy flags of the Microsoft default policy module were read on the CA host in this run without the flag, and the CA''s Enrollment Services object names a key-based-renewal CES.'
        }
        'ca-esc11-not-enforced'         = @{
            Alone     = 'The flag itself was read. A client that cannot encrypt must be replaced first; the script says so before it changes anything.'
            Class     = 'Repair'
            Statement = 'The CA does not require encrypted certificate requests over RPC (interface flag IF_ENFORCEENCRYPTICERTREQUEST, ESC11).'
            Evidence  = 'The interface flags were read in the CA''s configuration on the CA host in this run and the flag is not set.'
        }
        'ca-esc16-sid-extension-disabled' = @{
            Alone     = 'The list itself was read. Why the extension is in it does not change the repair.'
            Class     = 'Repair'
            Statement = 'The CA leaves the SID security extension out of every certificate it issues (DisableExtensionList, ESC16).'
            Evidence  = 'The DisableExtensionList of the Microsoft default policy module was read on the CA host in this run and names the SID extension.'
        }
        # FIX-6 (A6B-07): only a broad group; a named delegate may be intended, which a run cannot read (guided steps).
        'ca-manager-broad-group'        = @{
            Alone     = 'The security of the CA itself was read, and only a broad group counts, never a named group that may hold the right on purpose.'
            Class     = 'Repair'
            Statement = 'A broad group (everyone of a domain, or more) holds Manage CA or Issue and Manage Certificates in the CA''s own security.'
            Evidence  = 'The CA''s own security was read on the CA host in this run and an Allow entry of the broad group carries a management right.'
        }
        'template-name-without-object'  = @{
            Alone     = 'A second domain controller, or the fact that the forest has only one, rules out an object that is still on its way.'
            Class     = 'Repair'
            Statement = 'A CA publishes a template name for which Active Directory holds no template object.'
            Evidence  = 'The CA''s published template list and the Certificate Templates container were both read in this run: the name is on the list and no object has it.'
        }
        'ad-crl-older-than-ca'          = @{
            Alone     = 'The CA made its newer CRL longer ago than the grace period, so the directory is not just waiting for its replication.'
            Class     = 'Repair'
            Statement = 'Active Directory serves an older CRL than the one the CA has already issued.'
            Evidence  = 'Both CRLs were read in this run, the CA''s own from the CA itself and the other from the directory: same issuer, kind and CA version, and the number in Active Directory is lower.'
        }
        'template-broad-rights'         = @{
            Alone     = 'The settings and the rights were both read. The owner may want them so, which a run cannot know: this entry stays under revision.'
            Class     = 'Repair'
            Statement = 'A broad group holds enroll or write rights on a template whose settings make that dangerous.'
            Evidence  = 'The template''s settings and its access list were read from Active Directory in this run: the entry of the broad group and the setting are both there.'
        }
        'http-content-type-wrong'       = @{
            Alone     = 'IIS itself gave the answer, so no proxy and no other product put the label on it.'
            Class     = 'Repair'
            Statement = 'The web server sends a CRL or a CA certificate with a content type other than the one the RFC names.'
            Evidence  = 'The address answered in this run with the file and with the content type shown in the finding.'
        }
        'ca-not-in-cert-publishers'     = @{
            Alone     = 'No direct member of the group is a group itself, so the CA is not in it by way of another group.'
            Class     = 'Repair'
            Statement = 'The CA''s computer account is not a member of the Cert Publishers group of a domain of the forest.'
            Evidence  = 'The direct members of that domain''s Cert Publishers group and the CA''s computer account were read in this run: the account is not among them.'
        }
        # --- Causes the engine cannot confirm yet (Confirmable = $false): Add-MspkiConfirmedCause refuses them, so the entries that
        # repair them are not offered and their findings show the guided steps. Needs: the evidence the engine session must add
        # (the same list is in docs/ROADMAP.md, "FINISH-1: engine gaps").
        'dns-alias-missing'             = @{
            Alone     = 'Several different addresses of this run name the host, so it is not a typing error in one of them.'
            Class       = 'Repair'
            Statement   = 'The DNS alias that a published address or a certificate names is missing from the domain''s DNS zone.'
            Evidence    = 'The DNS servers of the domain, asked directly, say the name does not exist, and the name lies in a DNS zone of this forest.'
        }
        'ndes-pool-stopped'             = @{
            Alone     = 'Only the HTTP driver of Windows answers 503 this way: NDES itself was never reached, and a stopped site gives no HTTP answer.'
            Class       = 'Repair'
            Statement   = 'The application pool or the web site of the NDES (SCEP) service is stopped.'
            Evidence    = 'The answer came from the HTTP driver of Windows and not from the application: HTTP 503 with the Server header Microsoft-HTTPAPI, for both SCEP requests on a host that a published SCEP address names; a host only NDES template evidence names is not enough.'
        }
        'ocsp-pool-stopped'             = @{
            Alone     = 'Only the HTTP driver of Windows answers 503 this way: the responder itself was never reached, and a stopped site gives no HTTP answer.'
            Class       = 'Repair'
            Statement   = 'The application pool of the Online Responder is stopped.'
            Evidence    = 'The answer came from the HTTP driver of Windows and not from the application: HTTP 503 with the Server header Microsoft-HTTPAPI, at an address that authoritative evidence names.'
        }
        'ces-pool-stopped'              = @{
            Alone     = 'Only the HTTP driver of Windows answers 503 this way: the service itself was never reached.'
            Class       = 'Repair'
            Statement   = 'The application pools or the web site of the enrollment web services (CES/CEP) are stopped.'
            Evidence    = 'The answer came from the HTTP driver of Windows and not from the application: HTTP 503 with the Server header Microsoft-HTTPAPI, at an address that authoritative evidence names.'
        }
        # FIX-6: the engine reads the fact (Test-MspkiNdesTemplatePublication). LAB-5: a recorded lab finding (the NDES's own CA, one template
        # removed from its list, owner authorisation) proved the read; the stamp is on (docs/LAB-5.md).
        'service-template-unpublished'  = @{
            Alone     = 'The NDES server itself names the template, and the CA itself does not list it. NDES needs it published, however the difference came about.'
            Class       = 'Repair'
            Statement   = 'A template that a running service depends on is not published on its CA.'
            Evidence    = 'The NDES server names the template in its own registry (read in this run by an administrator) and the CA it issues from, whose published list was read in this run, does not hold it.'
        }
        'crl-file-missing-on-web'       = @{
            Alone     = 'The web server itself says that the file does not exist, or the same folder serves another CRL, so it is neither the folder, nor the file type, nor the plus sign.'
            Class     = 'Repair'
            Statement = 'A CRL file is missing from the web folder that the CA publishes to.'
            Evidence  = 'The address answered "not found" in this run while the same folder served another file that the addresses of the same CA lead to, and the file name needs no double escaping or IIS itself answered 404.0 (no such file).'
        }
        # FIX-6 (RP-22): the IIS substatus of the 404, read from the answer of the web server.
        'web-double-escaping-off'       = @{
            Alone     = 'IIS itself names its reason (404.11), which nothing else gives.'
            Class     = 'Repair'
            Statement = 'IIS refuses the plus sign in the delta CRL''s file name because double escaping is not allowed for the publication folder.'
            Evidence  = 'The delta CRL address (with a plus sign) answered HTTP 404 in this run, and the web server''s answer named the IIS substatus 404.11 (a refused double escape sequence).'
        }
        # FIX-6 (RP-23, A6B-14): not confirmable: the share rights live on the web server, the publication failures in the CA's event log.
        'crl-share-write-denied'        = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'The CA''s computer account has lost its write right on the share the CA publishes its CRLs to.'
            Evidence    = 'The web copy of a CRL is older than the CA''s own, and the share or its folder does not give the CA''s computer account Change and Modify, or the CA logged that it could not publish there (events 65/66).'
            Needs       = 'The rights of the CA''s computer account on the publication share and its folder, read on the web server with rights, or the CA''s publication-failure events read on the CA host. The tool reads neither of them today.'
        }
        # FIX-7 (V1-22): a refused port with another port accepted is a fit, not a confirmation (no IIS, a moved binding or a moved role look the same).
        # FIX-8 (owner decision D31): confirmable again, only from the state of the IIS site read on the web server (Add-MspkiWebSiteStateEvidence).
        'web-site-stopped'              = @{
            Alone     = 'The state of the site was read on the web server.'
            Class       = 'Repair'
            Statement   = 'The web site that serves the PKI publication folder is stopped.'
            Evidence    = 'The state of the IIS site that binds the port of the address, read on the web server (not a CA host) in this run, is Stopped. (A refused connection on the port while another port of the same computer accepted is recorded as an observation only.)'
        }
        # FIX-6 (RP-05): "access denied" over DCOM is a symptom; the machine-wide DCOM limits are not a CA-side setting of D11.
        'ca-dcom-limits-missing-entry'  = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'The machine-wide DCOM limits of the CA host lack the "Certificate Service DCOM Access" entry, so a normal user''s DCOM call to the CA is refused.'
            Evidence    = 'The machine-wide DCOM limits (MachineAccessRestriction, MachineLaunchRestriction) were read on the CA host in this run without that entry.'
            Needs       = 'The machine-wide DCOM limits read on the CA host with rights (HKLM\SOFTWARE\Microsoft\Ole). The tool does not read them today. An "access denied" from the CA alone is a symptom: the CA''s own security gives the same.'
        }
        # FIX-6 (A6B-09): a timeout on TCP 135 is a symptom; the rule itself is on the CA host, outside the reads D11 allows.
        'ca-host-firewall-block'        = @{
            Class       = 'Repair'
            Confirmable = $false
            Statement   = 'A local Windows Firewall rule on the CA host blocks this computer''s address on the CA''s RPC ports (TCP 135 and the dynamic RPC ports).'
            Evidence    = 'The inbound block rules of the CA host were read on that host in this run, and one covers this computer''s address on TCP 135 or the CA''s RPC ports.'
            Needs       = 'The inbound firewall rules of the CA host, read on that host with rights. The tool does not read them today. A timeout on TCP 135 alone is a symptom: a network firewall between the two computers gives the same.'
        }
        'ca-host-retired'               = @{
            Alone     = 'Three facts agree: the name is gone from DNS, the computer account is gone from the directory, and this run found no CRL of the CA that would show that it still works on another server.'
            Class     = 'Retirement'
            Statement = 'The CA is retired: its host no longer exists.'
            Retired     = '{0}'
            RemovalRisk = 'This script removes directory data of {0}. A CA that is only switched off, behind a firewall or missing from DNS is not retired, and removing its data breaks it for every client. Copy and Save stay off until you confirm in words.'
            Evidence  = 'Two independent facts of this run agree: the DNS servers of the CA host''s own domain, asked directly, say the name does not exist, and the directory holds no computer account with that DNS host name; and this run found no CRL of the CA whose next one is not overdue. "This computer could not resolve or reach it" is not one of them.'
        }
        'ca-installation-retired'       = @{
            Alone     = 'The CA of this name runs today and does not list the certificate, so the certificate is not one of its own.'
            Class     = 'Retirement'
            Statement = 'The certificate belongs to an earlier installation of a CA that now runs under the same name with another certificate.'
            Retired     = 'the earlier installation of {0}'
            RemovalRisk = 'This script removes directory data of an earlier installation of {0}; the CA that runs under that name today is not touched. If certificates of the earlier installation are still in use, removing its data breaks them (for example sign-in with a certificate). Copy and Save stay off until you confirm in words.'
            Evidence  = 'The CA of that name answered in this run, its own list of CA certificates does not hold the certificate, and no AIA object carries it.'
        }
    }
}
