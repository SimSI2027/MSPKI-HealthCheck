# Migration Planner runbook, scenario "Replace a server", CA role (NIGHT-2, MIG-1; design section 10). DATA ONLY: read with
# Import-PowerShellDataFile by src/Model/MigrationPlan.ps1, never run, loaded or dot-sourced. The commands are documentation: a person reads,
# copies and runs them on the machine and as the account each step names; the product never runs a command it prints (design section 2;
# tests/Night2.Migration.Tests.ps1 proves that no product code runs this text). tests/Hygiene.Tests.ps1 lets this one file name changes
# (services, registry, directory, certutil), as it does for the fix catalog; every AV/EDR pattern stays banned here too.
# Placeholders: {Name} is filled from the plan; a value with no evidence becomes <UNRESOLVED: what is missing>; a value only the user can
# choose stays <IN CAPITALS> (design section 5).
# Machine: Source, Target, Management, Dns, Client. Right: a key of Rights in src/Knowledge/Migration.psd1. When: Always, Enterprise,
# Offline, Online (not an offline root), or Rule:MR-nn (the step is in the plan only when that rule applies).
@{
    Steps = @(
        # ---- Prepare
        @{ Id = 'P-01'; Phase = 'Prepare'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Subject')
            What = 'Save a "before" run of this health check.'
            Why = 'The comparison after the move needs it: CA identity, addresses, CRLs, directory objects (design section 11). Run it as an administrator of the CA host for the full picture; a normal user gets everything except the CA-side settings.'
            Command = '.\Invoke-MspkiHealthCheck.ps1 -OutputPath .\migration-before -NoOpen'
            Expected = 'A results.json that lists {CAName}.'; Check = 'Open the report: {CAName} is listed with its addresses.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-02'; Phase = 'Prepare'; When = 'Online'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('CA')
            What = 'Write down the CA''s configuration.'
            Why = 'The registry settings carry the validity and CRL periods, the publication addresses with their tokens and the modules; the target must get the same.'
            Command = 'certutil -getreg CA\* > "<BACKUP FOLDER>\ca-config-before.txt"'
            Expected = 'The file lists CRLPublicationURLs, CACertPublicationURLs, ValidityPeriod and CRLPeriod. This run read: {ConfigSummary}.'; Check = 'Compare the file with the values this plan lists.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-03'; Phase = 'Prepare'; When = 'Rule:MR-18'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Templates')
            What = 'List the templates that only this CA publishes and agree the cutover window with their owners.'
            Why = 'Enrolment for them stops from the moment the old CA stops (step X-04) until the new one starts (step X-09): {OnlyHereTemplates}.'
            Command = 'certutil -config "{Config}" -catemplates'
            Expected = 'The list includes {OnlyHereTemplates}.'; Check = 'Each owner has agreed the window: <UNRESOLVED: cutover window length (it cannot be measured from here)>.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-04'; Phase = 'Prepare'; When = 'Rule:MR-07'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('CA')
            What = 'Copy CAPolicy.inf from the source.'
            Why = 'It sets the CA''s renewal and extension settings at installation; the target must have the same file before the role is configured (MR-07). {CaPolicySummary}'
            Command = 'Copy-Item -LiteralPath "$env:windir\CAPolicy.inf" -Destination "<BACKUP FOLDER>\"'
            Expected = 'A copy of CAPolicy.inf in the backup folder.'; Check = 'Open the copy and compare it with the source.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-05'; Phase = 'Prepare'; When = 'Rule:MR-06'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('CA')
            What = 'Find the installer of each module that is not the Microsoft default.'
            Why = 'A custom policy or exit module must be installed and registered on the target before the CA starts there (MR-06): {Modules}.'
            Command = 'certutil -getreg policy\Active ; certutil -getreg exit\Active'
            Expected = 'The module names this plan lists. Installer of each: <UNRESOLVED: where the installer and the licence of each module come from (this tool cannot read it)>.'; Check = 'The vendor or the team that wrote the module confirms the version for the target''s Windows.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-06'; Phase = 'Prepare'; When = 'Online'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Database')
            What = 'Check the target''s disk for the database and its logs.'
            Why = 'The database and logs move as they are (MR-13): {DbSummary}.'
            Command = 'Get-Volume | Format-Table DriveLetter, SizeRemaining, Size'
            Expected = 'Free space on the target volume larger than the database and logs together, with room to grow.'; Check = 'Note the volume for the restore in step X-08.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-07'; Phase = 'Prepare'; When = 'Offline'; Machine = 'Source'; Right = @('OfflineRootAdmin'); Context = 'Elevated'; Touches = @('CRL')
            What = 'Publish a fresh CRL on the offline root before starting, and copy it to every place the hierarchy reads it from.'
            Why = 'The move must finish inside the CRL''s validity (MR-14). The current CRL is valid until {CrlNextUpdate}.'
            Command = 'certutil -crl'
            Expected = 'A new CRL in %windir%\System32\CertSrv\CertEnroll with a new "next update" date.'; Check = 'certutil -dump <the new .crl file>: check "Next Update".'; Rollback = 'Nothing else has changed.' }
        @{ Id = 'P-08'; Phase = 'Prepare'; When = 'Rule:MR-17'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('CA')
            What = 'Decide when to renew the CA certificate: before the move or after it, never during it.'
            Why = 'The CA certificate is valid until {CaNotAfter} (MR-17).'
            Command = ''
            Expected = 'A date agreed for the renewal, outside the cutover.'; Check = 'The renewal is in the change calendar.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-09'; Phase = 'Prepare'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Consumers')
            What = 'Go through the list of consumers outside the PKI (MR-20).'
            Why = 'This read-only tool cannot see who uses the CA outside the PKI; the list is never complete: {Consumers}.'
            Command = ''
            Expected = 'An owner for each consumer that names the CA, its host or its address.'; Check = 'Each owner knows the cutover window.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-10'; Phase = 'Prepare'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Network')
            What = 'Plan the network checks from each client network (MR-19).'
            Why = '{NetworkNote}'
            Command = ''
            Expected = 'A client of each network chosen for a run after the move.'; Check = 'Firewall rules for the target''s address: <UNRESOLVED: the target''s address and the client networks (not discoverable from here)>.'; Rollback = 'Nothing has changed yet.' }
        # ---- Pre-stage the target
        @{ Id = 'S-01'; Phase = 'PreStage'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Build the target server: {TargetHost} with {TargetOS}.'
            Why = 'The target''s Windows must support the CA''s key and signature algorithm (MR-16): {AlgorithmSummary}.'
            Command = ''
            Expected = 'Windows installed and patched; the clock is right.'; Check = 'winver; w32tm /query /status'; Rollback = 'Nothing on the source has changed.' }
        @{ Id = 'S-02'; Phase = 'PreStage'; When = 'Enterprise'; Machine = 'Target'; Right = @('DomainJoin'); Context = 'Elevated'; Touches = @('Target')
            What = 'Join the target to the domain {Domain}.'
            Why = 'An enterprise CA needs a domain member.'
            Command = 'Add-Computer -DomainName {Domain} -Restart'
            Expected = 'The target restarts as a domain member.'; Check = 'nltest /sc_verify:{Domain}'; Rollback = 'Nothing on the source has changed.' }
        @{ Id = 'S-03'; Phase = 'PreStage'; When = 'Offline'; Machine = 'Target'; Right = @('OfflineRootAdmin'); Context = 'Elevated'; Touches = @('Target')
            What = 'Keep the new offline root out of any domain and off the network.'
            Why = 'A standalone offline root is a workgroup computer; the key never touches a network (learning card "An offline root is moved differently").'
            Command = ''
            Expected = 'A workgroup computer with no network adapter connected.'; Check = 'Get-NetAdapter shows no connected adapter.'; Rollback = 'Nothing on the source has changed.' }
        @{ Id = 'S-04'; Phase = 'PreStage'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Install the Certification Authority role binaries only. Do not configure the role yet.'
            Why = 'The role is configured with the existing key in step X-07.'
            Command = 'Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools'
            Expected = 'Success: True, the role installed and not configured.'; Check = 'Get-WindowsFeature ADCS-Cert-Authority'; Rollback = 'Uninstall-WindowsFeature ADCS-Cert-Authority' }
        @{ Id = 'S-05'; Phase = 'PreStage'; When = 'Rule:MR-06'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Install and register the custom modules on the target: {Modules}.'
            Why = 'The CA does not start with a module that is not registered (MR-06).'
            Command = '<UNRESOLVED: the vendor''s installer for each module>'
            Expected = 'Each module registered.'; Check = 'The module''s own check, or its class registered under HKLM\SOFTWARE\Classes.'; Rollback = 'The vendor''s uninstaller.' }
        @{ Id = 'S-06'; Phase = 'PreStage'; When = 'Rule:MR-07'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Put the copy of CAPolicy.inf into the target''s Windows folder, before the role is configured.'
            Why = 'It is read only when the role is configured (MR-07).'
            Command = 'Copy-Item -LiteralPath "<BACKUP FOLDER>\CAPolicy.inf" -Destination "$env:windir\"'
            Expected = 'The file is in the target''s Windows folder.'; Check = 'Get-Content "$env:windir\CAPolicy.inf"'; Rollback = 'Remove the file.' }
        @{ Id = 'S-07'; Phase = 'PreStage'; When = 'Rule:MR-02'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Alias')
            What = 'Lower the time to live of the aliases a day before the cutover: {Aliases}.'
            Why = 'Clients then follow the alias to the target quickly after step X-10 (MR-02).'
            Command = 'In DNS Manager, or Set-DnsServerResourceRecord on a DNS server of the zone: time to live 5 minutes for each alias.'
            Expected = 'Each alias answers with a short time to live.'; Check = 'Resolve-DnsName <alias> -Type CNAME (look at TTL).'; Rollback = 'Set the time to live back.' }
        @{ Id = 'S-08'; Phase = 'PreStage'; When = 'Rule:MR-01'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Write down the coexistence items, each with its remedy and its end date: {CoexistenceList}.'
            Why = 'Certificates already issued carry these addresses until the dates shown (MR-01, owner decision D71). Each one keeps answering through its standard remedy until then, and is removed in the decommission phase. If the CA''s own setting names the old host literally (not a token such as %1 or %2), new certificates keep carrying it: correct the setting before the import in step X-09.'
            Command = ''
            Expected = 'A dated list of coexistence items, agreed with the PKI owner.'; Check = 'Each item names its remedy, its end date and who removes it.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'S-09'; Phase = 'PreStage'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Lower the time to live of the old host''s DNS record a day before the cutover: {CoexNames}.'
            Why = 'Clients then follow the old name to the target quickly after step X-16.'
            Command = 'In DNS Manager, or Set-DnsServerResourceRecord on a DNS server of the zone: time to live 5 minutes for the A record of {SourceLabel}.'
            Expected = 'The old host''s record answers with a short time to live.'; Check = 'Resolve-DnsName {SourceHost} (look at TTL).'; Rollback = 'Set the time to live back.' }
        # ---- Coexistence
        @{ Id = 'C-01'; Phase = 'Coexistence'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Source', 'Target')
            What = 'Until step X-04 the old CA issues and the target holds only the role binaries.'
            Why = 'One key, one place, one active CA: the old CA stops before the new one starts, or the two databases split.'
            Command = ''
            Expected = 'One CA issuing at any time.'; Check = 'The target''s Certificate Services is not configured until step X-07.'; Rollback = 'Nothing has changed yet.' }
        # ---- Cutover
        @{ Id = 'X-01'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('CaAdmin', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('CRL')
            What = 'Publish a last CRL from the source, with a longer validity than usual.'
            Why = 'Clients keep a valid CRL while the CA is moving; Microsoft''s migration procedure publishes a CRL with an extended validity first (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority). Set the period back before the registry export in step X-03, so the target keeps the usual period ({ConfigSummary}).'
            Command = 'certutil -setreg CA\CRLPeriodUnits <LONGER PERIOD UNITS> ; Restart-Service CertSvc ; certutil -crl ; certutil -setreg CA\CRLPeriodUnits <USUAL PERIOD UNITS>'
            Expected = 'A new CRL in every place the CA publishes to.'; Check = 'certutil -dump on the new CRL: "This Update" is now.'; Rollback = 'Nothing to undo.' }
        @{ Id = 'X-02'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('CaAdmin', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('Key', 'Database')
            What = 'Back up the CA''s key and database.'
            Why = 'The key and the database move together (one key, one place).'
            Command = 'Backup-CARoleService -Path "<BACKUP FOLDER>" -Password (Read-Host -AsSecureString -Prompt "Backup password")'
            Expected = 'The backup folder holds the key file (.p12) and a Database folder.'; Check = 'Get-ChildItem -Recurse "<BACKUP FOLDER>"'; Rollback = 'Nothing has changed on the CA.' }
        @{ Id = 'X-03'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('CA')
            What = 'Export the CA''s registry settings.'
            Why = 'They are imported on the target in step X-09.'
            Command = 'reg export "HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration" "<BACKUP FOLDER>\CertSvc-Configuration.reg"'
            Expected = 'The .reg file holds a key named {CAName}.'; Check = 'Open the file and find {CAName}.'; Rollback = 'Nothing has changed on the CA.' }
        @{ Id = 'X-04'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'CA')
            What = 'Stop the old CA and keep it from starting.'
            Why = 'From here no certificate is issued until step X-09 (rollback point R-01).'
            Command = 'Stop-Service CertSvc ; Set-Service CertSvc -StartupType Disabled'
            Expected = 'Certificate Services stopped and disabled.'; Check = 'Get-Service CertSvc'; Rollback = 'R-01.' }
        @{ Id = 'X-05'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source')
            What = 'Copy the backup folder to the target and shut the source down. Keep the source intact and off until validation passes.'
            Why = 'Microsoft recommends removing the CA role service from the source before installing it on the target (removing it also deletes the CA''s directory configuration); its documented alternative is to disable Certificate Services and shut the source down before the installation on the target (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority). This plan uses the documented alternative because the untouched source is the rollback (design section 10); the role is removed in step D-02, after validation.'
            Command = 'Get-Service CertSvc (Stopped, Disabled since step X-04: Set-Service CertSvc -StartupType Disabled) ; Stop-Computer'
            Expected = 'The source is off; the backup is on the target.'; Check = 'The source does not answer; the target holds <BACKUP FOLDER>.'; Rollback = 'R-02.' }
        @{ Id = 'X-06'; Phase = 'Cutover'; When = 'Enterprise'; Machine = 'Target'; Right = @('EnterpriseInstall', 'LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target', 'CA', 'Key', 'ADObjects')
            What = 'Configure the CA on the target with the existing key: {CAName}, {CAType}.'
            Why = 'The CA keeps its name and key; only the server changes (learning card "The CA''s name is not the server''s name"). -OverwriteExistingCAinDS is not needed: its reference page describes it for a reused server with the same computer name, and the target has a new name (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority).'
            Command = 'Install-AdcsCertificationAuthority -CAType {CATypeParameter} -CertFile "<BACKUP FOLDER>\{CAName}.p12" -CertFilePassword (Read-Host -AsSecureString -Prompt "Backup password")'
            Expected = 'The CA is configured with the existing certificate.'; Check = 'certutil -cainfo name ; the CA certificate thumbprint is {CaThumbprint}.'; Rollback = 'R-02.' }
        @{ Id = 'X-07'; Phase = 'Cutover'; When = 'Offline'; Machine = 'Target'; Right = @('OfflineRootAdmin'); Context = 'Elevated'; Touches = @('Target', 'CA', 'Key')
            What = 'Configure the offline root on the target with the existing key: {CAName}.'
            Why = 'The root keeps its name and key; only the computer changes.'
            Command = 'Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CertFile "<BACKUP FOLDER>\{CAName}.p12" -CertFilePassword (Read-Host -AsSecureString -Prompt "Backup password")'
            Expected = 'The root CA is configured with the existing certificate.'; Check = 'certutil -cainfo name ; the CA certificate thumbprint is {CaThumbprint}.'; Rollback = 'R-02.' }
        @{ Id = 'X-08'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('CaAdmin', 'LocalAdminTarget'); Context = 'Elevated'; Touches = @('Database')
            What = 'Restore the CA database on the target.'
            Why = 'The issued and revoked certificates move with the CA.'
            Command = 'Stop-Service CertSvc ; Restore-CARoleService -Path "<BACKUP FOLDER>" -DatabaseOnly -Force'
            Expected = 'The restore ends without an error.'; Check = 'The database folder holds the restored files.'; Rollback = 'R-02.' }
        @{ Id = 'X-09'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('CA')
            What = 'Import the registry settings and start the CA.'
            Why = 'The target gets the same periods, addresses and modules. Before the import, edit the file: every value that names {SourceHost} or {SourceShort} (CAServerName, and the database paths if they differ) must name the target.'
            Command = 'reg import "<BACKUP FOLDER>\CertSvc-Configuration.reg" ; Start-Service CertSvc'
            Expected = 'Certificate Services running on the target.'; Check = 'certutil -getreg CA\CRLPublicationURLs ; Get-Service CertSvc'; Rollback = 'R-02.' }
        @{ Id = 'X-10'; Phase = 'Cutover'; When = 'Rule:MR-02'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Alias')
            What = 'Point the aliases at the target: {Aliases}.'
            Why = 'Addresses built on an alias move with it (MR-02).'
            Command = 'For each alias, change the CNAME (or A record) to {TargetHost} in DNS Manager, or with the DnsServer cmdlets on a DNS server of the zone.'
            Expected = 'Each alias resolves to the target.'; Check = 'Resolve-DnsName <alias>'; Rollback = 'R-03.' }
        @{ Id = 'X-11'; Phase = 'Cutover'; When = 'Rule:MR-01/Directory'; Machine = 'Target'; Right = @('CaAdmin', 'LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress', 'CRL')
            What = 'Make the new CA also publish its CRLs to the old directory location {CoexDirectoryContainer}, publication only, until {CoexDirectoryUntil}.'
            Why = 'Certificates already issued name that directory path in their CDP (MR-01, owner decision D71). Publication only: the extra location is never included in new certificates, so nothing new depends on it. The old host''s name is written literally instead of the %2 token, which now names the target.'
            Command = '{CoexDirectoryAdd} ; Restart-Service CertSvc ; certutil -crl'
            Expected = 'The CA lists the extra location with publication only.'; Check = 'certutil -getreg CA\CRLPublicationURLs : the new entry starts with 65 or 1 (publish, never 2 = in certificates).'; Rollback = 'Remove-CACrlDistributionPoint with the same address, then Restart-Service CertSvc.' }
        @{ Id = 'X-12'; Phase = 'Cutover'; When = 'Enterprise'; Machine = 'Management'; Right = @('CertPublishers', 'PksContainers'); Context = 'Not elevated'; Touches = @('ADObjects')
            What = 'Give the target''s computer account what the source had in the directory.'
            Why = 'The CA publishes its certificate and CRLs to the directory as its computer account: membership of Cert Publishers in each domain, and write access to its AIA and CDP objects.'
            Command = 'Add the target computer account to Cert Publishers in each domain (Active Directory Users and Computers); check the security of its AIA and CDP objects (Enterprise PKI console, Manage AD Containers).'
            Expected = 'The target is a member of Cert Publishers; it can write its objects.'; Check = 'The next CRL publication in step X-13 reaches the directory.'; Rollback = 'Remove the membership.' }
        @{ Id = 'X-15'; Phase = 'Cutover'; When = 'Rule:MR-01/Directory'; Machine = 'Management'; Right = @('PksContainers'); Context = 'Not elevated'; Touches = @('ADObjects', 'HostAddress')
            What = 'Let the target''s computer account write the CRL objects in the old location {CoexDirectoryContainer}.'
            Why = 'The objects there were created by the source''s computer account; the new CA publishes to them as its own computer account (step X-11).'
            Command = 'In the Enterprise PKI console (Manage AD Containers, CDP Container) or ADSI Edit: give the target''s computer account Full Control on the CRL objects under {CoexDirectoryContainer}.'
            Expected = 'The target''s computer account is listed on those objects.'; Check = 'After step X-13: certutil -url on an old certificate (Retrieve) shows the new CRL at the old directory path.'; Rollback = 'Remove the permission.' }
        @{ Id = 'X-13'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('CaAdmin'); Context = 'Elevated'; Touches = @('CRL')
            What = 'Publish a CRL and the CA certificate from the target.'
            Why = 'It proves that every publication path works from the new host.'
            Command = 'certutil -crl'
            Expected = 'A new CRL in every place in CRLPublicationURLs.'; Check = 'Each address in this plan''s address list answers with the new CRL.'; Rollback = 'Nothing to undo.' }
        @{ Id = 'X-14'; Phase = 'Cutover'; When = 'Offline'; Machine = 'Management'; Right = @('PksContainers'); Context = 'Not elevated'; Touches = @('CRL', 'ADObjects')
            What = 'Copy the offline root''s new CRL (removable media) to the web folder and the directory.'
            Why = 'The hierarchy reads the root''s CRL there; the root itself never touches the network.'
            Command = 'certutil -dspublish -f "<CRL FILE>" ; Copy-Item "<CRL FILE>" "<WEB FOLDER>"'
            Expected = 'The new CRL at every address in this plan.'; Check = 'certutil -url on a subordinate CA certificate (Retrieve).'; Rollback = 'Nothing to undo.' }
        @{ Id = 'X-16'; Phase = 'Cutover'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Point the old host name at the target: {CoexNames} becomes an alias of {TargetHost} until {CoexNameUntil}.'
            Why = 'Certificates already issued name the old host in their addresses (MR-01, owner decision D71). The source is off since step X-05, so its own record can go; the target must answer the same paths (its web server serves the CRL and certificate folder once the CA runs there).'
            Command = 'On a DNS server of the zone: Remove-DnsServerResourceRecord -ZoneName "{Domain}" -RRType A -Name "{SourceLabel}" ; Add-DnsServerResourceRecordCName -ZoneName "{Domain}" -Name "{SourceLabel}" -HostNameAlias "{TargetHost}"'
            Expected = 'The old name resolves to the target.'; Check = 'Resolve-DnsName {SourceHost} -Type CNAME ; then certutil -url on an old certificate (Retrieve).'; Rollback = 'R-04.' }
        @{ Id = 'X-17'; Phase = 'Cutover'; When = 'Rule:MR-01/Address'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress')
            What = 'Give the target the old address {CoexAddresses} as an extra address until {CoexAddressUntil}.'
            Why = 'Certificates already issued name the old server by its IP address (MR-01, owner decision D71). The source is off since step X-05, so the address is free.'
            Command = 'New-NetIPAddress -InterfaceAlias "<INTERFACE>" -IPAddress {CoexAddresses} -PrefixLength <PREFIX LENGTH> -SkipAsSource $true'
            Expected = 'The target answers at the old address.'; Check = 'certutil -url on an old certificate (Retrieve).'; Rollback = 'R-05.' }
        # ---- Validate
        @{ Id = 'V-01'; Phase = 'Validate'; When = 'Online'; Machine = 'Client'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Templates')
            What = 'Request a test certificate from the new CA, from a template it publishes ({OnlyHereTemplates}).'
            Why = 'It proves enrolment through the new host.'
            Command = 'Get-Certificate -Template <TEMPLATE NAME> -CertStoreLocation Cert:\CurrentUser\My'
            Expected = 'Status Issued.'; Check = 'The certificate''s issuer is {CAName}.'; Rollback = 'R-02 if it fails.' }
        @{ Id = 'V-02'; Phase = 'Validate'; When = 'Always'; Machine = 'Client'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('HostAddress', 'Alias', 'CRL')
            What = 'Check every address of an old and a new certificate.'
            Why = 'Old certificates carry the old addresses (MR-01), new ones the configured addresses.'
            Command = 'certutil -verify -urlfetch <CERTIFICATE FILE>'
            Expected = 'Every AIA and CDP address verified.'; Check = 'No "error" line in the output.'; Rollback = 'R-03 for an alias; R-02 otherwise.' }
        @{ Id = 'V-03'; Phase = 'Validate'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Subject')
            What = 'Run this health check again and compare it with the "before" run.'
            Why = 'The comparison shows the CA identity unchanged, every address answering from its new place, CRLs current, directory objects updated and what disappeared (design section 11).'
            Command = '.\Invoke-MspkiHealthCheck.ps1 -OutputPath .\migration-after -NoOpen -MigrationPlan "{CAName}" -MigrationBefore .\migration-before\<RUN FOLDER>\results.json'
            Expected = 'The comparison says "same CA" and lists no address that stopped answering.'; Check = 'migration-compare files in the output folder.'; Rollback = 'R-02 or R-03, by what failed.' }
        # ---- Rollback
        @{ Id = 'R-01'; Phase = 'Rollback'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'CA')
            What = 'Before step X-05: start the old CA again.'
            Why = 'Nothing has moved yet.'
            Command = 'Set-Service CertSvc -StartupType Automatic ; Start-Service CertSvc'
            Expected = 'The old CA issues again.'; Check = 'On the source: certutil -cainfo name, and Get-Service CertSvc (Running).'; Rollback = '' }
        @{ Id = 'R-02'; Phase = 'Rollback'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'Target', 'CA')
            What = 'After step X-05: stop the new CA, power the target off, and start the source again.'
            Why = 'The source was kept intact and off; it is the rollback.'
            Command = 'On the target: Stop-Service CertSvc ; Stop-Computer. On the source: Set-Service CertSvc -StartupType Automatic ; Start-Service CertSvc'
            Expected = 'Only the old CA runs; certificates issued by the new CA in the meantime are in its database only.'; Check = 'On the source: certutil -cainfo name, and Get-Service CertSvc (Running). Certificates issued on the target between X-09 and now: <UNRESOLVED: list them from the target''s database before it is switched off>.'; Rollback = '' }
        @{ Id = 'R-03'; Phase = 'Rollback'; When = 'Rule:MR-02'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Alias')
            What = 'Point the aliases back at {SourceHost}.'
            Why = 'Undoes step X-10.'
            Command = 'For each alias, change the CNAME back to {SourceHost}.'
            Expected = 'Each alias resolves to the source again.'; Check = 'Resolve-DnsName <alias>'; Rollback = '' }
        @{ Id = 'R-04'; Phase = 'Rollback'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Before the source starts again: remove the alias {SourceLabel} and give the old name back its own record.'
            Why = 'Undoes step X-16, so the source answers at its own name.'
            Command = 'Remove-DnsServerResourceRecord -ZoneName "{Domain}" -RRType CName -Name "{SourceLabel}" ; then on the source after it starts: ipconfig /registerdns'
            Expected = 'The old name resolves to the source again.'; Check = 'Resolve-DnsName {SourceHost}'; Rollback = '' }
        @{ Id = 'R-05'; Phase = 'Rollback'; When = 'Rule:MR-01/Address'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress')
            What = 'Before the source starts again: remove the old address {CoexAddresses} from the target.'
            Why = 'Undoes step X-17; two servers must never hold the same address.'
            Command = 'Remove-NetIPAddress -IPAddress {CoexAddresses}'
            Expected = 'The target no longer answers at the old address.'; Check = 'Get-NetIPAddress -IPAddress {CoexAddresses} (none) on the target.'; Rollback = '' }
        # ---- Decommission
        @{ Id = 'D-01'; Phase = 'Decommission'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Source')
            What = 'Keep the source off and intact until validation has passed and for the agreed time.'
            Why = 'It is the rollback until then.'
            Command = ''
            Expected = 'A date for the decommission.'; Check = 'Retention: <UNRESOLVED: how long the PKI owner keeps the old server>.'; Rollback = '' }
        @{ Id = 'D-02'; Phase = 'Decommission'; When = 'Online'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'Key')
            What = 'Remove the CA role service from the source and destroy its copy of the key.'
            Why = 'One key, one place: the old copy must not come back.'
            Command = 'Uninstall-AdcsCertificationAuthority -Force ; then delete the CA''s certificate and key from the source''s machine store (certlm.msc), and wipe the disk per your policy.'
            Expected = 'The source holds no CA key.'; Check = 'certutil -store my shows no certificate of {CAName} with a key.'; Rollback = 'Only from the backup.' }
        @{ Id = 'D-03'; Phase = 'Decommission'; When = 'Enterprise'; Machine = 'Management'; Right = @('PksContainers', 'CertPublishers'); Context = 'Not elevated'; Touches = @('ADObjects')
            What = 'Remove what the directory still holds for the old host: its membership of Cert Publishers and its computer account{CoexDirectoryKeep}.'
            Why = 'Leftovers of the old host are reported as stale references (the health check''s "Can I retire this CA?" view lists them).'
            Command = 'Run the health check; follow its leftover findings for {SourceShort}.'
            Expected = 'No leftover of {SourceShort}.'; Check = 'A health check run lists no stale reference to {SourceHost}.'; Rollback = 'From the directory backup.' }
        @{ Id = 'D-04'; Phase = 'Decommission'; When = 'Rule:MR-01/Directory'; Machine = 'Target'; Right = @('CaAdmin', 'LocalAdminTarget', 'PksContainers'); Context = 'Elevated'; Touches = @('HostAddress', 'ADObjects')
            What = 'After {CoexDirectoryUntil}: stop publishing to the old directory location {CoexDirectoryContainer}, then remove that container.'
            Why = 'No certificate that names it is still valid after that date (MR-01). Check the CA database first if the date is an upper bound.'
            Command = '{CoexDirectoryRemove} ; Restart-Service CertSvc ; then delete the container in the Enterprise PKI console (Manage AD Containers) when it holds nothing else.'
            Expected = 'The CA no longer lists the old location; the old container is gone.'; Check = 'certutil -getreg CA\CRLPublicationURLs ; a health check run lists no stale reference to {SourceShort}.'; Rollback = 'Add the publication again (step X-11).' }
        @{ Id = 'D-05'; Phase = 'Decommission'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'After {CoexNameUntil}: remove the alias {SourceLabel}.'
            Why = 'No certificate that names the old host is still valid after that date (MR-01). Check the CA database first if the date is an upper bound.'
            Command = 'Remove-DnsServerResourceRecord -ZoneName "{Domain}" -RRType CName -Name "{SourceLabel}"'
            Expected = 'The old name no longer resolves.'; Check = 'Resolve-DnsName {SourceHost} (no answer).'; Rollback = 'Create the alias again (step X-16).' }
        @{ Id = 'D-06'; Phase = 'Decommission'; When = 'Rule:MR-01/Address'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress')
            What = 'After {CoexAddressUntil}: remove the old address {CoexAddresses} from the target.'
            Why = 'No certificate that names it is still valid after that date (MR-01). Check the CA database first if the date is an upper bound.'
            Command = 'Remove-NetIPAddress -IPAddress {CoexAddresses}'
            Expected = 'The target no longer answers at the old address.'; Check = 'Get-NetIPAddress -IPAddress {CoexAddresses} (none).'; Rollback = 'Add it again (step X-17).' }
    )
}
