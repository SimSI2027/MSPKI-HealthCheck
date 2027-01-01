# Migration Planner runbook, scenario "Replace a server", CA role (NIGHT-2, MIG-1; design section 10). DATA ONLY: read with
# Import-PowerShellDataFile by src/Model/MigrationPlan.ps1, never run, loaded or dot-sourced. The commands are documentation: a person reads,
# copies and runs them on the machine and as the account each step names; the product never runs a command it prints (design section 2;
# tests/Night2.Migration.Tests.ps1 proves that no product code runs this text). tests/Hygiene.Tests.ps1 lets this one file name changes
# (services, registry, directory, certutil), as it does for the fix catalog; every AV/EDR pattern stays banned here too.
# Placeholders: {Name} is filled from the plan; a value with no evidence becomes <UNRESOLVED: what is missing>; a value only the user can
# choose stays <IN CAPITALS> (design section 5).
# {if:X-06|text|other text} is the first text in a plan that has step X-06, the other text in a plan that has not (FIX-4 of 2026-12-14, C4-12): a
# text names only steps of its own plan.
# Machine: Source, Target, Management, Dns, Client, or (LAB-7) a server beside the move whose service works with the CA: CesHost, NdesHost,
# OcspHost, WebHost, Dependents (all of them). Right: a key of Rights in src/Knowledge/Migration.psd1. When: Always, Enterprise,
# Offline, Online (not an offline root), Rule:MR-nn or Rule:MR-nn/<Case> (only when that rule applies), or Role:<role>[/<role>].
# A step is one of two things (FIX-5, C5-03): Command holds a command that runs as copied, once the reader has filled in every <IN CAPITALS>; or there is
# no Command, the step is done by hand, and ByHand says how. No sentence in a Command, no "then", no "the same for" (tests/Fix5.Runbook.Tests.ps1).
@{
    # LAB-9: parts of a command that repeat, once per folder or per old directory location. The engine only fills in the names.
    Snippets = @{
        MakeFolder = 'New-Item -ItemType Directory -Force "{Folder}" ; '
        DirectoryGrant = 'dsacls ("CN={Container},CN=CDP,CN=Public Key Services,CN=Services," + ([ADSI]"LDAP://RootDSE").configurationNamingContext) /I:T /G ''{Domain}\{TargetShort}$:GA'''
    }
    # LAB-7: how each role is removed from a server without a CA (step D-20 names only the roles that are there).
    RoleRemoval = @{
        WebEnrollment = 'Uninstall-AdcsWebEnrollment'; OCSP = 'Uninstall-AdcsOnlineResponder'; CES = 'Uninstall-AdcsEnrollmentWebService -AllEnrollmentServices'
        CEP = 'Uninstall-AdcsEnrollmentPolicyWebService -AllPolicyServers'; NDES = 'Uninstall-AdcsNetworkDeviceEnrollmentService'
    }
    Steps = @(
        # ---- Prepare
        @{ Id = 'P-01'; Scope = 'Any'; Phase = 'Prepare'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Subject')
            What = 'Save a "before" run of this health check.'
            Why = 'The comparison after the move needs it: CA identity, addresses, CRLs, directory objects. Run it as an administrator of {if:S-04|the CA host|the server you replace} for the full picture; a normal user gets everything except the settings that only an administrator can read.'
            Command = '.\Invoke-MspkiHealthCheck.ps1 -OutputPath .\migration-before -NoOpen'
            Expected = 'A results.json that lists {PlanSubject}.'; Check = 'Open the report: {PlanSubject} is listed with its addresses.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-02'; Phase = 'Prepare'; When = 'Online'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('CA')
            What = 'Write down the CA''s configuration.'
            Why = 'The registry settings carry the validity and CRL periods, the publication addresses with their tokens and the modules; the target must get the same. The second file holds the Windows audit setting for Certification Services: it is in no backup of the CA, and without it the CA on the target writes no audit events (step X-19).'
            Command = 'certutil -getreg CA\* > "<BACKUP FOLDER>\ca-config-before.txt" ; auditpol /get /subcategory:"{0CCE9221-69AE-11D9-BED3-505054503030}" > "<BACKUP FOLDER>\audit-before.txt"'
            Expected = 'The file lists CRLPublicationURLs, CACertPublicationURLs, ValidityPeriod and CRLPeriod. This run read: {ConfigSummary}.'; Check = 'Compare the file with the values this plan lists.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-03'; Phase = 'Prepare'; When = 'Rule:MR-18'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Templates')
            What = 'List the templates that only this CA publishes and agree the cutover window with their owners.'
            Why = 'Enrolment for them stops from the moment the old CA stops (step X-04) until the new one starts (step X-09): {OnlyHereTemplates}.'
            Command = 'certutil -config "{Config}" -catemplates'
            Expected = 'The list includes {OnlyHereTemplates}.'; Check = 'Each owner has agreed the window: <UNRESOLVED: cutover window length (it cannot be measured from here)>.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-11'; Phase = 'Prepare'; When = 'Enterprise'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Templates')
            What = 'Write down the list of templates the CA publishes, and change none of them until the move is over.'
            Why = 'The list is not in the database backup and not in the registry export: the directory holds it with the CA''s enrolment entry. Microsoft asks for it before an enterprise CA moves (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority). The target gets it in step X-18.'
            Command = 'certutil -catemplates > "<BACKUP FOLDER>\catemplates.txt"'
            Expected = 'One line per template; the name before the colon is the one step X-18 needs. The error 0x80070490 (Element not found) means that the CA publishes none.'; Check = 'Compare the file with the Certificate Templates folder in the Certification Authority console.'; Rollback = 'Nothing has changed yet.' }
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
        @{ Id = 'P-09'; Scope = 'Any'; Phase = 'Prepare'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Consumers')
            What = 'Go through the list of consumers outside the PKI.'
            Why = 'This read-only tool cannot see who uses the CA outside the PKI; the list is never complete: {Consumers}.'
            Command = ''
            Expected = 'An owner for each consumer that names the CA, its host or its address.'; Check = 'Each owner knows the cutover window.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-10'; Scope = 'Any'; Phase = 'Prepare'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Network')
            What = 'Plan the network checks from each client network.'
            Why = '{NetworkNote}'
            Command = ''
            Expected = 'A client of each network chosen for a run after the move.'; Check = 'Firewall rules for the target''s address: <UNRESOLVED: the target''s address and the client networks (not discoverable from here)>.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-20'; Scope = 'Any'; Phase = 'Prepare'; When = 'Rule:MR-08'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Role:Any', 'Source')
            What = 'Decide, role by role, whether each moves with the server or to a server of its own: {RoleList}.'
            Why = 'Several roles run on {SourceHost} (MR-08). A move is a good moment to separate them (learning card "A server often does more than one job"); each role''s steps below assume it moves to {TargetHost}.'
            Command = ''
            Expected = 'A written decision per role.'; Check = 'Each role names its new server.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-21'; Scope = 'Any'; Phase = 'Prepare'; When = 'Rule:MR-09'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Role:CES', 'Role:CEP')
            What = 'Ask the owners of other forests and networks whether their clients use the enrolment web services: {CesCepUrls}.'
            Why = 'A client in another forest or an untrusted network cannot be seen from here (MR-09). If one uses them, the forest trust, the firewall rules and selective authentication must allow the new server too.'
            Command = ''
            Expected = 'A written answer per forest or network.'; Check = 'Each client network that uses them is listed with the rule that lets it reach {TargetHost}.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-22'; Scope = 'Role'; Phase = 'Prepare'; When = 'Role:OCSP'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Role:OCSP')
            What = 'Write down the Online Responder''s revocation configurations: {OcspConfigs}.'
            Why = 'Each is created again on the target (MR-11). Note for each its CA certificate, signing template, CRL addresses (provider) and refresh interval.'
            ByHand = 'In Online Responder Management on the source: open each revocation configuration and write down its settings.'
            Expected = 'A list of every revocation configuration with its settings.'; Check = 'The list matches what this plan read.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-23'; Scope = 'Role'; Phase = 'Prepare'; When = 'Role:NDES'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Role:NDES')
            What = 'Write down NDES: its service account {NdesAccounts}, its SPNs ({NdesSpns}), its RA certificates ({NdesRa}), and every Intune certificate connector or device profile that names {SourceHost}.'
            Why = 'NDES moves with its service account; the SPN and the connectors follow the new host name (MR-10).'
            Command = 'setspn -L "{NdesAccountsFirst}"'
            Expected = 'The SPNs of the account, with HTTP/{SourceHost} among them.'; Check = 'The list of connectors and profiles is agreed with the device-management owner.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-25'; Scope = 'Role'; Phase = 'Prepare'; When = 'Role:NDES'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Role:NDES')
            What = 'Write down the template names that NDES uses: EncryptionTemplate, GeneralPurposeTemplate and SignatureTemplate.'
            Why = 'They are set by hand in the registry and do not move with the role; a new NDES starts with the default template of Windows.'
            Command = 'reg query HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP'
            Expected = 'The three values with the template names in use.'; Check = 'Each name is a template that the CA publishes.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-24'; Phase = 'Prepare'; When = 'Rule:MR-21/CES'; Machine = 'CesHost'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependents')
            What = 'On {DepCESHosts}: write down how the enrolment web service (CES) is set up, and agree the change with its owner.'
            Why = 'It keeps the CA''s server name in its own settings (MR-21); step X-29 sets it to the new server right after the CA runs there. Note its service account and its TLS certificate as well.'
            Command = 'Select-String -Path "$env:windir\SystemData\CES\*\web.config" -Pattern CAConfig'
            Expected = 'Each CES application names the CA as {Config}.'; Check = 'The owner knows the cutover window.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-26'; Phase = 'Prepare'; When = 'Rule:MR-21/NDES'; Machine = 'NdesHost'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependent:NDES')
            What = 'On {DepNDESHosts}: write down how NDES is set up, with its three template names, and agree the change with its owner.'
            Why = 'It keeps the CA''s server name in its registry (MR-21); step X-30 sets it to the new server and sets the template names again. Note its service account and its TLS certificate as well.'
            Command = 'reg query HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /s'
            Expected = 'CAInfo names the CA as {Config}; EncryptionTemplate, GeneralPurposeTemplate and SignatureTemplate name the templates in use.'; Check = 'The owner knows the cutover window.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-27'; Phase = 'Prepare'; When = 'Rule:MR-21/OCSP'; Machine = 'OcspHost'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependent:OCSP')
            What = 'On {DepOCSPHosts}: write down the revocation configuration of {CAName}, and agree the change with its owner.'
            Why = 'A configuration that enrols its own signing certificate holds the CA''s server name (MR-21); step X-31 checks it.'
            ByHand = 'In Online Responder Management: Revocation Configuration, open the configuration of {CAName}, and write down its signing settings and its CRL addresses.'
            Expected = 'The CA''s server name, if the configuration holds one, is {Config}.'; Check = 'The owner knows the cutover window.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'P-28'; Phase = 'Prepare'; When = 'Rule:MR-21/WebEnrollment'; Machine = 'WebHost'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependent:WebEnrollment')
            What = 'On {DepWebEnrollmentHosts}: note which CA the Web Enrolment pages use, and agree the change with their owner.'
            Why = 'The pages send every request to the CA server they were configured with (MR-21); step X-35 changes it.'
            ByHand = 'Open the pages: the CA''s name stands at the top of each page.'
            Expected = 'The pages use {CAName}.'; Check = 'The owner knows the cutover window.'; Rollback = 'Nothing has changed yet.' }
        # ---- Pre-stage the target
        @{ Id = 'S-01'; Scope = 'Any'; Phase = 'PreStage'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Build the target server: {TargetHost} with {TargetOS}.'
            Why = '{if:S-04|The target''s Windows must support the CA''s key and signature algorithm (MR-16): {AlgorithmSummary}.|The roles of this server need a Windows Server version that Microsoft supports.}'
            Command = ''
            Expected = 'Windows installed and patched; the clock is right.'; Check = 'winver; w32tm /query /status'; Rollback = 'Nothing on the source has changed.' }
        @{ Id = 'S-02'; Scope = 'Any'; Phase = 'PreStage'; When = 'Enterprise'; Machine = 'Target'; Right = @('DomainJoin'); Context = 'Elevated'; Touches = @('Target')
            What = 'Join the target to the domain {Domain}.'
            Why = '{if:S-04|An enterprise CA needs a domain member.|These roles work with the directory and with domain accounts, so they need a domain member.}'
            Command = 'Add-Computer -DomainName "{Domain}" -Restart'
            Expected = 'The target restarts as a domain member.'; Check = 'nltest /sc_verify:{Domain}'; Rollback = 'Nothing on the source has changed.' }
        @{ Id = 'S-03'; Phase = 'PreStage'; When = 'Offline'; Machine = 'Target'; Right = @('OfflineRootAdmin'); Context = 'Elevated'; Touches = @('Target')
            What = 'Keep the new offline root out of any domain and off the network.'
            Why = 'A standalone offline root is a workgroup computer; the key never touches a network (learning card "An offline root is moved differently").'
            Command = ''
            Expected = 'A workgroup computer with no network adapter connected.'; Check = 'Get-NetAdapter shows no connected adapter.'; Rollback = 'Nothing on the source has changed.' }
        @{ Id = 'S-04'; Phase = 'PreStage'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Install the Certification Authority role binaries only. Do not configure the role yet.'
            Why = 'The role is configured with the existing key in step {if:X-06|X-06|X-07} (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority).'
            Command = 'Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools'
            Expected = 'Success: True, the role installed and not configured.'; Check = 'Get-WindowsFeature ADCS-Cert-Authority'; Rollback = 'Uninstall-WindowsFeature ADCS-Cert-Authority' }
        @{ Id = 'S-05'; Phase = 'PreStage'; When = 'Rule:MR-06'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Install and register the custom modules on the target: {Modules}.'
            Why = 'The CA does not start with a module that is not registered (MR-06).'
            ByHand = 'Run the vendor''s installer for each module on the target: <UNRESOLVED: the vendor''s installer for each module>.'
            Expected = 'Each module registered.'; Check = 'The module''s own check, or its class registered under HKLM\SOFTWARE\Classes.'; Rollback = 'The vendor''s uninstaller.' }
        @{ Id = 'S-06'; Phase = 'PreStage'; When = 'Rule:MR-07'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Bring the copy of CAPolicy.inf to the target and put it into its Windows folder, before the role is configured.'
            Why = 'It is read only when the role is configured (MR-07). Only this one file is needed now; the backup itself follows in step X-05.'
            Command = 'Copy-Item -LiteralPath "<FOLDER WITH THE COPY>\CAPolicy.inf" -Destination "$env:windir\"'
            Expected = 'The file is in the target''s Windows folder.'; Check = 'Get-Content "$env:windir\CAPolicy.inf"'; Rollback = 'Remove the file.' }
        @{ Id = 'S-07'; Scope = 'Any'; Phase = 'PreStage'; When = 'Rule:MR-02'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Alias')
            What = 'Lower the time to live of the aliases a day before the cutover: {Aliases}.'
            Why = 'Clients then follow the alias to the target quickly after step X-10 (MR-02). Once for each alias; DNS Manager does the same (record, Properties, time to live).'
            Command = '$old = Get-DnsServerResourceRecord -ZoneName "<ZONE>" -Name "<ALIAS>" ; $new = $old.Clone() ; $new.TimeToLive = [TimeSpan]::FromMinutes(5) ; Set-DnsServerResourceRecord -ZoneName "<ZONE>" -OldInputObject $old -NewInputObject $new'
            Expected = 'Each alias answers with a short time to live.'; Check = 'Resolve-DnsName <alias> : the column TTL shows 300 or less, for a CNAME and for an A record.'; Rollback = 'Set the time to live back.' }
        @{ Id = 'S-08'; Scope = 'Any'; Phase = 'PreStage'; When = 'Rule:MR-01'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Write down the coexistence items, each with its remedy and its end date: {CoexistenceList}.'
            Why = 'Certificates already issued carry these addresses until the dates shown (MR-01). Each one keeps answering through its standard remedy until then, and is removed in the decommission phase. If the CA''s own setting names the old host literally (not a token such as %1 or %2), new certificates keep carrying it: correct the setting{if:X-09| before the import in step X-09| in the CA that publishes there}.'
            Command = ''
            Expected = 'A dated list of coexistence items, agreed with the PKI owner.'; Check = 'Each item names its remedy, its end date and who removes it.'; Rollback = 'Nothing has changed yet.' }
        @{ Id = 'S-09'; Scope = 'Any'; Phase = 'PreStage'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Lower the time to live of the old host''s DNS record a day before the cutover: {CoexNames}.'
            Why = 'Clients then follow the old name to the target quickly after step X-16.'
            Command = 'foreach ($old in @(Get-DnsServerResourceRecord -ZoneName "{Domain}" -Name "{SourceLabel}" -RRType A)) { $new = $old.Clone() ; $new.TimeToLive = [TimeSpan]::FromMinutes(5) ; Set-DnsServerResourceRecord -ZoneName "{Domain}" -OldInputObject $old -NewInputObject $new }'
            Expected = 'The old host''s record answers with a short time to live.'; Check = 'Resolve-DnsName {SourceHost} (look at TTL).'; Rollback = 'Set the time to live back.' }
        # ---- Coexistence
        @{ Id = 'C-01'; Phase = 'Coexistence'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Source', 'Target')
            What = 'Until step X-04 the old CA issues and the target holds only the role binaries.'
            Why = 'One key, one place, one active CA: the old CA stops before the new one starts, or the two databases split.'
            Command = ''
            Expected = 'One CA issuing at any time.'; Check = 'The target''s Certificate Services is not configured until step {if:X-06|X-06|X-07}.'; Rollback = 'Nothing has changed yet.' }
        # ---- Cutover
        @{ Id = 'X-01'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('CaAdmin', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('CRL')
            What = 'Publish a last CRL from the source, with a longer validity than usual.'
            Why = 'Clients keep a valid CRL while the CA is moving; Microsoft''s migration procedure publishes a CRL with an extended validity first (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority). It is published without a delta CRL: Windows needs both, so a delta CRL of one day would end the longer validity after one day. Choose a number of {CrlUnitName} that covers the move and a way back. Do not set the periods back while the CA runs: it would publish a short CRL again at once. Step X-04 does it after the stop, before the export in step X-03 ({ConfigSummary}).'
            Command = 'certutil -setreg CA\CRLPeriodUnits <LONGER PERIOD UNITS> ; certutil -setreg CA\CRLDeltaPeriodUnits 0 ; Restart-Service CertSvc ; $n = 0 ; do { Start-Sleep 2 ; $n++ ; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30) ; certutil -crl'
            Expected = 'A new CRL in every place the CA publishes to.'; Check = 'certutil -dump on the new CRL: "This Update" is now, "Next Update" is after the move, and there is no "Freshest CRL" in it.'; Rollback = 'Set the two values back and restart Certificate Services.' }
        @{ Id = 'X-02'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('CaAdmin', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('Key', 'Database')
            What = 'Back up the CA''s key and database.'
            Why = 'The key and the database move together (one key, one place).'
            Command = 'Backup-CARoleService -Path "<BACKUP FOLDER>" -Password (Read-Host -AsSecureString -Prompt "Backup password")'
            Expected = 'The backup folder holds the key file (.p12) and a Database folder.'; Check = 'Get-ChildItem -Recurse "<BACKUP FOLDER>"'; Rollback = 'Nothing has changed on the CA.' }
        @{ Id = 'X-04'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'CA')
            What = 'Stop the old CA, keep it from starting, and set the usual CRL periods back.'
            Why = 'From here no certificate is issued until step X-09 (rollback point R-01). The periods go back now, while the CA is stopped, so that the export in step X-03 carries the usual ones to the target.'
            Command = 'Stop-Service CertSvc ; Set-Service CertSvc -StartupType Disabled ; certutil -setreg CA\CRLPeriodUnits {CrlUnits} ; certutil -setreg CA\CRLDeltaPeriodUnits {DeltaUnits}'
            Expected = 'Certificate Services stopped and disabled.'; Check = 'Get-Service CertSvc ; certutil -getreg CA\CRL* shows the periods from step {if:P-02|P-02|P-07}.'; Rollback = 'R-01.' }
        @{ Id = 'X-03'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('CA')
            What = 'Export the CA''s registry settings.'
            Why = 'They are imported on the target in step X-09.'
            Command = 'reg export "HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration" "<BACKUP FOLDER>\CertSvc-Configuration.reg"'
            Expected = 'The .reg file holds a key named {CAName}.'; Check = 'Open the file and find {CAName}.'; Rollback = 'Nothing has changed on the CA.' }
        @{ Id = 'X-05'; Phase = 'Cutover'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source')
            What = 'Copy the backup folder to the target and shut the source down. Keep the source intact and off until validation passes.{if:P-20| If the server stays in use for its other roles, do not shut it down: see below.|}'
            Why = 'Microsoft recommends removing the CA role service from the source before installing it on the target, after the backups; the removal also deletes the CA''s configuration in the directory (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority). Keeping the role on the source is not the recommended way, but Microsoft describes it for a quick return: Certificate Services disabled and the source shut down before the installation on the target. This plan does that, because the untouched source is the fastest rollback. What follows: never remove the role from the source once the target is installed (step D-02). To take the recommended way instead, remove the role here with the Remove Roles and Features wizard; the way back is then the backup only.{if:P-20| A server that stays in use for its other roles (step P-20) cannot stay off: take the recommended way there, and remove only the CA role.|} The folder holds the CA''s key: use a medium or a share that only the administrators of both servers can read, and delete that copy afterwards. The key stays in the key store of this server, also after the role is removed: step D-02 deletes it.'
            Command = 'Set-Service CertSvc -StartupType Disabled ; Get-Service CertSvc | Format-List Status, StartType ; Copy-Item -Path "<BACKUP FOLDER>" -Destination "<PLACE THE TARGET CAN READ>" -Recurse ; Get-ChildItem "<BACKUP FOLDER>" -Recurse -File | Get-FileHash | Format-Table Hash, Path ; Stop-Computer'
            Expected = 'The source is off; the backup is on the target.'; Check = 'The source does not answer; Get-FileHash on the target shows the same hashes.'; Rollback = 'R-02.' }
        @{ Id = 'X-06'; Phase = 'Cutover'; When = 'Enterprise'; Machine = 'Target'; Right = @('EnterpriseInstall', 'LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target', 'CA', 'Key', 'ADObjects')
            What = 'Configure the CA on the target with the existing key: {CAName}, {CAType}.'
            Why = 'The CA keeps its name and key; only the server changes (learning card "The CA''s name is not the server''s name"). -OverwriteExistingCAinDS is not needed: its reference page describes it for a reused server with the same computer name, and the target has a new name (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority). The command asks "Are you sure?" and waits: answer Yes. It writes the target''s name into the CA''s entry in the directory and takes the old server''s rights off it. The CA then runs at once with an empty database: go on to step X-08 without a pause.'
            Command = 'Install-AdcsCertificationAuthority -CAType {CATypeParameter} -CertFile "<BACKUP FOLDER>\{BackupKeyFile}" -CertFilePassword (Read-Host -AsSecureString -Prompt "Backup password")'
            Expected = 'The CA is configured with the existing certificate.'; Check = 'certutil -cainfo name ; the CA certificate thumbprint is {CaThumbprint}.'; Rollback = 'R-02.' }
        @{ Id = 'X-07'; Phase = 'Cutover'; When = 'Offline'; Machine = 'Target'; Right = @('OfflineRootAdmin'); Context = 'Elevated'; Touches = @('Target', 'CA', 'Key')
            What = 'Configure the offline root on the target with the existing key: {CAName}.'
            Why = 'The root keeps its name and key; only the computer changes (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority).'
            Command = 'Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CertFile "<BACKUP FOLDER>\{BackupKeyFile}" -CertFilePassword (Read-Host -AsSecureString -Prompt "Backup password")'
            Expected = 'The root CA is configured with the existing certificate.'; Check = 'certutil -cainfo name ; the CA certificate thumbprint is {CaThumbprint}.'; Rollback = 'R-02.' }
        @{ Id = 'X-27'; Scope = 'Role'; Phase = 'Cutover'; When = 'WebFiles'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:WebPublishing')
            What = 'Serve the same web paths for CRLs and CA certificates on the target: {WebPaths}. Copy the CA certificate files (.crt) from the source''s folder. Create the same shares as on the source ({ShareList}).'
            Why = 'Addresses in certificates name these paths (MR-01, MR-02); the CAs publish into the folder through the share (MR-15). Folder permissions are not read by this tool: copy them from the source. The file name of a delta CRL ends with a plus sign: IIS answers 404 for it unless the folder allows double escaping (the last command allows it). certutil -crl never publishes the .crt files, so copy them. Do this before the names move: otherwise every old address answers 404. It needs IIS on the target (Install-WindowsFeature Web-Server -IncludeManagementTools) and TCP port 80 open. The share, and the rights on it, are needed only when a CA on another server publishes here: with the first share of a server, Windows adds the File Server role service and opens file sharing in the firewall.'
            Command = 'New-Item -ItemType Directory -Force "<FOLDER>" ; New-WebVirtualDirectory -Site "Default Web Site" -Name "<PATH>" -PhysicalPath "<FOLDER>" ; New-SmbShare -Name "<SHARE>" -Path "<FOLDER>" -ChangeAccess "<DOMAIN>\<CA COMPUTER>$" ; icacls "<FOLDER>" /grant ''<DOMAIN>\<CA COMPUTER>$:(OI)(CI)M'' ; Set-WebConfigurationProperty -PSPath "IIS:\Sites\Default Web Site\<PATH>" -Filter system.webServer/security/requestFiltering -Name allowDoubleEscaping -Value $true'
            Expected = 'Each path answers on the target; each CA can write to its share.'; Check = 'After the next CRL publication: each CRL address answers with the new CRL.'; Rollback = '{if:R-02|R-02|R-21} (the source serves them again).' }
        @{ Id = 'X-08'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('CaAdmin', 'LocalAdminTarget'); Context = 'Elevated'; Touches = @('Database')
            What = 'Restore the CA database on the target.'
            Why = 'The issued and revoked certificates move with the CA.'
            Command = 'Stop-Service CertSvc ; Restore-CARoleService -Path "<BACKUP FOLDER>" -DatabaseOnly -Force'
            Expected = 'The restore ends without an error.'; Check = 'The database folder holds the restored files.'; Rollback = 'R-02.' }
        @{ Id = 'X-36'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target')
            What = 'Save the target''s own CA settings before the import.'
            Why = 'Step X-09 writes the source''s settings over them. This file shows what the installation had set, and brings it back if the import goes wrong (Microsoft''s guide asks for it: https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority).'
            Command = 'reg export "HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration" "<BACKUP FOLDER>\DefaultRegCfgBackup.reg"'
            Expected = 'The operation completed successfully.'; Check = 'The file DefaultRegCfgBackup.reg is in the backup folder.'; Rollback = 'Nothing has changed. To go back to these settings after step X-09: Stop-Service CertSvc, then reg import of this file.' }
        @{ Id = 'X-09'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('CA')
            What = 'Change the server name in the exported settings, look at what was changed, import them and start the CA.'
            Why = 'The target gets the same periods, addresses and modules. Three values hold the server''s name, and Microsoft''s guide names them: CAServerName, CACertFileName and ConfigurationDirectory (the last two exist only on some servers). The command changes these three and nothing else: a CA''s name often holds the name of its first server, and a replacement over the whole file would rename the CA. It lists the old line (<=) and the new line (=>) of each change, then every other line that still holds {SourceShort} (the lines with the CA''s own name are left out), and stops before the import if a name of the CA would change. Read both lists. Lists of several lines, such as the publication addresses, are in the file as hex numbers and cannot be read there; the last command shows them. If one of them, or a line of the second list, names the old server itself, correct it after the import with certutil -setreg. Different database folders on the target: change the four paths in the file too. A folder on the CA''s own disk that it publishes to must exist before the start, or no CRL is written there (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority).'
            Command = '$dir = "<BACKUP FOLDER>" ; $old = @(Get-Content "$dir\CertSvc-Configuration.reg") ; $new = @($old | ForEach-Object { if ($_ -match ''^"CAServerName"='') { $_ -replace ''(?<==").*(?="$)'', "{TargetHost}" } elseif ($_ -match ''^"(CACertFileName|ConfigurationDirectory)"='') { $_ -replace [regex]::Escape("{SourceHost}"), "{TargetHost}" -replace (''(?<=\\\\\\\\)'' + [regex]::Escape("{SourceShort}") + ''(?=\\\\)''), "{TargetShort}" } else { $_ } }) ; $keep = ''^(\[|"(Active|CommonName)"=)'' ; if ((@($old -match $keep) -join "|") -cne (@($new -match $keep) -join "|") -or @($new -match ''^"CAServerName"='').Count -ne 1) { throw "Stopped, nothing imported: a name of the CA would change, or the file has no CAServerName." } ; Compare-Object $old $new | Format-Table SideIndicator, InputObject -AutoSize -Wrap | Out-Host ; "Other lines that hold the old server name:" ; @($new -notmatch $keep) -match [regex]::Escape("{SourceShort}") ; Set-Content "$dir\CertSvc-Target.reg" -Value $new -Encoding Unicode ; reg import "$dir\CertSvc-Target.reg" ; {MakeFolders}Start-Service CertSvc ; $n = 0 ; do { Start-Sleep 2 ; $n++ ; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30) ; certutil -getreg CA\CRLPublicationURLs ; certutil -getreg CA\CACertPublicationURLs'
            Expected = 'Certificate Services running on the target, with the publication addresses of the source and the name {CAName}.'; Check = 'certutil -cainfo name shows {CAName} ; certutil -getreg CA\CAServerName shows {TargetHost} ; Get-Service CertSvc.'; Rollback = 'R-02.' }
        @{ Id = 'X-19'; Phase = 'Cutover'; When = 'Online'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Target', 'CA')
            What = 'Set the Windows audit policy for Certification Services as it was on the source.'
            Why = 'The CA''s own audit filter came with the registry settings, but Windows writes the events only when this policy is on, and it is in no backup of the CA. Compare with audit-before.txt from step P-02. If a Group Policy sets it, leave it to the policy.'
            Command = 'auditpol /set /subcategory:"{0CCE9221-69AE-11D9-BED3-505054503030}" /success:enable /failure:enable'
            Expected = 'The same setting as in audit-before.txt.'; Check = 'auditpol /get /subcategory:"{0CCE9221-69AE-11D9-BED3-505054503030}"'; Rollback = 'The same command with disable.' }
        @{ Id = 'X-18'; Phase = 'Cutover'; When = 'Enterprise'; Machine = 'Target'; Right = @('CaAdmin'); Context = 'Elevated'; Touches = @('Templates', 'CA')
            What = 'Set the CA''s template list on the target, from the file written in step P-11.'
            Why = 'The names are those before the colon in catemplates.txt, separated by commas, without spaces; keep the quotation marks, or PowerShell passes on only a part of the list. "Already present" is a good answer: the directory entry had kept the list. The list came with neither the database nor the registry settings; without it the CA refuses every enrolment from a template that is missing (step P-11; https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority).'
            Command = 'certutil -setcatemplates "+<TEMPLATE NAMES>"'
            Expected = 'The target publishes the same templates as the source did.'; Check = 'certutil -catemplates on the target: the same names as in catemplates.txt.'; Rollback = 'certutil -setcatemplates -<TEMPLATE NAME> for a name that was not in the file.' }
        @{ Id = 'X-10'; Scope = 'Any'; Phase = 'Cutover'; When = 'Rule:MR-02'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Alias'); AfterRoles = $true
            What = 'Point the aliases at the target: {Aliases}.'
            Why = 'Addresses built on an alias move with it (MR-02). The command is for a CNAME. For an alias with an A record of its own, the middle part is: $new.RecordData.IPv4Address = [ipaddress]"<THE TARGET''S ADDRESS>". Once for each alias; DNS Manager does the same.{if:X-05|| On a server without a CA this comes last: the target already runs the roles, so nobody meets a server that does not answer.}'
            Command = '$old = Get-DnsServerResourceRecord -ZoneName "<ZONE>" -Name "<ALIAS>" ; $new = $old.Clone() ; $new.RecordData.HostNameAlias = "{TargetHost}." ; Set-DnsServerResourceRecord -ZoneName "<ZONE>" -OldInputObject $old -NewInputObject $new'
            Expected = 'Each alias resolves to the target.'; Check = 'Resolve-DnsName <alias>'; Rollback = 'R-03.' }
        @{ Id = 'X-15'; Phase = 'Cutover'; When = 'Rule:MR-01/Directory'; Machine = 'Management'; Right = @('PksContainers'); Context = 'Not elevated'; Touches = @('ADObjects', 'HostAddress')
            What = 'Let the target''s computer account write the CRL objects in the old location {CoexDirectoryContainer}.'
            Why = 'The objects there were created by the source''s computer account; the new CA publishes to them as its own computer account (step X-11). Without this right the new CA fails there with "Insufficient access rights", and one base CRL that cannot be published stops the delta CRL at every address. The command needs the AD DS tools (dsacls); the Enterprise PKI console (Manage AD Containers, CDP Container) does the same by hand.'
            Command = '{CoexDirectoryGrant}'
            Expected = 'The target''s computer account is listed on those objects.'; Check = 'After step X-13: certutil -url on an old certificate (Retrieve) shows the new CRL at the old directory path.'; Rollback = 'Remove the permission.' }
        @{ Id = 'X-11'; Phase = 'Cutover'; When = 'Rule:MR-01/Directory'; Machine = 'Target'; Right = @('CaAdmin', 'LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress', 'CRL')
            What = 'Make the new CA also publish its CRLs to the old directory location {CoexDirectoryContainer}, publication only, until {CoexDirectoryUntil}.'
            Why = 'Certificates already issued name that directory path in their CDP (MR-01). Publication only: the extra location is never included in new certificates, so nothing new depends on it. The old host''s name is written literally instead of the %2 token, which now names the target.'
            Command = '{CoexDirectoryAdd} ; Restart-Service CertSvc ; $n = 0 ; do { Start-Sleep 2 ; $n++ ; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30) ; certutil -crl'
            Expected = 'The CA lists the extra location with publication only.'; Check = 'certutil -getreg CA\CRLPublicationURLs : the new entry starts with 65 or 1 (publish, never 2 = in certificates).'; Rollback = 'Remove-CACrlDistributionPoint with the same address, then Restart-Service CertSvc.' }
        @{ Id = 'X-12'; Phase = 'Cutover'; When = 'Enterprise'; Machine = 'Management'; Right = @('CertPublishers', 'PksContainers'); Context = 'Not elevated'; Touches = @('ADObjects')
            What = 'Give the target''s computer account what the source had in the directory.'
            Why = 'The CA publishes its certificate and CRLs to the directory as its computer account: membership of Cert Publishers in each domain, and write access to its AIA and CDP objects. In the CA''s own domain the installation (step X-06) adds the target to the group by itself: check it there, and add it in every other domain where the source was a member (Active Directory Users and Computers).'
            Command = 'net localgroup "Cert Publishers" /domain'
            Expected = 'The target is a member of Cert Publishers; it can write its objects. In a very old domain the group can be a global one: then net group "Cert Publishers" /domain shows it.'; Check = 'The next CRL publication in step X-13 reaches the directory.'; Rollback = 'Remove the membership.' }
        @{ Id = 'X-13'; Phase = 'Cutover'; When = 'Always'; Machine = 'Target'; Right = @('CaAdmin'); Context = 'Elevated'; Touches = @('CRL')
            What = 'Publish a CRL from the target.'
            Why = 'It proves that every publication path works from the new host. The CA certificate file is not published by this command{if:X-27|: step X-27 copied it|}.'
            Command = 'certutil -crl'
            Expected = 'A new CRL in every place in CRLPublicationURLs.'; Check = 'Each address in this plan''s address list answers with the new CRL.'; Rollback = 'Nothing to undo.' }
        @{ Id = 'X-14'; Phase = 'Cutover'; When = 'Offline'; Machine = 'Management'; Right = @('PksContainers'); Context = 'Not elevated'; Touches = @('CRL', 'ADObjects')
            What = 'Copy the offline root''s new CRL (removable media) to the web folder and the directory.'
            Why = 'The hierarchy reads the root''s CRL there; the root itself never touches the network.'
            Command = 'certutil -dspublish -f "<CRL FILE>" ; Copy-Item "<CRL FILE>" "<WEB FOLDER>"'
            Expected = 'The new CRL at every address in this plan.'; Check = 'certutil -url on a subordinate CA certificate (Retrieve).'; Rollback = 'Nothing to undo.' }
        @{ Id = 'X-16'; Scope = 'Any'; Phase = 'Cutover'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress'); AfterRoles = $true
            What = 'Point the old host name at the target: {CoexNames} becomes an alias of {TargetHost} until {CoexNameUntil}.'
            Why = 'Certificates already issued name the old host in their addresses (MR-01). {if:X-05|The source is off since step X-05|Switch the source off first: the target already runs the roles}, so its own record can go; the target must answer the same paths (its web server serves the CRL and certificate folder once the CA runs there).'
            Command = 'foreach ($t in "A", "AAAA") { Get-DnsServerResourceRecord -ZoneName "{Domain}" -Name "{SourceLabel}" -RRType $t -ErrorAction SilentlyContinue | Remove-DnsServerResourceRecord -ZoneName "{Domain}" -Force } ; Add-DnsServerResourceRecordCName -ZoneName "{Domain}" -Name "{SourceLabel}" -HostNameAlias "{TargetHost}"'
            Expected = 'The old name resolves to the target.'; Check = 'Resolve-DnsName {SourceHost} -Type CNAME ; then certutil -url on an old certificate (Retrieve).'; Rollback = 'R-04.' }
        @{ Id = 'X-17'; Scope = 'Any'; Phase = 'Cutover'; When = 'Rule:MR-01/Address'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress'); AfterRoles = $true
            What = 'Give the target the old address {CoexAddresses} as an extra address until {CoexAddressUntil}.'
            Why = 'Certificates already issued name the old server by its IP address (MR-01). {if:X-05|The source is off since step X-05|Switch the source off first: the target already runs the roles}, so the address is free.'
            Command = 'New-NetIPAddress -InterfaceAlias "<INTERFACE>" -IPAddress {CoexAddresses} -PrefixLength <PREFIX LENGTH> -SkipAsSource $true'
            Expected = 'The target answers at the old address.'; Check = 'certutil -url on an old certificate (Retrieve).'; Rollback = 'R-05.' }
        @{ Id = 'X-20'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:WebEnrollment'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:WebEnrollment')
            What = 'Install and configure Web Enrolment on the target.'
            Why = 'Web Enrolment is configured against a CA; on the CA''s own server, after the CA runs there (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcswebenrollment).'
            Command = 'Install-WindowsFeature ADCS-Web-Enrollment ; Install-AdcsWebEnrollment -CAConfig "{RoleConfig}"'
            Expected = 'The configuration ends without an error.'; Check = 'https://{TargetHost}/certsrv/ asks for sign-in.'; Rollback = 'Uninstall-AdcsWebEnrollment on the target.' }
        @{ Id = 'X-21'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:OCSP'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:OCSP')
            What = 'Install the Online Responder on the target.'
            Why = 'The responder''s configurations do not move with a backup (MR-11); step X-37 creates them again (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsonlineresponder).'
            Command = 'Install-WindowsFeature ADCS-Online-Cert -IncludeManagementTools ; Install-AdcsOnlineResponder'
            Expected = 'The configuration ends without an error.'; Check = 'Get-Service OCSPSvc (Running).'; Rollback = 'Uninstall-AdcsOnlineResponder on the target.' }
        @{ Id = 'X-22'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:OCSP'; Machine = 'Management'; Right = @('TemplateAcl'); Context = 'Not elevated'; Touches = @('Role:OCSP')
            What = 'Let the target''s computer account enrol the OCSP signing certificates: Enroll (and Autoenroll) on {OcspTemplates}.'
            Why = 'Each revocation configuration enrols its signing certificate as the responder''s computer account (MR-11).'
            ByHand = 'In the Certificate Templates console: open the template, Security, add the target''s computer account with Read, Enroll and Autoenroll.'
            Expected = 'The target is listed on each signing template.'; Check = 'The revocation configurations on the target show a signing certificate.'; Rollback = 'Remove the permission.' }
        @{ Id = 'X-37'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:OCSP'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:OCSP')
            What = 'Create each revocation configuration again on the target: {OcspConfigs}.'
            Why = 'They are created from the list of step P-22 (MR-11).'
            ByHand = 'In Online Responder Management: Add Revocation Configuration, once per configuration, with the settings written down before.'
            Expected = 'Each configuration shows "Working" with a signing certificate.'; Check = 'certutil -url <A CERTIFICATE OF THAT CA> (OCSP, Retrieve) answers "Verified".'; Rollback = 'Uninstall-AdcsOnlineResponder on the target.' }
        @{ Id = 'X-23'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:CES'; Machine = 'Target'; Right = @('LocalAdminTarget', 'EnrollServicesInstall'); Context = 'Elevated'; Touches = @('Role:CES')
            What = 'Install the enrolment web service (CES) on the target with the same authentication types as now, once per address ({CesModes}): {CesCepUrls}.'
            Why = 'CES runs as its application-pool identity or a service account; each authentication type is one CES application. The CA''s Enrollment Services object lists each CES address: if the addresses keep their name (an alias moved{if:X-10| in step X-10|}, or the old name kept{if:X-16| in step X-16|}) the list stays; otherwise update it (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsenrollmentwebservice).{OtherCaNote}'
            Command = 'Install-WindowsFeature ADCS-Enroll-Web-Svc ; Install-AdcsEnrollmentWebService -CAConfig "{RoleConfig}" -AuthenticationType <AUTHENTICATION TYPE> -SSLCertThumbprint <TLS CERTIFICATE THUMBPRINT> -ServiceAccountName <SERVICE ACCOUNT> -ServiceAccountPassword (Read-Host -AsSecureString -Prompt "Service account password")'
            Expected = 'One CES application per authentication type, as on the source.'; Check = 'Each CES address answers on the target (the health check lists it as answering).'; Rollback = 'Uninstall-AdcsEnrollmentWebService on the target.' }
        @{ Id = 'X-24'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:CEP'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:CEP')
            What = 'Install the enrolment policy web service (CEP) on the target with the same authentication types as now.'
            Why = 'Clients find CEP by the address in their policy settings (Group Policy or by hand): keep the name (alias) or change those settings (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsenrollmentpolicywebservice).{OtherCaNote}'
            Command = 'Install-WindowsFeature ADCS-Enroll-Web-Pol ; Install-AdcsEnrollmentPolicyWebService -AuthenticationType <AUTHENTICATION TYPE> -SSLCertThumbprint <TLS CERTIFICATE THUMBPRINT>'
            Expected = 'One CEP application per authentication type, as on the source.'; Check = 'A client gets the policy from the CEP address.'; Rollback = 'Uninstall-AdcsEnrollmentPolicyWebService on the target.' }
        @{ Id = 'X-25'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:NDES'; Machine = 'Target'; Right = @('LocalAdminTarget', 'NdesInstall'); Context = 'Elevated'; Touches = @('Role:NDES')
            What = 'Install NDES on the target with the same service account {NdesAccountsFirst}, and put that account in the target''s local group IIS_IUSRS.'
            Why = 'NDES runs as its service account, which must be in IIS_IUSRS (MR-10). New RA certificates are enrolled for the target during the configuration. The cmdlet always asks for a password (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsnetworkdeviceenrollmentservice), and a group managed service account has none: for such an account NDES is configured with the application pool identity first, and the account is set on the application pool SCEP afterwards (https://techcommunity.microsoft.com/blog/coreinfrastructureandsecurityblog/setting-up-ndes-using-a-group-managed-service-account-gmsa/1129072).'
            Command = 'Install-WindowsFeature ADCS-Device-Enrollment ; Add-LocalGroupMember -Group IIS_IUSRS -Member "{NdesAccountsFirst}" ; Install-AdcsNetworkDeviceEnrollmentService -CAConfig "{RoleConfig}" -ServiceAccountName "<DOMAIN>\{NdesAccountsFirst}" -ServiceAccountPassword (Read-Host -AsSecureString -Prompt "Service account password")'
            # LAB-7: the account's name ends with a dollar sign (a group managed service account): it has no password to type.
            CommandManagedAccount = 'Install-WindowsFeature ADCS-Device-Enrollment ; Add-LocalGroupMember -Group IIS_IUSRS -Member "<DOMAIN>\{NdesAccountsFirst}" ; Install-AdcsNetworkDeviceEnrollmentService -CAConfig "{RoleConfig}" -ApplicationPoolIdentity'
            Expected = 'The configuration ends without an error and two new RA certificates are in the target''s machine store.'; Check = 'https://{TargetHost}/certsrv/mscep/mscep.dll?operation=GetCACaps answers in a browser.'; Rollback = 'Uninstall-AdcsNetworkDeviceEnrollmentService on the target.' }
        @{ Id = 'X-38'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:NDES'; Only = 'ManagedAccount'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:NDES')
            What = 'Let NDES run as the group managed service account {NdesAccountsFirst}.'
            Why = 'The installation cannot take an account without a password; it is set on the application pool afterwards (step X-25).'
            ByHand = 'In IIS Manager on the target: Application Pools, SCEP, Advanced Settings, Identity, Custom account, "<DOMAIN>\{NdesAccountsFirst}" with an empty password. Then recycle the application pool SCEP.'
            Expected = 'The application pool SCEP runs as that account.'; Check = 'https://{TargetHost}/certsrv/mscep/mscep.dll?operation=GetCACaps answers in a browser.'; Rollback = 'Set the identity back to ApplicationPoolIdentity.' }
        @{ Id = 'X-26'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:NDES'; Machine = 'Management'; Right = @('SpnWrite'); Context = 'Not elevated'; Touches = @('Role:NDES')
            What = 'Give the service account the HTTP SPN of the target: HTTP/{TargetHost}.'
            Why = 'Clients and the Intune connector authenticate to NDES with Kerberos by the server''s name (MR-10); the SPN of the old name is removed in step D-21.'
            Command = 'setspn -S HTTP/{TargetHost} "{NdesAccountsFirst}"'
            Expected = 'The account lists HTTP/{TargetHost}.'; Check = 'setspn -L "{NdesAccountsFirst}"'; Rollback = 'R-20.' }
        @{ Id = 'X-28'; Scope = 'CA'; Phase = 'Cutover'; When = 'Rule:MR-15'; Machine = 'Management'; Right = @('LocalAdminShareHost'); Context = 'Elevated'; Touches = @('CRL')
            What = 'Give the target CA''s computer account the same rights on the publishing shares as the source''s: {ShareList}.'
            Why = 'The CA writes its CRLs and certificate there as its computer account (MR-15); share and folder (NTFS) permissions both apply. Run it on the server that holds the share.'
            Command = 'Grant-SmbShareAccess -Name "<SHARE>" -AccountName "<DOMAIN>\<TARGET COMPUTER>$" -AccessRight Change ; icacls "<FOLDER>" /grant ''<DOMAIN>\<TARGET COMPUTER>$:(OI)(CI)M'''
            Expected = 'The target''s account is listed on the share and the folder.'; Check = 'Step X-13''s CRL reaches every share.'; Rollback = 'Revoke-SmbShareAccess and icacls /remove for that account.' }
        @{ Id = 'X-33'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:NDES'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('Role:NDES')
            What = 'Set the template names from step P-25 on the target, then restart IIS there.'
            Why = 'Until these three values name your template, NDES asks the CA for the default one (IPSECIntermediateOffline), and devices get no certificate or the wrong one (https://learn.microsoft.com/en-us/windows/security/identity-protection/hello-for-business/hello-hybrid-aadj-sso-cert).'
            Command = 'reg add HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /v EncryptionTemplate /t REG_SZ /d "<ENCRYPTION TEMPLATE>" /f ; reg add HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /v GeneralPurposeTemplate /t REG_SZ /d "<GENERAL PURPOSE TEMPLATE>" /f ; reg add HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /v SignatureTemplate /t REG_SZ /d "<SIGNATURE TEMPLATE>" /f ; iisreset'
            Expected = 'The three values are the same as on the source.'; Check = 'A test device gets a certificate from the right template.'; Rollback = 'Nothing to undo: the source still has its own settings.' }
        @{ Id = 'X-32'; Scope = 'Role'; Phase = 'Cutover'; When = 'Role:CES/CEP'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Role:CES', 'Role:CEP'); AfterRoles = $true
            What = 'Make the name in the service addresses lead to the target: {ServiceNames}.'
            Why = 'Clients keep these addresses: a CES address is in the CA''s Enrollment Services object, a CEP address in the clients'' policy settings. When the name stays and leads to the target, no client has to change. If the name is the source''s own computer name, do this only after the source is off. The TLS certificate on the target must hold this name, and the account that runs the service must own the SPN HTTP/<this name>.'
            ByHand = 'In DNS Manager: change the record of {ServiceNames} so that it leads to {TargetHost}.'
            Expected = 'The name resolves to the target.'; Check = 'Resolve-DnsName for each name, then the health check: each address answers.'; Rollback = 'R-08.' }
        @{ Id = 'X-29'; Phase = 'Cutover'; When = 'Rule:MR-21/CES'; Machine = 'CesHost'; Right = @('LocalAdminService', 'EnrollServicesInstall'); Context = 'Elevated'; Touches = @('Dependent:CES')
            What = 'On {DepCESHosts}: configure the enrolment web service (CES) again for the CA on its new server, once per address ({DepCesModes}).'
            Why = 'Each CES application keeps the CA''s server name in its own settings (the value CAConfig in its web.config); without this step it asks the server that is now off (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsenrollmentwebservice). The addresses stay the same, because they hold the CA''s name and not its server.'
            Command = 'Uninstall-AdcsEnrollmentWebService -CAConfig "{Config}" -AuthenticationType <AUTHENTICATION TYPE> ; Install-AdcsEnrollmentWebService -CAConfig "{NewConfig}" -AuthenticationType <AUTHENTICATION TYPE> -SSLCertThumbprint <TLS CERTIFICATE THUMBPRINT> -ServiceAccountName <SERVICE ACCOUNT> -ServiceAccountPassword (Read-Host -AsSecureString -Prompt "Service account password")'
            Expected = 'One CES application per address, as before.'; Check = 'The web.config of each application names {NewConfig}, and a client enrols through each address.'; Rollback = 'R-07.' }
        @{ Id = 'X-34'; Phase = 'Cutover'; When = 'Rule:MR-21/Delegation'; Machine = 'Management'; Right = @('DelegationWrite'); Context = 'Not elevated'; Touches = @('Dependent:CES')
            What = 'Let the CES service account act for clients at the CA''s new server: add HOST/{TargetHost} and RPCSS/{TargetHost} to its delegation list.'
            Why = 'CES passes each request to the CA in the client''s name, and Kerberos allows that only for the servers on this list (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-enrollment-certificate-key-based-renewal). The entries of the old server go in step D-07.'
            ByHand = 'In Active Directory Users and Computers: the service account, Delegation tab, Add, the computer {TargetHost}, the services HOST and rpcss.'
            Expected = 'Both services of the new server are on the list.'; Check = 'A user enrols through the CES address that uses Windows sign-in.'; Rollback = 'Remove the two entries.' }
        @{ Id = 'X-30'; Phase = 'Cutover'; When = 'Rule:MR-21/NDES'; Machine = 'NdesHost'; Right = @('LocalAdminService', 'NdesInstall'); Context = 'Elevated'; Touches = @('Dependent:NDES')
            What = 'On {DepNDESHosts}: configure NDES again for the CA on its new server, then set its template names again from step P-26.'
            Why = 'NDES keeps the CA''s server name in its registry (MSCEP\CAInfo, value Configuration); without this step every device request goes to the server that is now off (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcsnetworkdeviceenrollmentservice). The configuration enrols new RA certificates, so device profiles that hold the old ones have to be checked.'
            Command = 'Uninstall-AdcsNetworkDeviceEnrollmentService ; Install-AdcsNetworkDeviceEnrollmentService -CAConfig "{NewConfig}" -ServiceAccountName "<SERVICE ACCOUNT>" -ServiceAccountPassword (Read-Host -AsSecureString -Prompt "Service account password") ; reg add HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /v EncryptionTemplate /t REG_SZ /d "<ENCRYPTION TEMPLATE>" /f ; reg add HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /v GeneralPurposeTemplate /t REG_SZ /d "<GENERAL PURPOSE TEMPLATE>" /f ; reg add HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP /v SignatureTemplate /t REG_SZ /d "<SIGNATURE TEMPLATE>" /f ; iisreset'
            Expected = 'CAInfo names {NewConfig}, and the three template names are the old ones.'; Check = 'A test device gets a certificate.'; Rollback = 'R-07.' }
        @{ Id = 'X-31'; Phase = 'Cutover'; When = 'Rule:MR-21/OCSP'; Machine = 'OcspHost'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependent:OCSP')
            What = 'On {DepOCSPHosts}: in Online Responder Management, check that the revocation configuration of {CAName} names the CA on its new server; if it does not, create it again with the same CRL addresses.'
            Why = 'A configuration that enrols its own signing certificate holds the CA''s server name. Nothing fails at once: the responder answers until its signing certificate runs out, with the usual template within two weeks, and then stops. This run did not read the configurations of that server.'
            ByHand = 'In Online Responder Management: Revocation Configuration, Edit Properties, Signing. If it names the old server: Add Revocation Configuration with the same CRL addresses, then remove the old one.'
            Expected = 'The configuration shows "Working", and its signing certificate can be renewed from {NewConfig}.'; Check = 'certutil -url <A CERTIFICATE OF THAT CA> (OCSP, Retrieve) answers "Verified".'; Rollback = 'R-07.' }
        @{ Id = 'X-35'; Phase = 'Cutover'; When = 'Rule:MR-21/WebEnrollment'; Machine = 'WebHost'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependent:WebEnrollment')
            What = 'On {DepWebEnrollmentHosts}: configure Web Enrolment again for the CA on its new server.'
            Why = 'The pages send every request to the CA server they were configured with (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcswebenrollment).'
            Command = 'Uninstall-AdcsWebEnrollment ; Install-AdcsWebEnrollment -CAConfig "{NewConfig}"'
            Expected = 'The configuration ends without an error.'; Check = 'A test request through the pages is issued.'; Rollback = 'R-07.' }
        # ---- Validate
        @{ Id = 'V-01'; Phase = 'Validate'; When = 'Online'; Machine = 'Client'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Templates')
            What = 'Request a test certificate from the new CA, from a template it publishes ({OnlyHereTemplates}).'
            Why = 'It proves enrolment through the new host. This is for a template for users. For a template for computers use -CertStoreLocation Cert:\LocalMachine\My in an elevated window: in the user''s store it fails with 0x8004e00c.'
            Command = 'Get-Certificate -Template "<TEMPLATE NAME>" -CertStoreLocation Cert:\CurrentUser\My'
            Expected = 'Status Issued.'; Check = 'The certificate''s issuer is {CAName}.'; Rollback = 'R-02 if it fails.' }
        @{ Id = 'V-02'; Scope = 'Any'; Phase = 'Validate'; When = 'Always'; Machine = 'Client'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('HostAddress', 'Alias', 'CRL')
            What = 'Check every address of an old and a new certificate.'
            Why = 'Old certificates carry the old addresses (MR-01), new ones the configured addresses.'
            Command = 'certutil -verify -urlfetch "<CERTIFICATE FILE>"'
            Expected = 'Every AIA and CDP address verified.'; Check = 'Each address has "Verified" or "OK" in front of it, none "Failed" or "Expired". A line "No URLs" is normal. A certificate that was revoked before the move is still reported as revoked.'; Rollback = '{if:R-03|R-03 for an alias; |}{if:R-02|R-02|R-21}{if:R-03| otherwise|}.' }
        @{ Id = 'V-03'; Scope = 'Any'; Phase = 'Validate'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Subject')
            What = 'Run this health check again and compare it with the "before" run.'
            Why = 'The comparison shows the CA identity unchanged, every address answering from its new place, CRLs current, directory objects updated and what disappeared.'
            Command = '.\Invoke-MspkiHealthCheck.ps1 -OutputPath .\migration-after -NoOpen -MigrationPlan "{PlanSubject}" -MigrationBefore .\migration-before\<RUN FOLDER>\results.json'
            Expected = '{if:X-09|The comparison says "same CA" and lists no address that stopped answering.|Every address that named the old server answers from the target.}'; Check = '{if:X-09|migration-compare files in the output folder.|Both reports side by side: each role of the old server is found on the new one.}'; Rollback = '{if:R-02|R-02|R-21}{if:R-03| or R-03, by what failed|}.' }
        @{ Id = 'V-20'; Scope = 'Role'; Phase = 'Validate'; When = 'Role:Any'; Machine = 'Client'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Role:Any')
            What = 'Check each role on the target: {RoleList}.'
            Why = 'Each role answers from its new place before the source is decommissioned. The command tests the CRL and OCSP addresses; open each enrolment address in a browser as well (Web Enrolment, CEP, CES, NDES GetCACaps).'
            Command = 'certutil -verify -urlfetch "<CERTIFICATE FILE>"'
            Expected = 'Every address answers from the target.'; Check = 'The "after" run (step V-03) lists every role answering.'; Rollback = '{if:R-02|R-02|R-21}.' }
        @{ Id = 'V-21'; Scope = 'CA'; Phase = 'Validate'; When = 'Rule:MR-05'; Machine = 'Management'; Right = @('CaManager'); Context = 'Not elevated'; Touches = @('Database')
            What = 'Recover one archived test key from the CA on the target.'
            Why = 'Archived keys travel in the database (MR-05): prove one can be recovered before the source is decommissioned.'
            Command = 'certutil -config "{NewConfig}" -getkey <SERIAL NUMBER> "<OUTPUT FILE>"'
            Expected = 'The file with the encrypted key is written.'; Check = 'A key recovery agent runs certutil -recoverkey "<OUTPUT FILE>" "<PFX FILE>" and is asked for a password: the recovered key matches the test certificate.'; Rollback = 'R-02 if recovery fails.' }
        # ---- Rollback
        @{ Id = 'R-01'; Phase = 'Rollback'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'CA')
            What = 'Before step X-05: start the old CA again.'
            Why = 'Nothing has moved yet.'
            Command = 'Set-Service CertSvc -StartupType Automatic ; Start-Service CertSvc ; $n = 0 ; do { Start-Sleep 2 ; $n++ ; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30) ; certutil -cainfo name'
            Expected = 'The old CA issues again.'; Check = 'Get-Service CertSvc (Running) ; certutil -crl publishes a CRL with the usual period.'; Rollback = '' }
        @{ Id = 'R-02'; Phase = 'Rollback'; When = 'Always'; Machine = 'Target'; Right = @('LocalAdminTarget', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'Target', 'CA')
            What = 'After step X-05: write down what the new CA issued, stop and disable it, and start the source again.'
            Why = 'The source was kept intact and off; it is the rollback.{if:R-06| When step X-06 was already done, do step R-06 as well: the directory then still sends clients to the target.|} The old CA knows nothing of what the target issued since step X-09, and cannot revoke it. So save each of those certificates to a file on the target (certutil -view lists them, the Certification Authority console exports them) and take it into the old CA''s database: certutil -importcert "<FILE>". Then it can be revoked like any other. CRL numbers go back to the old CA''s count; that does no harm. Then start the old CA on the source with the command of step R-01.'
            Command = 'certutil -view -restrict "RequestID><LAST REQUEST ID OF THE SOURCE>,Disposition=20" -out "RequestID,SerialNumber,RequesterName" ; Stop-Service CertSvc ; Set-Service CertSvc -StartupType Disabled'
            Expected = 'Only the old CA runs, and it knows every certificate that the new one issued.'; Check = 'On the source: certutil -cainfo name, Get-Service CertSvc (Running), and certutil -crl.'; Rollback = '' }
        @{ Id = 'R-06'; Phase = 'Rollback'; When = 'Enterprise'; Machine = 'Management'; Right = @('PksContainers'); Context = 'Not elevated'; Touches = @('ADObjects', 'CA')
            What = 'With step R-02, when step X-06 was already done: point the CA''s enrolment entry in the directory back at the source.'
            Why = 'Clients find the CA''s server in its Enrollment Services object. The installation on the target wrote the target''s name there, so until it is put back clients ask a server that is switched off. It also took the old server''s rights off the entry: without them the old CA cannot read its template list (0x80070490). The command puts both back and needs the AD DS tools; ADSI Edit does the same by hand. To go forward again later: the role is configured on the target already, so do not repeat step X-06; repeat X-01 to X-05, X-08 and X-09 with a new backup, {if:X-11|X-11 (the import drops that address), |}and run this command with the names of the target in place of the source. The same attribute is described in https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority (the part about a cluster).'
            Command = '$dn = "CN={CAName},CN=Enrollment Services,CN=Public Key Services,CN=Services," + ([ADSI]"LDAP://RootDSE").configurationNamingContext ; Set-ADObject -Identity $dn -Replace @{ dNSHostName = "{SourceHost}" } ; dsacls $dn /G ''{Domain}\{SourceShort}$:GA'''
            Expected = 'dNSHostName is {SourceHost}.'; Check = 'certutil -config "{Config}" -ping answers, and certutil -catemplates on the source lists the same templates as catemplates.txt (step P-11).'; Rollback = '' }
        @{ Id = 'R-21'; Scope = 'Role'; Phase = 'Rollback'; When = 'Role:Any/NoCA'; Machine = 'Target'; Right = @('LocalAdminTarget', 'LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'Target', 'Role:Any')
            What = 'Take the target off the network, start the source if it was switched off, and let it serve its roles again: {RoleList}.'
            Why = 'Nothing is removed from the source before the decommission phase, so it can serve again at once.'
            Command = 'Stop-Computer'
            Expected = 'Each role answers from the source again.'; Check = 'certutil -verify -urlfetch <CERTIFICATE FILE> ; open each enrolment address in a browser.'; Rollback = '' }
        @{ Id = 'R-03'; Scope = 'Any'; Phase = 'Rollback'; When = 'Rule:MR-02'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Alias')
            What = 'Point the aliases back at {SourceHost}.'
            Why = 'Undoes step X-10. For an alias with an A record of its own, the middle part is: $new.RecordData.IPv4Address = [ipaddress]"<THE SOURCE''S ADDRESS>".'
            Command = '$old = Get-DnsServerResourceRecord -ZoneName "<ZONE>" -Name "<ALIAS>" ; $new = $old.Clone() ; $new.RecordData.HostNameAlias = "{SourceHost}." ; Set-DnsServerResourceRecord -ZoneName "<ZONE>" -OldInputObject $old -NewInputObject $new'
            Expected = 'Each alias resolves to the source again.'; Check = 'Resolve-DnsName <alias>'; Rollback = '' }
        @{ Id = 'R-04'; Scope = 'Any'; Phase = 'Rollback'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'Before the source starts again: remove the alias {SourceLabel} and give the old name back its own record.'
            Why = 'Undoes step X-16, so the source answers at its own name. It writes its own record again in step R-09.'
            Command = 'Remove-DnsServerResourceRecord -ZoneName "{Domain}" -RRType CName -Name "{SourceLabel}" -Force'
            Expected = 'The alias is gone.'; Check = 'Resolve-DnsName {SourceHost} (no answer until step R-09).'; Rollback = '' }
        @{ Id = 'R-09'; Scope = 'Any'; Phase = 'Rollback'; When = 'Rule:MR-01/Name'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('HostAddress')
            What = 'After the source has started again: let it write its own DNS record.'
            Why = 'Step R-04 removed the alias that stood in its place.'
            Command = 'ipconfig /registerdns'
            Expected = 'The old name resolves to the source again, within a few minutes.'; Check = 'Resolve-DnsName {SourceHost}'; Rollback = '' }
        @{ Id = 'R-05'; Scope = 'Any'; Phase = 'Rollback'; When = 'Rule:MR-01/Address'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress')
            What = 'Before the source starts again: remove the old address {CoexAddresses} from the target.'
            Why = 'Undoes step X-17; two servers must never hold the same address.'
            Command = 'Remove-NetIPAddress -IPAddress {CoexAddresses}'
            Expected = 'The target no longer answers at the old address.'; Check = 'Get-NetIPAddress -IPAddress {CoexAddresses} (none) on the target.'; Rollback = '' }
        @{ Id = 'R-20'; Scope = 'Role'; Phase = 'Rollback'; When = 'Role:NDES'; Machine = 'Management'; Right = @('SpnWrite'); Context = 'Not elevated'; Touches = @('Role:NDES')
            What = 'Remove the target''s HTTP SPN from the NDES service account.'
            Why = 'Undoes step X-26 when the source takes over again.'
            Command = 'setspn -D HTTP/{TargetHost} "{NdesAccountsFirst}"'
            Expected = 'The account no longer lists HTTP/{TargetHost}.'; Check = 'setspn -L "{NdesAccountsFirst}"'; Rollback = '' }
        @{ Id = 'R-07'; Phase = 'Rollback'; When = 'Rule:MR-21'; Machine = 'Dependents'; Right = @('LocalAdminService'); Context = 'Elevated'; Touches = @('Dependents')
            What = 'With step R-02: set the services on other servers back to the old CA server: {DepList}.'
            Why = 'They were set to the target, which is off now. Not needed for a service that was not changed yet.'
            ByHand = 'Do {if:X-29|step X-29 |}{if:X-30|step X-30 |}{if:X-31|step X-31 |}{if:X-35|step X-35 |}again with "{Config}" in place of "{NewConfig}".'
            Expected = 'Each service names {Config} again.'; Check = 'A client enrols through each of them.'; Rollback = '' }
        @{ Id = 'R-08'; Scope = 'Role'; Phase = 'Rollback'; When = 'Role:CES/CEP'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('Role:CES', 'Role:CEP')
            What = 'Make the name in the service addresses lead to the source again: {ServiceNames}.'
            Why = 'Undoes step X-32.'
            ByHand = 'In DNS Manager: change the record of {ServiceNames} back.'
            Expected = 'The name resolves to the source again.'; Check = 'Resolve-DnsName for each name.'; Rollback = '' }
        # ---- Decommission
        @{ Id = 'D-01'; Scope = 'Any'; Phase = 'Decommission'; When = 'Always'; Machine = 'Management'; Right = @('AnyUser'); Context = 'Not elevated'; Touches = @('Source')
            What = 'Keep the source off and intact until validation has passed and for the agreed time.'
            Why = 'It is the rollback until then.'
            Command = ''
            Expected = 'A date for the decommission.'; Check = 'Retention: <UNRESOLVED: how long the PKI owner keeps the old server>.'; Rollback = '{if:R-02|R-02, as long as the source is kept|R-21, as long as the source is kept}. Every certificate issued on the target since the move makes that way back longer.' }
        # FIX-4 of 2026-12-14 (C4-05, D105): Microsoft's guide: never remove the CA role from the source once the target is installed.
        @{ Id = 'D-02'; Phase = 'Decommission'; When = 'Always'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Source', 'Key')
            What = 'Retire the source for good: do not remove the CA role from it, never start it on the network again, and wipe or destroy its disks together with its copy of the key.{if:P-20| If the server stays in use for its other roles, do not wipe it: see below.|}'
            Why = 'Microsoft: once the CA runs on the target, the CA role service must not be removed from the source{if:X-06|, because the removal deletes the directory configuration that the new CA uses|} (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority). The source''s name or address may now belong to the target, so it must not answer on the network either. Any other role service on it goes with it. One key, one place: the old copy must not come back.{if:P-20| A server that stays in use for its other roles (step P-20): its copy of the key is still there, also when the CA role was removed in step X-05. Delete it as soon as nobody needs the way back (certutil -csp "<KEY PROVIDER>" -delkey "{CAName}"). If the CA role was not removed before step X-06, leave it there with Certificate Services disabled.|}'
            Command = ''
            Expected = 'No disk, snapshot or virtual machine copy of the source is left; the key is on the target and in the protected backup only.'; Check = 'The wipe or destruction is written down, snapshots and exports included. For a key in a hardware security module: the source''s access to it is withdrawn.'; Rollback = 'None: from here only the backup is left.{if:X-06| If the role was removed from the source by mistake, the new CA stops issuing at once (error 0x80094800) and a restart does not help. Create its entry under CN=Enrollment Services again from the directory backup, with the target as dNSHostName, and give the target''s computer account Full Control on it.|}' }
        @{ Id = 'D-03'; Phase = 'Decommission'; When = 'Enterprise'; Machine = 'Management'; Right = @('PksContainers', 'CertPublishers'); Context = 'Not elevated'; Touches = @('ADObjects')
            What = 'Remove what the directory still holds for the old host: its membership of Cert Publishers and its computer account{if:P-20| (keep the account if the server stays in use for its other roles)|}{CoexDirectoryKeep}.'
            Why = 'Leftovers of the old host are reported as stale references (the health check''s "Can I retire this CA?" view lists them). Run the health check and follow its leftover findings for {SourceShort}.'
            Command = '.\Invoke-MspkiHealthCheck.ps1 -OutputPath .\migration-leftovers -NoOpen'
            Expected = 'No leftover of {SourceShort}.'; Check = 'A health check run lists no stale reference to {SourceHost}.'; Rollback = 'From the directory backup.' }
        @{ Id = 'D-04'; Phase = 'Decommission'; When = 'Rule:MR-01/Directory'; Machine = 'Target'; Right = @('CaAdmin', 'LocalAdminTarget', 'PksContainers'); Context = 'Elevated'; Touches = @('HostAddress', 'ADObjects')
            What = 'After {CoexDirectoryUntil}: stop publishing to the old directory location {CoexDirectoryContainer}, then remove that container.'
            Why = 'No certificate that names it is still valid after that date (MR-01). Check the CA database first if the date is an upper bound. After the command, delete the container in the Enterprise PKI console (Manage AD Containers) when it holds nothing else.'
            Command = '{CoexDirectoryRemove} ; Restart-Service CertSvc'
            Expected = 'The CA no longer lists the old location; the old container is gone.'; Check = 'certutil -getreg CA\CRLPublicationURLs ; a health check run lists no stale reference to {SourceShort}.'; Rollback = 'Add the publication again (step X-11).' }
        @{ Id = 'D-05'; Scope = 'Any'; Phase = 'Decommission'; When = 'Rule:MR-01/Name'; Machine = 'Dns'; Right = @('DnsZone'); Context = 'Not elevated'; Touches = @('HostAddress')
            What = 'After {CoexNameUntil}: remove the alias {SourceLabel}.'
            Why = 'No certificate that names the old host is still valid after that date (MR-01). Check the CA database first if the date is an upper bound.'
            Command = 'Remove-DnsServerResourceRecord -ZoneName "{Domain}" -RRType CName -Name "{SourceLabel}"'
            Expected = 'The old name no longer resolves.'; Check = 'Resolve-DnsName {SourceHost} (no answer).'; Rollback = 'Create the alias again (step X-16).' }
        @{ Id = 'D-06'; Scope = 'Any'; Phase = 'Decommission'; When = 'Rule:MR-01/Address'; Machine = 'Target'; Right = @('LocalAdminTarget'); Context = 'Elevated'; Touches = @('HostAddress')
            What = 'After {CoexAddressUntil}: remove the old address {CoexAddresses} from the target.'
            Why = 'No certificate that names it is still valid after that date (MR-01). Check the CA database first if the date is an upper bound.'
            Command = 'Remove-NetIPAddress -IPAddress {CoexAddresses}'
            Expected = 'The target no longer answers at the old address.'; Check = 'Get-NetIPAddress -IPAddress {CoexAddresses} (none).'; Rollback = 'Add it again (step X-17).' }
        @{ Id = 'D-07'; Phase = 'Decommission'; When = 'Rule:MR-21/Delegation'; Machine = 'Management'; Right = @('DelegationWrite'); Context = 'Not elevated'; Touches = @('Dependent:CES')
            What = 'Remove the old CA server from the delegation list of the CES service account: HOST/{SourceHost} and RPCSS/{SourceHost}.'
            Why = 'The account must not be able to act for users at a server that no longer exists: a new computer with that name would inherit the trust.'
            ByHand = 'In Active Directory Users and Computers: the service account, Delegation tab, select the entries of {SourceHost}, Remove.'
            Expected = 'Only the new CA server is on the list.'; Check = 'A user still enrols through each CES address.'; Rollback = 'Add the two entries again.' }
        @{ Id = 'D-20'; Scope = 'Role'; Phase = 'Decommission'; When = 'Role:Services/NoCA'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Role:Any', 'Source')
            What = 'Remove the role services from the source, which holds no CA: {RoleList}.'
            Why = 'After validation, nothing may still answer from the old server by mistake (https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/uninstall-adcswebenrollment and the pages of the other cmdlets). If its name or address now belongs to the target, do this with the source on no network, or wipe it instead.'
            Command = '{RoleRemoval}'
            Expected = 'No PKI role service on the source.'; Check = 'Get-WindowsFeature ADCS-* on the source: none installed.'; Rollback = 'Install the role again from the steps above.' }
        @{ Id = 'D-22'; Scope = 'Role'; Phase = 'Decommission'; When = 'Role:WebPublishing/NoCA'; Machine = 'Source'; Right = @('LocalAdminSource'); Context = 'Elevated'; Touches = @('Role:WebPublishing', 'Source')
            What = 'Remove the web folder of the CRLs and CA certificates from the source, and the share that the CAs write to.'
            Why = 'After validation, no old CRL may still be served from the old server by mistake.'
            ByHand = 'In IIS Manager: remove the virtual directory. In Computer Management: remove the share. Then delete the folder.'
            Expected = 'The old server no longer serves the paths.'; Check = 'Each CRL address answers from the target.'; Rollback = 'Create them again from the target''s settings.' }
        @{ Id = 'D-21'; Scope = 'Role'; Phase = 'Decommission'; When = 'Role:NDES'; Machine = 'Management'; Right = @('SpnWrite'); Context = 'Not elevated'; Touches = @('Role:NDES')
            What = 'Remove the old HTTP SPN from the NDES service account: HTTP/{SourceHost}.'
            Why = 'A stale SPN breaks Kerberos for the name once the old computer is gone; keep it only while the old name is an alias of the target{if:X-16| (step X-16)|}, and remove it after that date.'
            Command = 'setspn -D HTTP/{SourceHost} "{NdesAccountsFirst}"'
            Expected = 'The account no longer lists HTTP/{SourceHost}.'; Check = 'setspn -L "{NdesAccountsFirst}"'; Rollback = 'setspn -S HTTP/{SourceHost} {NdesAccountsFirst}' }
    )
}
