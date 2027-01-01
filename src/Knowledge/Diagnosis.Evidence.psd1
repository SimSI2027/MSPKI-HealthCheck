# What proves each cause of a finding, and what rules it out. DATA only: read with Import-PowerShellDataFile, never run.
# One entry for every topic of the Diagnosis.Topics files. "Look" is the one quick, read-only look that decides between the causes.
# Every cause has a list of two to four texts:
#   1. the evidence that proves it (no other cause of the topic would give the same evidence)
#   2. the evidence that rules it out
#   3. optional: how the run recognises the proof in its own finding (a regular expression). Without it, and without a ConfirmedBy on the
#      cause, this run does not read the proof, so the product never calls it the cause.
#   4. optional: how the run recognises that the cause is ruled out
# A cause leads as "the cause" only when its proof was read in this run and no other cause of the topic is proven too. In every other case the
# product says that several causes fit, lists them, and shows the look. tests/Fix5.FirstCause.Tests.ps1 walks this table.
@{
    # ---------------------------------------------------------------- Directory
    'CA_AUDIT_NOT_READ' = @{
        Look = 'On the CA host, as an administrator, open the properties of the CA in the Certification Authority console and look at the Auditing tab.'
        'value-refused' = @('The registry value AuditFilter on the CA host cannot be opened, or is not a number.', 'The value opens on the CA host and is a number.')
    }
    'CA_AUDIT_OFF' = @{
        Look = 'Ask the PKI owner whether the audit categories were ever chosen; the Security log of the CA host shows older CA events when auditing was on before.'
        'never-enabled' = @('The filter is empty and the Security log of the CA host never held a CA audit event.', 'The filter holds some categories, so somebody chose them.', '', 'covers only part')
        'reduced-for-volume' = @('The filter holds some categories and a change record names the ones that were turned off.', 'The filter is empty: nothing was chosen.', '', 'audit filter is not set|audit filter is 0')
        'rebuilt-ca' = @('The CA database or its server is younger than the CA certificate, and older logs show CA audit events.', 'The filter holds some categories, which a rebuilt CA does not have.', '', 'covers only part')
    }
    'CA_AUDIT_PARTLY_CHECKED' = @{
        Look = 'On the CA host, as an administrator, run: auditpol /get /subcategory:"Certification Services"'
        'policy-not-read' = @('The finding itself: the tool does not read that policy.', 'Nothing rules it out: the policy is never read.')
    }
    'CA_COM_CLASS_MISSING' = @{
        Look = 'Run the check in Windows PowerShell 5.1 on another domain computer: when it works there, this computer lacks the component.'
        'client-without-component' = @('The same check works on another computer with Windows PowerShell 5.1.', 'The same check fails on every computer.')
    }
    'CA_DB_NOT_READ' = @{
        Look = 'Read the reason in the finding: it names the one thing that was missing.'
        'reader-not-installed' = @('The database reader is not registered on this computer.', 'The reader was found and started.', 'not installed on this computer')
        'ca-did-not-answer' = @('The CA did not answer earlier in this run.', 'The CA answered in this run.', 'did not answer earlier')
        'skipnetwork' = @('The run was started without network reads.', 'The run made network reads.', 'SkipNetwork')
    }
    'CA_HOST_NOT_RESOLVED_HERE' = @{
        Look = 'Ask a DNS server of the domain directly (nslookup <CA host> <DNS server>): an answer means this computer asks the wrong servers; "no such name" with a computer account that still exists means the record is missing.'
        'this-computer-dns' = @('The DNS servers of the domain, asked directly, resolve the name, and this computer does not.', 'The DNS servers of the domain say that the name does not exist.', 'asked directly, resolve the name|DNS servers resolve the host name', 'asked directly, say that the name')
        'host-record-missing' = @('The DNS servers of the domain say that the name does not exist, and the directory still holds the computer account.', 'The DNS servers of the domain resolve the name.', '(?s)(?=.*asked directly, say that the name)(?=.*still holds a computer account)', 'asked directly, resolve the name|DNS servers resolve the host name')
        'ca-retired-not-proven' = @('The DNS name and the computer account are both gone.', 'The directory still holds a computer account for the host, or the name resolves.', '', 'still holds a computer account|asked directly, resolve the name|DNS servers resolve the host name')
    }
    'CA_KBR_FLAG_MISSING' = @{
        Look = 'Ask the PKI owner whether key-based renewal is still used; the request log of the enrollment web service shows whether clients still renew through it.'
        'flag-reset' = @('The published service answers, and the flag is not set on the CA.', 'The published service no longer answers.')
        'kbr-retired' = @('Nobody renews through the address, and the service was retired on purpose.', 'The service still answers.', '', 'the key-based-renewal service \S+ answered in this run')
    }
    'CA_LEFTOVER_AIA' = @{
        Look = 'Ask whether the server of this CA still exists (its virtual machine, its computer account): only then is "down for now" possible.'
        'ca-retired-aia-kept' = @('The server of the CA no longer exists: no computer account and no DNS name.', 'The server still exists.')
        'host-temporarily-down' = @('The server exists and is switched off or cut off from this computer.', 'The server no longer exists.')
    }
    'CA_LEFTOVER_CDP' = @{
        Look = 'Ask whether the server of this CA still exists (its virtual machine, its computer account): only then is "down for now" possible.'
        'ca-retired-cdp-kept' = @('The server of the CA no longer exists: no computer account and no DNS name.', 'The server still exists.')
        'host-temporarily-down' = @('The server exists and is switched off or cut off from this computer.', 'The server no longer exists.')
    }
    'CA_LEFTOVER_KRA' = @{
        Look = 'Ask whether the server of this CA still exists (its virtual machine, its computer account): only then is "down for now" possible.'
        'ca-retired-kra-kept' = @('The server of the CA no longer exists: no computer account and no DNS name.', 'The server still exists.')
        'host-temporarily-down' = @('The server exists and is switched off or cut off from this computer.', 'The server no longer exists.')
    }
    'CA_LEFTOVER_NTAUTH' = @{
        Look = 'Ask whether the server of this CA still exists (its virtual machine, its computer account): only then is "down for now" possible.'
        'ca-retired-ntauth-kept' = @('The server of the CA no longer exists: no computer account and no DNS name.', 'The server still exists.')
        'host-temporarily-down' = @('The server exists and is switched off or cut off from this computer.', 'The server no longer exists.')
    }
    'CA_LEFTOVER_ROOT' = @{
        Look = 'Ask whether the server of this CA still exists (its virtual machine, its computer account): only then is "down for now" possible.'
        'ca-retired-root-kept' = @('The server of the CA no longer exists: no computer account and no DNS name.', 'The server still exists.')
        'host-temporarily-down' = @('The server exists and is switched off or cut off from this computer.', 'The server no longer exists.')
    }
    'CA_NAME_NOT_ON_HOST' = @{
        Look = 'On the host named in the finding run certutil -getreg CA\Active: it prints the name of the CA that lives there now, or an error when there is none.'
        'ca-renamed-or-rebuilt' = @('The host runs a CA with another name.', 'The host runs no CA at all.')
        'wrong-host-in-ad' = @('The host runs no CA, and the CA of this name runs on another server.', 'The host runs a CA with another name.')
    }
    'CA_NO_ANSWER' = @{
        Look = 'On the CA host look at the service "Active Directory Certificate Services" (Get-Service CertSvc). Stopped: that is the cause. Running: ask the CA from another computer with certutil -ping -config "<host>\<CA>"; an answer there points to this computer, its account or its path.'
        'certsvc-not-running' = @('The service is stopped on the CA host, or a CRL of this CA was not renewed on time.', 'The service is running and the CRLs are current.', '(?m)^Evidence: Linked:.*past its next-publish time|(?m)^Evidence: Linked: a CRL of this CA has expired')
        'dcom-refused' = @('The service runs, and an administrator gets an answer from the same computer.', 'The service is stopped, or an administrator gets no answer either.')
        'port-reset' = @('The service runs, and the CA answers from another network.', 'The CA answers from no computer at all.')
        'dcom-hardening' = @('The System log of the CA host holds event 10036, 10037 or 10038 at the time of the check.', 'The System log of the CA host holds no such event.')
    }
    'CA_NO_HOSTNAME' = @{
        Look = 'Open the Enrollment Services object in the Public Key Services view of the directory and look at its host name and its date of change.'
        'damaged-object' = @('The object exists and its host name is empty.', 'The object holds a host name.')
    }
    'CA_NOT_CERT_PUBLISHER' = @{
        Look = 'Look at the members of the Cert Publishers group of that domain, nested groups included; the change date of the group tells whether somebody removed the CA.'
        'other-domain-never-added' = @('The group belongs to another domain than the CA, and the CA was never a member.', 'The CA was a member before.')
        'removed-by-cleanup' = @('An older export or the audit log shows that the CA was a member.', 'The CA was never a member.')
        'nested-membership' = @('A group that is a member of Cert Publishers holds the computer account of the CA.', 'Cert Publishers holds no other group.', '', 'Nested membership ruled out')
    }
    'CA_SERVICE_STOPPED' = @{
        Look = 'On the CA host open the System log, source Service Control Manager, and the Application log, source CertificationAuthority: the newest entry says who stopped the service or why it refused to start.'
        'stopped-by-hand' = @('The service ended with exit code 0: a normal stop.', 'The service ended with an error of its own.', 'stopped with exit code (0 \(a normal stop\)|1077\b)', 'service-specific exit code 0x|stopped with exit code (?!0 \(a normal stop\)|1077\b)\d')
        'startup-revocation' = @('The exit code of the service is the one for "the revocation server is offline" or "no revocation check".', 'The service ended normally, or its CA is a root.', 'service-specific exit code 0x8009201[23]', 'stopped with exit code (?!1066\b)\d|service-specific exit code 0x(?!8009201[23])|is a root CA: its certificate on the Enrollment Services object is self-signed')
        'key-or-database' = @('The exit code of the service names a missing file or folder, a database error or a missing key.', 'The service ended normally, or with the error of the revocation check.', 'stopped with exit code (2|3|21|112)\b|service-specific exit code 0x(C8000[0-9A-F]{3}|FFFF[0-9A-F]{4}|8009001[69]|8009000D|8007000[23]|80070015|80070070)', 'stopped with exit code (0 \(a normal stop\)|1077\b)|service-specific exit code 0x8009201[23]')
        'ca-cert-expired' = @('The certificate of the CA has expired.', 'The certificate of the CA is still valid.', '(?m)^Evidence: Linked:.*CA certificate.*expired')
    }
    'CA_SETTINGS_NEEDS_RIGHTS' = @{
        Look = 'Run the check as a member of the local Administrators group of the CA host: when it reads the settings then, only the account was missing the right.'
        'normal-user' = @('The account is not a local administrator of the CA host.', 'The account is a local administrator of the CA host.')
        'admin-without-remote-rights' = @('The account is a local administrator of the CA host and is still refused.', 'The account is not a local administrator of the CA host.')
    }
    'CA_SETTINGS_NOT_READ' = @{
        Look = 'From this computer run Test-WSMan <CA host>: an answer means that remote management works and the name or the sign-in is the problem; no answer means that it is turned off or blocked.'
        'winrm-closed' = @('Port 5985 of the CA host does not answer from this computer although the name resolves.', 'Port 5985 answers, or the name does not resolve.', '', 'does not resolve|cannot be resolved|could not be resolved|No such host')
        'name-or-kerberos' = @('The host name does not resolve on this computer.', 'The name resolves and the sign-in works.', 'does not resolve|cannot be resolved|could not be resolved|No such host')
    }
    'CA_URLS_NOT_JUDGED' = @{
        Look = 'Open the finding about the CA itself: it says why the CA could not be read.'
        'ca-not-read' = @('Another finding of this run says that the CA was not read.', 'The CA was read in this run.')
    }
    'CERT_PUBLISHERS_NOT_CHECKED' = @{
        Look = 'Search the directory for the computer account of the CA server: no account means a retired server, an account with another DNS name means a renamed one.'
        'ca-host-gone' = @('No computer account of that server exists.', 'The server still has its computer account.')
        'host-name-differs' = @('The computer account exists with another DNS host name.', 'No computer account of that server exists.')
    }
    'CLOCK_SKEW' = @{
        Look = 'On the server with the wrong time run w32tm /query /source and w32tm /query /status: the source it names decides (a domain controller, a manual source, the clock of the virtual machine, or none).'
        'time-source' = @('The time service names a manual source, its own clock, or does not run.', 'The time service names a domain controller and is in step with it.')
        'vm-time-sync' = @('The time service names the virtual machine host as its source.', 'The server is a physical computer, or the source is a domain controller.')
        'wrong-timezone' = @('The clock on the wall is right and the time zone is wrong, or the difference is a whole number of hours.', 'The difference is not a whole number of hours.')
    }
    'DC_NOT_FOUND' = @{
        Look = 'Run nltest /dsgetdc:<domain> on this computer, then ipconfig /all: no network of the organisation, or DNS servers that are not the ones of the domain, decide it.'
        'off-network' = @('This computer has no address in a network of the organisation.', 'Other servers of the domain answer from this computer.')
        'dns-not-ad' = @('The computer is on the network, and its DNS servers do not know the records of the domain.', 'The DNS servers answer the question for the domain controllers.')
        'not-joined' = @('The computer is a member of a workgroup.', 'The computer is a member of a domain.')
    }
    'DIRECTORY_ERROR' = @{
        Look = 'Read the error text in the evidence: a referral names another server; "no such object" and "insufficient access" name the other two.'
        'referral' = @('The error is a referral to another server or domain.', 'The error is not a referral.', '202B|referral')
        'object-or-attribute' = @('The error is "no such object", or the object lacks the attribute.', 'The error is a referral or a refusal.', '', '202B|referral')
        'insufficient-access' = @('The error is "insufficient access", and another account can read the object.', 'The error is a referral or "no such object".', '', '202B|referral')
    }
    'DIRECTORY_UNAVAILABLE' = @{
        Look = 'Run nltest /dsgetdc:<domain> /force, then Test-NetConnection <domain controller> -Port 389: a refused or silent port on a server that answers otherwise points to a firewall; no server at all points to this computer or its network.'
        'not-on-network' = @('No server of the organisation answers from this computer.', 'Other servers of the domain answer from this computer.')
        'dc-down-or-stale' = @('Another domain controller answers from this computer.', 'No domain controller answers from this computer.')
        'firewall-ldap' = @('The domain controller answers on other ports and not on the directory ports.', 'The directory ports answer.')
    }
    'EXPECTED_OFFLINE' = @{
        Look = 'Ask the PKI owner whether this root is kept switched off on purpose.'
        'offline-root' = @('The PKI owner keeps this root switched off by design.', 'The CA is an Enterprise CA, or it issues every day.')
    }
    'CA_SERVICE_PAUSED' = @{
        Look = 'Run Get-Service CertSvc on the CA host: Paused is the whole cause, and Resume in the Services console ends it.'
        'paused' = @('The service manager of the CA host shows the service as paused.', 'The service manager shows it as running or stopped.', 'Service CertSvc on \S+: Paused')
    }
    'CA_REQUEST_HANDLING' = @{
        Look = 'In the CA console open the properties of the CA, Policy Module, Properties, Request Handling: the choice there is the cause. Then ask the PKI owner whether it is wanted.'
        'holds-all' = @('The request handling of the CA is set to pending.', 'The request handling is set to refuse, or follows the template.', 'RequestDisposition: 0x[0-9A-F]+ \(the CA holds every request')
        'refuses-all' = @('The request handling of the CA is set to deny.', 'The request handling is set to pending, or follows the template.', 'RequestDisposition: 0x[0-9A-F]+ \(the CA refuses every request')
    }
    'TEMPLATE_NOBODY_ENROLLS' = @{
        Look = 'Open the Security tab of the template: no entry has Enroll ticked. Then decide: give the right to a group, or take the template off the CA.'
        'no-enroll-entry' = @('The access list of the template has no entry that grants Enroll.', 'An entry of the access list grants Enroll.', 'none of them grants Enroll')
    }
    'NAME_DEAD_ADDRESS' = @{
        Look = 'Ask who owns the address that does not answer: look it up in the DNS console and try another port of it (Test-NetConnection <Address> -Port 445). Nobody owns it: delete its record. A server answers there: its web site or its firewall is the cause.'
        'old-record' = @('No server in use has this address any more.', 'A computer answered at this address.', '', 'the computer there refused the connection')
        'server-off' = @('The address belongs to a server in use, and that server answers on no port.', 'A computer answered at this address.', '', 'the computer there refused the connection')
        'web-service-off' = @('The server answers on other ports, and its web site is stopped or has no binding for this address.', 'The server answers on no port.')
        'firewall-one' = @('The server answers on other ports, and a rule blocks this one.', 'No rule of the server or on the way blocks this port.')
    }
    'CA_REFUSES_REQUESTS' = @{
        Look = 'On the CA host run certutil -getreg CA\InterfaceFlags: is IF_NOREMOTEICERTREQUEST in the list? Yes: that is the cause. No: look at the Security tab of the CA.'
        'no-remote-requests' = @('The interface flags of the CA hold IF_NOREMOTEICERTREQUEST.', 'The interface flags do not hold it.', 'hold IF_NOREMOTEICERTREQUEST \(0x2\): the CA refuses', 'do not hold IF_NOREMOTEICERTREQUEST')
        'no-request-right' = @('The Security tab of the CA gives the account no Request Certificates right, or denies it.', 'The account has that right on the CA.')
    }
    'NDES_NO_SCEP_ANSWER' = @{
        Look = 'On the NDES server run certutil -ping -config "<CAHost>\<CAName>" for its CA. No answer: NDES cannot reach its CA. An answer: the NDES application itself hangs, and its Application log says why.'
        'ca-not-reachable-from-ndes' = @('The CA does not answer on the NDES server.', 'The CA answers on the NDES server.')
        'application-hangs' = @('The CA answers on the NDES server, and the SCEP address still does not.', 'The SCEP address answers on the server itself.')
    }
    'INTERNAL_ERROR' = @{
        Look = 'Run the check again on another computer: the same error there points to a defect of the tool, no error there points to this computer.'
        'tool-bug' = @('The same error comes back on another computer with the same PKI.', 'The error is seen on this computer only.')
        'environment' = @('The error is seen on this computer only.', 'The same error comes back on another computer.')
    }
    'ISSUED_READ_DENIED' = @{
        Look = 'Look at the Security tab of the CA: the account, or one of its groups, needs Read there.'
        'no-read-permission' = @('The Security tab of the CA gives the account no Read.', 'The account has Read there.')
    }
    'ISSUED_TRUNCATED' = @{
        Look = 'Compare the number of rows in the finding with the number of issued certificates in the CA console.'
        'large-database' = @('The CA holds more issued certificates than the limit of this run.', 'The CA holds fewer certificates than the limit.')
    }
    'ISSUED_VIEW_MISSING' = @{
        Look = 'Run the check on a computer that has the AD CS management tools.'
        'management-tools-absent' = @('The check reads the certificates on a computer that has the tools.', 'The tools are installed on this computer.')
    }
    'LOCAL_ROOT_SETTINGS_NOT_READ' = @{
        Look = 'Start the tool again on this computer from a window that was opened with "Run as administrator".'
        'not-elevated' = @('The same read works from an administrator window.', 'The window already runs as administrator.')
        'local-read-failed' = @('The same read fails from an administrator window too.', 'The same read works from an administrator window.')
    }
    'NETWORK_PATH_FAIL' = @{
        Look = 'Run nslookup <host> on this computer: no address means a name problem; an address means that the ports for file sharing or remote calls are closed.'
        'name-resolution' = @('The name does not resolve on this computer.', 'The name resolves on this computer.')
        'smb-or-rpc-blocked' = @('The name resolves, and ports 445 and 135 of the host do not answer.', 'The name does not resolve.')
    }
    'NOT_APPLICABLE' = @{
        Look = 'Read the finding: it names the step or the option that left nothing to check.'
        'dependency-missing' = @('An earlier finding of this run names the step that failed.', 'All earlier steps worked.', '', 'SkipNetwork')
        'switch' = @('A run option turned the check off.', 'The run used no such option.', 'SkipNetwork')
    }
    'NOT_CONFIGURED' = @{
        Look = 'Ask the PKI owner whether anything in this environment needs it.'
        'not-used' = @('The PKI owner says that nothing needs it.', 'A client, a service or a design document needs it.')
        'forgotten' = @('A client, a service or a design document needs it.', 'The PKI owner says that nothing needs it.')
    }
    'NOT_DISCOVERED' = @{
        Look = 'Ask the PKI owner whether it exists. When it does, the place that should name it (the directory, a certificate) has a gap.'
        'not-present' = @('The PKI owner says that it does not exist.', 'It is known to exist.')
        'no-reference' = @('It exists, and neither the directory nor a certificate names it.', 'The directory or a certificate names it.')
        'access' = @('Another account or a computer in another network finds it.', 'Every account finds nothing.')
    }
    'OK' = @{
        Look = 'Nothing to look at.'
        'none' = @('The check passed.', 'The check found a problem.')
    }
    'PERMISSION_DENIED' = @{
        Look = 'Run the check with an account that has the right named in the finding: when it reads the data then, only the right was missing.'
        'standard-user' = @('The account is an ordinary domain user, and the read needs an administrator.', 'The account is an administrator of the host.')
        'object-acl' = @('Other objects of the same kind can be read with this account.', 'No object of this kind can be read with this account.')
        'remote-host-policy' = @('An administrator of that host is refused too.', 'An administrator of that host can read it.')
    }
    'RPC_ACCESS_DENIED' = @{
        Look = 'On the CA host open dcomcnfg, My Computer, COM Security, Edit Limits (both buttons): is the group "Certificate Service DCOM Access" in the list? Missing there is the first cause; present there leaves the group itself, the policies and the security of the CA.'
        'com-security-limits' = @('The group is missing in one of the two "Edit Limits" lists.', 'The group is in both lists with all rights.')
        'dcom-access-group' = @('The local group exists and does not hold Authenticated Users.', 'The group holds Authenticated Users.')
        'user-rights-gpo' = @('The Security log of the CA host shows that the network sign-in of the account was refused, or arrived as anonymous.', 'The Security log shows a network sign-in of the account at that time.', 'ANONYMOUS LOGON')
        'users-group' = @('The local Users group of the CA host lost its default members.', 'The local Users group holds its default members.')
        'ca-security' = @('The Security tab of the CA gives the account neither Read nor Request.', 'The Security tab gives Authenticated Users the right to request.')
        'enabledcom-or-rpc-policy' = @('The value EnableDCOM on the CA host is N, or the policy for unauthenticated clients is set.', 'EnableDCOM is Y and the policy is not set.')
    }
    'RPC_NO_ANSWER' = @{
        Look = 'On the CA host look at the service (Get-Service CertSvc). Stopped: that is the cause. Running: ask from a computer in the network of the CA with certutil -ping; an answer there means that a firewall blocks the dynamic ports on the way.'
        'dynamic-ports-blocked' = @('The service runs, and the CA answers from a computer in its own network.', 'The CA answers from no computer.')
        'certsvc-stopped' = @('The service is stopped or still starting.', 'The service is running.', '', 'Certificate Services runs on the CA host')
        'dcom-hardening' = @('The System log of the CA host holds event 10036, 10037 or 10038 at the time of the check.', 'The System log of the CA host holds no such event.')
    }
    'STALE_CA_OBJECT' = @{
        Look = 'Ask whether the server of this CA still exists (its virtual machine, its computer account). Only a server that is gone makes this a leftover.'
        'decommissioned-ca' = @('The DNS servers of the domain say that the name does not exist, and no computer account is left.', 'The server still exists.')
        'host-temporarily-down' = @('The server exists and is switched off or cut off from this computer.', 'The server no longer exists.')
    }
    'STALE_DC_OBJECT' = @{
        Look = 'Ask whether that domain controller still exists; repadmin /showrepl on another domain controller shows whether it still replicates.'
        'incomplete-demotion' = @('The server no longer exists as a domain controller.', 'The server still replicates.')
    }
    'STALE_REFERENCE' = @{
        Look = 'Ask whether the server that is named still exists.'
        'decommission-leftover' = @('The server no longer exists.', 'The server exists and is only down.')
    }
    'STALE_URL_REFERENCE' = @{
        Look = 'Ask whether the host in the address was ever replaced, and whether valid certificates still name it.'
        'old-design' = @('The host was retired and newer certificates name another one.', 'The newest certificates still name this host.')
    }
    'UNSUPPORTED' = @{
        Look = 'Run the check on the server itself, or on a newer Windows, as the finding says.'
        'environment' = @('The same check works on a computer that has the component.', 'The component is present on this computer.')
        'remote-not-possible' = @('The same check works when it runs on that server itself.', 'The check was made on this computer, not on another one.')
    }

    # ---------------------------------------------------------------- Network
    'CONTENT_MISMATCH' = @{
        Look = 'Open the file at the address and read its issuer: the name of another CA means a wrong or overwritten file; the right name with an older key means that the new file was not published.'
        'renewal-not-published' = @('The file belongs to the same CA and to its earlier key.', 'The file belongs to another CA.', '', 'is issued by .*, not by the expected CA')
        'other-ca-file' = @('The file at the address is issued by another CA.', 'The file is issued by the expected CA.', 'is issued by .*, not by the expected CA')
        'shared-path' = @('The publication settings of two CAs lead to the same file name.', 'Only one CA writes to that file name.')
    }
    'CRL_KIND_SWAPPED' = @{
        Look = 'On the CA host run: certutil -getreg CA\CRLPublicationURLs. A file name without %9 before .crl: the CA writes both CRLs to one name. All names have it: a copy job or a person stored the file under the wrong name.'
        'one-name-for-both' = @('A publication address of the CA has no %9 in its file name.', 'Every publication address of the CA has %9 in its file name.')
        'copied-to-wrong-name' = @('Every publication address of the CA has %9 in its file name, and the web folder still holds the wrong file under that name.', 'The folder of the CA itself holds the same wrong file under that name.')
    }
    'CONTENT_WRONG_TYPE' = @{
        Look = 'Open the file at the address in a text editor: readable markup is a web page; text that begins with "-----BEGIN" is a copy saved as text; an empty or short file is a damaged copy.'
        'text-copy' = @('The file is Base64 text.', 'The file is binary, or it is a web page.', 'the file is Base64 text', 'the answer is a web page|the file is cut off|the file is empty')
        'error-page' = @('The answer is a web page.', 'The answer is not a web page.', 'the answer is a web page', 'the file is (Base64 text|cut off|empty)')
        'file-damaged' = @('The file is empty or shorter than its own first bytes say.', 'The file is complete.', 'the file is cut off|the file is empty', 'the file is Base64 text|the answer is a web page')
        'ad-attribute-wrong' = @('The unreadable value was read from an object in the directory.', 'The value came from a web address.', 'Category=ADContainer|AD:')
    }
    'DNS_NO_ANSWER' = @{
        Look = 'Read the name letter by letter first, then ask a DNS server of the domain directly (nslookup <name> <DNS server>). An answer there: this computer asks the wrong servers. No such name and the name is right: the record is missing. The name is wrong: the address was mistyped or is old.'
        'no-record' = @('The DNS servers of the zone say that the name does not exist, and a server of that name is in use.', 'The DNS servers of the zone resolve the name.', '', 'asked directly, resolve the name')
        'wrong-dns-server' = @('The DNS servers of the domain, asked directly, resolve the name, and this computer does not.', 'The DNS servers of the domain say that the name does not exist.', 'asked directly, resolve the name', 'say that the name \S+ does not exist')
        'typo-or-stale-url' = @('No server of that name was ever in use, and a name that differs by a few letters works.', 'The DNS servers of the zone resolve the name.', '', 'asked directly, resolve the name')
    }
    'HTTP_AUTH_REFUSED' = @{
        Look = 'On the web server open the newest IIS log and find the request: 401.2 and 401.3 are sign-in and file rights, 403.4 is "SSL required", 403.6 an address rule; no line at all means that something in front of the server answered.'
        'anonymous-blocked' = @('The IIS log shows 401.2, 401.3 or 403.14 for the request.', 'The IIS log shows 403.4, or has no line for the request.')
        'ssl-required' = @('The IIS log shows 403.4 or 403.7, or the same address works with https.', 'The answer is 401.', '', 'Category=(CRL|AIA|CDP)[\s\S]*HTTP 401')
        'proxy-or-waf' = @('The IIS log has no line for the request, although the client got the answer.', 'The IIS log has a line for the request.')
    }
    'HTTP_BAD_REQUEST' = @{
        Look = 'Copy the address from the finding and read it: a plus sign, a space or a leftover such as %3 decides it.'
        'double-escaping' = @('The address holds a plus sign, and the same file under a name without it works.', 'The address holds no plus sign.')
        'bad-url' = @('The address holds a space, a typing error or an unfilled placeholder.', 'The address is well formed.')
    }
    'HTTP_CONTENT_LABEL' = @{
        Look = 'On the web server look at "MIME Types" of the publication folder; then compare the Server header of the answer with that server.'
        'mime-map-changed' = @('IIS itself sent the file with another type: its MIME list for the site or the folder says so.', 'The MIME list holds the standard type, or another product sent the answer.')
        'base64-copied' = @('The file itself is text (Base64) and not binary.', 'The file is binary.', 'is Base64 text, not DER')
        'other-server' = @('The answer carries the Server header of another product, or the IIS log has no line for the request.', 'The answer came from IIS itself.', '', 'Server header: Microsoft-IIS')
    }
    'HTTP_NOT_FOUND' = @{
        Look = 'On the web server look into the folder of the address: is a file with exactly this name there? Not there: it was not published, or has another name. There: IIS refuses it, and its log names the reason (404.11 double escaping, 404.3 unknown file type); no line in the log at all means that no site of it serves this host name.'
        'not-published' = @('IIS says that the file does not exist (404.0) while the same folder serves another file of this CA.', 'The file is in the folder.', '', 'IIS substatus: 404\.(?!0(?![0-9]))\d+')
        'double-escaping' = @('IIS names 404.11: it refused the plus sign in the file name.', 'The name holds no plus sign, or IIS names another reason.', '', 'IIS substatus: 404\.(?!11)\d+')
        'name-mismatch' = @('The folder holds the file under a slightly different name.', 'The name in the address is the one that Windows gives the file.', '', 'IIS substatus: 404\.(?!0(?![0-9]))\d+|The file name in the address is the one that Windows gives')
        'type-not-known' = @('IIS names 404.3: it does not know the file type.', 'IIS names another reason, or the same folder serves another file of this type.', 'IIS substatus: 404\.3(?![0-9])', 'IIS substatus: 404\.(?!3(?![0-9]))\d+')
        'wrong-virtual-dir' = @('The server or the folder of the address is not the one the CA publishes to.', 'The same folder serves other files of this CA.', '', 'The same folder served another file|IIS substatus: 404\.(3|11)(?![0-9])')
    }
    'HTTP_OTHER' = @{
        Look = 'Read the status number in the finding: 503 is a stopped pool or site, 405 and 410 are an answer about this one address.'
        'service-unavailable' = @('The answer is HTTP 503.', 'The answer has another number.', '\bHTTP 503\b')
        'method-or-gone' = @('The answer is HTTP 405 or 410.', 'The answer has another number.', '\bHTTP (405|410)\b')
    }
    'HTTP_REDIRECT' = @{
        Look = 'Read the address that the redirect leads to: the same address with https, a sign-in page, or another server. Another server: ask DNS for its name; no answer means that the redirect was left behind and the server is gone.'
        'http-to-https' = @('The target is the same host and path with https.', 'The target is another host or page, or is itself plain HTTP.', 'http://(\S+?)[\s,][\s\S]*?redirects to https://\1[\s,;]|redirects to https://(\S+?),[\s\S]*?http://\2(?!\S)', 'redirects to http://')
        'redirect-loop' = @('The redirect leads to an address that redirects again, without an end.', 'The last address answers.', 'More than \d+ redirect')
        'moved-content' = @('The target is the same file name on another server, over plain HTTP.', 'The target is the same address with https.', 'https?://([^/\s]+)/\S*?([^/\s]+\.(?:crl|crt|cer|p7c)) answers HTTP \d+ and redirects to http://(?!\1/)\S*/\2[\s,;]', 'http://(\S+?)[\s,][\s\S]*?redirects to https://\1[\s,;]')
        'sign-in-page' = @('The target is a sign-in page.', 'The target is a file.', '', 'redirects to \S+\.(?:crl|crt|cer|p7c)[\s,;]')
    }
    'HTTP_SERVER_ERROR' = @{
        Look = 'Open the address in a browser on the web server itself: IIS then shows the detailed error with its number (500.19 is a broken web.config, 503 a stopped pool). For a service, the Application log of that server names the reason.'
        'app-pool-identity' = @('The Application log of the server names a refused access of the pool account.', 'The address is a plain file, or the pool account can read everything it needs.', '', 'Category=(CRL|AIA|CDP)')
        'role-half-installed' = @('The role service is installed, and its configuration was never finished.', 'The address is a plain file, or the role answered correctly before.', '', 'Category=(CRL|AIA|CDP)')
        'expired-or-broken-cert' = @('The Application log names a certificate that is expired, revoked or has no usable key.', 'The address is a plain file, or all certificates of the service are valid.', '', 'Category=(CRL|AIA|CDP)')
        'folder-configuration' = @('IIS names 500.19: it cannot read the web.config.', 'The address belongs to a service and not to a file, or IIS names another number.', '\b500\.19\b')
        'service-unavailable' = @('The answer is HTTP 503.', 'The answer is HTTP 500.', '\bHTTP 503\b', '\bHTTP 500\b')
    }
    'NETWORK_TIMEOUT' = @{
        Look = 'Look whether the server is on (its console), then test the port on the server itself (Test-NetConnection localhost -Port <port>). Off: switched off. The port answers there but not here: a firewall. No answer there: the service or the site is stopped.'
        'firewall-drop' = @('The service behind the port runs, and the port does not answer from this computer.', 'The port does not answer on the server itself either, or the connection was made.', 'Certificate Services runs on the CA host', 'TcpStatus=Pass')
        'slow-server' = @('The connection was made, and the answer did not come in time.', 'No connection was made.', 'TcpStatus=Pass', 'No TCP connection within|TcpStatus=Timeout')
        'host-off' = @('The server is switched off or no longer has this address.', 'Another port of the server answered in this run.', '', 'accepted a connection in this run|Certificate Services runs on the CA host|TcpStatus=Pass')
        'dns-slow' = @('No DNS server answered the question for the name in time.', 'The name was resolved.', 'No DNS answer within|DnsStatus=Timeout', 'DnsStatus=Pass')
        'web-stopped' = @('The state of the web service or the web site was read on the server and is "stopped".', 'The web service and the web site are started.', 'the web service \(W3SVC\) is (?!Running)|the web site that binds [^\n]*'' is Stopped', 'the web site that binds [^\n]*'' is Started|TcpStatus=Pass')
    }
    'NO_ADDRESS_WORKS' = @{
        Look = 'Open the finding of the first address in the list: it says why that address failed. Repair one address and clients work again.'
        'object-expired' = @('An address of the list answered with an object that has expired.', 'No address answered with an expired object.', 'Linked: the address in place \d+ fails because of its own finding \S+ \(OBJECT_EXPIRED\)')
        'address-down' = @('An address of the list did not answer, or has no file.', 'Every address answered with a file.', 'Linked: the address in place \d+ fails because of its own finding \S+ \((DNS_FAIL|TCP_FAIL|TIMEOUT|HTTP_\w+|RETRIEVAL_FAIL|DIRECTORY_\w+|NETWORK_PATH_FAIL|TLS_\w+)\)')
        'wrong-object' = @('An address of the list answered with something that clients reject.', 'Every address that answered gave the right kind of object.', 'Linked: the address in place \d+ fails because of its own finding \S+ \((CONTENT_\w+|SIGNATURE_INVALID|SIZE_LIMIT)\)')
    }
    'PKI_HOST_SILENT' = @{
        Look = 'Look at the server itself (its console, or the list of virtual machines). Off or hanging: switch it on. Running: test it from a computer in its own network; an answer there means that something blocks the way from here.'
        'host-off' = @('The console shows that the server is off, hangs or has no network.', 'The server answers from a computer in its own network.')
        'path-filtered' = @('The server answers from a computer in its own network.', 'The server answers from no computer.')
        'host-gone' = @('The server was retired or has another address now.', 'The server still exists with this address.')
    }
    'RETRIEVAL_FAIL' = @{
        Look = 'Repeat the read from another computer and with another account: what changes the result names the cause.'
        'network-path' = @('The same read works from another network.', 'The same read fails from every network.')
        'service-state' = @('The service on the other side is stopped, or the same read works a few minutes later.', 'The service runs the whole time.')
        'permissions' = @('The same read works with another account from the same computer.', 'The same read fails with every account.')
    }
    'RETRIEVAL_ORDER' = @{
        Look = 'Look at the finding of the first address in the list: is that address meant to work at all? If yes, repair it; if no, take it off the CA and off new certificates.'
        'dead-url-first' = @('The first address was given up on purpose or never worked.', 'The first address worked until now.')
        'ldap-from-outside' = @('The first address is LDAP and it failed.', 'The first address is not LDAP.', '', 'Evidence: 1\. https?://')
        'first-url-broken' = @('The first address is the main web address and worked until now.', 'The first address was given up, or is LDAP.', '', 'Evidence: 1\. ldaps?://')
    }
    'SIZE_LIMIT' = @{
        Look = 'Compare the size at the address with the size of the CRL file on the CA host.'
        'not-the-file' = @('The answer is not a CRL or a certificate at all.', 'The file on the CA host has the same size.')
        'huge-crl' = @('The CRL on the CA host is as large.', 'The CRL on the CA host is small.')
    }
    'TCP_UNREACHABLE' = @{
        Look = 'On the server test the port itself (Test-NetConnection localhost -Port <port>). It answers there: a firewall is in the way. It does not: the service or the site is stopped. The server itself is off: that is the cause.'
        'service-stopped' = @('The server refused the connection: it is on, and nothing listens on the port.', 'No answer came at all, or the service was seen running.', 'actively refused', 'Certificate Services runs on the CA host')
        'firewall' = @('The service behind the port was seen running, and the port does not answer from this computer.', 'The server refused the connection itself.', 'Certificate Services runs on the CA host', 'actively refused')
        'host-down' = @('The server is switched off, or its address is no longer in use.', 'The server refused the connection itself, or its service was seen running.', '', 'actively refused|Certificate Services runs on the CA host')
    }
    'TLS_CLOSED_BY_SERVER' = @{
        Look = 'On the server open the https binding of the site in IIS Manager and look at its certificate. Empty or gone: that is the cause. A valid certificate there: the protocol versions that the server allows decide it (System log, source Schannel).'
        'https-binding-without-cert' = @('The https binding has no certificate, or one without its key.', 'The binding holds a valid certificate with its key.')
        'client-certificate-or-policy' = @('The binding holds a valid certificate, and the Schannel log names a protocol or a cipher.', 'The binding has no certificate.')
        'not-a-pki-need' = @('No address of the PKI on this host uses https.', 'An enrollment service or another address of the PKI uses https on this host.')
    }
    'TLS_HANDSHAKE' = @{
        Look = 'On the server open the https binding of the site and look at its certificate; then read the System log, source Schannel, for the protocol version.'
        'no-certificate-bound' = @('The https binding has no certificate, or one without its key.', 'The binding holds a valid certificate with its key.')
        'protocol-mismatch' = @('The Schannel log of the server names a protocol version or a cipher.', 'The server answers other clients with TLS 1.2 or newer.')
        'middlebox' = @('The same address works from a computer in the network of the server.', 'The address fails on the server itself.')
    }
    'TLS_NAME' = @{
        Look = 'Read the names in the certificate (the finding lists them): the name of the same server without the alias, or the name of another service.'
        'alias-not-in-san' = @('The certificate names this server, and the address uses an alias of it.', 'The certificate belongs to another service.')
        'wrong-certificate-bound' = @('The certificate belongs to another service or host.', 'The certificate names this server.')
    }
    'TLS_NAME_ALIAS' = @{
        Look = 'Ask whether anybody still uses the alias; the IIS log of the host shows requests with that name.'
        'san-missing-alias' = @('Clients still use the alias.', 'Nobody uses the alias.')
        'alias-leftover' = @('Nobody uses the alias any more.', 'Clients still use the alias.')
    }
    'TLS_PARTIAL' = @{
        Look = 'On the server run certutil -verify -urlfetch on its certificate file: a failing AIA address there is the first cause, all addresses working is the second.'
        'aia-not-reachable' = @('The address of the issuing CA certificate that the server certificate names does not work.', 'That address works from this computer.')
        'server-sends-no-intermediate' = @('The address works, and the server sends only its own certificate.', 'The server sends the certificate of its issuing CA too.')
    }
    'TLS_UNTRUSTED' = @{
        Look = 'Read the issuer of the server certificate: the name of your own root CA means that this computer has not received it; another name means a foreign or self-signed certificate.'
        'root-not-distributed' = @('The chain ends at a root of this organisation that is missing on this computer.', 'The root belongs to nobody in this organisation.')
        'private-or-self-signed' = @('The certificate is self-signed or comes from a CA outside this PKI.', 'The chain ends at a root of this organisation.')
    }
    'WATCHED_ADDRESS_UNREADABLE' = @{
        Look = 'Run Test-NetConnection <address> -Port <port> on this computer: no connection is the first cause, a connection is the second.'
        'not-reachable' = @('The name does not resolve, or the port does not answer.', 'The connection was made.', 'StatusCode=(DNS_FAIL|TCP_FAIL|TIMEOUT)')
        'not-tls' = @('The connection was made and the TLS handshake failed.', 'No connection was made.', 'StatusCode=TLS_HANDSHAKE_FAIL')
    }
    'WATCHED_CERT_EXPIRY' = @{
        Look = 'Look in the certificate store of the device or server for a newer certificate with the same name: none means that it was not renewed, one means that it was not selected.'
        'not-renewed' = @('No newer certificate exists on the device.', 'A newer certificate exists on the device.', '', 'CA certificate of .* in the chain')
        'renewed-not-bound' = @('A newer certificate exists on the device, and the old one still answers.', 'No newer certificate exists on the device.', '', 'CA certificate of .* in the chain')
        'ca-expiring' = @('The certificate that ends is the one of a CA in the chain.', 'Only the server certificate itself ends.', 'CA certificate of .* in the chain')
    }
    'WATCHED_CERT_NAME' = @{
        Look = 'Read the names in the certificate: names of the same device mean that this one was left out; names of another device mean that the address leads to the wrong place.'
        'name-not-requested' = @('The certificate names the right device under another name.', 'The certificate belongs to another device.')
        'wrong-address' = @('The certificate belongs to another device or service.', 'The certificate names the right device.')
    }
    'WATCHED_CERT_UNTRUSTED' = @{
        Look = 'Read the error in the finding: it says whether the root is not trusted, a CA certificate is missing in between, or another check failed.'
        'self-signed-or-private-root' = @('The chain ends at a root that this computer does not trust.', 'The chain ends at a trusted root.', 'a root this computer does not trust')
        'missing-intermediate' = @('The chain stops at a CA certificate that was not sent and not found.', 'The chain reaches a root.', 'could not be completed')
        'other-chain-error' = @('The chain is complete, and Windows reports another error for it.', 'The chain is not complete, or ends at an unknown root.', 'StatusCode=CHAIN_INVALID')
    }

    # ---------------------------------------------------------------- Pki
    'AD_CA_CERT_NOT_PUBLISHED' = @{
        Look = 'Look at the change date of the container object in the directory: an object that never held the certificate, or one that was changed after the CA was installed.'
        'publish-never-done' = @('The container never held a certificate of this CA.', 'An older export or a backup of the directory holds it.')
        'cleaned-up' = @('An older export or a backup of the directory holds it.', 'The container never held a certificate of this CA.')
    }
    'AIA_WRONG_CERT' = @{
        Look = 'Open the certificate at the address and compare its subject and its key identifier with the CA: another name, the same name with an older key, or a certificate that no CA here knows.'
        'renewed-not-republished' = @('The certificate is an earlier one of the same CA.', 'The certificate belongs to another CA.', '', 'returns a certificate for .*, not the expected issuer|none of them is the expected issuer')
        'other-ca-file' = @('The certificate names another CA.', 'The certificate names the expected CA.', 'returns a certificate for .*, not the expected issuer|none of them is the expected issuer')
        'tampered' = @('The certificate names the expected CA, and the CA never had this key.', 'The CA lists the certificate as one of its own.')
    }
    'CA_CERT_EXPIRED' = @{
        Look = 'On the CA host look at the General tab of the CA: does it list a newer certificate than this one? Yes: an old one. No: the renewal was missed.'
        'renewal-missed' = @('The CA has no newer certificate.', 'The CA has a newer certificate.', '', '(?i)lifecycle: Historical')
        'old-generation' = @('The CA lists a newer certificate, and this one is an earlier one.', 'The CA has no newer certificate.', '(?i)lifecycle: Historical')
    }
    'CA_CERT_EXPIRING' = @{
        Look = 'Look at the General tab of the CA: is a newer certificate already there?'
        'lifecycle' = @('The CA has no newer certificate and the end date is near.', 'The CA already has a newer certificate.')
    }
    'CA_CERT_LOOKALIKE' = @{
        Look = 'Ask the PKI owner whether the CA was ever installed again; the start date of the certificate and the age of the CA server tell the same.'
        'earlier-installation' = @('The CA was installed again, and the certificate is older than the present installation.', 'The CA was never installed again.')
        'copied-or-test' = @('The CA was never installed again, or the certificate comes from another forest or a test.', 'The certificate was made by an earlier installation of this CA.')
    }
    'CA_CERT_WEAK' = @{
        Look = 'Read the finding: it names the weak hash or key, or the dates that do not fit.'
        'old-defaults' = @('The certificate has a SHA-1 signature or a short key.', 'The hash and the key meet the present rules.')
        'validity-inside-issuer' = @('The dates of the certificate lie outside the dates of its issuer.', 'The dates lie inside the dates of the issuer.')
    }
    'CA_GENERATION_UNKNOWN' = @{
        Look = 'On the CA host look at the General tab of the CA: it lists every certificate the CA has ever had. A certificate that is not in the list comes from an earlier installation.'
        'earlier-installation' = @('The CA was installed again, and its own list does not hold the certificate.', 'The list of the CA holds the certificate.')
        'renewal-generation' = @('The CA was renewed with a new key, and the certificate is one of its earlier ones.', 'The CA was never renewed with a new key.')
        'read-incomplete' = @('The CA could not be asked for its own list in this run.', 'The CA gave its own list in this run.', 'could not be read|was not read')
    }
    'CA_SIGNING_HASH_NOT_READ' = @{
        Look = 'Look at the newest CRL file of this CA: its date tells whether it is current, its properties name the hash.'
        'ca-not-read' = @('The CA did not answer, and no CRL of it was found.', 'The CA or one of its CRLs was read.')
        'no-current-crl' = @('Every CRL of this CA has run out.', 'A CRL of this CA is current.')
        'no-network' = @('The run was started without network reads.', 'The run made network reads.', 'SkipNetwork')
    }
    'CDP_LDAP_ONLY' = @{
        Look = 'Ask whether any client outside the domain (a phone, a network device, a partner) has to check these certificates.'
        'ldap-only-by-choice' = @('Nobody ever added a web address, and clients outside the domain exist.', 'A design document says that domain members are the only clients.')
        'only-domain-clients' = @('A design document or the PKI owner says that domain members are the only clients.', 'A client outside the domain has to check these certificates.')
    }
    'CRL_EXPIRED' = @{
        Look = 'Look into the folder CertSrv\CertEnroll on the CA host: a newer CRL file there means that only the copy is old; an old file there means that the CA has stopped publishing; for a root that is switched off nobody made a new one.'
        'publication-stopped' = @('The CA itself has no newer CRL, although it should be online.', 'The CA or another address holds a newer CRL.', '', 'Linked: the CA itself holds the newer|newer number|another location')
        'offline-root-forgotten' = @('The CA is an offline root, and it has no newer CRL.', 'The CA is an Enterprise CA, or it holds a newer CRL.', '', 'Linked: the CA itself holds the newer|newer number|another location|Role=(EnterpriseSubordinate|IssuingCA)\b')
        'copy-not-refreshed' = @('The CA or another address holds a newer CRL than this address.', 'The CA itself has no newer CRL.', 'Linked: the CA itself holds the newer|newer number|another location')
    }
    'CRL_EXPIRING' = @{
        Look = 'Look at the date of the CRL file in CertSrv\CertEnroll on the CA host after its next planned publication: a new date is the normal cycle, an old date is a broken publication.'
        'normal-cycle' = @('The CA publishes the next CRL on its planned day.', 'The planned day of the next publication has passed.')
        'publication-broken' = @('The planned day of the next publication has passed without a new CRL.', 'The CA published on its planned day.')
    }
    'CRL_NUMBER_MISMATCH' = @{
        Look = 'Look at who writes the older place: the CA itself (then its Application log holds event 65, 66 or 75) or a copy job (then look at the last run of the job).'
        'publish-partly-failed' = @('The CA writes to both places, and its Application log names a failed publication.', 'The CA does not write to the older place itself.')
        'manual-copy-lag' = @('A copy job or a person fills the older place.', 'The CA writes to the older place itself.')
    }
    'CRL_PUBLICATION_FAIL' = @{
        Look = 'On the CA host look at the Application log, source CertificationAuthority: events 65, 66 and 75 name a refused write. No such event: the address is not ticked for publication, or the object was removed later.'
        'ad-permissions' = @('The CA logged that its write to the directory was refused.', 'The CA logged a successful publication to that place.')
        'never-published' = @('The Extensions tab of the CA does not tick publication for that place.', 'The Extensions tab ticks publication for that place.')
        'object-removed' = @('The CA published there before, and the object is gone now.', 'The object is there.')
    }
    'CRL_PUBLICATION_OVERDUE' = @{
        Look = 'On the CA host look at the service (Get-Service CertSvc). Stopped: that is the cause. Running: compare the date of the CRL file in CertSrv\CertEnroll; a new file there means that the publication to this address fails.'
        'ca-service-not-running' = @('The state of the service was read in this run and is not "running".', 'The service is running.', '(?m)^Evidence: Linked: the CA that issues this CRL, [^\n]* is not running')
        'publication-failing' = @('The CA itself holds a newer CRL than this address.', 'The newest CRL that the CA itself holds is overdue too.', '', 'CA''s own CRL number|as the CA [^\n]* holds it')
        'published-by-hand' = @('The CA is an offline or standalone CA, or a person copies the file.', 'The CA publishes to this address by itself.')
        'replication-delay' = @('Another domain controller already holds the newer CRL.', 'Every domain controller holds the same CRL, or the address is a web address.', '', '(?m)^Endpoint: https?:|CA''s own CRL number|as the CA [^\n]* holds it')
    }
    'CRL_STALE' = @{
        Look = 'Compare the date of the file at this address with the file in CertSrv\CertEnroll on the CA host, then look at the job or the share that brings it to the web folder.'
        'one-location-not-updated' = @('The CA writes to this place itself, and its Application log names a failed publication.', 'A copy job fills this place.')
        'web-copy-not-updated' = @('The address is a web address, and its file is older than the one the CA made.', 'The file in the web folder is the newest one.', '(?m)^Endpoint: https?:')
        'replication-delay' = @('Another domain controller already holds the newer CRL.', 'The address is a web address.', '', '(?m)^Endpoint: https?:')
        'cache' = @('The file in the web folder is new, and the address still gives the old one.', 'The file in the web folder is old itself.', '', '(?m)^Endpoint: ldaps?:')
    }
    'ENROLLMENT_OBJECT_CERT_MISMATCH' = @{
        Look = 'Compare the certificate list on the General tab of the CA with the certificate on its Enrollment Services object.'
        'renewal-not-published' = @('The CA lists a newer certificate than the object holds.', 'The object holds the newest certificate of the CA.')
    }
    'NO_ENTERPRISE_CA' = @{
        Look = 'Run certutil -dump on this computer: a list of CAs means that the directory read failed in this run; no list means that there is no Enterprise CA.'
        'no-enterprise-ca' = @('No Enterprise CA is registered, and the directory answered.', 'A directory finding of this run says that the read failed.')
        'cannot-read' = @('A directory finding of this run says that the read failed.', 'The directory answered in this run.')
    }
    'NTAUTH_AIA_MISMATCH' = @{
        Look = 'On the CA host look at the General tab of the CA: is the certificate in its list? The newest in the list, an earlier one, or not in the list at all decides it.'
        'renewal-leftover' = @('The CA lists the certificate as one of its earlier ones.', 'The certificate is the current one, or the CA does not list it.', 'lifecycle: Historical \(confirmed by the CA: CA signing certificate index', 'lifecycle: Current|not among the CA''s own signing certificates')
        'current-not-in-aia' = @('The certificate is the current one of the CA.', 'The CA lists it as an earlier one, or not at all.', 'lifecycle: Current', 'lifecycle: Historical')
        'earlier-installation' = @('The CA answers, and its own list does not hold the certificate.', 'The list of the CA holds the certificate.', 'lifecycle: Historical \(confirmed by the CA: not among the CA''s own signing certificates', 'lifecycle: Current|CA signing certificate index')
        'manual-ntauth-entry' = @('The certificate belongs to a CA that this forest does not have.', 'A CA of this forest has this certificate.', '', 'lifecycle: Current|CA signing certificate index')
    }
    'NTAUTH_CA_GONE' = @{
        Look = 'Ask the PKI owner whether this certificate belongs to a CA that is still in use (a cloud CA, a CA of a partner). Only then is the entry wanted.'
        'ca-uninstalled-ntauth-kept' = @('The directory still holds an AIA or CDP object of a CA with this name.', 'The certificate belongs to a CA outside this forest that is in use.', 'Trace of a CA of this name in the directory: an? (AIA|CDP)')
        'ntauth-added-on-purpose' = @('The PKI owner names the service that needs it.', 'The directory still holds an AIA or CDP object of a CA with this name.', '', 'Trace of a CA of this name in the directory: an? (AIA|CDP)')
    }
    'NTAUTH_MISSING' = @{
        Look = 'Ask whether certificates of this CA are used to sign in (smart cards, Wi-Fi, VPN, domain controllers); the templates that the finding lists answer it for an Enterprise CA.'
        'not-a-logon-ca' = @('No template of the CA can be used to sign in.', 'The CA publishes a template that can be used to sign in.', '', 'publishes \d+ template\(s\) that can be used to sign in')
        'removed-or-not-added' = @('The CA is an Enterprise CA that publishes templates for sign-in, and its certificate is not in the list.', 'The CA is a standalone or a foreign CA.', 'can be used to sign in: ')
        'standalone-or-third-party' = @('The CA is not registered as an Enterprise CA of this forest.', 'The CA is an Enterprise CA of this forest.', '', 'can be used to sign in: ')
    }
    'NTAUTH_OWNER_NOT_CHECKED' = @{
        Look = 'Read the evidence line that starts with "Not read" or "Damaged or incomplete": it names the object.'
        'enrollment-services-not-read' = @('The run names an object that it could not read.', 'Every object was read.', 'Not read: ')
        'ca-entry-damaged' = @('The run names an entry that holds no usable certificate.', 'Every entry holds a certificate.', 'Damaged or incomplete: ')
    }
    'OCSP_ENDPOINT_FAIL' = @{
        Look = 'On the responder look at the service (Get-Service OCSPSvc) and at the pool OCSPISAPIAppPool in IIS Manager. Both running: compare the path of the address with the name of the web application.'
        'responder-down' = @('The service or its pool is stopped.', 'The service and its pool run, or the server does not answer at all.', '', '\bHTTP 40\d|StatusCode=(TCP_FAIL|TIMEOUT|DNS_FAIL)')
        'host-silent' = @('No port of the server answers, from no computer.', 'The server answered in this run.', '', '\bHTTP [1-5]\d\d')
        'path-or-binding' = @('The service and its pool run, and the address with another path or host name answers.', 'The service or its pool is stopped, or the server does not answer at all.', '', '\bHTTP 50\d|StatusCode=(TCP_FAIL|TIMEOUT|DNS_FAIL)')
    }
    'OCSP_UNUSED' = @{
        Look = 'Look at the Extensions tab of the CA (Authority Information Access): is an OCSP address ticked? Then ask whether anybody planned to use the responder.'
        'role-installed-not-published' = @('The responder was meant to be used, and no OCSP address is ticked on the CA.', 'Nobody plans to use the responder.')
        'leftover' = @('Older certificates name the responder and newer ones do not, or nobody plans to use it.', 'The responder is part of the present design.')
    }
    'OFFLINE_ROOT_CRL_EXPIRED' = @{
        Look = 'Look for a newer CRL file on the root itself or on the medium of the last ceremony.'
        'ceremony-missed' = @('The root holds no newer CRL.', 'A newer CRL exists on the root.')
        'copy-missed' = @('A newer CRL exists on the root.', 'The root holds no newer CRL.')
    }
    'OFFLINE_ROOT_CRL_EXPIRING' = @{
        Look = 'Ask when the next CRL ceremony is planned.'
        'schedule' = @('The next ceremony is planned before the end date.', 'The next ceremony is planned after the end date, or not at all.')
    }
    'OFFLINE_ROOT_CRL_SHORT' = @{
        Look = 'On the root run certutil -getreg CA\CRLPeriodUnits and CA\CRLPeriod when it is next switched on.'
        'default-period' = @('The CRL period of the root is still one week.', 'The CRL period of the root is months or a year.')
    }
    'OFFLINE_ROOT_CRL_UNKNOWN' = @{
        Look = 'Read the CRL address in the certificate of a CA under this root, then open that address.'
        'never-published' = @('The certificate names an address, and no file was ever put there.', 'The file is at the address.')
        'urls-unreachable' = @('The address cannot be reached from this computer, or the certificate names none.', 'The address can be reached from this computer.')
    }
    'ROOT_CRL_DEPENDENCE' = @{
        Look = 'Ask whether the root is meant to be always on, or to be switched off most of the time.'
        'root-with-default-periods' = @('The root is meant to be offline and still has the CRL periods of a new CA.', 'The root is meant to be always on.')
        'root-issues-every-day' = @('The root issues certificates to users and computers itself.', 'The root issues to other CAs only.')
    }
    'TEMPLATE_LIST_MISMATCH' = @{
        Look = 'Compare the list "Certificate Templates" in the CA console with the certificateTemplates attribute of the CA object on another domain controller.'
        'replication-or-delay' = @('The lists are equal a few minutes later.', 'The lists still differ after the replication has finished.')
        'edited-one-side' = @('The lists still differ after the replication has finished.', 'The lists are equal a few minutes later.')
    }
    'WEAK_TODAY_CRYPTO' = @{
        Look = 'Read the lines that start with "Weak today": they name the certificate, the template or the CA, and what is weak in it.'
        'legacy-ca' = @('The certificate of the CA itself has the weak hash or the short key.', 'Only a template or the present signing hash is weak.')
        'old-template' = @('A published template allows short keys.', 'No published template allows short keys.', 'published template .* allows (keys of|elliptic-curve keys)')
        'sha1-request-hash' = @('A published template asks for a weak hash in its requests.', 'No published template names a weak hash.', 'published template .* asks for .* request signatures')
        'ca-signing-hash' = @('The newest CRL or certificate of the CA carries a weak signature hash.', 'The CA signs with a strong hash today.', 'Weak today: the CA .* signs with')
        'dsa-key' = @('A CA certificate or a template uses DSA.', 'No DSA key was found.', 'Weak today: .*\bDSA keys? \(')
        'device-limit' = @('A device or an application is known that cannot use a stronger key or hash.', 'Every client can use a stronger key and hash.')
    }

    # ---------------------------------------------------------------- Services
    'CEP_NOT_CONFIGURED' = @{
        Look = 'Run certutil -policyserver on a client that enrolls: it lists the policy addresses in use.'
        'ad-policy' = @('Clients list the directory policy only.', 'A client lists a policy address.')
    }
    'CES_ACCOUNT_DISABLED' = @{
        Look = 'Open the Account tab of the service account: disabled, or locked out.'
        'disabled-by-cleanup' = @('The account is disabled.', 'The account is enabled and locked.')
        'locked-out' = @('The account is enabled and locked.', 'The account is disabled.')
    }
    'CES_ACCOUNT_NO_CA_READ' = @{
        Look = 'Look at the Security tab of the CA: no entry for the account, a Deny entry, or a right that was given after the last start of the pool.'
        'never-granted' = @('The Security tab holds no Read for the account or its groups.', 'The account has Read there.')
        'denied' = @('The Security tab holds a Deny for the account or one of its groups.', 'The Security tab holds no Deny.')
        'not-recycled' = @('The account has Read, and the pool was last started before that.', 'The pool was started after the right was given.')
    }
    'CES_CEP_CANDIDATES_SILENT' = @{
        Look = 'Ask whether enrollment web services are in use at all; certutil -policyserver on a client shows the address.'
        'not-installed' = @('No client uses an enrollment web service.', 'A client lists such an address.')
        'other-host' = @('A client lists an address on another server.', 'No client uses an enrollment web service.')
    }
    'CES_CEP_ENDPOINT_FAIL' = @{
        Look = 'On the web server look at the site, the pools and the https binding, in this order: a stopped site or pool, then the binding (netsh http show sslcert): does its certificate exist, and is TLS 1.2 switched on? All fine: the service account and its rights come next.'
        'kerberos-delegation' = @('The policy service answers, the enrollment service refuses, and the account lacks the delegation or its service name.', 'The connection ended before any sign-in, or the account has its service name and the delegation.', '', 'StatusCode=(TLS_\w+|TCP_FAIL|TIMEOUT|DNS_FAIL)')
        'tls-binding' = @('The certificate that the server sends is not trusted, has expired or does not cover the name.', 'The certificate is trusted, valid and covers the name.', 'StatusCode=TLS_(NAME_MISMATCH|UNTRUSTED_ROOT|PARTIAL_CHAIN)', 'before it presents a certificate')
        'service-down' = @('The state of the web service or the site was read on the server and is "stopped".', 'The web service and the site are started.', 'the web service \(W3SVC\) is (?!Running)|the web site that binds [^\n]*'' is Stopped', 'the web site that binds [^\n]*'' is Started|before it presents a certificate|\bHTTP [1-5]\d\d\b')
        'app-pool-stopped' = @('The server answers HTTP 503: the pool behind the address is stopped.', 'The server gives another answer, or none.', '\bHTTP 503\b', 'StatusCode=(TLS_\w+|TCP_FAIL|TIMEOUT|DNS_FAIL)')
        'no-certificate' = @('The https binding on the server has no certificate, or one without its key.', 'The server sent a certificate.', '', 'StatusCode=TLS_(NAME_MISMATCH|UNTRUSTED_ROOT|PARTIAL_CHAIN)')
        'tls-versions' = @('The binding or Windows on the server has TLS 1.2 and 1.3 switched off.', 'The handshake got as far as a certificate, or the port does not answer.', '', 'StatusCode=(TLS_(NAME_MISMATCH|UNTRUSTED_ROOT|PARTIAL_CHAIN)|TCP_FAIL|DNS_FAIL)|\bHTTP [1-5]\d\d\b')
        'port-closed' = @('The server answers on another port, or its site is started, and this port does not answer.', 'The port answers.', 'accepted a connection in this run, port \d+ did not answer|TIMEOUT[\s\S]*the web site that binds [^\n]*'' is Started', 'before it presents a certificate|\bHTTP [1-5]\d\d\b')
    }
    'CES_CEP_NOT_A_SERVICE' = @{
        Look = 'On the web server look whether the application of the address still exists in IIS Manager.'
        'wrong-site-or-removed' = @('The application no longer exists, or the address leads to another site.', 'The application exists and answers on the server itself.')
    }
    'CES_CEP_SIGNIN_EXPECTED' = @{
        Look = 'Request a test certificate through the address with a user who may enroll: when that works, the service works.'
        'working' = @('A client enrolls through the address.', 'Clients fail through the address.')
        'delegation-or-spn' = @('Clients fail, and the account lacks its service name or the delegation.', 'A client enrolls through the address.')
        'site-wide-rule' = @('A path that does not exist on the server gives the same answer.', 'Other paths give another answer.')
    }
    'CES_CEP_SIGNIN_REQUIRED' = @{
        Look = 'On the host look in IIS Manager for the applications of the enrollment web services.'
        'installed-not-published' = @('Only the standard paths of these services ask for a sign-in; other paths on the host do not.', 'Every path on the host asks for a sign-in.', 'specific to the paths above')
        'site-wide-signin' = @('Every path on the host asks for a sign-in.', 'Other paths on the host answer without a sign-in.', '', 'specific to the paths above')
        'published-elsewhere' = @('Clients reach the services through another address.', 'No client uses the services.')
    }
    'CES_DELEGATION_MISSING' = @{
        Look = 'Open the Delegation tab of the service account: an empty list, the name of an old CA server, or "Kerberos only" decides it.'
        'never-configured' = @('The list on the Delegation tab is empty.', 'The list holds entries.')
        'wrong-ca-host' = @('The list names another server, or only one of the two services.', 'The list names HOST and rpcss of the CA server.')
        'protocol-transition' = @('The list is right, and "Kerberos only" is selected.', '"Any authentication protocol" is selected.')
    }
    'CES_DELEGATION_UNCONSTRAINED' = @{
        Look = 'Open the Delegation tab of the service account: "Trust for delegation to any service" is the setting to change.'
        'quick-fix' = @('The account is trusted for delegation to any service.', 'The account is limited to named services.')
    }
    'CES_NOT_PUBLISHED' = @{
        Look = 'Ask whether any client enrolls over https from outside the domain.'
        'not-deployed' = @('No client enrolls over https.', 'A client enrolls over https.')
    }
    'CES_SPN_DUPLICATE' = @{
        Look = 'Run setspn -Q HTTP/<host>: it lists both accounts; the one that runs the pools in IIS Manager is the right one.'
        'second-registration' = @('Both accounts are in use, and the name was added to the second one later.', 'One of the two accounts is an old one that was replaced.')
        'account-replaced' = @('The account that no longer runs the pools still holds the name.', 'Both accounts are in use.')
    }
    'CES_REFUSES_SIGN_IN' = @{
        Look = 'On the web server open the newest IIS log and find the request: 403.7 is "client certificate required" (SSL Settings of the folder), 403.6 is an address rule. No line at all means that something in front of the server answered.'
        'client-certificate-demanded' = @('The IIS log shows 403.7 for the request, and the SSL Settings of the folder say "Require".', 'The IIS log shows another number, or has no line for the request.')
        'address-rule' = @('The IIS log shows 403.6, or has no line because another device answered.', 'The IIS log shows 403.7.')
        'service-gone' = @('IIS Manager shows no application at this address.', 'IIS Manager shows the application of the service at this address.')
    }
    'CES_SPN_MISSING' = @{
        Look = 'In IIS Manager look at the identity of the pools, and compare the host name in the address with the name of the server.'
        'spn-removed' = @('The pools run as a service account, and the address uses the usual name.', 'The pools run as the built-in identity, or the address uses a new name.')
        'alias-changed' = @('The address uses a new name, and the old name still has its registration.', 'The address uses the usual name.')
        'pool-is-computer' = @('The pools run as the built-in identity, and the address does not use the name of the computer.', 'The pools run as a service account.')
    }
    'CNAME_DANGLING' = @{
        Look = 'Run nslookup on the target of the alias, and ask whether that server still exists.'
        'target-removed' = @('The target server was removed or has another name now.', 'The target server exists with that name.')
    }
    'INTUNE_NOT_FOUND' = @{
        Look = 'Ask on which server the connector runs, and run the check there.'
        'not-here' = @('The connector runs on another server, or nobody uses it.', 'The connector is installed on this computer.')
    }
    'INTUNE_REMOTE_NOT_CHECKED' = @{
        Look = 'On the server open the event log of the connector (Microsoft-Intune-CertificateConnectors): its newest entries say whether it works.'
        'remote-not-possible' = @('The finding itself: the tool does not read the connector on another computer.', 'The check was made on the server itself.')
        'connector-certificate-expired' = @('Devices fail, and the event log of the connector names its certificate.', 'Devices get their certificates.')
    }
    'INTUNE_WEAK_MATCH' = @{
        Look = 'Look in the list of installed programs for "Certificate Connector for Microsoft Intune" and its version.'
        'leftover-or-lookalike' = @('The list holds an old connector, or none.', 'The list holds the present connector.')
    }
    'LOCAL_STORE_MISSING' = @{
        Look = 'Run gpupdate /force on this computer and check again: when the certificate arrives, it was only late; when not, gpresult /h shows why the policy does not apply.'
        'gpo-not-applied' = @('The certificate is still missing after a policy refresh.', 'The certificate arrives with a policy refresh.')
        'recent-publication' = @('The certificate arrives with a policy refresh.', 'The certificate was published days ago.')
    }
    'NDES_ADMIN_OPEN' = @{
        Look = 'On the NDES server look at "Authentication" of the NDES admin application (the one whose name ends in _admin) in IIS Manager.'
        'anonymous-enabled' = @('Anonymous sign-in is enabled on the application or the site.', 'Anonymous sign-in is disabled there.')
        'exposed-by-proxy' = @('Anonymous sign-in is disabled there, and a proxy in front signs in by itself.', 'No proxy stands in front of the server.')
    }
    'NDES_CA_NO_ANSWER' = @{
        Look = 'On the NDES server run certutil -ping -config "<CA host>\<CA>": an answer there means that only this computer is blocked.'
        'ca-down' = @('The CA answers on no computer.', 'The CA answers on the NDES server.')
        'ca-blocked-for-this-computer' = @('The CA answers on the NDES server.', 'The CA answers on no computer.')
    }
    'NDES_CANDIDATE_UNCONFIRMED' = @{
        Look = 'Ask whether the server that is named still exists and still has the NDES role.'
        'host-renamed-or-retired' = @('The server has another name now, or no longer exists.', 'The server exists with this name.')
        'dns-gap' = @('The server exists with this name, and DNS has no record of it.', 'The server no longer exists.')
    }
    'NDES_NOT_DISCOVERED' = @{
        Look = 'Ask how phones and network devices get their certificates: that names the SCEP address when there is one.'
        'none-exists' = @('No device uses SCEP.', 'A device uses a SCEP address.')
        'invisible-to-this-account' = @('An administrator with the AD CS tools finds the server.', 'An administrator with the AD CS tools finds nothing either.')
        'other-forest-or-vendor' = @('Devices use a SCEP address of another product or forest.', 'No device uses SCEP.')
    }
    'NDES_RA_EXPIRED' = @{
        Look = 'On the NDES server look at the two registration authority certificates in the store of the computer: their end dates decide.'
        'ra-not-renewed' = @('The certificates that the server returns are past their end date.', 'Newer certificates exist and are in use.', 'has expired')
        'revocation-failing' = @('The certificates are valid, and a CRL in their chain cannot be read on the server.', 'Every CRL in their chain can be read on the server.')
        'app-pool-key-access' = @('Newer certificates exist, and the pool account may not read their keys.', 'The pool account may read the keys.')
    }
    'NDES_RA_TEMPLATE_MISSING' = @{
        Look = 'Ask whether an NDES server exists or ever existed.'
        'no-ndes-planned' = @('No NDES server ever existed.', 'An NDES server exists.')
        'templates-deleted' = @('An NDES server exists.', 'No NDES server ever existed.')
    }
    'NDES_RA_TEMPLATE_UNPUBLISHED' = @{
        Look = 'Ask whether the NDES server that the template permissions name is still in use.'
        'unpublished-after-setup' = @('The NDES server is still in use.', 'The NDES server was retired.')
        'ndes-retired' = @('The NDES server was retired.', 'The NDES server is still in use.')
    }
    'NDES_SERVER_ERROR' = @{
        Look = 'On the NDES server open the Application log, source NetworkDeviceEnrollmentService: the newest error names the key, the CA or the certificate. No such entry: look at the pool SCEP in IIS Manager.'
        'ra-key-access' = @('The log names a certificate whose key cannot be opened, and the certificate is valid.', 'The pool account may read the keys.')
        'ca-not-available' = @('The CA of this NDES server was seen stopped in this run, or the log names the CA.', 'The CA answers on the NDES server.', '(?m)^Evidence: Linked: the CA that this NDES server enrolls through, [^\n]* is not running')
        'ra-expired-or-revocation' = @('The log names a certificate that has expired or cannot be checked for revocation.', 'The certificates are valid, and their CRLs can be read on the server.')
        'service-account' = @('The System log names the pool account (event 5009, 5021 or 5057), or the account is locked.', 'The pool runs with its account.')
        'iis-rights' = @('The security policy of the server does not give IIS_IUSRS the right to impersonate a client.', 'IIS_IUSRS has that right.')
        'pool-stopped' = @('The server answers HTTP 503: the pool or the site is stopped.', 'The server answers with another number.', '\bHTTP 503\b')
    }
    'NDES_TEMPLATE_MISSING' = @{
        Look = 'Compare the name in the NDES registry with the list of templates: a name with spaces or a typing error, or a name that existed before.'
        'wrong-name' = @('A template with a very similar name exists.', 'No similar template exists.')
        'template-deleted' = @('A template of this name existed before.', 'No template of this name ever existed.')
    }
    'NDES_TEMPLATE_UNPUBLISHED' = @{
        Look = 'Ask whether NDES worked with this template before: then it was unpublished; if not, NDES was pointed at a new one.'
        'unpublished-in-cleanup' = @('NDES issued certificates from this template before.', 'NDES never issued a certificate from this template.')
        'ndes-points-at-wrong-template' = @('The name in the NDES registry was changed recently.', 'NDES issued certificates from this template before.')
    }
    'NDES_TEMPLATES_NOT_READ' = @{
        Look = 'From this computer run Test-WSMan <NDES server>: an answer means that remote management works.'
        'winrm-closed' = @('The remote management port of the server did not answer.', 'The server answered the read.', 'did not answer', 'holds no NDES template names')
        'ndes-not-configured' = @('The server answered the read and holds no NDES template names.', 'The server did not answer the read.', 'holds no NDES template names', 'did not answer')
    }
    'NDES_UNREACHABLE' = @{
        Look = 'Look whether the server is on, then on the server look at the site and the pool SCEP in IIS Manager. All running: a firewall is in the way.'
        'site-or-iis-stopped' = @('The server is on, and its site, its pool or the web service is stopped.', 'The site and the web service run.')
        'host-down' = @('The server is off or has no network.', 'Another port of the server answers.', '', 'accepted a connection in this run|actively refused')
        'firewall' = @('The site runs, and the address works on the server itself.', 'The address fails on the server itself.', '', 'actively refused')
        'retired' = @('The server no longer exists, or lost the role on purpose.', 'The server is still in use for SCEP.')
    }
    'OCSP_ANSWER_REJECTED' = @{
        Look = 'On the responder open the Online Responder console, select the server under "Array Configuration" and read the state of the revocation configuration: it names the certificate or the CRL.'
        'signing-cert-expired' = @('The certificate that signed the answer has expired.', 'The certificate that signed the answer is valid.', 'signing certificate .* expired on')
        'wrong-signing-cert' = @('The certificate that signed the answer lacks the OCSP purpose or comes from another CA.', 'The certificate has the purpose and comes from this CA.', 'does not hold the OCSP Signing purpose|was not issued by')
        'crl-not-refreshed' = @('The answer itself is past its "next update".', 'The answer is within its dates.', 'revocation data for .* expired on')
        'signer-not-sent' = @('The answer does not carry the certificate that signed it.', 'The answer carries its signing certificate.', 'signer could not be identified')
    }
    'OCSP_CACHED_ANSWER' = @{
        Look = 'Ask the responder again after the "next update" of its answer: a newer answer then is normal.'
        'response-cache' = @('The time of the answer is older than the request, and the answer is still within its dates.', 'Every request gets a fresh answer.', 'answered from its response cache')
    }
    'OCSP_ERROR_STATUS' = @{
        Look = 'HTTP 403 or 404: on the responder open IIS Manager and look at the application ocsp: its SSL settings, its address rules, and the host names of its site. Any other answer: look at the service (Get-Service OCSPSvc). Stopped: that is the cause. Running: the Online Responder console names the revocation configuration that is broken.'
        'service-stopped' = @('The state of the service was read on the responder and is "stopped".', 'The service is running, or the responder gave an OCSP answer of its own.', 'OCSPSvc\) on \S+: Stopped', 'OCSPSvc\) on \S+: Running|unauthorized|tryLater|malformedRequest|sigRequired|\bHTTP 40\d')
        'no-revocation-config' = @('The responder answers "unauthorized": it has no configuration for this CA.', 'The responder gives another answer.', 'unauthorized', 'tryLater|internalError|malformedRequest|sigRequired|\bHTTP [45]\d\d')
        'config-broken' = @('The responder answers "tryLater" or "internalError" while its service runs.', 'The service is stopped, or the web server refused the request before the responder saw it.', 'tryLater|(?s)(?=.*internalError)(?=.*OCSPSvc\) on \S+: Running)', 'OCSPSvc\) on \S+: Stopped|unauthorized|\bHTTP 40\d')
        'https-required' = @('The same address works with https, or the IIS log shows 403.4.', 'The answer is not HTTP 403.', '', '\bHTTP (?!403\b)\d{3}\b')
        'access-rule' = @('The IIS log shows 401 or 403.6 for the request, or has no line for it.', 'The answer is neither HTTP 401 nor 403.', '', '\bHTTP (?!40[13]\b)\d{3}\b')
        'site-not-serving-name' = @('No binding of a site on the server has this host name.', 'The answer is not HTTP 404.', '', '\bHTTP (?!404\b)\d{3}\b')
        'application-missing' = @('The site that serves this host name has no application ocsp.', 'The answer is not HTTP 404.', '', '\bHTTP (?!404\b)\d{3}\b')
        'request-refused' = @('The responder answers "malformedRequest" or "sigRequired".', 'The responder gives another answer.', 'malformedRequest|sigRequired', 'unauthorized|tryLater|internalError|\bHTTP [45]\d\d')
    }
    'OCSP_REVOKED_ANSWERED_GOOD' = @{
        Look = 'Compare "this update" of the answer with the date of the newest CRL: an older answer comes from the cache or from an old CRL.'
        'response-cache' = @('The old answer comes from the cache, while a new question gets newer data.', 'A new question gets old data too.', 'comes from its response cache')
        'crl-not-loaded' = @('The data behind the answer is older than the newest CRL, and the next refresh is not due yet.', 'The responder has already loaded the newest CRL.', 'has not loaded the CRL yet')
        'old-crl-source' = @('The CRL address in the revocation configuration gives an older CRL.', 'The CRL address in the revocation configuration gives the newest CRL.')
    }
    'OCSP_UNAVAILABLE' = @{
        Look = 'On the responder look in IIS Manager at the pool OCSPISAPIAppPool, then at the site.'
        'pool-stopped' = @('The pool is stopped and the site is started.', 'The pool is started.')
        'site-stopped' = @('The site or the web service is stopped.', 'The site and the web service are started.')
    }
    'PTR_MISSING' = @{
        Look = 'On the DNS server look for a reverse lookup zone of this subnet: a zone without the record, or no zone at all.'
        'record-missing' = @('The reverse lookup zone exists and holds no record for the address.', 'No reverse lookup zone exists for the subnet.', '(?m)^Evidence: The reverse lookup zone [^\n]* exists')
        'no-reverse-zone' = @('The DNS servers hold no reverse lookup zone for the subnet.', 'The reverse lookup zone exists.', '', '(?m)^Evidence: The reverse lookup zone [^\n]* exists')
    }
    'PTR_OTHER_HOST' = @{
        Look = 'Ask which server has the address today; the other name is the old one.'
        'stale-ptr' = @('The other server no longer has this address.', 'Both servers share the address on purpose.')
    }
    'PTR_SHORT_NAME' = @{
        Look = 'Open the record in the reverse lookup zone and read its host name.'
        'registered-short' = @('The record holds the short name only.', 'The record holds the full name.')
    }
    'REVERSE_ZONE_MISSING' = @{
        Look = 'Ask whether other DNS servers (of the network team, for example) hold the reverse zones; if not, the zone was never made.'
        'zone-never-created' = @('No DNS server of the organisation holds the zone.', 'Another DNS server holds the zone.')
        'zone-elsewhere' = @('Another DNS server holds the zone.', 'No DNS server of the organisation holds the zone.')
    }
    'SAN_NAME_OUTSIDE_FOREST' = @{
        Look = 'Ask whether the name belongs to a partner or another forest that uses this certificate.'
        'other-forest-name' = @('The name resolves in its own network.', 'Nobody knows the name.')
        'leftover-certificate' = @('Nobody knows the name, or it comes from a test.', 'The name resolves in its own network.')
    }
    'SAN_NO_DNS' = @{
        Look = 'Ask whether the name is planned or old; the start date of the certificate helps.'
        'alias-never-created' = @('The name is part of a plan, and its record was never made.', 'The name belonged to a server that is gone.')
        'retired-name' = @('The name belonged to a server that is gone.', 'The name is still wanted.')
    }
    'SERVICE_NOT_TESTED' = @{
        Look = 'Open the https address in a browser on the server itself: an error there means that the binding is broken for everybody.'
        'https-broken' = @('The address fails on the server itself too.', 'The address works on the server itself.')
        'tls-not-accepted-here' = @('The address works on the server itself or on another client.', 'The address fails on the server itself too.')
    }
    'WEB_ENROLLMENT_NOT_FOUND' = @{
        Look = 'On the CA host run Get-WindowsFeature ADCS-Web-Enrollment: it says whether the role service is installed.'
        'role-not-installed' = @('The host refused the connection: no web server listens there.', 'The role service is installed.', 'actively refused')
        'firewall' = @('The role service is installed and the port does not answer from this computer.', 'The host refused the connection itself.', '', 'actively refused')
    }
    'WEB_ENROLLMENT_UNUSABLE' = @{
        Look = 'On the CA host open the application CertSrv in IIS Manager and look at "SSL Settings", then at the https binding of the site.'
        'ssl-required-no-https' = @('The address is refused over http, and every https connection is closed.', 'The https address answers.', 'TLS handshake|TLS_HANDSHAKE_FAIL')
        'left-over-role' = @('The role service is no longer installed, and the application is still there.', 'The role service is installed and set up.')
        'ip-restriction' = @('The pages work from another network.', 'The pages fail from every network.')
    }

    # ---------------------------------------------------------------- Templates
    'CA_NO_TEMPLATES' = @{
        Look = 'Ask the PKI owner what this CA is for; the number of certificates it has issued tells whether it ever had templates.'
        'installed-without-defaults' = @('The CA has never issued a certificate from a template.', 'The CA issued certificates from templates before.')
        'removed-by-mistake' = @('The CA issued certificates from templates before, and nobody planned the change.', 'The change was planned.')
        'being-retired' = @('The PKI owner is moving the templates to another CA.', 'The CA is meant to stay in use.')
    }
    'CHAIN_INVALID' = @{
        Look = 'Read the chain error in the finding: it names dates that do not fit, or a revocation check that did not work.'
        'validity-outside-issuer' = @('The dates of the certificate lie outside the dates of its issuer.', 'The dates lie inside the dates of the issuer.')
        'revocation-offline' = @('The chain error says that the revocation status is unknown or the server offline.', 'The chain error names the dates.')
    }
    'CHAIN_PARTIAL' = @{
        Look = 'Read the address of the issuing CA certificate in the certificate and open it.'
        'aia-missing' = @('The address does not work or is LDAP only.', 'The address works.')
        'not-in-ad' = @('The AIA container in the directory does not hold the issuing CA certificate.', 'The AIA container holds it.')
    }
    'CHAIN_UNTRUSTED_ROOT' = @{
        Look = 'Read the name of the root: your own root means that this computer has not received it; another name means a foreign PKI.'
        'root-not-distributed' = @('The root is in the directory and missing on this computer.', 'The directory does not hold the root.')
        'foreign-root' = @('The root belongs to another organisation.', 'The root is one of this organisation.')
    }
    'CONFIG_MISMATCH' = @{
        Look = 'Check again in 15 minutes: a difference that is gone was replication; one that stays was made in one place only.'
        'one-side-not-updated' = @('The difference stays after the replication has finished.', 'The difference is gone a few minutes later.')
        'replication' = @('The difference is gone a few minutes later.', 'The difference stays after the replication has finished.')
    }
    'CONFIG_RISK' = @{
        Look = 'Ask the owner of the setting whether it is still needed and whether the risk was accepted in writing.'
        'historic-default' = @('Nobody needs the setting any more.', 'The owner names the use that needs it.')
        'intentional' = @('The owner names the use that needs it.', 'Nobody needs the setting any more.')
    }
    'ENROLLMENT_FAIL' = @{
        Look = 'Read the error number in the finding: it names the step that failed.'
        'ca-unreachable-or-denied' = @('The error is 0x800706BA: the CA did not answer.', 'The error has another number.', '800706BA')
        'domain-unreachable' = @('The error is 0x8007054B: no domain controller answered.', 'The error has another number.', '8007054B|could not be contacted')
        'template-permission' = @('The error is 0x80094012 or 0x80094800: the template refused the account, or the CA does not offer it.', 'The error has another number.', '80094012|TEMPLATE_DENIED|permissions on the certificate template do not allow|80094800|UNSUPPORTED_CERT_TYPE|not supported by this CA')
        'request-rejected' = @('The CA lists the request under "Failed Requests" or "Pending Requests" with its reason.', 'The CA never saw the request.')
        'enrollment-web-service' = @('The error is a fault of the enrollment web service.', 'The request went straight to the CA.', 'WS_E_ENDPOINT_FAULT|803d0013|fault was received from the remote endpoint|service\.svc')
    }
    'ESC1' = @{
        Look = 'Look at the certificates issued from this template: who uses them, and do they need their own subject names?'
        'app-needed-supply-subject' = @('An application is known that needs its own subject names.', 'Nobody uses the template.')
        'copied-default' = @('The template is a copy of a built-in one with the same permissions.', 'The permissions were set for a purpose.')
        'unused-published' = @('No valid certificate comes from this template.', 'Valid certificates come from this template.')
    }
    'ESC10' = @{
        Look = 'On a domain controller read the value StrongCertificateBindingEnforcement under the key of the KDC service.'
        'compat-mode' = @('The value is 0 or 1.', 'The value is 2.')
    }
    'ESC11' = @{
        Look = 'On the CA host run certutil -getreg CA\InterfaceFlags and look for IF_ENFORCEENCRYPTICERTREQUEST.'
        'flag-off-for-old-clients' = @('The flag is missing, and an old client is named that needs it so.', 'The flag is set.')
    }
    'ESC12' = @{
        Look = 'Ask the PKI owner how the CA server signs in to the hardware module, and who may sign in to that server.'
        'hsm-access' = @('Everybody who signs in to the CA host can use the key.', 'The module asks for its own sign-in.')
    }
    'ESC13' = @{
        Look = 'Open the group that the policy is linked to, and compare its rights with the accounts that may enroll.'
        'policy-linked-to-privileged-group' = @('The linked group has special rights, and a broad group may enroll.', 'Only the intended accounts may enroll.')
    }
    'ESC14' = @{
        Look = 'Read the value altSecurityIdentities of the account: a mapping by name is weak, one by serial number or key is strong.'
        'weak-mapping' = @('The mapping names only an issuer, a subject or a mail address.', 'The mapping names a serial number, a key identifier or a hash.')
    }
    'ESC15' = @{
        Look = 'Look at the version of the template and at the date of the last update of the CA server.'
        'v1-template-open-to-broad-group' = @('The template has schema version 1, lets the requester name the subject and is open to a broad group.', 'The template has a newer version.', 'schema version 1')
        'unpatched-ca' = @('The CA server has no update from November 2024 or later.', 'The CA server is up to date.')
    }
    'ESC16' = @{
        Look = 'On the CA host run certutil -getreg policy\DisableExtensionList.'
        'ca-wide-disable' = @('The list names the security identifier extension.', 'The list does not name it.')
    }
    'ESC2' = @{
        Look = 'Look at "Application Policies" of the template: empty, or "Any Purpose".'
        'sub-ca-or-legacy-template' = @('The template names no purpose or every purpose.', 'The template names one purpose.')
    }
    'ESC3' = @{
        Look = 'Look at the Security tab of the template: which accounts really act for others?'
        'agent-template-open' = @('A broad group may enroll from the template.', 'Only the named agents may enroll.')
    }
    'ESC4' = @{
        Look = 'Look at the Security tab of the template, "Advanced", and see from where the write entry is inherited.'
        'inherited-or-wide-acl' = @('A broad group has a write right on the template.', 'Only PKI administrators have write rights.')
    }
    'ESC5' = @{
        Look = 'Look at the Security tab of the container that the finding names.'
        'wide-container-permissions' = @('An account outside the PKI administrators may write there.', 'Only PKI administrators and CA computers may write there.')
    }
    'ESC6' = @{
        Look = 'Ask who set the flag and for which application; the Security log of the CA host shows event 4892 when auditing was on.'
        'flag-set-for-an-old-app' = @('An application is known that adds names this way.', 'No application needs it.')
        'set-by-someone-with-manage-ca' = @('The Security log of the CA host shows a recent change of the setting.', 'The flag has been set for years.')
    }
    'ESC7' = @{
        Look = 'Look at the Security tab of the CA and ask for each entry with a management right who it is and why.'
        'delegated-group' = @('The PKI owner names the task of the group.', 'Nobody knows the entry.')
        'wide-ca-acl' = @('A broad group holds a management right on the CA.', 'Only named accounts or small groups hold it.', 'Broad groups hold CA management rights')
        'test-or-leftover' = @('Nobody knows the entry, or its account no longer exists.', 'The PKI owner names the task of the entry.')
    }
    'ESC8' = @{
        Look = 'Ask whether anybody uses the enrollment pages; the IIS log of the host shows requests to /certsrv.'
        'http-and-ntlm' = @('The pages accept a Windows sign-in over plain http.', 'The pages work over https only, with extended protection.', 'plain HTTP|served over HTTP|over HTTP')
        'role-not-needed' = @('Nobody uses the pages.', 'Somebody uses the pages.')
    }
    'ESC9' = @{
        Look = 'Run certutil -v -template <name> and look for CT_FLAG_NO_SECURITY_EXTENSION.'
        'security-extension-off' = @('The template has the flag.', 'The template does not have the flag.')
    }
    'KRA_EMPTY' = @{
        Look = 'Look at the Recovery Agents tab of the CA: "Do not archive the key" means that nothing is missing.'
        'no-key-archival' = @('The CA does not archive keys.', 'The CA archives keys.')
    }
    'KRA_EXPIRED' = @{
        Look = 'Look at the Recovery Agents tab of the CA: it shows the state of each certificate.'
        'not-renewed' = @('No newer recovery agent certificate exists.', 'A newer certificate exists and is only not selected.')
    }
    'KRA_PARTIAL' = @{
        Look = 'Look at the Recovery Agents tab of the CA: it marks the certificate that cannot be used.'
        'stale-agent-entry' = @('One of the listed certificates has expired or was revoked.', 'All listed certificates are valid.')
    }
    'LOCAL_CERT_CHAIN' = @{
        Look = 'Open the certificate on this computer and read the tab "Certification Path": the first entry with a red mark is the cause.'
        'forged-or-planted' = @('The signature of the certificate does not fit the CA that it names.', 'The signature fits.', 'StatusCode=SIGNATURE_INVALID')
        'issuer-not-local' = @('The certificate of its issuer is not in the stores of this computer.', 'The certificate of its issuer is in the stores.', 'StatusCode=CHAIN_PARTIAL')
        'root-not-trusted' = @('The chain ends at a root that this computer does not trust, or the certificate is self-signed.', 'The chain ends at a trusted root.', 'StatusCode=CHAIN_UNTRUSTED_ROOT')
        'expired-or-not-yet-valid' = @('A certificate of the chain has expired, or is not valid yet.', 'Every certificate of the chain is within its dates.', 'a CA certificate in its chain has expired|it is not valid before')
    }
    'LOCAL_CERT_EXPIRING' = @{
        Look = 'Run certutil -pulse on this computer while it is connected to the domain, then look for a new certificate: none means that nothing renews it by itself.'
        'away-from-domain' = @('The certificate is renewed as soon as the computer reaches the domain and the CA.', 'The computer reaches the domain and the CA, and nothing happens.')
        'no-autoenrollment' = @('Autoenrollment is off by policy, or the template does not allow it.', 'Other certificates of this computer are renewed by themselves.')
        'manual-request' = @('The certificate was requested by a person or a script.', 'The certificate came by autoenrollment.')
    }
    'LOCAL_CERT_TEMPLATE_UNPUBLISHED' = @{
        Look = 'Look whether another published template names this one under "Superseded Templates".'
        'unpublished-by-cleanup' = @('No published template supersedes it, and certificates from it are in use.', 'A published template supersedes it.')
        'superseded-on-purpose' = @('A published template supersedes it.', 'No published template supersedes it.', 'Superseded: the published template', 'No published template supersedes it')
    }
    'OBJECT_EXPIRED' = @{
        Look = 'Look for a newer certificate with the same name in the same store: none means that the renewal was missed.'
        'renewal-missed' = @('No newer one exists.', 'A newer one exists.')
        'renewed-not-in-use' = @('A newer one exists, and the service still presents the old one.', 'No newer one exists.')
        'old-history' = @('A newer one exists and is in use.', 'The expired one is still in use.')
    }
    'OBJECT_EXPIRING' = @{
        Look = 'Look for a newer one with the same name, and ask who renews it.'
        'normal-lifecycle' = @('No newer one exists yet and the end date is near.', 'A newer one already exists.')
    }
    'OID_LINK_BROKEN' = @{
        Look = 'Search every domain of the forest for the group that the link names.'
        'group-deleted' = @('No domain of the forest holds the group.', 'A domain of the forest holds the group.')
        'not-readable' = @('An administrator of the other domain finds the group.', 'No administrator finds the group.')
    }
    'PUBLICATION_FAIL' = @{
        Look = 'Look at the log of the account or the CA that publishes: a refused write, or no attempt at all.'
        'permissions-on-target' = @('The log names a refused write.', 'The log shows no attempt to write.')
        'never-published' = @('The log shows no attempt to write.', 'The log names a refused write.')
    }
    'SIGNATURE_INVALID' = @{
        Look = 'Compare the authority key identifier of the object with the key identifiers of the CA: an earlier key of the same CA, or a key that the CA never had.'
        'wrong-generation' = @('The object was signed with an earlier or later key of the same CA.', 'The CA never had the key.')
        'tampered-or-wrong-file' = @('The CA never had the key that signed the object.', 'The key belongs to the CA.')
    }
    'TEMPLATE_ACL_UNREADABLE' = @{
        Look = 'Look at the directory findings of this run: a failed read there is the cause; none there leaves the permissions of the templates.'
        'directory-failed' = @('A directory finding of this run says that a read failed.', 'All directory reads worked.', 'see the discovery')
        'acl-restricted' = @('Other templates were read, and these were not.', 'No template was read.')
    }
    'TEMPLATE_OBJECT_MISSING' = @{
        Look = 'Look for the template on another domain controller: missing everywhere means deleted.'
        'template-deleted' = @('No domain controller that was asked holds the template.', 'Another domain controller holds the template.')
        'replication' = @('Another domain controller holds the template.', 'No domain controller that was asked holds the template.', 'Another domain controller \([^)]*\) holds', 'this is not a replication delay')
    }
    'TEMPLATE_UNPUBLISHED' = @{
        Look = 'Look at the list in the finding: the default templates of Windows need no action, your own copies may be old.'
        'defaults-and-leftovers' = @('The names are default templates or old copies.', 'A service or a person needs one of them today.')
    }
}
