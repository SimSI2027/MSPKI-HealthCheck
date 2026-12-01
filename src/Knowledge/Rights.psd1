# Which right unlocks which check (FIX-5 C1, parity work package PW-8; docs/PARITY.md row 13). DATA ONLY, read with
# Import-PowerShellDataFile by src/Reporters/ReportParity.ps1. One entry per check of the coverage model (src/Model/Coverage.ps1), plus the
# opt-in issued-certificate read. NormalUser: whether a normal domain user is expected to complete it (owner decision D19: the checks that
# say No never decide the exit code). Sources: docs/KNOWLEDGE-SOURCES.md (AD CS security, CA permissions, remote management).
@{
    Checks = @(
        @{ Id = 'hierarchy.cacerts'; Right = 'Read the PKI objects in the Configuration partition of Active Directory.'; WhoByDefault = 'Every authenticated user of the forest.'; NormalUser = 'Yes' }
        @{ Id = 'hierarchy.caread'; Right = 'Ask each Enterprise CA for its properties through its request interface (RPC): the CA''s "Request certificates" permission and the CA host''s machine-wide DCOM limits for remote access.'; WhoByDefault = 'Authenticated Users on the CA; the host''s "Certificate Service DCOM Access" group (which holds Authenticated Users).'; NormalUser = 'Yes' }
        @{ Id = 'hierarchy.chains'; Right = 'Nothing more than the two reads above.'; WhoByDefault = 'Every user.'; NormalUser = 'Yes' }
        @{ Id = 'publication.caurls'; Right = 'The same request interface as the CA read (the CA reports the addresses it writes into certificates).'; WhoByDefault = 'Authenticated Users on the CA.'; NormalUser = 'Yes' }
        @{ Id = 'publication.addresses'; Right = 'Download over HTTP (anonymous, no credentials) and LDAP (a read of the directory as the running account).'; WhoByDefault = 'Every user (LDAP: every authenticated user).'; NormalUser = 'Yes' }
        @{ Id = 'publication.hosts'; Right = 'DNS name lookups.'; WhoByDefault = 'Every user.'; NormalUser = 'Yes' }
        @{ Id = 'revocation.crls'; Right = 'Download the CRLs (as for the addresses).'; WhoByDefault = 'Every user.'; NormalUser = 'Yes' }
        @{ Id = 'revocation.ocsp'; Right = 'One anonymous OCSP request per responder (no credentials).'; WhoByDefault = 'Every user.'; NormalUser = 'Yes' }
        @{ Id = 'revocation.caside'; Right = 'Remote management (WinRM) of the CA host and a read of the CA''s registry settings there.'; WhoByDefault = 'Local administrators of the CA host (Domain Admins by default).'; NormalUser = 'No' }
        @{ Id = 'security.templates'; Right = 'Read the certificate template objects and their permissions in Active Directory.'; WhoByDefault = 'Every authenticated user of the forest.'; NormalUser = 'Yes' }
        @{ Id = 'security.catemplates'; Right = 'Read the CA''s template list in Active Directory and through the CA''s request interface.'; WhoByDefault = 'Authenticated Users.'; NormalUser = 'Yes' }
        @{ Id = 'security.caside'; Right = 'Remote management (WinRM) of the CA host and a read of the CA''s registry settings and security there (ESC6, ESC7, ESC11, ESC16).'; WhoByDefault = 'Local administrators of the CA host (Domain Admins by default).'; NormalUser = 'No' }
        @{ Id = 'directory.containers'; Right = 'Read the Public Key Services containers in Active Directory.'; WhoByDefault = 'Every authenticated user of the forest.'; NormalUser = 'Yes' }
        @{ Id = 'directory.ntauth'; Right = 'Read the NTAuthCertificates object.'; WhoByDefault = 'Every authenticated user of the forest.'; NormalUser = 'Yes' }
        @{ Id = 'directory.stale'; Right = 'Nothing more than the directory reads and the address checks.'; WhoByDefault = 'Every authenticated user.'; NormalUser = 'Yes' }
        @{ Id = 'services.webenrollment'; Right = 'One anonymous request to the standard Web Enrollment path on each CA host.'; WhoByDefault = 'Every user.'; NormalUser = 'Yes' }
        @{ Id = 'services.cescep'; Right = 'Anonymous requests to the enrollment web services that AD or this computer''s policy names.'; WhoByDefault = 'Every user.'; NormalUser = 'Yes' }
        @{ Id = 'services.ndes'; Right = 'Read the NDES registration-authority templates and their accounts in Active Directory; anonymous SCEP requests (GetCACaps, GetCACert).'; WhoByDefault = 'Every authenticated user.'; NormalUser = 'Yes' }
        @{ Id = 'services.ndesdb'; Right = 'Read the CA database (the CA''s "Read" permission) and the CA database reader on this computer (AD CS management tools).'; WhoByDefault = 'CA administrators and certificate managers; the reader is installed with the AD CS management tools.'; NormalUser = 'No' }
        @{ Id = 'services.intune'; Right = 'List the services of this computer.'; WhoByDefault = 'Every user (only this computer is looked at).'; NormalUser = 'Yes' }
        @{ Id = 'issued'; Right = 'Read the CA database (opt-in, -IncludeIssuedCertificates): the CA''s "Read" permission and the CA database reader on this computer.'; WhoByDefault = 'CA administrators and certificate managers.'; NormalUser = 'No' }
    )
}
