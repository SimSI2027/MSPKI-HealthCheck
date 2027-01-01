# MSPKI Health Check diagnosis knowledge base, topics: Directory. DATA ONLY. Format and rules: see Diagnosis.psd1.
@{
        # ===== Directory, RPC/DCOM and run-level topics =====
        'DIRECTORY_UNAVAILABLE' = @{
            Title = 'A domain controller or directory service did not answer'
            What = 'An LDAP request to Active Directory failed because no server answered ("server is not operational", or the domain could not be contacted). Everything that is read from AD after this point is missing from the result.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'not-on-network'; Cause = 'This computer is not on the corporate network (VPN down, a guest or home network), so it cannot reach any domain controller.'
                   Confirm = @('nltest /dsgetdc:<DomainDnsName>', 'Test-NetConnection <DomainController> -Port 389')
                   Fix = @('Connect to the corporate network or VPN and run the check again.')
                   Signals = @(@{ When = 'DC_NOT_FOUND|No domain controller answered'; Weight = 20; Because = 'no domain controller answered at all' }) }
                @{ Id = 'dc-down-or-stale'; Cause = 'The domain controller this computer picked is down, was retired, or is stale in DNS (an old SRV record or server object).'
                   Confirm = @('nltest /dsgetdc:<DomainDnsName> /force', 'Resolve-DnsName _ldap._tcp.dc._msdcs.<DomainDnsName> -Type SRV')
                   Fix = @('Remove the stale SRV records and server objects of retired domain controllers (metadata cleanup), and check replication health.') }
                @{ Id = 'firewall-ldap'; Cause = 'A firewall blocks LDAP (TCP 389, 636, 3268) between this computer and the domain controllers.'
                   Confirm = @('Test-NetConnection <DomainController> -Port 389')
                   Fix = @('Allow LDAP from client networks to the domain controllers.') }
            ) }

        'DIRECTORY_ERROR' = @{
            Title = 'Active Directory returned an error this tool cannot name more precisely'
            What = 'A directory read failed with an LDAP error that does not say whether the server, the permissions or the object is at fault. The exact error is in the finding message and evidence.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'referral'; Cause = 'The server answered with a referral to another server or domain. The tool never follows referrals, because that would send a second directory bind.'
                   Confirm = @('Read the error code in the evidence; a referral shows as 0x8007202B.')
                   Fix = @('Run the check from a computer in the domain that holds the object, or ask the owner to fix the DNS name that produced the referral.')
                   Signals = @(@{ When = '202B|referral'; Weight = 40; Because = 'the error is a referral' }) }
                @{ Id = 'object-or-attribute'; Cause = 'The object or attribute named in the URL does not exist (a CDP or AIA URL that points at an AD object that was deleted or never published).'
                   Confirm = @('Open the LDAP path from the evidence in ADSI Edit (view only).')
                   Fix = @('Republish the CA''s CRL or certificate to AD, or remove the URL from the extension.')
                   Signals = @(@{ When = 'ldap:'; Weight = 15; Because = 'the failing source is an LDAP URL' }) }
                @{ Id = 'insufficient-access'; Cause = 'The account running the tool may not read that object (permissions on a container).'
                   Confirm = @('Compare with an account that is a member of Domain Admins (read only).')
                   Fix = @('Grant read access on the container to Authenticated Users (the default for PKI containers).') }
            ) }

        'DC_NOT_FOUND' = @{
            Title = 'No domain controller could be found; the directory location was guessed from the domain name'
            What = 'The tool could not read RootDSE from any domain controller. It built the Configuration naming context from the domain name so later reads can still try, but nothing it reports from AD can be fully trusted.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'off-network'; Cause = 'The computer is not connected to the domain network.'
                   Confirm = @('nltest /dsgetdc:<DomainDnsName>', 'echo %LOGONSERVER%')
                   Fix = @('Connect to the network or VPN, then run the check again.') }
                @{ Id = 'dns-not-ad'; Cause = 'The computer''s DNS servers do not host the AD zones (no SRV records for domain controllers).'
                   Confirm = @('Resolve-DnsName _ldap._tcp.dc._msdcs.<DomainDnsName> -Type SRV')
                   Fix = @('Point the computer at DNS servers that host the AD zones.') }
                @{ Id = 'not-joined'; Cause = 'The computer is not joined to a domain, so there is nothing to discover.'
                   Confirm = @('(Get-CimInstance Win32_ComputerSystem).PartOfDomain')
                   Fix = @('Run the tool from a domain-joined computer.') }
            ) }

        'NETWORK_PATH_FAIL' = @{
            Title = 'A network path or computer name was not found'
            What = 'A Windows call to a remote computer failed with "network path not found". The name did not resolve for that service, or the remote service is not reachable.'
            Sources = @('S42', 'S01')
            Causes = @(
                @{ Id = 'name-resolution'; Cause = 'The computer name does not resolve (NetBIOS and DNS differ, a short name without a suffix, a retired host).'
                   Confirm = @('Resolve-DnsName <Host> -DnsOnly', 'ping -a <Address>')
                   Fix = @('Fix DNS for the host or correct the name stored in AD.') }
                @{ Id = 'smb-or-rpc-blocked'; Cause = 'File and printer sharing or RPC is blocked by the host firewall.'
                   Confirm = @('Test-NetConnection <Host> -Port 445', 'Test-NetConnection <Host> -Port 135')
                   Fix = @('Allow the needed ports from the management network only.') }
            ) }

        'RPC_NO_ANSWER' = @{
            Title = 'The CA host answers on port 135 but the CA itself does not answer'
            What = 'The first step of a DCOM call to the CA (the endpoint mapper on TCP 135) worked, but the call to the CA did not complete, and it took a long time to fail. That points to the path to the CA''s dynamic RPC port, or to a CA service that is not running. A quick refusal is a different case (an access problem), reported separately.'
            Sources = @('S42', 'S04', 'S01', 'S02')
            Causes = @(
                @{ Id = 'dynamic-ports-blocked'; Cause = 'A firewall between this computer and the CA host blocks the dynamic RPC ports (49152-65535, or the fixed port the CA uses), so the connection after the endpoint mapper hangs.'
                   Confirm = @('Test-NetConnection <CAHost> -Port 135  (works if the mapper is reachable)', 'certutil -config "<CAHost>\<CAName>" -ping  (a slow failure points at the ports)', 'On a computer in the CA network the same ping works.')
                   Fix = @('Allow RPC dynamic ports from client or management networks to the CA host, or fix the CA to one RPC port and allow only that.')
                   Signals = @(@{ When = 'dynamic RPC port|firewall'; Weight = 20; Because = 'the failure was slow after TCP 135 answered, which fits blocked dynamic ports' }) }
                @{ Id = 'certsvc-stopped'; Cause = 'The Certificate Services service on the CA host is stopped, hung or still starting, so no endpoint answers behind the mapper.'
                   Confirm = @('Ask the CA owner to run: Get-Service CertSvc on the CA host', 'certutil -config "<CAHost>\<CAName>" -ping from the CA host itself')
                   Fix = @('Start Certificate Services; if it stops again, read the Application log of the CA host (events from CertificationAuthority) and fix the cause, such as an expired CRL (see the CRL topics).')
                   }
                @{ Id = 'dcom-hardening'; Cause = 'DCOM hardening (KB5004442) rejects the call because client and server do not agree on the authentication level.'
                   Confirm = @('On the CA host (owner): System log, source DistributedCOM, events 10036 and 10037.')
                   Fix = @('Update the older side so both use packet integrity; do not turn the hardening off.') }
            ) }

        'CA_NO_ANSWER' = @{
            Title = 'The CA could not be read and the cause is not known (service not running, or this account refused)'
            Verdict = 'Ask the PKI owner'
            VerdictWhy = 'It may be a CA outage or only a permission; one check on the CA host by someone with rights there settles it.'
            What = 'The CA host answered on TCP 135 and then ended the request at once with error 0x800706BA ("RPC server unavailable"). Windows gives that same error when Certificate Services is not running on the host and when the host refuses the account at the DCOM layer, so the error alone does not say which it is. The tool tried to read the state of the service on the CA host and was not able to with this account. Until someone with rights on the CA host checks, treat it as a possible CA outage. The causes are listed most common first; a cause is called likely only when something else in this run points at it.'
            Sources = @('S01', 'S03', 'S42', 'S17')
            Causes = @(
                @{ Id = 'certsvc-not-running'; Cause = 'Certificate Services on the CA host is not running: it was stopped, or it stopped itself at start-up (for example because it could not check the revocation of its own CA certificate, error 0x80092013). No account can read the CA then, and services that enroll through it fail.'
                   Confirm = @('On the CA host (owner): Get-Service CertSvc  (Stopped confirms this cause).', 'From this computer as an administrator of the CA host: certutil -config "<CAHost>\<CAName>" -ping  (it fails for an administrator too when the service is down; a permission would not stop an administrator).', 'On the CA host (owner): Application log, source CertificationAuthority, around the last start: events 100, 48 or 91 name the reason.')
                   Fix = @('Start Certificate Services on the CA host after removing the reason it stopped (see the topic "Certificate Services is not running on the CA host").')
                   Signals = @(@{ When = '(?m)^Evidence: Linked:.*past its next-publish time'; Weight = 20; Because = 'a CRL of this CA is past the time the CA planned to publish the next one, and no newer CRL was seen: a running CA publishes on time, a CA that only refuses this account still does' }
                               @{ When = '(?m)^Evidence: Linked:.*enrolls through this CA is failing'; Weight = 5; Because = 'a service that enrolls through this CA is failing in this run (this fits a stopped CA, and also a CA host that refuses ordinary accounts)' }) }
                @{ Id = 'dcom-refused'; Cause = 'Certificate Services is running, but the CA host refuses this account at the DCOM layer: the machine-wide DCOM limits have no entry for the group "Certificate Service DCOM Access", or that group does not contain Authenticated Users. An administrator of the CA host can then read the CA, an ordinary account cannot.'
                   Confirm = @('On the CA host (owner): Get-Service CertSvc  (Running rules out the first cause).', 'From this computer: certutil -config "<CAHost>\<CAName>" -ping as this account fails at once, while the same command as an administrator of the CA host works.', 'On the CA host (owner): compare the machine-wide DCOM limits with a CA host that works (see the topic "The CA host turned down this account").')
                   Fix = @('Put the "Certificate Service DCOM Access" entries back into the machine-wide DCOM limits of the CA host (see the topic "The CA host turned down this account").')
                   Signals = @(@{ When = '(?m)^Evidence: Linked:.*enrolls through this CA is failing'; Weight = 5; Because = 'a service that enrolls through this CA is failing in this run (its service account is an ordinary account too)' }) }
                @{ Id = 'port-reset'; Cause = 'A firewall or security device between this computer and the CA host rejects the CA''s dynamic RPC port with an immediate reset (instead of dropping the packets), which also fails within milliseconds.'
                   Confirm = @('From a computer in the same network as the CA host: certutil -config "<CAHost>\<CAName>" -ping as the same account works there.', 'Ask the network team whether RPC dynamic ports (49152-65535, or the CA''s fixed port) are rejected between the two networks.')
                   Fix = @('Allow the CA''s RPC dynamic ports from client networks, or fix the CA to one RPC port and allow that.') }
                @{ Id = 'dcom-hardening'; Cause = 'DCOM hardening (KB5004442) on the CA host rejects the call because client and server do not agree on the authentication level.'
                   Confirm = @('On the CA host (owner): System log, source DistributedCOM, events 10036 and 10037 at the time of the run.')
                   Fix = @('Update the older side so both use packet integrity; do not turn the hardening off.') }
            ) }

        'CA_SERVICE_STOPPED' = @{
            Title = 'Certificate Services is not running on the CA host'
            Verdict = 'Act now'
            VerdictWhy = 'The CA is down: it issues no certificates and publishes no CRLs, and what depends on it fails.'
            What = 'The tool read the state of the Certificate Services service on the CA host and it is not running. This is an outage of the CA, not a permission of the account that ran the tool. While it lasts nobody can enroll or renew through this CA, services that use it (NDES, enrollment web services) answer with errors, and the CA''s CRLs run out when their next update passes, after which revocation checks fail for every certificate it issued.'
            Sources = @('S03', 'S16', 'S17', 'S01')
            Causes = @(
                # LAB-7: an ordinary stop comes first unless this run saw a sign of the start-up check (the service's exit code, an unusable CRL of the
                # issuing CA): stopped live by hand, two of three runs without rights to read the exit code had named the start-up check first.
                @{ Id = 'stopped-by-hand'; Cause = 'The service was stopped for maintenance (a backup, a restore, a configuration change, an update) and not started again, or its start type is Manual or Disabled.'
                   Confirm = @('On the CA host (owner): sc.exe qc CertSvc  (START_TYPE).', 'System log, source Service Control Manager: events 7036 and 7040 show who stopped it or changed the start type, and when.')
                   Fix = @('Ask first whether the service was switched off on purpose (a retired or replaced CA). If not: set the start type to Automatic (a disabled service cannot be started), then start Certificate Services.')
                   Signals = @(@{ When = 'stopped with exit code 0 \(a normal stop\)'; Weight = 40; Because = 'the service stopped normally (exit code 0, read on the CA host in this run)' }
                               @{ When = 'start mode (Manual|Disabled)'; Weight = 20; Because = 'the service''s start mode, read on the CA host in this run, is not automatic' }) }
                @{ Id = 'startup-revocation'; Cause = 'The service stopped itself at start-up because it could not check the revocation of its own CA certificate (error 0x80092013, revocation server offline): the issuing CA''s CRL is expired or was not reachable at that moment (the delta CRL counts too: when the base CRL names one, an expired delta CRL is enough). When that CRL is published over LDAP only, a domain controller that is not ready yet during a cold start is enough.'
                   Confirm = @('On the CA host (owner): sc.exe query CertSvc  (STOPPED with a service exit code such as 0x80092013).', 'On the CA host (owner): Application log, source CertificationAuthority: events 100 and 48 at the failed start.', 'certutil -verify -urlfetch <CACertificateFile> on the CA host (read only): can it fetch a current CRL of the parent CA now?')
                   Fix = @('Make a current CRL of the parent CA reachable (publish a new one if it expired: switch the parent CA on and run certutil -crl there), then start Certificate Services on the CA host. It does not start again by itself.', 'To keep it from coming back: publish the parent CA''s CRL over HTTP as well as LDAP, and consider the delayed automatic start for the service so the directory is up first.')
                   Signals = @(@{ When = 'is a root CA: its certificate on the Enrollment Services object is self-signed'; Weight = -100; Because = 'this CA is a root: a self-signed CA certificate is never checked for revocation, so this cause does not apply' }
                               # FIX-2 B5 (N1-05): the issuer's CRL as this run saw it.
                               @{ When = 'Linked: a CRL of the issuing CA .* is not usable in this run'; Weight = 30; Because = 'a CRL of the issuing CA that this check needs is expired or overdue in this run' }
                               # FIX-6 (AUDIT-6B A6B-41): a CRL that is current now says nothing about the moment of the failed start, so it no
                               # longer pushes this cause down. The service's own exit code, read on the CA host with rights, decides.
                               @{ When = 'service-specific exit code 0x8009201[23]'; Weight = 80; Because = 'the service''s own exit code, read on the CA host in this run, is the error of its start-up revocation check' }
                               @{ When = 'stopped with exit code 0 \(a normal stop\)'; Weight = -40; Because = 'the service stopped normally (exit code 0, read on the CA host in this run), not with a start-up error' }) }
                @{ Id = 'key-or-database'; Cause = 'The service cannot start because its private key (for example on a hardware security module that is offline) or its database is not available.'
                   Confirm = @('On the CA host (owner): Application log, source CertificationAuthority and ESENT, at the failed start.', 'certutil -verifystore My on the CA host (read only): is the CA certificate''s private key reachable?')
                   Fix = @('Bring the key store or the database volume back, then start the service; restore from backup only with the PKI owner.') }
                @{ Id = 'ca-cert-expired'; Cause = 'The CA''s own certificate has expired, so the service refuses to start.'
                   Confirm = @('In this report: the CA certificate findings for this CA (expiry date).')
                   Fix = @('Renew the CA certificate (see the CA certificate topics), then start the service.')
                   Signals = @(@{ When = '(?m)^Evidence: Linked:.*CA certificate.*expired'; Weight = 30; Because = 'this run found the CA''s certificate expired' }) }
            ) }

        'RPC_ACCESS_DENIED' = @{
            Title = 'The CA host turned down this account (DCOM access denied, shown as "RPC server unavailable")'
            What = 'The CA host answered quickly on TCP 135, then ended the DCOM request of the account that runs the tool, and Certificate Services is running on that host (the tool read the service state, or the CA itself answered "access denied"). Windows shows such a refusal as error 0x800706BA, "RPC server unavailable", which is misleading: this account is not allowed to talk to the CA over DCOM. The refusal itself is inferred (confidence Inferred), because the real fault code (access denied) is not visible to the tool.'
            Sources = @('S01', 'S04', 'S02', 'S45')
            Causes = @(
                @{ Id = 'com-security-limits'; Cause = 'The machine-wide DCOM limits of the CA host (Access, and Launch and Activation) have no entry for the group "Certificate Service DCOM Access", while the group itself is intact (it still contains Authenticated Users). The CA setup writes these entries once and then marks that as done (the SetupStatus flag SETUP_DCOM_SECURITY_UPDATED_FLAG), so when the entries are lost later, for example by an in-place upgrade or a security baseline, the CA does not put them back by itself. Administrators of the host still get in; ordinary accounts, and with them enrollment by users, computers and service accounts, are refused. This has been seen in practice.'
                   Confirm = @('Start here, it takes a minute. On the CA host (owner): lusrmgr.msc > Groups > Certificate Service DCOM Access: when Authenticated Users is missing, it is the next cause (the group), not this one; when it is a member, go on here.', 'On the CA host (owner): dcomcnfg > Component Services > Computers > My Computer > Properties > COM Security > Edit Limits, for Access Permissions and for Launch and Activation Permissions: is "Certificate Service DCOM Access" listed, with Remote Access and with Remote Launch and Remote Activation? Compare both lists with a CA host that works.', 'On the CA host (owner): certutil -getreg SetupStatus  (read only). When SETUP_DCOM_SECURITY_UPDATED_FLAG is listed although the entries are missing, the CA will not repair them by itself.', 'From this computer: certutil -config "<CAHost>\<CAName>" -ping fails at once as this account and works as an administrator of the CA host.', 'Do not wait for DCOM events (10027, 10028, 10036) in the System log: they are not always written, so their absence proves nothing.')
                   Fix = @('This changes machine-wide COM security on a CA host: plan it in a change window, with a checkpoint or system backup of the host.', 'Back up first: export the registry key HKLM\SOFTWARE\Microsoft\Ole and the CA configuration key on the CA host, copy the files off the host and read them back.', 'Repair that worked in a test environment: on the CA host run certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG (it clears that one flag), then restart Certificate Services. At start the CA writes both entries again and sets the flag again. Enrollment and CRL signing pause for the seconds of the restart; the host is not restarted.', 'Or, the way Microsoft documents: add the group in both Edit Limits dialogs with Local and Remote Access, and Local and Remote Launch and Activation. Never write the two binary registry values by hand.', 'Then check: both limit lists carry the group like the host that works, and certutil -ping works as an ordinary account.')
                   FixOwner = 'Owner of the CA host (local administrator), agreed with the PKI owner' }
                @{ Id = 'dcom-access-group'; Cause = 'The local group "Certificate Service DCOM Access" on the CA host does not contain Authenticated Users (the CA setup adds it; a rebuild or an upgrade can lose it), or the account is in none of the groups that group allows.'
                   Confirm = @('On the CA host (owner): lusrmgr.msc > Groups > Certificate Service DCOM Access > members  (Authenticated Users missing confirms this cause; present rules it out).', 'From this computer as the same account: certutil -config "<CAHost>\<CAName>" -ping  (the same error in a fraction of a second confirms the refusal, not which cause it has).')
                   Fix = @('Add NT AUTHORITY\Authenticated Users to the "Certificate Service DCOM Access" group on the CA host (the Microsoft default), then run the check again.') }
                @{ Id = 'user-rights-gpo'; Cause = 'A Group Policy on the CA host denies the account network logon: "Access this computer from the network" omits the user, or "Deny access to this computer from the network" includes Everyone, Users or a group the account belongs to. Kerberos then fails and the call falls back to an anonymous logon, which DCOM refuses.'
                   Confirm = @('On the CA host (owner): gpresult /h <file>.html and read Computer Configuration > Windows Settings > Security Settings > Local Policies > User Rights Assignment.', 'System log: DistributedCOM 10027 naming ANONYMOUS LOGON.')
                   Fix = @('Add the right groups to "Access this computer from the network" and remove the account''s group from the deny policy; talk to the security team first, the policy is there for a reason.')
                   Signals = @(@{ When = 'ANONYMOUS LOGON'; Weight = 40; Because = 'an anonymous logon was recorded' }) }
                @{ Id = 'users-group'; Cause = 'The local Users group on the CA host lost its default members (Domain Users, Authenticated Users, INTERACTIVE).'
                   Confirm = @('On the CA host (owner): lusrmgr.msc > Groups > Users.')
                   Fix = @('Restore the default members of the Users group.') }
                @{ Id = 'ca-security'; Cause = 'The account has no Read or Request Certificates permission in the CA''s own Security tab.'
                   Confirm = @('On the CA host (owner): Certification Authority console > CA Properties > Security.')
                   Fix = @('Grant Authenticated Users Read and Request Certificates (the default).') }
                @{ Id = 'enabledcom-or-rpc-policy'; Cause = 'DCOM is switched off (EnableDCOM = N in the OLE registry key) or the policy "Restrictions for Unauthenticated RPC Clients" is set on the CA host.'
                   Confirm = @('On the CA host (owner): reg query HKLM\Software\Microsoft\OLE /v EnableDCOM', 'gpresult /h <file>.html and look for Restrictions for Unauthenticated RPC Client.')
                   Fix = @('Set EnableDCOM to Y (restart needed) or set the RPC restriction policy to Not Configured, as the Microsoft article describes.') }
            ) }

        'PERMISSION_DENIED' = @{
            Title = 'The account running the tool was not allowed to read something'
            What = 'A read was refused for permission reasons. This tool reads only and keeps permission failures apart from outages, so the part of the PKI behind this refusal is simply not checked in this run.'
            Sources = @('S01', 'S18')
            Causes = @(
                @{ Id = 'standard-user'; Cause = 'The data needs more rights than an ordinary domain user has (for example the CA database, the CA registry, or a remote service state). This is expected for a standard user.'
                   Confirm = @('Run the tool again from an account the PKI owner has granted read access, and compare the results.')
                   Fix = @('If the check matters, ask the PKI owner for a read-only audit account, or let the owner run the check. Do not give the account administrator rights.')
                   Signals = @(@{ When = 'Standard user|standard account'; Weight = 10; Because = 'the run is under a standard account' }) }
                @{ Id = 'object-acl'; Cause = 'An AD object (a template, a container, a user) has permissions that exclude this account.'
                   Confirm = @('Open the object in ADSI Edit as view only and read its Security tab.')
                   Fix = @('Grant Read to Authenticated Users on PKI containers, which is the default; non-default permissions should be reviewed by the PKI owner.') }
                @{ Id = 'remote-host-policy'; Cause = 'The remote host''s DCOM, firewall or user-rights policy refuses this account.'
                   Confirm = @('See the DCOM access topic: certutil -config "<CAHost>\<CAName>" -ping as the same account.')
                   Fix = @('The PKI owner adjusts the host''s DCOM and user-rights settings.') }
            ) }

        'CA_NAME_NOT_ON_HOST' = @{
            Title = 'The host answers, but no CA of the expected name runs there'
            What = 'The CA host was reached, but the Certification Authority name that AD publishes for it does not exist on that host. The AD object and the real CA no longer agree.'
            Sources = @('S33', 'S12')
            Causes = @(
                @{ Id = 'ca-renamed-or-rebuilt'; Cause = 'The CA was rebuilt, renamed or reinstalled with a different name while the old Enrollment Services object stayed in AD.'
                   Confirm = @('certutil -config "<CAHost>" -ping  (lists the CA names that answer on that host)', 'Compare with the Enrollment Services object name in AD (finding evidence).')
                   Fix = @('Remove the stale Enrollment Services object (and AIA, CDP and KRA objects of the old CA) as part of a decommission, or reinstall the CA under the published name.')
                   Signals = @(@{ When = 'ParentCA|rebuilt|renamed'; Weight = 5; Because = 'the finding mentions a rebuilt or renamed CA' }) }
                @{ Id = 'wrong-host-in-ad'; Cause = 'The Enrollment Services object points to a host that is no longer the CA host (the CA moved to another server).'
                   Confirm = @('Check dNSHostName on the Enrollment Services object and the real CA server name.')
                   Fix = @('Correct the object by re-registering the CA, or remove it if the CA is gone.') }
            ) }

        'CA_COM_CLASS_MISSING' = @{
            Title = 'This computer has no CA client component'
            What = 'The in-box COM class used to ask a CA for its properties is not registered on this computer, so no CA could be asked.'
            Sources = @('S17')
            Causes = @(
                @{ Id = 'client-without-component'; Cause = 'The computer is a stripped-down or non-Windows-PowerShell-5.1 environment, or the Certificate Services client component is missing.'
                   Confirm = @('$PSVersionTable.PSVersion', 'Run the tool in Windows PowerShell 5.1 (not PowerShell 7).')
                   Fix = @('Run the tool from a normal domain-joined Windows computer with Windows PowerShell 5.1.') }
            ) }

        'CA_NO_HOSTNAME' = @{
            Title = 'The Enrollment Services object has no host name'
            What = 'The AD object that registers the CA does not say which server it runs on, so the tool cannot contact it.'
            Sources = @('S33')
            Causes = @(
                @{ Id = 'damaged-object'; Cause = 'The object was damaged or created by hand, or left half-removed during a decommission.'
                   Confirm = @('Read the dNSHostName attribute of the Enrollment Services object (ADSI Edit, view only).')
                   Fix = @('Re-register the CA (certutil -dsPublish is not enough; reinstall or repair the CA), or delete the dead object.') }
            ) }

        'ISSUED_VIEW_MISSING' = @{
            Title = 'The issued certificates could not be read: the CA administration view is not on this computer'
            What = 'With -IncludeIssuedCertificates the tool lists what each CA issued through the in-box CA administration view (CertificateAuthority.View). That COM class comes with the AD CS management tools, which an ordinary client does not have. Nothing is wrong with the PKI; only this inventory is missing.'
            Sources = @('S17')
            Causes = @(
                @{ Id = 'management-tools-absent'; Cause = 'The AD CS management tools (RSAT: Active Directory Certificate Services Tools) are not installed on the computer that ran the tool.'
                   Confirm = @('Get-WindowsCapability -Online -Name Rsat.CertificateServices* (read-only) shows State NotPresent on a client; on a server, Get-WindowsFeature RSAT-ADCS.')
                   Fix = @('Run the inventory on a computer that has the management tools (a CA host or an admin workstation), or ask the workstation owner to add the RSAT AD CS tools. The rest of the run does not need them.') }
            ) }

        'ISSUED_READ_DENIED' = @{
            Title = 'The CA refused to list its issued certificates to this account'
            What = 'Listing the CA database needs the Read permission on that CA (the finding names the CA). By default only CA administrators and certificate managers have it; normal users may request certificates but not list them. The rest of the run is not affected.'
            Sources = @('S17')
            Causes = @(
                @{ Id = 'no-read-permission'; Cause = 'The account that ran the tool has no Read permission on this CA (the default for normal users).'
                   Confirm = @('CA console > CA name > Properties > Security (view only): which groups have Read; whoami /groups for the account that ran the tool.')
                   Fix = @('Run the inventory as a CA administrator or certificate manager, or have the CA owner grant Read to a dedicated reporting group.') }
            ) }

        'ISSUED_TRUNCATED' = @{
            Title = 'The issued-certificate inventory stopped at its row cap'
            What = 'The CA holds more issued or revoked certificates than the cap of -IssuedCertificateMaxRows (default 50,000). The rows with the lowest request ids were read; the summaries cover only those.'
            Sources = @('S17')
            Causes = @(
                @{ Id = 'large-database'; Cause = 'A busy CA with many certificates (auto-enrollment, short lifetimes).'
                   Confirm = @('The finding names the last request id read.')
                   Fix = @('Run again with a higher -IssuedCertificateMaxRows if the full list is needed; the time limits still apply.') }
            ) }
        'CA_KBR_FLAG_MISSING' = @{
            Title = 'Key-based renewal is published but the CA refuses renewals on behalf of others'
            Verdict = 'Act now'
            VerdictWhy = 'Every key-based renewal of the clients outside the forest fails; their certificates expire unless someone renews them by hand.'
            What = 'A renewal-only CES with key-based renewal is published for this CA. In that mode CES submits each renewal itself, in the name of the client whose existing key signed it, and the CA accepts such requests only when its policy module flag EDITF_ENABLERENEWONBEHALFOF is set. The flag is not set, so these renewals are refused. New enrolments through the other endpoints are not affected.'
            Sources = @('S12')
            Causes = @(
                @{ Id = 'flag-reset'; ConfirmedBy = @('ca-kbr-flag-missing'); Cause = 'The flag was never set when key-based renewal was built, or it was lost: the policy module settings were reset, the CA was restored or rebuilt from an older configuration, or someone removed it while cleaning up edit flags.'
                   Confirm = @('On the CA host (owner, read only): certutil -getreg policy\EditFlags lists EDITF_ENABLERENEWONBEHALFOF when it is set.')
                   Fix = @('On the CA host (owner): certutil -setreg policy\EditFlags +EDITF_ENABLERENEWONBEHALFOF, then restart Certificate Services (back up the policy module registry key first).') }
                @{ Id = 'kbr-retired'; Cause = 'Key-based renewal was retired on purpose but its CES address is still published.'
                   Confirm = @('Ask the PKI owner; check whether the CES certificate application still exists on the CES server.')
                   Fix = @('Remove the key-based-renewal CES address from the CA''s Enrollment Services object (and the CES role instance), so clients stop trying it.') }
            ) }
        'CA_AUDIT_OFF' = @{
            Title = 'CA auditing is off or covers only part of the CA events'
            What = 'A CA records who requested, issued, revoked and changed what only when its audit filter selects those event categories AND the Windows audit policy "Audit Certification Services" is on for the CA host. Without it, a certificate issued through a misused template or a changed CA setting leaves no trace in the Security log. Microsoft''s hardening guidance turns every category on (audit filter 127). The tool reads the audit filter from the CA host when the account may; it cannot read the Windows audit policy from here.'
            Sources = @('S47', 'S48')
            Causes = @(
                @{ Id = 'never-enabled'; Cause = 'Auditing was never turned on: a new CA has an empty audit filter until someone selects the categories (CA properties > Auditing).'
                   Confirm = @('On the CA host (owner): certutil -getreg CA\AuditFilter  (read only; "not found" or 0 means off).', 'CA console > CA properties > Auditing tab (view only).')
                   Fix = @('Select every category (certutil -setreg CA\AuditFilter 127, or tick all boxes on the Auditing tab), turn on Audit Certification Services for Success and Failure in the CA host''s audit policy (Group Policy: Advanced Audit Policy > Object Access), restart Certificate Services, and check that event 4880 appears.')
                   Signals = @(@{ When = 'audit filter is not set|audit filter is 0'; Weight = 25; Because = 'the audit filter was read and is empty' }) }
                @{ Id = 'reduced-for-volume'; Cause = 'Some categories were turned off to reduce log volume (often "Issue and manage certificate requests" on a busy CA).'
                   Confirm = @('The finding lists the categories that are not audited; compare with the documented monitoring design and the Security log size on the CA host.')
                   Fix = @('Turn the categories back on and size the Security log (or forward it) instead of dropping events.')
                   Signals = @(@{ When = 'covers only part'; Weight = 20; Because = 'some categories are selected' }) }
                @{ Id = 'rebuilt-ca'; Cause = 'The CA was rebuilt or restored from a backup without its registry settings, which reset the audit filter.'
                   Confirm = @('Compare the CA''s installation date (CA certificate validity start, setup log) with the date auditing was last confirmed.')
                   Fix = @('Restore the audit filter and the audit policy as above; keep the CA registry export with the CA backup.') }
            ) }

        'CA_URLS_NOT_JUDGED' = @{
            Title = 'The CA''s AIA and CDP design was not judged in this run'
            What = 'Whether a CA publishes its certificate and CRLs over HTTP or only over LDAP is read from the addresses it writes into new certificates: from the CA itself, or from a certificate it issued. Neither was available in this run, so the design check was skipped for this CA. Fewer warnings in this run do not mean the design improved.'
            Sources = @('S15', 'S14')
            Causes = @(
                @{ Id = 'ca-not-read'; Cause = 'The CA could not be read in this run (its service is stopped, the host refused the account, or it did not answer); see the CA finding.'
                   Confirm = @('The CA finding of the same run names why the CA was not read.')
                   Fix = @('Fix the CA read first; the next run judges the design again.') }
            ) }

        # NIGHT-5 (owner decision D84): the product runs on a standalone root and may not read its settings.
        'LOCAL_ROOT_SETTINGS_NOT_READ' = @{
            Title = 'The settings of the CA on this computer were not read'
            What = 'This computer is itself a Certification Authority that Active Directory does not know (a standalone root, often kept switched off). The tool can read its settings, read-only, but only for a local Administrator of this computer. They were not read in this run: this is neither a pass nor a fault of the CA.'
            Sources = @('S49', 'S17')
            Causes = @(
                @{ Id = 'not-elevated'; Cause = 'The run was made by an account that is not a local Administrator here, or from a window that was not started as administrator.'
                   Confirm = @('whoami /groups in the same window: BUILTIN\Administrators is missing, or is marked "Group used for deny only".')
                   Fix = @('Start the tool again on this computer in a window started as administrator, with an account in its local Administrators group.') }
                @{ Id = 'local-read-failed'; Cause = 'The account has the right, but Windows could not answer the read (the management service on this computer has a problem).'
                   Confirm = @('Get-Service Winmgmt (view only) shows whether the Windows management service runs.', 'certutil -getreg ca (read-only) shows the same settings without it.')
                   Fix = @('Repair the Windows management service on this computer, then run the tool again.') }
            ) }
        'CA_SETTINGS_NEEDS_RIGHTS' = @{
            Title = 'The CA-side settings need local Administrators on the CA host'
            What = 'CA auditing, the request flags (ESC6, ESC16), RPC encryption (ESC11) and the CA''s own permissions (ESC7) live in the registry of the CA host. The tool reads them read-only through remote management (WinRM and the in-box WMI registry provider) only when the account may use it there, which by default only the host''s administrators may. The CA host turned this account down, so these settings were not judged: this is neither a pass nor a fault of the PKI.'
            Sources = @('S49', 'S18')
            Causes = @(
                @{ Id = 'normal-user'; Cause = 'The run was made by a normal user (the expected case): remote management on a CA host is for its administrators.'
                   Confirm = @('whoami /groups (the account that ran the tool): it is not in Domain Admins or the CA host''s local Administrators group.')
                   Fix = @('Nothing to fix. Run the tool once as an account that administers the CA hosts to have these settings checked, or ask the PKI owner to run the read-only checks in the evidence on the CA host.')
                   Signals = @(@{ When = 'refused this account'; Weight = 20; Because = 'the CA host refused this account' }) }
                @{ Id = 'admin-without-remote-rights'; Cause = 'The account is an administrator, but WinRM on the CA host is restricted further (a custom WinRM security setting or a policy that limits remote management).'
                   Confirm = @('On the CA host (owner): winrm get winrm/config/service (read only) and look at RootSDDL; Get-PSSessionConfiguration (view only).')
                   Fix = @('Use an account that the CA host''s remote management allows, or run the tool on the CA host itself.') }
            ) }

        'CA_AUDIT_NOT_READ' = @{
            Title = 'The audit filter of a CA could not be read'
            What = 'The tool read the CA-side settings on the CA host, but the one value that holds the CA''s audit filter did not come back. Whether CA auditing is on was not judged. This is not a finding about auditing; it says the check could not be made.'
            Sources = @('S48', 'S49')
            Causes = @(
                @{ Id = 'value-refused'; Cause = 'The registry provider refused that value (a permission on the CA''s configuration key was changed), or the value has an unexpected type.'
                   Confirm = @('On the CA host (owner): certutil -getreg CA\AuditFilter (read only).')
                   Fix = @('Nothing to repair for the check itself; run the tool on the CA host, or read the value there with certutil.') }
            ) }

        'CA_AUDIT_PARTLY_CHECKED' = @{
            Title = 'CA auditing was checked in part: the Windows audit policy was not read'
            What = 'A CA writes audit events only when two settings are on: its own audit filter (every CA event category selected) and the Windows audit policy "Audit Certification Services" (Object Access, Success and Failure) on the CA host. The tool read the audit filter, and it is complete. The Windows audit policy lives in the local security policy of the CA host, which this tool does not read, so whether the CA actually writes its events is not known. This is not a fault; it says which half was checked.'
            Sources = @('S48', 'S49')
            Causes = @(
                @{ Id = 'policy-not-read'; Cause = 'The tool does not read the local security policy of a host: the second half of CA auditing is left to the PKI owner.'
                   Confirm = @('On the CA host (owner): auditpol /get /subcategory:"Certification Services" (read only): Success and Failure should both be on.', 'Security event log on the CA host (owner): recent events 4886 to 4890 show that the CA writes its events.')
                   Fix = @('If the policy is off: turn on "Audit Certification Services" for Success and Failure in the Group Policy that applies to the CA host (Advanced Audit Policy Configuration, Object Access).') }
            ) }
        'CERT_PUBLISHERS_NOT_CHECKED' = @{
            Title = 'Cert Publishers membership of a CA was not checked'
            What = 'The tool checks that the computer account of each Enterprise CA is a member of the Cert Publishers group of each domain (it publishes certificates and CRLs to AD through that group). The CA''s computer account was not found, so the membership was not checked.'
            Sources = @('S01', 'S03')
            Causes = @(
                @{ Id = 'ca-host-gone'; Cause = 'The host named on the CA''s Enrollment Services object no longer has a computer account: the CA was retired or moved and its AD objects were left behind (see the finding about that CA).'
                   Confirm = @('The other findings of this CA in this run (does its host resolve, does it answer?).')
                   Fix = @('Follow the finding about the CA itself; nothing to change in Cert Publishers for a host that is gone.') }
                @{ Id = 'host-name-differs'; Cause = 'The host name on the Enrollment Services object differs from the computer''s DNS host name in AD (a renamed host).'
                   Confirm = @('Compare dNSHostName on the Enrollment Services object with the CA computer''s dNSHostName (read only).')
                   Fix = @('Correct the host name on the Enrollment Services object with the PKI owner.') }
            ) }
        'CA_SETTINGS_NOT_READ' = @{
            Title = 'The CA-side settings could not be read: remote management did not answer'
            What = 'The tool reads CA auditing, the request flags and the CA permissions through WinRM (TCP 5985) on the CA host. It did not answer in time or could not be reached, so these settings were not judged.'
            Sources = @('S49', 'S42')
            Causes = @(
                @{ Id = 'winrm-closed'; Cause = 'WinRM is turned off on the CA host, or a firewall between this computer and the CA host blocks TCP 5985.'
                   Confirm = @('From this computer: Test-NetConnection <CA host> -Port 5985 (read only).', 'On the CA host (owner): Get-Service WinRM and the inbound rule "Windows Remote Management (HTTP-In)" (view only).')
                   Fix = @('Allow TCP 5985 from administration computers to the CA host if your design permits remote management, or run the tool on the CA host itself.')
                   Signals = @(@{ When = 'did not answer|cannot connect|cannot complete'; Weight = 15; Because = 'remote management did not answer' }) }
                @{ Id = 'name-or-kerberos'; Cause = 'The host name in AD does not resolve to the CA host, or Kerberos cannot get a ticket for it (missing HTTP/WSMAN service name).'
                   Confirm = @('Resolve-DnsName <CA host> (read only); setspn -L <CA computer account> (read only).')
                   Fix = @('Correct the DNS record or the service names of the CA host. A host name that no longer resolves at all usually belongs to a retired CA: see the finding about that CA''s stale objects.')
                   Signals = @(@{ When = 'does not resolve|cannot be resolved|could not be resolved|No such host'; Weight = 40; Because = 'the CA host name does not resolve from this computer' }) }
            ) }

        'CA_DB_NOT_READ' = @{
            Title = 'The CA database was not read'
            What = 'The tool can use the CA''s issued-certificates database as one more source (for NDES evidence). It was skipped, so that source is missing. This is not a fault of the PKI.'
            Sources = @('S17')
            Causes = @(
                @{ Id = 'reader-not-installed'; Cause = 'The AD CS management tools are not installed on this computer, so the in-box database reader is not registered.'
                   Confirm = @('The finding message says whether the reader is missing; an ordinary client does not have it.')
                   Fix = @('Nothing to fix. Other routes (template permissions, SPNs) are used instead.')
                   Signals = @(@{ When = 'not installed on this computer'; Weight = 30; Because = 'the database reader is not installed here' }) }
                @{ Id = 'ca-did-not-answer'; Cause = 'The CA did not answer earlier in the run, so its database was not tried.'
                   Confirm = @('Look at the CA findings above this one (RPC or permission).')
                   Fix = @('Fix the CA connection first (see the RPC topics).')
                   Signals = @(@{ When = 'did not answer earlier'; Weight = 40; Because = 'the CA did not answer earlier in the run' }) }
                @{ Id = 'skipnetwork'; Cause = 'The run used -SkipNetwork, which turns off every network read.'
                   Confirm = @('Check how the run was started.')
                   Fix = @('Run without -SkipNetwork.')
                   Signals = @(@{ When = 'SkipNetwork'; Weight = 50; Because = 'the run was started with -SkipNetwork' }) }
            ) }

        'CLOCK_SKEW' = @{
            Title = 'Clocks differ by more than the tolerance'
            What = 'Two clocks that must agree do not. Kerberos allows 5 minutes by default; a CA clock that is wrong also issues certificates and CRLs with wrong validity dates.'
            Sources = @('S23', 'S35')
            Causes = @(
                @{ Id = 'time-source'; Cause = 'The Windows Time service on one side does not sync with the domain hierarchy (a wrong NTP source on the PDC emulator, or a stopped service).'
                   Confirm = @('w32tm /query /status', 'w32tm /monitor')
                   Fix = @('Point the PDC emulator at a reliable time source and let all other computers use the domain hierarchy.') }
                @{ Id = 'vm-time-sync'; Cause = 'A virtual machine takes its time from its host and the host clock is off.'
                   Confirm = @('Compare the VM clock with a domain controller: w32tm /stripchart /computer:<DomainController> /samples:3 /dataonly')
                   Fix = @('Disable host time sync for domain members, or fix the host clock.') }
                @{ Id = 'wrong-timezone'; Cause = 'A wrong time zone or a manually set clock.'
                   Confirm = @('Get-TimeZone; Get-Date')
                   Fix = @('Correct the time zone and let Windows Time set the clock.') }
            ) }

        # CHECK-5 C5-16: the CA's own answer 0x80094011.
        'CA_SERVICE_PAUSED' = @{
            Title = 'The service of the CA is paused'
            What = 'Somebody or something paused Certificate Services. The CA can still answer and issue while it is paused, so this is a setting to put back and not an outage. Monitoring that asks for a running service raises an alarm.'
            Sources = @('S01', 'S46')
            Causes = @(
                @{ Id = 'paused'; Cause = 'A person, a script or a backup program paused the service and did not resume it.'
                   Confirm = @('On the CA host (view only): Get-Service CertSvc shows Paused.', 'System log of the CA host, source Service Control Manager, around the time it was paused.')
                   Fix = @('On the CA host: Services console > Active Directory Certificate Services > Resume.') }
            ) }

        'CA_REQUEST_HANDLING' = @{
            Title = 'The CA is set to hold or to refuse every request'
            What = 'The request handling of the CA applies to every template. Users and devices that expect a certificate at once get none.'
            Sources = @('S46', 'S27')
            Causes = @(
                @{ Id = 'holds-all'; Cause = 'The CA is set to put every request in "Pending Requests" until a CA manager approves it.'
                   Confirm = @('CA console > the CA > Properties > Policy Module > Properties > Request Handling: "Set the certificate request status to pending" is chosen.', 'CA console > Pending Requests: do requests wait there?')
                   Fix = @('If nobody wants it this way: choose "Follow the settings in the certificate template, if applicable" there, and restart Certificate Services. Approve the requests that wait. A single template that needs an approval has its own setting (Issuance Requirements).') }
                @{ Id = 'refuses-all'; Cause = 'The CA is set to refuse every request (often on a CA that is being retired).'
                   Confirm = @('On the CA host (view only): certutil -getreg policy\RequestDisposition shows REQDISP_DENY.', 'Ask the PKI owner whether this CA should still issue.')
                   Fix = @('If it should issue: choose "Follow the settings in the certificate template, if applicable" on the Request Handling tab of the policy module, and restart Certificate Services.') }
            ) }

        'CA_REFUSES_REQUESTS' = @{
            Title = 'The CA refuses requests from this account or this computer'
            What = 'The CA answered, so its service runs and the network works, and it refused the request. A user or computer that gets the same answer cannot enroll or renew through this CA. It is a setting of the CA, not an outage.'
            Sources = @('S01', 'S04', 'S18')
            Causes = @(
                @{ Id = 'no-remote-requests'; Cause = 'The CA is set to refuse every request that comes from another computer (interface flag IF_NOREMOTEICERTREQUEST). Then nobody can enroll, except on the CA host itself.'
                   Confirm = @('On the CA host (view only): certutil -getreg CA\InterfaceFlags: is IF_NOREMOTEICERTREQUEST in the list?')
                   Fix = @('If nobody wants it this way: certutil -setreg CA\InterfaceFlags -IF_NOREMOTEICERTREQUEST on the CA host, then restart Certificate Services.')
                   Signals = @(@{ When = 'hold IF_NOREMOTEICERTREQUEST'; Weight = 60; Because = 'the interface flags were read on the CA host in this run, and this flag is set' }) }
                @{ Id = 'no-request-right'; Cause = 'The security of the CA gives this account no right to request certificates (Request Certificates), or denies it.'
                   Confirm = @('On the CA host (view only): Certification Authority console > the CA > Properties > Security: does Authenticated Users, or a group of this account, have Request Certificates, and is no Deny set?')
                   Fix = @('Give the group that should enroll Request Certificates on the Security tab of the CA (Authenticated Users is the default), or leave it if only named groups may enroll here.') }
            ) }

        'INTERNAL_ERROR' = @{
            Title = 'The tool hit an unexpected error'
            What = 'Something the tool did not expect happened while it ran one check. It is more likely a fault in this tool than a problem in the PKI, so the check was skipped and the run went on.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'tool-bug'; Cause = 'A defect in this tool, triggered by data it has not seen before.'
                   Confirm = @('Open run.log in the output folder and find the line for this check; it has the error and the first lines of the stack.')
                   Fix = @('Report it with run.log (after you remove real names from it). The check can be repeated after an update.')
                   Signals = @(@{ When = 'Exception'; Weight = 5; Because = 'the finding carries an exception' }) }
                @{ Id = 'environment'; Cause = 'A restricted environment (Constrained Language Mode, an antivirus that blocks a call, a missing in-box component).'
                   Confirm = @('$ExecutionContext.SessionState.LanguageMode  (should be FullLanguage)', 'Check the antivirus log for a blocked call at the time of the run.')
                   Fix = @('Run the tool in a standard Windows PowerShell 5.1 session.') }
            ) }

        'UNSUPPORTED' = @{
            Title = 'This feature is not available here'
            What = 'The tool tried something this computer, this PowerShell host or the remote server does not support. The check was skipped.'
            Sources = @('S17')
            Causes = @(
                @{ Id = 'environment'; Cause = 'The computer lacks the component (an older Windows build, a non-domain computer, or a CA property this CA version does not have).'
                   Confirm = @('Read the message: it names the component or property.')
                   Fix = @('Run from a supported computer (domain-joined Windows with Windows PowerShell 5.1 and .NET Framework 4.x).') }
                @{ Id = 'remote-not-possible'; Cause = 'A remote check is not reliable without local Administrators on the other host (for example whether the Intune Certificate Connector runs on a remote NDES server).'
                   Confirm = @('The check is only done on the computer running the tool.')
                   Fix = @('Run the tool on the server itself, or let its owner check.')
                   Signals = @(@{ When = 'remote'; Weight = 15; Because = 'the check would need to run on the other host' }) }
            ) }

        'NOT_CONFIGURED' = @{
            Title = 'Something is not set up'
            What = 'The tool looked in the place where a setting should be and found it empty. Whether that is a problem depends on whether you want that feature. Many are normal (no key archival, no CEP policy servers, no HTTP CDP).'
            Sources = @('S14')
            Causes = @(
                @{ Id = 'not-used'; Cause = 'The feature is not used in this PKI, on purpose.'
                   Confirm = @('Check the design document or the PKI owner.')
                   Fix = @('Nothing to do if it is intended.') }
                @{ Id = 'forgotten'; Cause = 'It should be set up and was missed (a CDP without HTTP, a published template list that is empty, a PTR record that was never created).'
                   Confirm = @('Read the finding message: it names what is missing and what depends on it.')
                   Fix = @('Configure it if clients depend on it; otherwise accept and document it.') }
            ) }

        'NOT_DISCOVERED' = @{
            Title = 'Nothing was found in the places the tool may look'
            What = 'The tool only checks hosts and objects that an authoritative source names (AD, CA properties, certificates). It found nothing for this item. That does not prove it does not exist: it may live where the tool is not allowed or not able to look.'
            Sources = @('S14', 'S42')
            Causes = @(
                @{ Id = 'not-present'; Cause = 'The service or object does not exist in this environment.'
                   Confirm = @('Ask the PKI owner whether it should exist.')
                   Fix = @('Nothing to do if it should not.') }
                @{ Id = 'no-reference'; Cause = 'It exists, but nothing in AD or in the certificates names it, so the tool has no authoritative lead (a standalone offline CA, a web server nobody registered).'
                   Confirm = @('Look at the server list of the PKI owner and compare.')
                   Fix = @('Register or reference it where clients and tools can find it (AD publication, CDP/AIA extensions).') }
                @{ Id = 'access'; Cause = 'This account or network cannot see it (a different forest, permission, or a firewall).'
                   Confirm = @('Run the tool from the server network or with a read-only audit account.')
                   Fix = @('Run it from where the item is visible.') }
            ) }

        'NOT_APPLICABLE' = @{
            Title = 'The check does not apply or could not be done'
            What = 'The tool skipped this check because something it depends on was missing or turned off, or because the item is not relevant here. The message says which.'
            Sources = @('S14')
            Causes = @(
                @{ Id = 'dependency-missing'; Cause = 'An earlier step failed or found nothing, so this step had nothing to check.'
                   Confirm = @('Look at the findings above it for the first failure.')
                   Fix = @('Fix the first failure; this one then runs.') }
                @{ Id = 'switch'; Cause = 'A run option turned it off (-SkipNetwork, a missing opt-in switch).'
                   Confirm = @('Check how the run was started.')
                   Fix = @('Run with the option if you want the check.')
                   Signals = @(@{ When = 'SkipNetwork'; Weight = 40; Because = 'the run used -SkipNetwork' }) }
            ) }

        'OK' = @{
            Title = 'Nothing to fix'
            What = 'This result passed or is informational.'
            Sources = @('S14')
            Causes = @(
                @{ Id = 'none'; Cause = 'No problem was found by this check.'; Confirm = @('Nothing to confirm.'); Fix = @('No action needed.') }
            ) }

        'EXPECTED_OFFLINE' = @{
            Title = 'A component is offline by design'
            What = 'An offline root CA is switched off on purpose. Its certificate and CRL are published by hand, so it cannot answer a network check.'
            Sources = @('S14', 'S16')
            Causes = @(
                @{ Id = 'offline-root'; Cause = 'This is a standalone offline root, as recommended for a two-tier hierarchy.'
                   Confirm = @('Check that its CRL is still valid (see the offline root topics).')
                   Fix = @('Nothing to fix; keep a calendar entry for the next CRL ceremony.') }
            ) }

        'STALE_REFERENCE' = @{
            Title = 'Something refers to a server or object that no longer answers'
            What = 'A name, URL or AD object still points at something that seems retired. The reference is old data rather than live configuration, but it can still slow clients down or hide a real gap.'
            Sources = @('S33', 'S14')
            Causes = @(
                @{ Id = 'decommission-leftover'; Cause = 'A CA, web server or domain controller was removed without cleaning up its AD objects and URLs.'
                   Confirm = @('Check with the PKI owner that the server is really retired.')
                   Fix = @('Remove the leftover object or URL after confirming that no certificate that has not expired still needs it.') }
            ) }

        'STALE_DC_OBJECT' = @{
            Title = 'A server object of a removed domain controller is still in AD'
            What = 'A server object under the Sites container looks like a domain controller, but it has no NTDS Settings object or no DNS record, so it is a leftover. The tool does not count it as a live domain controller and never contacts it.'
            Sources = @('S42')
            Causes = @(
                @{ Id = 'incomplete-demotion'; Cause = 'A domain controller was removed by force, or its metadata cleanup was never completed.'
                   Confirm = @('repadmin /showrepl  (replication partners)', 'nltest /dclist:<DomainDnsName>')
                   Fix = @('Complete the metadata cleanup of the removed domain controller (the AD owner does this).') }
            ) }

        'CA_NOT_CERT_PUBLISHER' = @{
            Title = 'An Enterprise CA is not in the Cert Publishers group of a domain of the forest'
            What = 'The Cert Publishers group of each domain may write certificates to that domain''s users and computers. Setup adds a CA only to the group of its own domain, so a CA that issues certificates to another domain of the forest cannot store them there: the CA still issues them, but logs event 80 and the directory copy is missing.'
            Sources = @('S38')
            Causes = @(
                @{ Id = 'other-domain-never-added'; Cause = 'The CA serves a domain other than its own, and its computer account was never added to that domain''s Cert Publishers group (setup only does its own domain).'
                   Confirm = @('In the domain named in the finding: Get-ADGroupMember -Identity "Cert Publishers" -Server <a domain controller of that domain> (or Active Directory Users and Computers, Users container, Cert Publishers, Members).', 'On the CA host: look for event 80 (Microsoft-Windows-CertificationAuthority) when it issues a certificate to a user or computer of that domain.')
                   Fix = @('Add the CA''s computer account to the Cert Publishers group of that domain (a Domain Admin of that domain), then restart Certificate Services on the CA so it uses the new membership.') }
                @{ Id = 'removed-by-cleanup'; Cause = 'The CA was a member, and a group clean-up or a restricted-groups policy removed it.'
                   Confirm = @('Look at the group''s change history (directory service changes audit, event 5136 or 4729/4757 on a domain controller) and at any Group Policy "Restricted Groups" setting for Cert Publishers (gpresult /h on a domain controller).')
                   Fix = @('Add the CA again, and add it to the restricted-groups list so policy keeps it.') }
                @{ Id = 'nested-membership'; Cause = 'The CA is a member through a nested group, which this check does not expand (it reads direct members only).'
                   Confirm = @('Look at the groups that are members of Cert Publishers in that domain and whether one of them holds the CA.')
                   Fix = @('Nothing to fix if a nested group holds the CA; adding it directly makes the setting plain to read.') }
            ) }

        'STALE_CA_OBJECT' = @{
            Title = 'An Enterprise CA is registered in AD, but its host does not answer'
            What = 'The Enrollment Services object of a CA exists, but its host is proven not to exist any more (the DNS servers of its own domain, asked directly, have no record of it and the directory holds no computer account for it), or its host does not answer and every CA certificate has expired. The CA is probably decommissioned without cleanup.'
            Sources = @('S33', 'S12')
            Causes = @(
                @{ Id = 'decommissioned-ca'; ConfirmedBy = @('ca-host-retired'); Cause = 'The CA was shut down without removing its AD objects (Enrollment Services, AIA, CDP, KRA).'
                   Confirm = @('Confirm with the PKI owner that the CA is retired and that no valid certificate depends on its CRL.')
                   Fix = @('Follow the decommission steps: keep the CRL published until the last certificate expires, then remove the objects.')
                   Signals = @(@{ When = 'every CA certificate for it has expired'; Weight = 25; Because = 'every certificate of this CA has expired' }) }
                @{ Id = 'host-temporarily-down'; Cause = 'The CA host is down for a reason that is not permanent (maintenance, a network problem on the check path).'
                   Confirm = @('Test-NetConnection <CAHost> -Port 135 from the CA network.')
                   Fix = @('Bring the host back. A host that stays down is not proof that the CA is retired: confirm with the PKI owner.') }
            ) }

        # FINISH-1 A4 (AUDIT-6B A6B-01, ruling B4-16, D25): the failed lookup is a fact about the computer that ran the check. Not a leftover.
        'CA_HOST_NOT_RESOLVED_HERE' = @{
            Title = 'This computer cannot resolve the name of a CA host'
            What = 'An Enterprise CA is registered in AD and at least one of its CA certificates is valid, but the computer that ran the check could not resolve the name of the CA host. That is a fact about this computer and its DNS, not about the CA: a running CA looks exactly like this from a computer on another network or with a wrong DNS server. The tool calls a CA host gone only when the DNS servers of the host''s own domain, asked directly, have no record of it and the directory holds no computer account for it. The evidence says which of the two was missing.'
            Sources = @('S14', 'S55')
            Causes = @(
                @{ Id = 'this-computer-dns'; Cause = 'This computer uses a DNS server, a search suffix or a local name rule that does not know the CA host (another network, a VPN, split DNS, a hosts file or name-resolution policy entry).'
                   Confirm = @('Get-DnsClientServerAddress', 'Resolve-DnsName <CAHost> -DnsOnly -Server <DnsServerOfTheDomain>', 'Run the check from a computer that uses the DNS servers of the domain and compare.')
                   Fix = @('Point this computer at the DNS servers of the domain, or add a conditional forwarder for the zone on the DNS server it uses, then run the check again. Nothing on the CA or in the directory needs to change.')
                   Signals = @(@{ When = 'DNS servers resolve the host name'; Weight = 30; Because = 'the DNS servers of the domain, asked directly, resolve the name' }
                               @{ When = 'were not asked directly|no DNS server of the domain answered'; Weight = 30; Because = 'the DNS servers of the domain could not be asked from this computer' }) }
                @{ Id = 'host-record-missing'; Cause = 'The address record of the CA host is missing in DNS although the server exists (scavenging removed it, or the server did not register it).'
                   Confirm = @('Resolve-DnsName <CAHost> -DnsOnly -Server <DnsServerOfTheDomain>', 'On the CA host: ipconfig /all (its addresses and the DNS servers it uses).')
                   Fix = @('Register the record again from the CA host (ipconfig /registerdns), or create the A record in the zone. Clients cannot enroll until the name resolves.')
                   Signals = @(@{ When = 'still holds a computer account'; Weight = 25; Because = 'the directory still holds a computer account for the host' }) }
                @{ Id = 'ca-retired-not-proven'; ConfirmedBy = @('ca-host-retired'); Cause = 'The CA was retired and its directory objects were left. This run found no proof of that.'
                   Confirm = @('Ask the PKI owner whether the CA is retired.', 'Run the check where the DNS servers of the domain answer: only then can the tool tell a retired host from a lookup fault.')
                   Fix = @('Remove nothing because one computer could not resolve a name. If the PKI owner confirms the retirement, follow the decommission steps: keep the CRL published until the last certificate expires, then remove the objects.') }
            ) }

        'STALE_URL_REFERENCE' = @{
            Title = 'A URL in old certificates points at a host that does not answer'
            What = 'A CDP or AIA URL appears only in expired or historical CA certificates and its host does not answer. It is probably a leftover from an earlier design. The tool cannot see the certificates a CA issued, so it cannot say whether certificates that are still valid carry it.'
            Sources = @('S14', 'S33')
            Causes = @(
                @{ Id = 'old-design'; Cause = 'An earlier CA design used that host and it was retired.'
                   Confirm = @('Check which certificates carry the URL (the CA database, or a sample).')
                   Fix = @('If valid certificates still carry it, restore a working endpoint for it; otherwise nothing to do, and keep it off new certificates.') }
            ) }

        # BUILD-3 F4 (C3-20): the directory entries a retired CA leaves behind. Uninstalling a CA removes only its Enrollment Services object
        # (S55); the rest stays until someone removes it. Each topic: what the entry is for, when it may go, and how.
        'CA_LEFTOVER_AIA' = @{
            Title = 'The AIA object of a CA whose host does not answer'
            What = 'CN=<CA>,CN=AIA holds the CA certificate that clients download (through ldap:// AIA addresses) to build chains. It belongs to a CA whose host does not answer. While certificates that CA issued can still be valid it is needed; after that it is a leftover.'
            Sources = @('S55', 'S33')
            Causes = @(
                @{ Id = 'ca-retired-aia-kept'; ConfirmedBy = @('ca-host-retired'); Cause = 'The CA was retired (or its server removed) and its AIA object was left on purpose, for the certificates it issued, or forgotten.'
                   Confirm = @('Confirm with the PKI owner that the CA is retired.', 'Check the date in the evidence: until when certificates it issued can be valid (the issued-certificate inventory of the CA, if its database still exists, gives the real date).')
                   Fix = @('Keep it while certificates of the CA can still be valid. After that, export it and remove it: catalog fix script "Remove a leftover AIA object of a retired CA".')
                   Signals = @(@{ When = 'Every CA certificate of'; Weight = 20; Because = 'every CA certificate of the CA has expired' }) }
                @{ Id = 'host-temporarily-down'; Cause = 'The CA host is down for a reason that is not permanent, or this computer cannot reach it.'
                   Confirm = @('Test-NetConnection <CA host> -Port 135 from a computer on the CA''s network.')
                   Fix = @('Bring the host back; nothing in the directory needs to change.') }
            ) }

        'CA_LEFTOVER_CDP' = @{
            Title = 'The CDP object of a CA whose host does not answer'
            What = 'CN=<CA>,CN=<host>,CN=CDP holds the CRL that clients read through ldap:// CDP addresses. Its CA does not answer, so nobody publishes a new CRL there: when the CRL passes its next update, revocation checks of the CA''s certificates fail.'
            Sources = @('S55', 'S33')
            Causes = @(
                @{ Id = 'ca-retired-cdp-kept'; ConfirmedBy = @('ca-host-retired'); Cause = 'The CA was retired and its CDP object was left for the certificates it issued (correct while they are valid), or forgotten.'
                   Confirm = @('Confirm with the PKI owner that the CA is retired.', 'Read the CRL''s next update in the CRL finding of this CA, and compare it with the date until which its certificates can be valid (evidence).')
                   Fix = @('While its certificates can still be valid: make sure a final CRL with a long validity is published there (before the CA is removed). After that: export and remove the object, and its host container when it is empty (catalog fix script "Remove a leftover CDP object of a retired CA").')
                   Signals = @(@{ When = 'Every CA certificate of'; Weight = 20; Because = 'every CA certificate of the CA has expired' }) }
                @{ Id = 'host-temporarily-down'; Cause = 'The CA host is down for a reason that is not permanent, or this computer cannot reach it.'
                   Confirm = @('Test-NetConnection <CA host> -Port 135 from a computer on the CA''s network.')
                   Fix = @('Bring the host back; nothing in the directory needs to change.') }
            ) }

        'CA_LEFTOVER_KRA' = @{
            Title = 'The KRA object of a CA whose host does not answer'
            What = 'CN=<CA>,CN=KRA lists the key recovery agent certificates. Its CA does not answer, so there is no CA to recover keys from: the object is a leftover. Keys archived by that CA are in its database or backup, not in this object.'
            Sources = @('S55')
            Causes = @(
                @{ Id = 'ca-retired-kra-kept'; ConfirmedBy = @('ca-host-retired'); Cause = 'The CA was retired and its KRA object was not removed (uninstalling a CA does not remove it).'
                   Confirm = @('Confirm with the PKI owner that the CA is retired and that its database backup (with any archived keys) is kept where the key recovery policy says.')
                   Fix = @('Export and remove the object: catalog fix script "Remove a leftover KRA object of a retired CA".') }
                @{ Id = 'host-temporarily-down'; Cause = 'The CA host is down for a reason that is not permanent, or this computer cannot reach it.'
                   Confirm = @('Test-NetConnection <CA host> -Port 135 from a computer on the CA''s network.')
                   Fix = @('Bring the host back; nothing in the directory needs to change.') }
            ) }

        'CA_LEFTOVER_NTAUTH' = @{
            Title = 'NTAuth still trusts a CA whose host does not answer'
            What = 'Domain controllers accept smart card and certificate logon only from CAs in NTAuthCertificates. A CA whose host is gone is still trusted for logon there: anyone with a copy of its key (an old backup, a disk of a removed server) could issue logon certificates.'
            Sources = @('S55', 'S41', 'S24')
            Causes = @(
                @{ Id = 'ca-retired-ntauth-kept'; ConfirmedBy = @('ca-host-retired'); Cause = 'The CA was retired and its certificate was not removed from NTAuth (uninstalling a CA does not remove it).'
                   Confirm = @('Confirm with the PKI owner that the CA is retired and that nobody still signs in with certificates it issued (smart cards, Windows Hello for Business certificate trust, 802.1X).', 'certutil -viewstore -enterprise NTAuth lists what NTAuth trusts (read-only).')
                   Fix = @('Move users to logon certificates from the CA that stays, then remove only this certificate from NTAuth (export first): catalog fix script "Remove a retired CA''s certificate from NTAuth".')
                   Signals = @(@{ When = 'Every CA certificate of'; Weight = 10; Because = 'every CA certificate of the CA has expired' }) }
                @{ Id = 'host-temporarily-down'; Cause = 'The CA host is down for a reason that is not permanent, or this computer cannot reach it.'
                   Confirm = @('Test-NetConnection <CA host> -Port 135 from a computer on the CA''s network.')
                   Fix = @('Bring the host back; nothing in the directory needs to change.') }
            ) }

        'CA_LEFTOVER_ROOT' = @{
            Title = 'A root of a CA whose host does not answer is still trusted through AD'
            What = 'CN=<CA>,CN=Certification Authorities makes every computer of the forest trust the root. Its CA does not answer. Removing it is the last step of retiring a hierarchy, after every certificate under the root has expired or been replaced.'
            Sources = @('S55', 'S33')
            Causes = @(
                @{ Id = 'ca-retired-root-kept'; ConfirmedBy = @('ca-host-retired'); Cause = 'The root CA was retired (or its server removed) and its trusted-root entry was kept, on purpose for the certificates under it, or forgotten.'
                   Confirm = @('Confirm with the PKI owner that the root and every CA under it are retired, and that no valid certificate chains to it.', 'An offline root does not answer on purpose: in that case it is not a leftover.')
                   Fix = @('Remove it last, after every certificate under it has expired or been replaced (export the certificate first; the clean-up is the PKI owner''s guided step: certutil -dspublish removal is not offered as a script, because removing a root changes the trust of every computer of the forest).') }
                @{ Id = 'host-temporarily-down'; Cause = 'The CA host is down for a reason that is not permanent, or this computer cannot reach it.'
                   Confirm = @('Test-NetConnection <CA host> -Port 135 from a computer on the CA''s network.')
                   Fix = @('Bring the host back; nothing in the directory needs to change.') }
            ) }
}
