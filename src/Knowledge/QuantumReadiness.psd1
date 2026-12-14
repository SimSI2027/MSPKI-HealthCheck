# Quantum Readiness knowledge (PQC-1, docs/PQC-DESIGN.md sections 6 to 8). DATA only: read with Import-PowerShellDataFile, never run.
# Each PQ finding gets its planning card from here: what it means, why it matters, the likely reasons (ranked), how to confirm each one
# (read-only), what to plan, and the sources. Nothing here is a fix script: Quantum Readiness has none (owner decision D53).
# Sources checked on 2026-12-08; dates and wording in docs/KNOWLEDGE-SOURCES.md.
@{
    Version = '2026-12-08'

    Sources = @(
        @{ Id = 'Q1'; Title = 'Transition to Post-Quantum Cryptography Standards (NIST IR 8547, final, October 2026)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/ir/8547/final' }
        @{ Id = 'Q2'; Title = 'What is ML-DSA support in AD CS?'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/ml-dsa-overview' }
        @{ Id = 'Q3'; Title = 'Configure a certification authority to use ML-DSA'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-ml-dsa-certification-authority' }
        @{ Id = 'Q4'; Title = 'Configure certificate templates for ML-DSA'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-ml-dsa-certificate-templates' }
        @{ Id = 'Q5'; Title = 'Configure Online Responders (OCSP) to use ML-DSA'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-ml-dsa-online-responder' }
        @{ Id = 'Q6'; Title = 'Post-quantum cryptography in AD CS overview'; Publisher = 'Microsoft Learn'; Url = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/post-quantum-cryptography-overview' }
        @{ Id = 'Q7'; Title = 'May 12, 2026: KB5087539 (OS Build 26100.32860)'; Publisher = 'Microsoft Support'; Url = 'https://support.microsoft.com/en-us/servicing/os/windows-server/2026/05/may-12-2026-kb5087539-os-build-26100-32860' }
        @{ Id = 'Q8'; Title = 'Post-Quantum Cryptography APIs Now Generally Available on Microsoft Platforms'; Publisher = 'Microsoft Security Community blog'; Url = 'https://techcommunity.microsoft.com/blog/microsoft-security-blog/post-quantum-cryptography-apis-now-generally-available-on-microsoft-platforms/4469093' }
        @{ Id = 'Q9'; Title = 'FIPS 204, Module-Lattice-Based Digital Signature Standard (ML-DSA)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/fips/204/final' }
        @{ Id = 'Q10'; Title = 'FIPS 205, Stateless Hash-Based Digital Signature Standard (SLH-DSA)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/fips/205/final' }
        @{ Id = 'Q11'; Title = 'FIPS 203, Module-Lattice-Based Key-Encapsulation Mechanism Standard (ML-KEM)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/pubs/fips/203/final' }
        @{ Id = 'Q12'; Title = 'RFC 10073: Composite ML-DSA for use in X.509 Public Key Infrastructure'; Publisher = 'IETF'; Url = 'https://www.rfc-editor.org/rfc/rfc10073' }
        @{ Id = 'Q13'; Title = 'Computer Security Objects Register (algorithm object identifiers)'; Publisher = 'NIST'; Url = 'https://csrc.nist.gov/projects/computer-security-objects-register/algorithm-registration' }
    )

    # The four stages (design section 6). Next is the one plain sentence the page shows for a run at that stage; Meaning is the short line
    # under the stage's name that says what the name means (FIX-4 of 2026-12-14, owner decision D101).
    Stages = @(
        @{ Number = 0; Name = 'Not started'; Next = 'Next: find out what you have. Every CA certificate needs a key and signature algorithm this product can name; run the check with an account that can read the Configuration partition of AD.' }
        @{ Number = 1; Name = 'Know'; Meaning = 'Every CA key and signature has a name we recognise.'; Next = 'Next: prepare. Bring one CA platform to a level that can issue ML-DSA (Windows Server 2025 with KB5087539 or later), make one template post-quantum capable, and publish CA certificates and CRLs over HTTP.' }
        @{ Number = 2; Name = 'Prepare'; Meaning = 'A CA, a template and the web addresses are ready for post-quantum certificates.'; Next = 'Next: build a post-quantum pilot hierarchy alongside your current one: a new ML-DSA root, an ML-DSA issuing CA, their CRLs over HTTP and one post-quantum template.' }
        @{ Number = 3; Name = 'Pilot'; Meaning = 'A post-quantum PKI works next to the current one.'; Next = 'Next: use post-quantum certificates outside the pilot: issue them for a few real services, and add those addresses to the watch-list so this page can see them.' }
        @{ Number = 4; Name = 'Transition'; Meaning = 'Services outside the pilot use post-quantum certificates.'; Next = 'Next: keep moving services and plan the classical roots'' retirement. Key exchange and encryption are still ahead: ML-KEM certificates and composite certificates are not yet issued by AD CS.' }
    )

    # The classes shown to the user (design section 4). Colours never carry meaning alone: every class has a label and an icon name.
    Classes = @(
        @{ Id = 'PostQuantum'; Label = 'Post-quantum'; Icon = 'ShieldCheck'; Meaning = 'ML-DSA, SLH-DSA or ML-KEM: built to resist a quantum computer.' }
        @{ Id = 'Composite'; Label = 'Composite'; Icon = 'ShieldHalf'; Meaning = 'A classical and a post-quantum algorithm together in one certificate: safe while either one holds.' }
        @{ Id = 'QuantumVulnerable'; Label = 'Quantum-vulnerable'; Icon = 'Hourglass'; Meaning = 'RSA, ECDSA or EdDSA at a size that is acceptable today; a large quantum computer would break it.' }
        @{ Id = 'WeakToday'; Label = 'Weak today'; Icon = 'Warning'; Meaning = 'A SHA-1 or MD5 signature, RSA under 2048 bits, a curve under 256 bits, or DSA at any size: a problem now, not in 2030.' }
        @{ Id = 'Unknown'; Label = 'Unknown'; Icon = 'Question'; Meaning = 'An algorithm identifier this product does not know. It is shown as it is and never guessed.' }
    )

    Timeline = @{ From = 2026; To = 2040; Lines = @(
            @{ Year = 2030; Label = 'After 2030: quantum-vulnerable signatures deprecated (NIST IR 8547)'; SourceId = 'Q1' }
            @{ Year = 2035; Label = 'After 2035: quantum-vulnerable signatures disallowed (NIST IR 8547)'; SourceId = 'Q1' }) }

    # The planning card of every PQ finding (design section 7). Causes are ranked by how common they are; Confirm steps are read-only.
    Findings = @{
        'PQ-01' = @{ Title = 'Quantum-vulnerable CA certificates still valid after 2030'
            Why = 'NIST deprecates quantum-vulnerable signature algorithms (RSA, ECDSA, EdDSA) after 2030. A CA certificate that is still valid then keeps the whole chain under it on an algorithm that is being phased out.'
            Plan = 'Put these CA certificates in the migration plan: decide which hierarchy replaces them, and when. Do not renew them past 2030 with the same algorithm without a reason on record.'
            Causes = @(
                @{ Id = 'long-lived-ca'; Cause = 'The CA certificate was issued with a long validity (10 to 20 years is common for roots and issuing CAs) before post-quantum algorithms were available.'; Confirm = @('Open the CA certificate (from the report folder or the AD PKI containers) and read Valid to, Public key and Signature algorithm.'); Fix = @('Plan a post-quantum hierarchy and the date this one stops issuing; nothing needs to change today.') }
            )
            Sources = @('Q1', 'Q2') }
        'PQ-02' = @{ Title = 'Quantum-vulnerable CA certificates still valid after 2035'
            Why = 'NIST disallows quantum-vulnerable signature algorithms after 2035. Roots come first: every certificate under a root depends on it, and a root is the slowest thing to replace because every relying party must trust its successor.'
            Plan = 'Start with the roots: build and distribute the trust of a post-quantum root well before 2035, then move issuing CAs under it. Plan to retire these certificates before 2035.'
            Causes = @(
                @{ Id = 'root-lifetime'; Cause = 'Roots are usually created with a 20-year validity, which carries a classical root created in 2026 past 2040.'; Confirm = @('Read Valid to on the root certificate (Certification Authorities container in AD, or the report folder).'); Fix = @('Plan the post-quantum root first and the order in which relying parties will trust it.') }
            )
            Sources = @('Q1', 'Q2', 'Q3') }
        'PQ-03' = @{ Title = 'Weak today: SHA-1 or MD5 signatures, RSA under 2048 bits, curves under 256 bits or DSA'
            Why = 'These are broken or below today''s minimum without any quantum computer, and DSA is no longer approved for new signatures (FIPS 186-5). Modern clients already refuse many of them.'
            Plan = 'Treat these as today''s work, not part of the 2030 plan: replace them with SHA-256 or stronger and RSA 3072 or ECDSA P-256 or stronger, or move them straight to ML-DSA.'
            Causes = @(
                @{ Id = 'old-ca-defaults'; Cause = 'The CA or the certificate was created with old defaults (SHA-1 was the AD CS default before Windows Server 2012).'; Confirm = @('Open the certificate or CRL and read Signature algorithm and Public key.'); Fix = @('Renew the CA certificate with a SHA-256 or stronger hash, or replace the CA.') }
            )
            Sources = @('Q1') }
        'PQ-04' = @{ Title = 'Unknown algorithm identifier'
            Why = 'This product cannot name the algorithm, so it cannot say whether it is post-quantum or classical. It never guesses.'
            Plan = 'Find out which algorithm the identifier names (the issuing product''s documentation or the NIST register) before counting it either way.'
            Causes = @(
                @{ Id = 'new-or-private-oid'; Cause = 'A new or vendor-specific algorithm identifier, or a draft identifier that was later replaced.'; Confirm = @('Look the identifier up in the NIST Computer Security Objects Register or the RFC of the algorithm.'); Fix = @('If it is a draft identifier, plan to reissue with the final one.') }
            )
            Sources = @('Q13', 'Q12') }
        'PQ-05' = @{ Title = 'Mixed chain: a post-quantum element under a quantum-vulnerable signature'
            Why = 'A chain is only as quantum-safe as its weakest signature. An ML-DSA certificate signed by an RSA CA can be forged once RSA falls, so the post-quantum key below it does not protect the chain.'
            Plan = 'Use mixed chains only to learn. For protection, the post-quantum certificates need a post-quantum issuer all the way to a post-quantum root.'
            Causes = @(
                @{ Id = 'pq-under-classical'; Cause = 'A post-quantum CA was installed under an existing classical root (quick to set up, but the root''s signature stays classical).'; Confirm = @('Read the signature algorithm of each certificate in the chain, from the root down.'); Fix = @('Plan a post-quantum root and move the post-quantum CA under it (a new CA install; AD CS does not migrate a CA in place).') }
            )
            Sources = @('Q2', 'Q3') }
        'PQ-06' = @{ Title = 'CA platforms that can issue ML-DSA'
            Why = 'AD CS issues ML-DSA certificates on Windows Server 2025 from the May 2026 update (KB5087539, OS build 26100.32860) on. A CA on an older build cannot sign with ML-DSA at all.'
            Plan = 'Choose (or build) the server that will run the post-quantum CA and bring it to Windows Server 2025 with KB5087539 or later. ML-DSA CAs are new installs, so this can be a new server.'
            Causes = @(
                @{ Id = 'build-below-update'; Cause = 'The CA host runs Windows Server 2025 below build 26100.32860, or an older Windows Server.'; Confirm = @('On the CA host, run winver or read HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion (CurrentBuildNumber and UBR).'); Fix = @('Install the current cumulative update, or plan the post-quantum CA on a new Windows Server 2025 host.') }
                @{ Id = 'not-read'; Cause = 'The platform was not read: this account is not an administrator of the CA host, the host did not answer, or the run was made without network checks. The finding says which.'; Confirm = @('Read the reason in the finding, then run the check again with what was missing; or run winver on the CA host.'); Fix = @('Nothing to change: this is a reading limit.') }
            )
            Sources = @('Q7', 'Q2', 'Q3') }
        'PQ-07' = @{ Title = 'CA key on a legacy cryptographic service provider (CSP)'
            Why = 'A CA whose key lives in a legacy CSP can never use post-quantum algorithms: ML-DSA needs a CNG key storage provider. The way forward is a new CA (crypto agility), not a change to this one.'
            Plan = 'Plan the replacement CA with a CNG key storage provider (software or HSM). Keep this CA until its certificates expire.'
            Causes = @(
                @{ Id = 'old-install'; Cause = 'The CA was installed with a legacy CSP (the default before Windows Server 2008, or chosen for an old HSM).'; Confirm = @('On the CA host, read HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\<CA name>\CSP (Provider and ProviderType; a ProviderType other than 0 is a legacy CSP).'); Fix = @('Plan a new CA with a CNG key storage provider.') }
            )
            Sources = @('Q3', 'Q2') }
        'PQ-08' = @{ Title = 'Templates that can issue post-quantum certificates'
            Why = 'An ML-DSA certificate needs a template with Windows Server 2008 or later compatibility, a CNG key storage provider and the Signature purpose. Templates at Windows Server 2003 compatibility (schema version 1 or 2) can never offer ML-DSA.'
            Plan = 'Duplicate one signature template (for example Code Signing or Web Server), raise its compatibility, choose a key storage provider and the Signature purpose, and select an ML-DSA parameter set.'
            Causes = @(
                @{ Id = 'legacy-templates'; Cause = 'The templates in use are old copies at Windows Server 2003 compatibility, or use a legacy CSP, or have the Signature and encryption purpose.'; Confirm = @('In the Certificate Templates console, open the template: Compatibility, Cryptography (Provider category) and Request Handling (Purpose) tabs.'); Fix = @('Create a post-quantum template from a duplicate, as Microsoft Learn describes.') }
            )
            Sources = @('Q4') }
        'PQ-09' = @{ Title = 'Encryption and key-exchange templates have no post-quantum path in AD CS yet'
            Why = 'ML-DSA only signs. Templates that encrypt or exchange keys (for example EFS, S/MIME encryption, or Web Server with Signature and encryption) need ML-KEM certificates, which AD CS does not issue yet.'
            Plan = 'Wait and watch: list these templates so they are ready to move when AD CS adds ML-KEM. Nothing to change today.'
            Causes = @(
                @{ Id = 'kem-not-in-adcs'; Cause = 'ML-KEM certificates are on Microsoft''s plan for AD CS but not available yet.'; Confirm = @('Read the post-quantum overview for AD CS on Microsoft Learn for the current status.'); Fix = @('Nothing yet: revisit when ML-KEM support ships.') }
            )
            Sources = @('Q6', 'Q11') }
        'PQ-10' = @{ Title = 'Relying parties: which PKI hosts run Windows that can validate ML-DSA'
            Why = 'A post-quantum certificate only helps where the relying party can validate it. Windows 11 and Windows Server 2025 got ML-DSA in CNG with the November 2025 update; older Windows cannot validate ML-DSA signatures at all.'
            Plan = 'Use this as a first sample: it covers only the PKI servers this run read and this computer, and the product never lists the computers of your forest. Check the rest of the estate with your own management tools (device management or inventory reports), build and update level, and move first the computers that will validate the first post-quantum certificates.'
            Causes = @(
                @{ Id = 'os-family'; Cause = 'Hosts on Windows Server 2022 or older, or Windows 10, cannot validate ML-DSA.'; Confirm = @('Read winver on the host (build and update level), or the operatingSystemVersion of its computer object.'); Fix = @('Plan the relying parties that must move first (those that validate the certificates you will issue first).') }
            )
            Sources = @('Q8', 'Q2') }
        'PQ-11' = @{ Title = 'Post-quantum hierarchy: publication of CA certificates and CRLs'
            Why = 'Post-quantum signatures and keys are several times larger than RSA ones, so CA certificates and CRLs grow too. Clients outside the domain can fetch them only over HTTP; LDAP-only distribution reaches domain members only.'
            Plan = 'Publish every post-quantum CA certificate and CRL over HTTP, and watch the CRL size as revocations grow.'
            Causes = @(
                @{ Id = 'ldap-only'; Cause = 'The CA was set up with the default LDAP locations only.'; Confirm = @('Read the AIA and CDP extensions of the post-quantum CA certificates.'); Fix = @('Add HTTP locations to the CA''s AIA and CDP settings for the next certificates and CRLs.') }
            )
            Sources = @('Q3', 'Q2') }
        'PQ-12' = @{ Title = 'OCSP for the post-quantum CA'
            Why = 'An OCSP responder answers with its own signature. For a post-quantum CA the responder should sign with ML-DSA too, or the revocation answer becomes the weakest link.'
            Plan = 'If the post-quantum CA needs OCSP, set up an Online Responder with an ML-DSA OCSP signing certificate; otherwise clients use the CRLs.'
            Causes = @(
                @{ Id = 'no-responder'; Cause = 'No OCSP address is published for the post-quantum CA (clients then use its CRLs).'; Confirm = @('Read the AIA extension of the certificates the CA issues for an OCSP address.'); Fix = @('Add an Online Responder for the CA if your clients need OCSP.') }
            )
            Sources = @('Q5') }
    }

    # Learning cards (design section 8, item 6). Short, plain, each with its source.
    LearningCards = @(
        @{ Id = 'roots-first'; Title = 'Why roots come first'; SourceIds = @('Q1', 'Q2')
            Text = 'Every certificate under a root depends on the root''s signature, and every relying party has to trust a new root before it can be used. Replacing a root takes the longest, so a post-quantum root is the first thing to build and distribute.' }
        @{ Id = 'sign-vs-kem'; Title = 'Signatures versus key exchange'; SourceIds = @('Q9', 'Q11', 'Q6')
            Text = 'ML-DSA (FIPS 204) and SLH-DSA (FIPS 205) sign; ML-KEM (FIPS 203) agrees keys. AD CS issues ML-DSA certificates today. Key exchange in TLS can already use hybrid ML-KEM, but certificates for encryption are still ahead.' }
        @{ Id = 'pure-vs-composite'; Title = 'Pure versus composite certificates'; SourceIds = @('Q12', 'Q2')
            Text = 'A pure certificate has one post-quantum algorithm. A composite certificate (RFC 10073) carries a classical and a post-quantum key and signature together, and stays safe while either holds. AD CS issues pure ML-DSA today.' }
        @{ Id = 'adcs-today'; Title = 'What AD CS supports today'; SourceIds = @('Q2', 'Q3', 'Q4', 'Q7')
            Text = 'Windows Server 2025 with KB5087539 (OS build 26100.32860) or later can run an ML-DSA CA: a new install with a CNG key storage provider, ML-DSA-44, -65 or -87, and templates at Windows Server 2008 compatibility with the Signature purpose.' }
        @{ Id = 'wider-estate'; Title = 'Relying parties beyond the PKI servers'; SourceIds = @('Q8', 'Q2'); FindingIds = @('PQ-10')
            Text = 'Every computer that validates your certificates is a relying party, not only the PKI servers. This product never lists the computers of your forest: it reads only the PKI servers it found and this computer. Check the rest of the estate with your own management tools (device management or inventory reports): the Windows build and update level decide whether a computer can validate ML-DSA.' }
        @{ Id = 'dates'; Title = 'What 2030 and 2035 mean'; SourceIds = @('Q1')
            Text = 'NIST IR 8547 deprecates quantum-vulnerable signature algorithms after 2030 and disallows them after 2035, at every key size. A CA certificate created today with RSA often lives past both dates.' }
    )
}
