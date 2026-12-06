# Decommission readiness (BUILD-3 F3): what each kind of dependency on a CA means and what to do before the CA is retired. DATA ONLY,
# read with Import-PowerShellDataFile by src/Model/DecommissionReadiness.ps1 and shown in report.html. The staged plan behind it is
# docs/SCENARIOS.md section 10. Blocking: the CA cannot be retired while this exists; otherwise it is clean-up after the retirement.
@{
    Verdicts = @{
        NotReady     = @{ Text = 'Not ready'; Meaning = 'Something still depends on this CA: retiring it now breaks the items marked "blocks retirement".' }
        NotKnown     = @{ Text = 'Not known: the certificates it issued were not read'; Meaning = 'Nothing found here blocks the retirement, but the deciding fact, how many valid certificates this CA issued, was not read. Read the CA''s own database (or run with -IncludeIssuedCertificates as an account that may read it) before planning anything.' }
        ReadyExcept  = @{ Text = 'Ready except for the listed items'; Meaning = 'Nothing found that this CA must keep serving, but there is clean-up to plan, or a part could not be checked.' }
        NothingFound = @{ Text = 'Nothing found'; Meaning = 'This run found nothing that depends on this CA. The list of what could not be checked says how far that goes.' }
    }
    Kinds = @{
        ValidCertificates = @{ Title = 'Valid certificates it issued'; Blocking = $true
            Advice = 'Replace them from the new CA (autoenrolment from a replacement template, or a new request) or let them expire; then publish a final CRL with a long validity before the CA is removed, so that certificates still in use can be checked until they expire.' }
        IssuedCA = @{ Title = 'CA certificates it issued'; Blocking = $true
            Advice = 'A subordinate CA (or a CA of a cloud service) that chains to this CA stops being trusted when this CA is retired: re-sign or re-anchor it under the new hierarchy first.' }
        TemplatesOnlyHere = @{ Title = 'Templates that only this CA publishes'; Blocking = $true
            Advice = 'Publish each template (or a replacement) on the CA that takes over, move the clients to it (Group Policy names, superseded templates), then take it off this CA.' }
        LocalCertificates = @{ Title = 'Certificates on this computer from this CA'; Blocking = $true
            Advice = 'This computer still uses them: renew them from the new CA before this one stops issuing.' }
        Services = @{ Title = 'Services that depend on this CA or run on its host'; Blocking = $true
            Advice = 'Move each service first: enrolment web services (CES) to the new CA, NDES to a new registration authority, an Online Responder to a host that stays; a responder that also serves another CA must keep running for it.' }
        DirectoryEntries = @{ Title = 'Directory entries that name it'; Blocking = $false
            Advice = 'After the CA is removed, export and then remove its Enrollment Services object, its KRA entry and its NTAuth value; keep its AIA and CDP objects until the last certificate it issued has expired, so that revocation checks keep working.' }
        NotChecked = @{ Title = 'What could not be checked'; Blocking = $false
            Advice = 'Run again with the missing parts (for example the issued-certificate inventory on a computer with the CA database reader, by an account that may read the CA) before deciding.' }
    }
}
