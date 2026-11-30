# Remediation playbook

What is known to repair a fault, written so that a person can do it by hand and so that a Fix button (`docs/FIX-MODE.md`) does exactly
the same. Names are the generic ones of `docs/NAMING.md`.

## Rules

1. **A fix is listed under "Proven fixes" only after it has been run in the lab**, in a batch the owner approved (`docs/SCENARIOS.md`):
   inject, detect, fix, verify, roll back, restore check. Each with its date. A fix that was only read about, reasoned out or run
   half-way is a candidate, never proven. A repair whose fix and verify ran in the lab but whose rollback did not is listed in its own
   section with exactly that status.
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

None yet. "Proven" needs all of rule 1, including the rollback and its restore check. Lab Batch 1A (2026-11-29) ran the fix and the
verify of five repairs on real faults; none was rolled back, so they are listed in the next section, not here.

## Fix and verify proven in the lab (rollback not run yet: no Fix button until it is)

Lab Batch 1A, 2026-11-29 local time (00:39 to 00:49 UTC on 2026-11-30), approved by the owner; product commit `bf1879c`. The "inject" of
each was the real fault found in the lab. Each repair was verified by a direct check on the server **and** by a product run as
`CORP\pki-admin` and as `CORP\std-user` (not elevated). Every rollback below is written from the backup that was taken, and is **untested**.

### RP-01 Start Certificate Services on the issuing CA (S-01)
- Status:            Fix and verify proven in the lab on 2026-11-29 (scenario S-01, product commit `bf1879c`). Rollback not run.
- Symptom:           The product cannot read the CA (today it says "the CA host turned down this account", `PERMISSION_DENIED`, also for an
                     administrator: product defect PD-1); NDES answers HTTP 500 to GetCACaps and GetCACert (`SERVICE_FAILING`); the CA's delta
                     CRL is past its next-publish time (Timeline only, PD-4). `certutil -ping` fails at once for every account.
- Cause:             The service `CertSvc` on the CA host is stopped. In the lab it stopped itself at boot with `0x80092013`: the directory was
                     not ready, and the CA certificate's revocation can only be checked over LDAP. Service recovery does not cover a failed start.
- How to confirm:    (check) on `sub-ca01`: `sc.exe query CertSvc` shows `STOPPED`, `SERVICE_EXIT_CODE 0x80092013`. (check) Application log,
                     source CertificationAuthority: events 91, 94, 48, 100 at the stop. (check) `certutil -config "sub-ca01\Example-Sub-CA" -ping`
                     fails as an administrator too, which rules out a permission.
- Exact fix steps:   0. (backup, read-only) save `sc.exe query`, `sc.exe qc` and `sc.exe qfailure` of `CertSvc`; export the CA's configuration key;
                     export the CA's CDP object from AD. 1. (change) on `sub-ca01`: `Start-Service CertSvc`. Starts the service; no setting changes.
                     2. (check) after 20 seconds: `Get-Service CertSvc` is Running, event 26 is logged. 3. (change, only if the base CRL should
                     also be new; the CA publishes the overdue delta CRL by itself) on `sub-ca01`: `certutil -CRL`.
- Rights needed:     Local Administrators on the CA host (start rights on the service are enough for step 1).
- Risk and impact:   Low. No restart (the service is not running). Enrollment and revocation start working again. Safe during working hours.
- Verify:            `certutil -ping` answers; the CDP object in AD holds a delta CRL with a higher number and a future next update (in the lab
                     16 seconds after the start); NDES answers GetCACaps and GetCACert with 200 without any change on the NDES host; product run:
                     the CA is read by both accounts, the NDES failure is gone.
- Rollback:          `Stop-Service CertSvc` on the CA host; restore check: `certutil -ping` fails and the product's CA read fails as before. CRL
                     numbers that moved on are not put back. **Untested.**
- Proven in lab:     inject: real fault (stopped since the lab's cold start) · detect 2026-11-29 (wrongly described, PD-1, PD-3, PD-4) · fix
                     2026-11-29 · verify 2026-11-29 · rollback: not run · by an approved session as `CORP\pki-admin` · on `sub-ca01`, `ndes01`, `dc01`
- Sources:           S03, S17
- Notes:             One start cleared three faults. NDES needed no application pool recycle. The CA published only the overdue delta CRL by
                     itself; the base CRL was not due and stayed, so "publish a new CRL now" is its own step. Hardening applied with it: RP-01b.

### RP-01b Delayed automatic start for Certificate Services on the issuing CA (S-01, hardening)
- Status:            Applied on 2026-11-29; the setting is verified, **the effect is not** (it shows only at the next cold start of the lab).
- Symptom / Cause:   As RP-01: at a cold start the CA service starts before the directory answers and stops itself.
- Exact fix steps:   (change) on `sub-ca01`: `sc.exe config CertSvc start= delayed-auto`. (check) `sc.exe qc CertSvc` shows `AUTO_START (DELAYED)`.
- Rights needed:     Local Administrators on the CA host. Risk: Low; no restart; the CA comes up about two minutes later after a boot.
- Rollback:          `sc.exe config CertSvc start= auto`. **Untested.**
- Notes:             A stop-gap. The real repair is an HTTP CDP in the CA's own certificate (S-03, then a renewal, S-90).

### RP-02 Create the reverse lookup zone and the PTR records of the PKI hosts (S-07)
- Status:            Fix and verify proven in the lab on 2026-11-29 (scenario S-07, product commit `bf1879c`). Rollback not run.
- Symptom:           One Information finding per host: "No reverse DNS (PTR) record for <host> (<address>)" (`NOT_CONFIGURED`). Five in the lab.
- Cause:             The DNS server has no reverse lookup zone for the server subnet (the product does not say this: PD-7).
- How to confirm:    (check) on `dc01`: `Get-DnsServerZone` lists no reverse zone for the subnet. (check) `Resolve-DnsName <address> -Type PTR -DnsOnly` fails.
- Exact fix steps:   0. (backup, read-only) save the zone list. 1. (change) on `dc01`: `Add-DnsServerPrimaryZone -NetworkId '<subnet>/24'
                     -ReplicationScope Forest -DynamicUpdate Secure`. 2. (change) per host: `Add-DnsServerResourceRecordPtr -ZoneName
                     '<reverse zone>' -Name '<last octet>' -PtrDomainName '<host>.corp.example.test'`.
- Rights needed:     DNS administrator (in the lab: Domain Admins).
- Risk and impact:   Low. Additive. No restart. Safe during working hours.
- Verify:            `Resolve-DnsName <address> -Type PTR -DnsOnly` answers the host name for each address (clear the client's DNS cache first);
                     product run: the five findings are gone for both accounts.
- Rollback:          `Remove-DnsServerZone -Name '<reverse zone>' -Force` on `dc01`; restore check: the five findings are back. **Untested.**
- Proven in lab:     inject: real fault · detect 2026-11-29 · fix 2026-11-29 · verify 2026-11-29 · rollback: not run · `CORP\pki-admin` · on `dc01`
- Sources:           none yet (standard DNS server administration)
- Notes:             One zone cleared five findings. Guided only in Fix mode version 1 (DNS, OD-6).

### RP-03 Add the DNS alias that a certificate names (S-08)
- Status:            Fix and verify proven in the lab on 2026-11-29 (scenario S-08, product commit `bf1879c`). Rollback not run.
- Symptom:           Warning `DNS_FAIL`: a certificate in the computer store names `app.corp.example.test` in its Subject Alternative Name, but
                     the name has no DNS record; plus an identity note for the name.
- Cause:             The alias was put into the certificate request and never created in DNS.
- How to confirm:    (check) on `dc01`: `Get-DnsServerResourceRecord -ZoneName 'corp.example.test' -Name 'app'` finds nothing. (check) the owner
                     confirms the alias is wanted (the other valid repair is a certificate without it, which needs a new key: by hand).
- Exact fix steps:   0. (backup, read-only) record that no such record exists. 1. (change) on `dc01`: `Add-DnsServerResourceRecordCName -ZoneName
                     'corp.example.test' -Name 'app' -HostNameAlias 'web01.corp.example.test'`.
- Rights needed:     DNS administrator.
- Risk and impact:   Low. Additive. No restart. Clients may hold the "no such name" answer for a few minutes.
- Verify:            `Resolve-DnsName app.corp.example.test -DnsOnly` answers the alias and the host's address; product run: the warning and the
                     note are gone, new Pass "Every DNS name in the certificate ... resolves", for both accounts.
- Rollback:          `Remove-DnsServerResourceRecord -ZoneName 'corp.example.test' -Name 'app' -RRType CName -Force`; restore check: the warning
                     is back. **Untested.**
- Proven in lab:     inject: real fault · detect 2026-11-29 · fix 2026-11-29 · verify 2026-11-29 · rollback: not run · `CORP\pki-admin` · on `dc01`
- Sources:           none yet (standard DNS server administration)
- Notes:             A decision, not only a repair: adding the alias makes the name reachable. Guided only in Fix mode version 1 (OD-6).

### RP-04 Remove a leftover CA certificate of an earlier installation from NTAuth (S-06)
- Status:            Fix and verify proven in the lab on 2026-11-29 (scenario S-06, product commit `bf1879c`). Rollback not run.
- Symptom:           Warning `CONFIG_MISMATCH`: "A generation of Example-Sub-CA (valid to ...) is in NTAuth but not in the AIA container."
- Cause:             The CA was removed and installed again with the same name and a new key; AIA was cleaned, NTAuth was not.
- How to confirm:    (check) the CA is running and its own certificate (the file in its `CertEnroll` folder, or the CA's certificate list) is a
                     different certificate. (check) list NTAuth: thumbprint, subject, validity, serial number of every value. (check) nobody still
                     uses certificates of the old key (the product cannot know this: the PKI owner decides).
- Exact fix steps:   0. (backup, read-only) `ldifde -f ntauth-before.ldf -d "CN=NTAuthCertificates,CN=Public Key Services,CN=Services,
                     CN=Configuration,DC=corp,DC=example,DC=test" -p base`, and save every value as a `.cer` file named by its thumbprint; read
                     each file back. 1. (change) with `System.DirectoryServices`: bind to the NTAuth object, find the **one** value whose
                     thumbprint is the leftover's, remove that value, `CommitChanges()`. Stop if not exactly one value matches.
- Rights needed:     Enterprise Admins (write on the NTAuth object).
- Risk and impact:   Medium to High: a forest-wide trust object. Removing the wrong value breaks certificate sign-in. No restart; computers
                     pick it up at their next policy refresh.
- Verify:            Bind again and list the values: the current CA certificate and the root are still there, the leftover is not; product
                     run: the warning is gone, new Pass "Every CA certificate in NTAuth that has not expired (2) is also in AIA", one generation
                     of the CA is listed, for both accounts.
- Rollback:          `certutil -dspublish -f ntauth-<thumbprint>.cer NTAuthCA` with the saved file; restore check: three values, the warning is
                     back. **Untested.**
- Proven in lab:     inject: real fault (leftover of a reinstall) · detect 2026-11-29 · fix 2026-11-29 · verify 2026-11-29 · rollback: not run ·
                     `CORP\pki-admin` (Enterprise Admins) · AD through `dc01`
- Sources:           S24, S41
- Notes:             Script trap met in the lab: in PowerShell a single matching value (a byte array) is unwrapped, so "count the matches" counted
                     its bytes and the guard stopped the script before any change. Count values one by one. Before the removal, once the CA
                     could be read, the product called this certificate "Unknown" instead of "Historical" and added a second warning (PD-10).

### RP-05 Put the "Certificate Service DCOM Access" entry back into the machine-wide DCOM limits of a CA host (S-02)
- Status:            Fix and verify proven in the lab on 2026-11-29 (scenario S-02, product commit `bf1879c`). Rollback not run.
- Symptom:           A normal user cannot read the CA: `PERMISSION_DENIED` ("the CA host turned down this account"); `certutil -ping` fails for
                     the user and works for an administrator. Enrollment by non-administrators fails in the same way.
- Cause:             The machine-wide limits `MachineAccessRestriction` and `MachineLaunchRestriction` (`HKLM\SOFTWARE\Microsoft\Ole`) have no
                     entry for the group "Certificate Service DCOM Access" (S-1-5-32-574), **and** the CA's `SetupStatus` still carries
                     `SETUP_DCOM_SECURITY_UPDATED_FLAG` (0x2000), so the CA service believes the entries exist and never writes them again.
                     The group and its members (Authenticated Users) were correct all the time.
- How to confirm:    (check) read both values as SDDL on the CA host and on a healthy CA host: the healthy one has `(A;;CCDCLC;;;CD)` in the
                     access limit and `(A;;CCSWRP;;;CD)` in the launch limit; the faulty one has neither. (check) `SetupStatus` under the CA's
                     configuration key has the 0x2000 bit set. (check) the group contains Authenticated Users (rules out the group cause).
- Exact fix steps:   0. (backup) on the CA host: `reg export "HKLM\SOFTWARE\Microsoft\Ole" <file>` and export the CA's configuration key; copy
                     both off the host; read them back. 1. (change) on `root-ca01`: `certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG`
                     (clears the one bit: 0x6003 became 0x4003). 2. (change) on `root-ca01`: `Restart-Service CertSvc`. At start the CA writes both
                     entries and sets the bit again. Never write the two binary values by hand.
- Rights needed:     Local Administrators on the CA host.
- Risk and impact:   High (machine-wide COM security on a CA host). The CA service restarts: enrollment and CRL signing pause for seconds. No
                     host restart. Do it in a change window; keep a checkpoint or system backup.
- Verify:            (check) both limits now carry the group's entries, equal to the healthy host; `SetupStatus` is 0x6003 again. The normal
                     user's product run, started one minute after the restart, reads the CA: `PERMISSION_DENIED` is gone and the CA's
                     templates, Enrollment Services object and own CRLs are checked (6 more Pass). Administrator run unchanged.
- Rollback:          On the CA host `reg import <saved Ole file>`, then restart `CertSvc`; restore check: the normal user is refused again. The
                     flag stays set after the import, which is the faulty state. **Untested.**
- Proven in lab:     inject: real fault (cause of the loss unknown; both CA hosts were upgraded in place) · detect 2026-11-29 (first cause wrong,
                     PD-2) · fix 2026-11-29 · verify 2026-11-29 · rollback: not run · `CORP\pki-admin` · on `root-ca01`; reference `sub-ca01`
- Sources:           S17; lab result (a Microsoft source for the setup flag is still to be added to `docs/KNOWLEDGE-SOURCES.md`)
- Notes:             The flag method was enough: no Component Services dialog, no second restart, no host restart. The CA configuration holds
                     two values named `SetupStatus` (one per CA, one for the service); the flag is in the service-level one. The product's
                     advice names neither the flag nor this repair (PD-12).

## Candidates (not proven; do not present as proven)

Root causes below were established by read-only investigation on 2026-11-29 (`docs/SCENARIOS.md` §2). The fixes are **planned**, not run.

| Scenario | Fault | Planned fix | Why it is still a candidate |
|---|---|---|---|
| S-03 | AIA and CDP over LDAP only | Web publication point, HTTP entries on both CAs, restarts, new CRLs | Not run (not approved in Batch 1A). A design change. |
| S-04 | Online Responder installed, never configured | Remove the role, or configure it fully | Not run. Owner's choice. |
| S-05 | HTTPS binding names a certificate that is not in the store | Remove the binding and unneeded web roles, or bind a new certificate | Not run (not approved in Batch 1A). Owner's choice. |
