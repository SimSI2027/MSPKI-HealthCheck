# The learning path of the Learn page: seven stops of about two minutes for someone who has never seen a CA. DATA ONLY: read with
# Import-PowerShellDataFile, never run. Each stop: Key, Title, Glyph (icon code), Lead (the first sentence), Text (paragraphs), Sections
# (optional: Heading, Numbered, Lines), Remember (one line to take away), Show (Text of the button and what it opens: a command name of
# Get-MspkiGuiPaletteCommand, or page:<index>), Example (what the stop says about the invented company of docs/DEMO-WORLD.md when no run is on show) and
# Sources (ids of the table below). What a run adds to a stop ("In your PKI") is built in src/Gui/GuiLearn.ps1 from the run on show.
# The path teaches only what a public source confirms: every address below is listed in docs/KNOWLEDGE-SOURCES.md with the day it was read.
# The story of the CRL stop happened in the test lab of this product; its explanation is the one of the sources named there.
@{
    Version = '2027-01-01'
    Title   = 'Learning path'
    Example = 'Alcyone Orbital Systems'
    Sources = @(
        @{ Id = 'P1'; Title = 'What is Active Directory Certificate Services in Windows Server?'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/active-directory-certificate-services-overview' }
        @{ Id = 'P2'; Title = 'What is the Certification Authority Role Service in Windows Server?'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certification-authority-role' }
        @{ Id = 'P3'; Title = 'RFC 5280: Internet X.509 Public Key Infrastructure Certificate and CRL Profile'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc5280' }
        @{ Id = 'P4'; Title = 'Configure the CDP and AIA extensions on a CA'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-the-cdp-and-aia-extensions-on-ca1' }
        @{ Id = 'P5'; Title = 'CRL and AIA publishing guidance (Practical PKI, part 2)'; Publisher = 'Microsoft Tech Community (Core Infrastructure and Security Blog)'; Url = 'https://techcommunity.microsoft.com/blog/coreinfrastructureandsecurityblog/crl--aia-publishing-guidance-practical-pki-part-2/4485713' }
        @{ Id = 'P6'; Title = 'Error 0x80092013 (CRYPT_E_REVOCATION_OFFLINE): causes and resolution'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/networking/directaccess-clients-unable-connect-error-0x80092013' }
        @{ Id = 'P7'; Title = 'Certificate Authority disaster recovery steps when no valid CRL can be published'; Publisher = 'Microsoft Learn (Ask the Directory Services Team archive)'; Url = 'https://learn.microsoft.com/en-us/archive/blogs/askds/certificate-authority-disaster-recovery-steps-when-smartcard-logon-is-required-but-no-valid-crl-can-be-published' }
        @{ Id = 'P8'; Title = 'AD CS: The CRL publication interval for a stand-alone root CA should be at least 30 days'; Publisher = 'Microsoft Learn (Best Practices Analyzer)'; Url = 'https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2008-R2-and-2008/dd379541(v=ws.10)' }
        @{ Id = 'P9'; Title = 'How EffectiveDate (thisupdate), NextUpdate and NextCRLPublish are calculated'; Publisher = 'Microsoft Learn (Windows PKI blog archive)'; Url = 'https://learn.microsoft.com/en-us/archive/blogs/pki/how-effectivedate-thisupdate-nextupdate-and-nextcrlpublish-are-calculated' }
        @{ Id = 'P10'; Title = 'Certificate template concepts in Windows Server'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts' }
        @{ Id = 'P11'; Title = 'Manage Certificate Templates in Windows Server'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates' }
        @{ Id = 'P12'; Title = 'Certified Pre-Owned: abusing Active Directory Certificate Services'; Publisher = 'SpecterOps'; Url = 'https://specterops.io/research/certified-pre-owned/' }
        @{ Id = 'P13'; Title = 'Transition to Post-Quantum Cryptography Standards (NIST IR 8547)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/ir/8547/final' }
        @{ Id = 'P14'; Title = 'FIPS 204, Module-Lattice-Based Digital Signature Standard (ML-DSA)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/fips/204/final' }
        @{ Id = 'P15'; Title = 'Post-quantum cryptography in AD CS overview'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/post-quantum-cryptography-overview' }
        @{ Id = 'P16'; Title = 'Migrate a Certification Authority in Windows Server'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority' }
        @{ Id = 'P17'; Title = 'Decommissioning an old certification authority without affecting previously issued certificates'; Publisher = 'Microsoft Learn (PKI blog archive)'; Url = 'https://docs.microsoft.com/en-us/archive/blogs/pki/decommissioning-an-old-certification-authority-without-affecting-previously-issued-certificates-and-then-switching-operations-to-a-new-one' }
    )
    Stops   = @(
        @{ Key = 'ca'; Title = 'What a CA is'; Glyph = 0xE8A4
           Lead = 'A certification authority (CA) is a server that signs certificates. A certificate says: this key belongs to this name, and the CA vouches for it.'
           Text = @(
               'A certificate ties a name (a person, a computer or a service) to a pair of keys. Whoever holds the private key of the pair can prove to be that name. Everyone else needs only the certificate, and that is public.'
               'A CA has two jobs for as long as it lives. It issues certificates, and it says which of them it has taken back before their end. That list is the certificate revocation list, the CRL.'
               'In Windows the role is called Active Directory Certificate Services. An Enterprise CA is registered in Active Directory and issues from certificate templates. A standalone CA is not registered there and uses no templates.'
               'Everything a CA signs is only as good as the secrecy of the CA''s own private key. That is why the most important CA, the root, is usually kept switched off.'
           )
           Remember = 'A CA issues certificates and publishes the list of the ones it took back. Both jobs must keep working.'
           Show = @{ Text = 'Show me the CAs of this PKI'; Command = 'pkihier' }
           Example = @(
               'Alcyone Orbital Systems runs a few Earth-observation satellites. Its main forest has two CAs: the Alcyone Lodestar Root CA and, under it, the Alcyone Meridian Issuing CA.'
               'The issuing CA signs the certificates of the ground stations: their web servers, their Remote Desktop and their devices.'
           )
           Sources = @('P1', 'P2') }

        @{ Key = 'trust'; Title = 'How trust flows'; Glyph = 0xE71B
           Lead = 'Nobody trusts a certificate by itself. A computer trusts it because it can follow the signatures up to a root CA that it trusts already.'
           Text = @(
               'A root CA signs its own certificate. A computer trusts a root only because someone put it into that computer''s list of trusted roots. In a Windows domain, Active Directory and Group Policy do that for every member.'
               'The root signs the certificate of the CA below it, called a subordinate or issuing CA. That CA signs the certificates of users, computers and services. Together they are the chain.'
               'To accept a certificate, a computer builds the chain upward and checks every link: the signature, the dates, what the certificate may be used for, and whether it was revoked. One bad link, and the certificate is refused.'
               'So the trust in thousands of certificates hangs on very few CA certificates. When a CA certificate runs out, everything that CA signed stops being trusted with it.'
           )
           Remember = 'Trust flows down from the root. Checking goes up to the root. Every link has to hold.'
           Show = @{ Text = 'Show me a chain, link by link'; Command = 'tlchain' }
           Example = @(
               'The Alcyone Lodestar Root CA signed itself, and it signed the Alcyone Meridian Issuing CA.'
               'A web server of a ground station shows a certificate from the issuing CA. A laptop that opens the page follows it up to the root in two steps.'
           )
           Sources = @('P3', 'P2') }

        @{ Key = 'addresses'; Title = 'Where a certificate points'; Glyph = 0xE774
           Lead = 'A certificate carries addresses. They tell a computer where to fetch the certificate of the CA that signed it, and where to fetch that CA''s CRL.'
           Text = @(
               'The first kind is called AIA, authority information access: where the CA certificate is. A computer that does not have the CA certificate yet fetches it there to build the chain. An AIA entry can also name an Online Responder (OCSP), which answers for one certificate at a time.'
               'The second kind is called CDP, CRL distribution point: where the CRL is. A computer that checks revocation fetches the CRL there.'
               'The addresses are written into each certificate when it is issued, and nobody can change them afterwards. A certificate issued today for three years needs its addresses to answer for three years, also after the server behind them was replaced.'
               'An address can be a web address (HTTP) or a place in Active Directory (LDAP). A web address works for every device that can reach it. A directory address works only for computers that can read that directory.'
           )
           Remember = 'The addresses inside issued certificates are promises. Keep them answering until the last certificate that carries them has run out.'
           Show = @{ Text = 'Show me the addresses on the map'; Command = 'mapfit' }
           Example = @(
               'Every certificate of Alcyone points only to Active Directory (LDAP) for its CA certificate and its CRL: there is no web address.'
               'A device outside the domain cannot read those addresses, so it cannot check an Alcyone certificate. The health check reports that as a weakness.'
           )
           Sources = @('P3', 'P4', 'P5') }

        @{ Key = 'crl'; Title = 'Why a CRL can stop a company'; Glyph = 0xEA41
           Lead = 'A CRL is a small signed file with an end date. When the CRL of a root CA runs out, the CAs below it do not start any more, and good certificates are refused everywhere. This is a true story from the test lab of this product.'
           Text = @()
           Sections = @(
               @{ Heading = 'What happened'; Numbered = $false; Lines = @(
                       'The root CA was switched off, as a root should be. Six days later the CA below it was restarted, and its service did not start.'
                       'Nothing could be issued. The Online Responder answered with an error. Computers called good certificates bad. It looked as if the whole PKI was broken.'
                       'The root being off was not the fault. With the root off and its CRL still valid, the same CA started in nine seconds.'
                   ) }
               @{ Heading = 'Why'; Numbered = $false; Lines = @(
                       'Every time its service starts, a CA checks whether its own certificate was revoked. For that it needs a valid CRL of the CA above it. It does not need that CA to be on.'
                       'When that CRL has run out, Windows says "revocation server offline" (error 0x80092013, events 48 and 100 of the CA), and the service stays stopped. It does not start by itself when the root comes back.'
                       'Windows gives every new CA the settings of a busy one: a base CRL every week and a delta CRL every day. A CA needs both, so the CAs under such a root can do without it for about a day and a half. A root is meant to be off for months.'
                   ) }
               @{ Heading = 'The repair, in this order'; Numbered = $true; Lines = @(
                       'Switch the root on and publish a new CRL on it.'
                       'Check that the new CRL has arrived at every address that the certificate of the CA below names.'
                       'Start Certificate Services on the CA below. If an Online Responder still answers with an error, restart that service too.'
                   ) }
               @{ Heading = 'So that it never happens again'; Numbered = $false; Lines = @(
                       'On the root: a base CRL that lasts 6 to 12 months, with some weeks of overlap, and no delta CRL.'
                       'Put the date of the next CRL into a calendar that more than one person reads.'
                       'Publish the root''s CRL at a web address too, not only in Active Directory.'
                       'The price: a CA certificate that the root revokes stays trusted on computers that hold the old CRL, until it runs out. After such a revocation, publish at once.'
                   ) }
               @{ Heading = 'Only in an emergency'; Numbered = $false; Lines = @(
                       'Windows has a setting that lets a CA start without this check (CRLF_REVCHECK_IGNORE_OFFLINE). The CA then runs without knowing whether its own certificate was revoked. Take the setting back the same day.'
                   ) }
           )
           Remember = 'A root that is off is normal. A root CRL that ran out stops everything. Know its date.'
           Show = @{ Text = 'Show me when my CRLs run out'; Command = 'tlcrls' }
           Example = @(
               'Both CAs of Alcyone sign a base CRL and a delta CRL, and today all of them are fresh.'
               'If Alcyone switched its root off with these settings, the issuing CA would not survive a restart after about a day and a half.'
           )
           Sources = @('P7', 'P6', 'P8', 'P9', 'P5') }

        @{ Key = 'enrol'; Title = 'Who may enrol'; Glyph = 0xE8A5
           Lead = 'A certificate template is a recipe: what the certificate is for, how long it lives, and who may ask for it. Most security problems of a PKI are a template that lets too many people ask for too much.'
           Text = @(
               'An Enterprise CA issues only from the templates it publishes. A template that no CA publishes issues nothing.'
               'On each template, permissions say who may enrol (ask for a certificate) and who may autoenrol (get one without asking, through Group Policy). The CA has a permission of its own that says who may request certificates from it at all.'
               'Two settings decide how dangerous a wide permission is. The first: may the requester write the name into the request, or does the CA take it from Active Directory? The second: can the certificate be used to sign in?'
               'A template that lets many users enrol, lets them write any name and allows sign-in lets each of them become anyone, a domain administrator included. Approval by a CA manager, or a smaller group, closes that door.'
           )
           Remember = 'Read a template as one sentence: WHO may get a certificate for WHICH name, good for WHAT.'
           Show = @{ Text = 'Show me the templates and who publishes them'; Command = 'pkitpl' }
           Example = @(
               'Alcyone has 41 templates, and its CAs publish 25 of them. The other 16 exist and issue nothing.'
               'The template "Alcyone-WebServer" is for the web servers of the ground stations. "Alcyone-RDPServerAuth" is requested through Group Policy for Remote Desktop.'
           )
           Sources = @('P10', 'P11', 'P12') }

        @{ Key = 'quantum'; Title = 'What quantum changes'; Glyph = 0xE9D9
           Lead = 'A large quantum computer would break the signatures that almost every PKI uses today: RSA and elliptic curves. Nobody has such a computer yet. The dates to plan for are set already.'
           Text = @(
               'NIST, the standards body of the United States, has published new signature algorithms that are built to resist such a computer. The one used for certificates is called ML-DSA.'
               'NIST plans to deprecate the signature algorithms of today after 2030 and to disallow them after 2035. A CA certificate often lives ten or twenty years, so a root created today with RSA is still valid after both dates.'
               'Windows Server can run a CA with ML-DSA keys: Windows Server 2025 with the update of May 2026, or later. Every computer that has to check such a certificate must understand the new algorithm too, and that takes years.'
               'So the change is not a switch. It is a second hierarchy beside the first one, and a time in which both are used.'
           )
           Remember = 'Nothing breaks tomorrow. But CA certificates live long: the ones you create now decide where you stand in 2030 and 2035.'
           Show = @{ Text = 'Show me Quantum Readiness'; Command = 'page:10' }
           Example = @(
               'The root CA of Alcyone signs with RSA 2048 and SHA-256. That is fine today, and it is one of the algorithms NIST plans to deprecate after 2030.'
               'Alcyone has no CA with a post-quantum key yet. Its first step is to know every key and signature it has.'
           )
           Sources = @('P13', 'P14', 'P15') }

        @{ Key = 'move'; Title = 'How a CA moves'; Glyph = 0xE8AB
           Lead = 'Servers grow old, and a CA has to outlive them. Moving a CA to a new server is routine when it is planned, and an outage when it is not.'
           Text = @(
               'A CA is three things: its pair of keys with its certificate, its database of everything it issued and revoked, and its settings. A move takes all three to the new server. The CA keeps its name, so the certificates it issued stay valid.'
               'The hard part is what points at the old server. Certificates that are already issued carry its addresses for the CA certificate and the CRL. Those addresses must keep answering, usually through a name that moves to the new server.'
               'The order matters: back up and check the backup, prepare the new server, stop the old CA, restore on the new one, publish a new CRL, check from a client, and only then retire the old server. Until the checks pass, the old server stays intact and off: it is the way back.'
               'A move is also the moment to correct what the old CA got wrong, such as addresses that name a server instead of a neutral name.'
           )
           Remember = 'A CA is its key, its database and its name. The server is only where they live.'
           Show = @{ Text = 'Show me Plan a migration'; Command = 'migchoose' }
           Example = @(
               'The addresses in Alcyone''s certificates name a place in Active Directory, not a server, so they would survive a move of the CA.'
               'Its ground-station devices enrol through a gateway (NDES) that they know by its host name. When the gateway moves, that name has to keep working.'
           )
           Sources = @('P16', 'P17') }
    )
}
