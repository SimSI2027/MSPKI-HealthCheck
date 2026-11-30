# Remediation playbook

What is known to repair a fault, written so that a person can do it by hand and so that a Fix button (`docs/FIX-MODE.md`) does exactly
the same. Names are the generic ones of `docs/NAMING.md`.

## Rules

1. **A fix is listed under "Proven fixes" only after it has been run in the lab**, in a batch the owner approved (`docs/SCENARIOS.md`):
   inject, detect, fix, verify, roll back, restore check. Each with its date. A fix that was only read about, reasoned out or run
   half-way is a candidate, never proven.
2. A Fix button may exist only for a proven fix (REQUIREMENTS FX-20e, FX-72). The manual steps here and the button do the same thing.
3. Every step is marked **check** (read-only) or **change**. A "how to confirm" step is never a change.
4. No step handles a key or a password. Steps that need a new certificate are for the PKI owner and say so.
5. An entry that stops being true (a Windows change, a lab result) is corrected or moved back to candidates, with the date and why.

## Entry format

```
### <Fix id> <Title>
- Status:            Candidate | Proven in the lab on <date> (scenario <S-nn>, product commit <hash>)
- Symptom:           what the user and the product see (finding, status code, message)
- Cause:             the one cause this entry repairs
- How to confirm:    read-only checks that prove this cause and rule out the neighbours (each marked "check")
- Exact fix steps:   numbered; each marked "change"; the exact command or console path; what each one alters
- Rights needed:     the least rights that work, and on what
- Risk and impact:   Low | Medium | High; restart impact; who notices; change-window advice
- Verify:            what to run and what it must show (including the product run)
- Rollback:          the exact steps back, from the backup taken in step 1; and the restore check
- Proven in lab:     inject <date> · detect <date> · fix <date> · verify <date> · rollback <date> · by whom · on which lab hosts (generic names)
- Sources:           ids from docs/KNOWLEDGE-SOURCES.md
- Notes:             what surprised us; what the product still gets wrong about this fault
```

## Proven fixes

None yet. No fix has been run. (Batch 1 of `docs/SCENARIOS.md` is planned and waits for the owner's approval.)

## Candidates (not proven; do not present as proven)

Root causes below were established by read-only investigation on 2026-11-29 (`docs/SCENARIOS.md` §2). The fixes are **planned**, not run.

| Scenario | Fault | Planned fix | Why it is still a candidate |
|---|---|---|---|
| S-01 | Issuing CA service stopped since boot (the directory was not ready when it checked its own certificate's revocation) | Start the service; consider delayed automatic start; add an HTTP CDP (S-03) | Not run. |
| S-02 | Root CA host's machine-wide DCOM limits lack the "Certificate Service DCOM Access" entry | Restore the entry in both limits (Component Services), or the documented setup-flag reset with a CA service restart | Not run. Which of the two methods works on this Windows version, and whether a restart is needed, is unknown. |
| S-03 | AIA and CDP over LDAP only | Web publication point, HTTP entries on both CAs, restarts, new CRLs | Not run. A design change. |
| S-04 | Online Responder installed, never configured | Remove the role, or configure it fully | Not run. Owner's choice. |
| S-05 | HTTPS binding names a certificate that is not in the store | Remove the binding and unneeded web roles, or bind a new certificate | Not run. Owner's choice. |
| S-06 | Leftover CA certificate of an earlier installation in NTAuth | Remove that one value, after saving it | Not run. |
| S-07 | No reverse lookup zone for the server subnet | Create the zone and the PTR records | Not run. |
| S-08 | Alias in a certificate with no DNS record | Add the alias, or reissue the certificate | Not run. Owner's choice. |
