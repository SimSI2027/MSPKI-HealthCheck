# Migration Planner knowledge (NIGHT-2, MIG-1; design: docs/MIGRATION-DESIGN.md). DATA ONLY, read with Import-PowerShellDataFile by
# src/Model/MigrationPlan.ps1. Never run. Commands named in the runbook are documentation that a person copies and runs; the product never
# runs a command it prints (design section 2).
# Rights (owner decision of NIGHT-2, "rights per runbook step"): every right names its least-privilege alternative where one exists and the
# Microsoft Learn page it was checked against (paraphrased, never copied). Verified = 'yes' when the page states it; 'verify' when no page
# states it exactly (the plan then says "verify").
@{
    Rights = @{
        AnyUser = @{ Name = 'Any domain user'; Where = 'a domain-joined management computer'; LeastPrivilege = 'Nothing more is needed.'; Source = 'docs/USER-GUIDE.md (made for a normal domain user first)'; Verified = 'yes' }
        LocalAdminSource = @{ Name = 'Local Administrators'; Where = 'the source server'; LeastPrivilege = 'No smaller right is enough: the backup, the service stop and the registry export run as a member of the local Administrators group of the source.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'; Verified = 'yes' }
        LocalAdminTarget = @{ Name = 'Local Administrators'; Where = 'the target server'; LeastPrivilege = 'No smaller right is enough: installing the role binaries and importing the registry need the local Administrators group of the target.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'; Verified = 'yes' }
        CaAdmin = @{ Name = 'CA Administrator (Manage CA)'; Where = 'the CA (source, then target)'; LeastPrivilege = 'A delegated CA Administrator instead of a forest-wide group: on an enterprise CA the default CA administrators are local Administrators, Enterprise Admins and Domain Admins; on a standalone CA, local Administrators.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority ; https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority ; https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/operate-certificate-revocation-crl-cdp'; Verified = 'yes' }
        CaManager = @{ Name = 'CA Manager (Issue and Manage Certificates)'; Where = 'the CA'; LeastPrivilege = 'Only for approving or revoking test certificates during validation; not needed for the move itself.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority'; Verified = 'yes' }
        EnterpriseInstall = @{ Name = 'Enterprise Admins (or a delegated enterprise CA installation)'; Where = 'the forest (Configuration partition), from the target server'; LeastPrivilege = 'Delegated installation: a group given the rights on the Public Key Services container (and the computer added to Cert Publishers) can install an enterprise CA without Enterprise Admins.'; Source = 'https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority ; https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn722303(v=ws.11)'; Verified = 'yes' }
        PksContainers = @{ Name = 'Enterprise Admins, or a delegated write right on the Public Key Services container'; Where = 'the forest (Configuration partition: AIA, CDP, Enrollment Services objects)'; LeastPrivilege = 'Full Control on the source CA''s AIA and CDP objects for the target''s computer account (the migration guide''s step, made by a member of Enterprise Admins); rights on the Public Key Services container delegated to a PKI admin group instead of Enterprise Admins (delegated enterprise CA installation).'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority ; https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn786430(v=ws.11)'; Verified = 'yes' }
        DomainJoin = @{ Name = 'Join computers to the domain'; Where = 'the target computer''s domain'; LeastPrivilege = 'A delegated right to join computers to one OU instead of Domain Admins.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'; Verified = 'yes' }
        DnsZone = @{ Name = 'DnsAdmins, or full control of the zone (zone-level delegation)'; Where = 'the DNS zone that holds the alias'; LeastPrivilege = 'A group with full control of that zone only, instead of DnsAdmins (which controls every zone). For one record, Microsoft documents no delegated alternative: its record pages name the Administrators group or equivalent, and delegation is described per zone.'; Source = 'https://learn.microsoft.com/en-us/windows-server/networking/dns/zone-types ; https://learn.microsoft.com/en-us/windows-server/networking/dns/manage-resource-records'; Verified = 'yes' }
        CertPublishers = @{ Name = 'Manage the membership of Cert Publishers'; Where = 'each domain of the forest where the CA publishes certificates'; LeastPrivilege = 'The delegated task "Modify the membership of a group" on the Cert Publishers group of each domain (Delegation of Control Wizard) instead of Domain Admins.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups ; https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegation-control-wizard'; Verified = 'yes' }
        # MIG-2 (DAY-3): the rights of the role steps. Checked on Microsoft Learn on 2026-12-10. NIGHT-3: each states the requirement Microsoft
        # documents; where Microsoft documents no delegated alternative the text says exactly that (no right is left "verify").
        TemplateAcl = @{ Name = 'Change the permissions of a certificate template (Domain Admins, or equivalent delegated permissions)'; Where = 'the forest (Certificate Templates container)'; LeastPrivilege = 'Microsoft documents "equivalent delegated permissions" as the alternative to Domain Admins for administering templates: Write on the one template object (its Security tab in the Certificate Templates console).'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates ; https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts'; Verified = 'yes' }
        EnrollServicesInstall = @{ Name = 'Enterprise Admins, and Request Certificates on the CA (CES installation)'; Where = 'the CA and the forest (the CES installation writes the CA''s Enrollment Services object)'; LeastPrivilege = 'Request Certificates on the CA is needed in any case. Microsoft documents no delegated alternative to Enterprise Admins (the Install-AdcsEnrollmentWebService reference names Domain Admins for an enterprise CA).'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-enrollment-web-service ; https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsenrollmentwebservice'; Verified = 'yes' }
        NdesInstall = @{ Name = 'Domain Admins for the NDES configuration with an enterprise CA (local Administrators on the CA with a standalone CA)'; Where = 'the forest (the RA certificates are enrolled from the CA during the configuration)'; LeastPrivilege = 'Microsoft documents no delegated alternative. The NDES service account itself needs only Request on the CA, Read and Enroll on the NDES template and membership of IIS_IUSRS on the NDES server.'; Source = 'https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsnetworkdeviceenrollmentservice ; https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/create-domain-user-account-ndes-service-account'; Verified = 'yes' }
        SpnWrite = @{ Name = 'Write the servicePrincipalName of the NDES service account (Domain Admins or Enterprise Admins, or delegated read and write of that attribute)'; Where = 'the NDES service account in the directory'; LeastPrivilege = 'Read and write of servicePrincipalName on that one account ("Validated write to service principal name"), delegated instead of Domain Admins or Enterprise Admins.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/how-to-configure-spn ; https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/setspn'; Verified = 'yes' }
        # LAB-7 (MR-21): the services on other servers that work with the CA.
        LocalAdminService = @{ Name = 'Local Administrators'; Where = 'each other server whose service works with this CA'; LeastPrivilege = 'No smaller right is enough: the role services are removed and configured by that server''s local Administrators.'; Source = 'https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsenrollmentwebservice'; Verified = 'yes' }
        DelegationWrite = @{ Name = 'Set delegation on the CES service account (Domain Admins, or an account with the right to trust accounts for delegation)'; Where = 'the CES service account in the directory'; LeastPrivilege = 'The user right "Enable computer and user accounts to be trusted for delegation" on the domain controllers, with write access to that one account, instead of Domain Admins.'; Source = 'https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/enable-computer-and-user-accounts-to-be-trusted-for-delegation'; Verified = 'yes' }
        LocalAdminShareHost = @{ Name = 'Local Administrators'; Where = 'the server that holds the publishing share'; LeastPrivilege = 'No smaller right is enough: share and folder permissions are changed by that server''s administrators.'; Source = 'https://learn.microsoft.com/en-us/powershell/module/smbshare/grant-smbshareaccess'; Verified = 'yes' }
        OfflineRootAdmin = @{ Name = 'The offline root''s local Administrators'; Where = 'the offline root (old and new), with no network'; LeastPrivilege = 'No smaller right is enough: a standalone CA''s administrators are its local Administrators.'; Source = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'; Verified = 'yes' }
    }
    Phases = @(
        @{ Id = 'Prepare'; Title = 'Prepare'; What = 'Inventory, backups planned, prerequisites.' }
        @{ Id = 'PreStage'; Title = 'Pre-stage the target'; What = 'Build, join, install prerequisites, aliases planned.' }
        @{ Id = 'Coexistence'; Title = 'Coexistence'; What = 'What runs where during the change.' }
        @{ Id = 'Cutover'; Title = 'Cutover'; What = 'Stop the old CA, move the key and database, install the role, restore, move aliases.'; WhatNoCA = 'Install the roles on the target, then move the names and addresses.' }
        @{ Id = 'Validate'; Title = 'Validate'; What = 'Checks, then the before/after comparison.' }
        @{ Id = 'Rollback'; Title = 'Rollback'; What = 'What to do at each point; the old server is kept intact and off until validation passes.' }
        @{ Id = 'Decommission'; Title = 'Decommission'; What = 'Retire the old server for good; remove what still names it.' }
    )
    # The plain words of the plan's own codes: the ONE table that the written plan (Markdown, HTML), the comparison, the map data and the
    # window page share (Get-MspkiMigrationWord). The data keeps its codes; nobody has to read them. The phases have their titles above.
    Words = @{
        # How an address depends on the server that is replaced.
        Address = @{
            HostName = 'Names this server'; HostAddress = 'Names this server''s IP address'; Alias = 'Alias of this server'; AliasElsewhere = 'Alias of another server'
            OtherHost = 'Another server'; DirectoryHostPath = 'In the directory, under this server''s name'; DirectoryPath = 'In the directory, no server named'
            Unresolved = 'Not known where it points'
        }
        # The result of a rule.
        Result = @{ Blocker = 'Blocker'; Prerequisite = 'Prerequisite'; Risk = 'Risk'; Info = 'For information'; NotKnown = 'Not known'; NotApplicable = 'Does not apply' }
        # How well a fact is known.
        Evidence = @{ Confirmed = 'Confirmed'; Inferred = 'Inferred'; Unresolved = 'Not known'; Inaccessible = 'Needs rights'; NotApplicable = 'Does not apply' }
        # Which kind of date "live until" is.
        Until = @{ Confirmed = 'the latest one seen'; Inferred = 'upper bound'; Unresolved = 'not known' }
        # What keeps an old address alive.
        Case = @{ Directory = 'Old directory location'; Name = 'Old host name'; Address = 'Old IP address' }
        Verdict = @{ Ready = 'Ready'; ReadyWithPrerequisites = 'Ready with prerequisites'; NotEnoughEvidence = 'Not enough evidence'; Blocked = 'Blocked' }
        Complexity = @{ Low = 'Low'; Medium = 'Medium'; High = 'High'; VeryHigh = 'Very high' }
        Role = @{
            CA = 'Certification authority'; WebEnrollment = 'Web Enrolment'; OCSP = 'Online Responder (OCSP)'; CES = 'Enrolment web service (CES)'
            CEP = 'Enrolment policy web service (CEP)'; NDES = 'NDES (SCEP)'; WebPublishing = 'Web publishing of CRLs and CA certificates'
        }
        CaType = @{
            EnterpriseRoot = 'Enterprise root CA'; EnterpriseSubordinate = 'Enterprise subordinate CA'; StandaloneRoot = 'Standalone root CA'
            StandaloneSubordinate = 'Standalone subordinate CA'
        }
        # The map: what a node is, and what a line between two nodes means (read from its start to its end).
        Node = @{
            Server = 'Server'; CA = 'Certification authority'; Key = 'CA key'; Database = 'CA database'; Role = 'Role'; Address = 'Address'; Alias = 'Alias'
            Template = 'Template'; Consumers = 'Consumers'
        }
        Link = @{
            hostedOn = 'runs on'; signsFor = 'signs for'; databaseOf = 'database of'; publishedFor = 'published for'; servedVia = 'served through'
            servedBy = 'served by'; resolvesTo = 'points at'; enrollsThrough = 'enrols through'; dependsOn = 'depends on'
            coexistencePublishedBy = 'also published by, for a time'; coexistenceServedBy = 'also served by, for a time'
        }
        # The comparison of the run before the move with the run after it.
        Comparison = @{
            Same = 'Same'; Changed = 'Changed'; Moved = 'Moved'; Answering = 'Answers'; Fixed = 'Fixed'; StoppedAnswering = 'Stopped answering'; StillFailing = 'Still failing'
            Current = 'Current'; NotCurrent = 'Not current'; Leftover = 'Leftover'; Disappeared = 'Gone'; New = 'New'; NotKnown = 'Not known'
        }
    }
    Rules = @{
        'MR-01' = @{ Title = 'Addresses that name the host are inside issued certificates (coexistence until they expire)'; Card = 'addresses-live' }
        'MR-02' = @{ Title = 'Addresses use an alias that points at this host'; Card = 'aliases' }
        'MR-03' = @{ Title = 'CA key in a hardware security module'; Card = 'one-key' }
        'MR-04' = @{ Title = 'CA key on a legacy CryptoAPI provider'; Card = 'one-key' }
        'MR-05' = @{ Title = 'Key archival: archived keys travel with the database'; Card = 'one-key' }
        'MR-06' = @{ Title = 'Policy or exit module that is not the Microsoft default'; Card = 'ca-name' }
        'MR-08' = @{ Title = 'Several roles on one server'; Card = 'more-than-one-job' }
        'MR-09' = @{ Title = 'Enrolment web services (CEP, CES) other forests may use'; Card = 'more-than-one-job' }
        'MR-10' = @{ Title = 'NDES: service account, SPN, RA certificates, connectors'; Card = 'more-than-one-job' }
        'MR-11' = @{ Title = 'Online Responder: revocation configurations and signing certificates'; Card = 'more-than-one-job' }
        'MR-12' = @{ Title = 'The enrolment object''s host name'; Card = 'ca-name' }
        'MR-15' = @{ Title = 'Publishing paths: shares and folder permissions'; Card = 'more-than-one-job' }
        'MR-07' = @{ Title = 'CAPolicy.inf on the source'; Card = 'ca-name' }
        'MR-13' = @{ Title = 'Database and log size'; Card = 'one-key' }
        'MR-14' = @{ Title = 'Offline root: finish inside the current CRL''s validity'; Card = 'offline-root' }
        'MR-16' = @{ Title = 'The target''s Windows supports the CA''s algorithms'; Card = 'ca-name' }
        'MR-17' = @{ Title = 'CA certificate near renewal'; Card = 'one-key' }
        'MR-18' = @{ Title = 'Templates that only this CA publishes'; Card = 'one-key' }
        'MR-19' = @{ Title = 'Network paths to the new address'; Card = 'addresses-live' }
        'MR-20' = @{ Title = 'Consumers outside the PKI'; Card = 'more-than-one-job' }
        'MR-21' = @{ Title = 'Services on other servers that work with this CA'; Card = 'more-than-one-job' }
    }
    Cards = @{
        'ca-name' = @{ Title = 'The CA''s name is not the server''s name'; Text = 'A CA can move to a server with another host name and keep its name, its key and its database. Clients mostly care about the CA''s name and its addresses, not the server.' }
        'addresses-live' = @{ Title = 'Addresses printed in certificates live until those certificates expire'; Text = 'Every certificate carries AIA and CDP addresses that cannot be edited. An address that names the old server must keep answering until the last certificate carrying it expires. Standard remedies: for a directory path, the new CA also publishes there (publication only, never in new certificates); for a host name, the old name becomes an alias of the new server; for an IP address, the new server takes it over. Each ends on a date, then it is removed.' }
        'aliases' = @{ Title = 'Aliases are your friend'; Text = 'An address built on a DNS alias moves by pointing the alias at the new server. An address built on a host name does not.' }
        'one-key' = @{ Title = 'One key, one place, one active CA'; Text = 'The CA''s private key and database move together. The old CA is stopped before the new one starts issuing, or the two databases split.' }
        'offline-root' = @{ Title = 'An offline root is moved differently'; Text = 'No enrolment, no directory enrolment object; its risk is the CRL window: the move must finish before its CRL expires.' }
        'more-than-one-job' = @{ Title = 'A server often does more than one job'; Text = 'Web enrolment, OCSP, CEP, CES and NDES each move in their own way, and a move is a good moment to separate them.' }
    }
    # Owner decision D72 (DAY-3): "Blocked" means only that the move cannot start and no known in-place remedy exists. These are the only
    # conditions a rule may report as a blocker (tests/Day3.MigrationRules.Tests.ps1); everything else with a remedy is a prerequisite, and
    # missing evidence is "Not enough evidence". docs/MIGRATION-DESIGN.md section 17 lists the same.
    BlockingConditions = @(
        @{ Rule = 'MR-06'; Condition = 'A policy or exit module that is not the Microsoft default, whose installer, version and configuration are not known.'; Why = 'The CA cannot start on the target without the module, and this tool cannot tell where to get it or how it was configured.' }
        @{ Rule = 'MR-16'; Condition = 'The CA key is post-quantum and the planned target Windows cannot use it (older than Windows Server 2025 with KB5087539, build 26100.32860).'; Why = 'The target cannot load the key: the move cannot start on that Windows. Choose a target that supports it.' }
    )
    # MR-20 (always shown, never claimed complete): consumers this read-only tool cannot see.
    Consumers = @(
        'VPN and Wi-Fi (NPS) servers that trust this CA or check its CRL'
        'Intune certificate connectors and cloud certificate profiles that name this CA or its NDES'
        'Domain controllers and LDAPS servers whose certificates this CA issued (renewal goes to the new host after the move)'
        'Applications with mutual TLS that pin this CA or its intermediate certificate'
        'Scripts and tools that name the CA''s configuration string (host\CA name)'
        'Monitoring that watches the old host name or address'
        'Firewall rules that allow clients to reach the old host''s address (CRL, AIA, enrolment)'
    )
    # MR-19 (design correction of NIGHT-2): the product tests paths from the computer it runs on only.
    NetworkNote = 'This tool tests addresses from the computer it runs on only. Reachability from other client networks, and to the new server''s address, cannot be tested from here: run this health check on a client of each network after the move (the before/after comparison then covers it).'
}
