# VERIFY-1: independent final verification (2026-12-06)

Find and report only: no product code, test, tool, catalog entry, playbook entry or entry state was changed, and nothing was fixed.
Every "Fixed", "proven" and score written by an earlier session was treated as a claim to test. Lab names are replaced with the
generic names of `docs/NAMING.md`; the real-name ledger is kept outside the repository. Lab changes were made only for the proofs of
Parts B and C, one fault at a time, each written down with its restore command before it was made, restored and checked.

Generic names used here: `sub-ca02` (Example-Sub-CA2, the first new sub CA), `root-ca01` (the legacy root CA host, which also runs
Web Enrollment and the Online Responder), `cepces01` (the enrolment web services, reached through the alias
`enroll.corp.example.test`), `web01` (the computer the tool runs on), `CORP\std-user` (the normal account of the scheduled task).

This report was written Part by Part; all Parts, A to F, are complete. The verdict is in F1.

## Part A: start state

- **A1.** The leftover check at the start said "clean". No ledger existed, so nothing was waiting to be restored. The session prompt was
  saved privately before any work. The commit under test is `641c589` (FIX-6 E2). The last full-suite result on record was not for this
  commit, so the full suite was run once, with git on the path and the private-name list set: **3400 run, 3399 passed, 0 failed,
  1 skipped, 34 min 37 s**, and its own leftover check said clean.
- **A2.** Two runs of the product as shipped, both with `-IncludeIssuedCertificates`, into the session's private output folder:

| Run | Account | IsAdmin | Exit | Findings | Pass | Information | Warning | Skipped | Not applicable |
|---|---|---|---|---|---|---|---|---|---|
| A2 administrator | the session's Domain Admin | true | 3 | 216 | 117 | 76 | 10 | 10 | 3 |
| A2 normal user | `CORP\std-user` (scheduled task) | **false** | 3 | 211 | 113 | 73 | 8 | 14 | 3 |

  Both runs equal the final runs of FIX-6 finding by finding: 0 differences by key, status and status code for each account. The
  start state is therefore the state FIX-6 left. The issued-certificate read was asked for but not made: the CA database reader is not
  installed on `web01` (owner decision D14). Both runs say so, per CA, as Skipped / UNSUPPORTED, never as a pass.

## Part B1: the 25 repaired entries and the 3 rebuilt removal entries, line by line

Method. Each entry's final script text was read line by line from the catalog (`src\Knowledge\FixScripts.*.psd1`, read as data). The
text FIX-6 actually ran in the lab (the saved files under `out\fix-6`) was compared with the catalog text by SHA-256 after line-end
normalisation. The cause each entry repairs was traced to the place in the engine that stamps it (`Add-MspkiConfirmedCause`). The
shared proof-of-retirement function of the six removal entries is byte-identical in all six (one hash).

Proven text = catalog text for 25 of 28 entries. The three that differ:

| Entry | What differs | Effect |
|---|---|---|
| RP-11 | The default backup folder moved from `%TEMP%` to `%ProgramData%\MspkiFixBackup` after the last recorded lab run (ledger: the move was decided at 20:32, the RP-11 proof ended at 20:17). The undo reads that folder. | The final text was never run in the lab. Re-proven in Part B2. |
| RP-33 | The script name changed (`Remove-StaleCesAddress` to `Remove-StaleEnrollmentServerUrl`), and "no Enrollment Services object" changed from a refusal (`throw`) to "nothing to do". | The final text was never run. |
| RP-09, RP-41 | Comment lines only (an example line). | None. |

What the earlier session recorded as proof (private ledger of FIX-6): every entry below has an inject, detect, fix, verify, undo
line. For RP-06, RP-08 and RP-26 the per-run outcome is recorded only as "outcome checked in the session output" plus one summary
line; RP-06 was offered on the legacy CA's finding while the script ran on `sub-ca02`. RP-05, RP-23, RP-30, RP-31, RP-32, RP-33 and
RP-43 were "not offered by the product (cause not confirmable)": the catalog text was run, not the product's file. RP-25's fix was
proven, but the product did not detect the fault in that session (F6-03). RP-45 has no check.

Causes that no code in `src\` ever stamps (so the entry can never be offered, whatever its state): `ca-dcom-limits-missing-entry`
(RP-05), `crl-share-write-denied` (RP-23), `ces-delegation-missing` (RP-30), `ces-account-disabled` (RP-31),
`enrollment-web-tls-certificate-wrong` (RP-32), `ces-host-retired` (RP-33), `ca-host-firewall-block` (RP-43), `local-nrpt-rule-wrong`
(RP-44), `member-time-source-manual` (RP-45).

Verdicts: **ready** = ready to offer once the owner decides (FIX-MODE 12.5); **after change** = ready after the change named;
**not ready** = must not be offered. Verdicts of the six entries proven live in Part B2 take that proof into account.

| Entry | AUDIT-6B change made (where) | Script read line by line | Risk, restart, rights, place, values | Why texts | Proof record | Cause tie; can the product confirm it? | Verdict |
|---|---|---|---|---|---|---|---|
| RP-05 DCOM limits | A6B-11: stopped CA refused (line 35) | Sets one setup flag with `certutil -setreg`; registry export of the Ole and CertSvc keys first; undo `reg import`; second run "nothing to do" | High, restart: honest | Right | Equal; steps recorded | `ca-dcom-limits-missing-entry`: never stamped | **Not ready** (cannot be offered; guided) |
| RP-06 CA auditing | A6B-11 (line 24); A6B-12: `auditpol /r` with the subcategory GUID, language-free | Does what it says. It still replaces a deliberately chosen audit subset with all events (127) without saying so, and its "did not stick" check cannot see a later Group Policy override | Low, restart: honest | "Why the fix works" silent on the subset | Equal; outcome "checked in the session output" only, offered on another CA's finding | Stamped (CA settings, admin only) | **After change**: say the subset is replaced; record a proof on the CA's own finding |
| RP-07 ESC6 | A6B-11; active policy module checked (A6B-20) | Removes one flag; registry export; undo `reg import` | Medium, restart: honest | Right | Equal; full cycle recorded | Stamped | **Ready** |
| RP-08 ESC11 | A6B-11 | Sets one interface flag; value recorded; undo | Medium, restart; non-Windows RPC clients still not named | Right | Equal; summary line only | Stamped | **Ready** (add the client note) |
| RP-09 CA manager | A6B-07: only the two manager bits are taken out (lines 57-63); A6B-11 (line 39) | Refuses built-in administrators (line 38) and "no other manager" (line 46); binary backup; undo writes it back | Medium, restart: honest | Right | Equal (comment only); full cycle | Stamped (`ca-manager-broad-group`) | See B2 |
| RP-11 CA cert in AIA | A6B-04: certificate taken from the CA's Enrollment Services object (lines 36-45), published as SubCA (line 67), self-signed refused (48), expired refused (49), name check (51) | Does what it says; undo lines 75-76 | Medium: right | Right | **Differs**: backup folder changed after the proof | Stamped (`aia-missing-ca-certificate`) | See B2 |
| RP-16 Web Enrollment SSL | A6B-06: Extended Protection set and verified (lines 68, 75) | Refuses no https binding (55), HTTPS not answering (57); IIS backup; undo line 74 | Medium: right | Right | Equal; full cycle | Stamped (EndpointIdentity) | See B2 |
| RP-18 start the responder | A6B-10: cause stamped only when the service was read as Stopped (EndpointHealth) | Starts OCSPSvc, refuses Disabled, verifies through the responder's configuration error codes. A Paused or StartPending service, or a COM error, ends without a "Result:" line | Low: right | Right | Equal; full cycle | Stamped, admin only (a normal user cannot read the state: no offer, honest) | See B2 |
| RP-22 double escaping | A6B-20: refuses anything but 404 / 404.11 (lines 69-70) | One folder's request filtering; IIS backup; undo | Low: right; SitePath must be filled (the product cannot know the IIS path) | Right | Equal; full cycle | Stamped (IIS 404.11) | **Ready** |
| RP-23 CA write to share | A6B-14: account taken from AD (Enrollment Services host, global catalog); deny refused; undo `icacls /restore` on the parent | Does what it says | Low | Right | Equal; full cycle | `crl-share-write-denied`: never stamped | **Not ready** (cannot be offered) |
| RP-25 stale responder answer | A6B-12: serial and CRL read from DER, not `certutil` text | Recycles the pool only when the responder says "good" for a serial the verified CRL lists; refuses a stopped pool; no undo needed | Low, recycle: honest | Right | Equal; fix proven, but the product missed the fault in that session (F6-03) | Stamped (EndpointHealth) | **After change**: a live run of this build must detect and stamp it before it is offered |
| RP-26 ESC16 | A6B-11; active policy module checked | Removes one extension id from the disabled list; undo | Medium, restart | Right | Equal; summary line only | Stamped | **Ready** |
| RP-29 CES SPN | A6B-16: the `-RemoveFrom` branch is gone | Adds one SPN only when no other owner holds it (HOST/ included); undo removes it; second run "nothing to do" | Low; ServiceAccount must be filled | Right | Equal; full cycle | Stamped (`ces-spn-missing`) | See B2 |
| RP-30 CES delegation | A6B-15: High with `-AnyProtocol`; undo command printed | Adds the four HOST/rpcss entries only; refuses unconstrained delegation and a host no Enrollment Services object names | High: right | Right | Equal; catalog text run | `ces-delegation-missing`: never stamped | **Not ready** (cannot be offered) |
| RP-31 enable CES account | A6B-15: Medium | Clears disabled and lockout only; refuses an account without an HTTP SPN. The account name goes into the LDAP filter unescaped (line 25; RP-30 escapes it) | Medium: right | Right | Equal; catalog text run | `ces-account-disabled`: never stamped | **Not ready** (cannot be offered) |
| RP-32 CES TLS binding | A6B-12: SAN read from DER, chain by `Test-Certificate`; rollback on failure | Handles only the `0.0.0.0!port` binding: a site with an SNI or IP-specific binding gets a second, wildcard binding | Low | Right | Equal; catalog text run | `enrollment-web-tls-certificate-wrong`: never stamped | **Not ready** (cannot be offered) |
| RP-34 CES/CEP HTTPS + EPA | A6B-08: HTTP kept unless `-RemoveHttpBinding`, refused on a shared site (lines 55-61); firewall rule by name (108); honest risk and restart | Touches only the wrong applications | Medium, restart: right | Right | Equal; full cycle | Stamped (`enrollment-web-windows-signin-http`) | See B2 |
| RP-35 publish template again | A6B-15: Medium; refuses ESC1, ESC2, ESC3 patterns | Adds one name to one CA's list; undo removes it. The risk check knows ESC1-3 only (not ESC15: a schema version 1 template whose requester supplies the subject; not a template whose own permissions are a finding) | Medium; CAName must be filled | Right | Equal; full cycle | Stamped (template in use, published by no CA) | See B2 |
| RP-36 renew on behalf | A6B-11 | Sets flag 0x04000000 on the active policy module; undo | Medium, restart | Right | Equal; summary line only | Stamped | **Ready** |
| RP-38 retired CA AIA object | Proof of retirement (FIX-MODE 12.6) | Needs the CA's Enrollment Services object (its host name is the proof): a CA that was uninstalled cleanly has none, so the usual leftover is always refused; `-NoValidCertificateLeft` guard; values as files; undo one command | Catalog Low, shown as "Removal: High" | Right | Equal; ghost proof recorded | Stamped with proof (`ca-host-retired`) | **Ready** (removal, typed confirmation) |
| RP-39 retired CA CDP object | As RP-38; container checked against the host (line 82); delta CRLs kept | As RP-38 | As RP-38 | Right | Equal | As RP-38 | **Ready** (as RP-38) |
| RP-40 retired CA KRA object | As RP-38 | As RP-38 | As RP-38 | Right | Equal | As RP-38 | **Ready** (as RP-38) |
| RP-43 CA host firewall | A6B-09: lists the rules and stops; acts only on `-RuleName`; refuses wide rules, rules from Group Policy and unknown names | Sound | High: right | Right | Equal; catalog text run | `ca-host-firewall-block`: never stamped | **Not ready** (cannot be offered; keep guided). See B2 |
| RP-44 local DNS view | A6B-13: removes only a local rule whose own servers answer differently; DNSSEC/DirectAccess rules refused; full rule export; cache cleared in the change step | Sound | Low | Right | Equal; full cycle | `local-nrpt-rule-wrong`: never stamped | **Not ready** (cannot be offered) |
| RP-45 member time source | (not offered by AUDIT-6B) | Refuses a domain controller and a Group Policy source; registry export; undo | Low | Right | Equal; no detection exists | `member-time-source-manual`: no check | **Not ready** (no detection) |
| RP-33 stale CES address (removal) | A6B-03: proof of retirement on the address's host | The address's host is normally an alias: in the lab the live CES address uses an alias that has no computer account (its HTTP SPN is on the service account). The proof's directory half is then always true, and the proof reduces to "the forest's DNS has no such name", which is exactly the repairable fault RP-03 adds back. A deleted alias record would make a live CES address "proven gone" | High | Right | **Differs** (name and logic changed after the proof) | `ces-host-retired`: never stamped | **Not ready** (High, V1-03) |
| RP-37 retired CA Enrollment Services object (removal) | A6B-01: proof from the forest's DNS servers and the global catalog | Proof is sound for a host name from the CA object (it must be a computer). Backup is the values plus the access list (DACL only, not owner or audit list; no LDIF as A6B-01 asked) | High | Right | Equal; ghost proof | Stamped with proof | See B2 |
| RP-41 retired CA in NTAuth (removal) | A6B-02: refuses a certificate no Enterprise CA object holds; proof per holder; `-NoValidCertificateLeft` | Every NTAuth value saved as a file; undo one command | High | Right | Equal (comment only) | Stamped with proof | See B2 |

Shared proof of retirement (six removal entries): if the host's domain lists no domain controller, `$dcs[0]` is empty and the
script stops with a PowerShell error instead of a "Result:" line (no change is made). The engine's own proof (FIX-MODE 12.6) uses
the same two facts.

## Part B2: live proofs, as a user would get them

Method. One fault at a time, each written in the private ledger with its exact restore command before it was made, backed up first,
restored and checked afterwards. For each fault the product ran as both accounts (administrator and `CORP\std-user`, about 85 s per
pair). Every entry under test is UnderRevision or Withdrawn, so the shipped product offers none of them; this was checked every time.
To take the script "as a user would get it", the entry under test was treated as Offerable **in the memory of one checking process
only**. The product's own gate then had to find the confirmed cause on the real run's finding. The product's own view built the text
of "Copy script", which was saved as the product saves it. A removal script was saved through the window's fix sheet with the CA name
typed, and the window's own Save. The saved file was run on the host its header names, with the command line it prints. Then:
verify (a new run, both accounts), the printed undo, a check that the fault was back, the script again, and a second run on the
healthy target.

| Entry | Fault (generic names) | Found by admin / user | Cause stamped | Saved file run | Verify | Undo, again, healthy | Restored | Verdict |
|---|---|---|---|---|---|---|---|---|
| RP-11 | `sub-ca02`'s AIA object deleted; then a second variant: the object holds only another CA's certificate | Both (exit 4: one Fail, two Warnings) | Both, same evidence | On `web01`: fixed (both variants; the other value kept) | Both: the three findings gone, exit 3 | Undo deletes the object (variant 1) or removes exactly the added value from the ProgramData backup (variant 2); fixed again; healthy: "nothing to do" | Values and access list equal to the backup | **Ready** |
| RP-16 | Web Enrollment on `root-ca01`: Require SSL and Extended Protection off | Both | Both (401 plus Windows sign-in over HTTP) | On `root-ca01`: fixed; HTTP 403, HTTPS 401; IIS configuration byte-identical to before the fault | Both: warning gone | Undo brings the fault back; fixed again; healthy: "nothing to do" | Hash equal to the backup | **Ready** |
| RP-09 | Authenticated Users given Manage CA on `sub-ca02` (CA restarted) | Admin only (Fail, exit 4); the user sees "needs rights" for the CA-side settings and is offered nothing | Admin | On `sub-ca02`: fixed (only the manager bit removed, CA restarted) | Admin: Fail gone | The printed undo failed once with "could not find a part of the path" although the file was there; the identical line in a new session worked. Fixed again; healthy: "nothing to do"; `-Sid` of BUILTIN\Administrators refused before any change | Security value equal to the backup | **Ready** (admin-only detection) |
| RP-34 | `cepces01`: an HTTP binding, the firewall rule, and Require SSL plus Extended Protection off on the CES application | Both | Both | On `cepces01` (host value filled from the finding: the alias): fixed, only the changed application touched, HTTP binding kept | Both: warning gone | Undo (three commands, web.config from ProgramData) brings the fault back; fixed again; healthy: "nothing to do" | Configuration and web.config hashes equal to the backup | **Ready** |
| RP-43 | A firewall rule on `sub-ca02` blocking RPC from `web01` only | Both: Fail TIMEOUT, Referenced, "does not accept RPC connections (TCP 135) from this computer"; the diagnosis ranks a firewall first | **None** (by design: a timeout is a symptom) | Nothing offered, even with the entry forced Offerable | n/a | n/a | Rule removed | **Not ready** (guided steps only, as shipped) |
| RP-18 | Online Responder service stopped on `root-ca01` | Both (three Fails: empty HTTP 200, once HTTP 500) | Admin only: "OCSPSvc ... Stopped (read in this run)". The user: "could not be read with this account", no cause, and the diagnosis ranks a stopped service first as Typical | On `root-ca01`: fixed; every revocation configuration 0x0 | Both: 0 OCSP Fails | Undo (Stop-Service) brings the fault back; fixed again; healthy: "nothing to do" | Running, all configurations 0x0 | **Ready** (admin-only cause) |
| RP-29 (newest ten) | The HTTP SPN of the enrolment alias removed from the CES service account | Both (Warning) | Both | The printed line holds `<REPLACE-ME:ServiceAccount>`: run as it stands, it does not parse and nothing runs. Filled in: fixed | Both: warning gone | Undo brings the fault back; fixed again; healthy: "nothing to do" | SPN list equal to the backup | **After change** (V1-04) |
| RP-35 (newest ten) | A template in use on `web01` taken off `sub-ca02`'s list | Both (Warning, from a certificate on this computer) | Both | CAName must be filled (the finding cannot name the CA). Filled with the right CA: fixed | Both: warning gone | Undo brings the fault back; fixed again; healthy: "nothing to do" | List equal to the backup | **Ready** |
| RP-41 (removal) | Test CA `TEST-VERIFY1-GhostCA` (host `test-v1ghost.corp.example.test`: no DNS record, no computer account): Enrollment Services, AIA, CDP and KRA objects, one NTAuth value, one CES address | Both: `ca-host-retired` with proof on the Enrollment Services, AIA, CDP, KRA and NTAuth findings | Both | As shipped nothing is offered (Withdrawn). Forced Offerable: the sheet holds no script (0 characters) until the CA name is typed. The printed command refuses (the certificate is still valid) until `-NoValidCertificateLeft` is added, although the sheet says "Nothing to fill" (V1-12). Then fixed, with the proof printed | Both: the NTAuth finding gone | Undo restores the value; fixed again; healthy: "nothing to do"; refuses the live sub CA's certificate (DNS answers, account exists) | Configuration partition equal to the snapshot (136 objects), NTAuth 4 values as before | **Ready** (removal class; owner decision) |
| RP-37 (removal) | As above | As above | As above | Fixed, with the proof printed. It does not refuse while the CA's AIA, CDP and KRA objects remain, and its note names only AIA and KRA | Both: the Enrollment Services finding gone, **and the remaining AIA, CDP and KRA objects are no longer reported as leftovers at all** (the CA now shows as a standalone root) | Undo restores the object (values and access list); fixed again; healthy: "nothing to do"; refuses the live sub CA | As above | **After change** (V1-02) |
| RP-33 (removal) | The test CA's CES address | Both: Fail DNS_FAIL on the CES endpoint | **None**: `ces-host-retired` is never stamped | Never offered, even forced. The catalog text, run directly: fixed on the test address; undo restores it. Run read-only against the live CES address, it refused **only because DNS answered**: its directory half reported "0 computer accounts named" the live alias | n/a | n/a | As above | **Not ready** (V1-03, now shown live) |

What B2 showed beyond the table:

- Both accounts get byte-identical scripts for the same cause (only the finding id in the header differs). A normal user is offered
  nothing for a cause that only an administrator can read (RP-09, RP-18): honest.
- Every saved repair script did what its header promised, printed a working undo, and said "nothing to do" on a healthy target. The
  ProgramData backup that the RP-11 undo reads (the change FIX-6 made after its proof) works.
- RP-16, RP-19 and RP-34 leave one IIS configuration backup per run on the host (named in their output). Earlier sessions left 20 such
  backups on `root-ca01` and 23 on `cepces01`, including one dated during FIX-6 on each, although FIX-6 recorded "every backup
  removed" (V1-14).
- After the RP-18 restart, the user's run a minute later saw HTTP 500 from the responder for one CA (a real, short-lived state; it was
  gone in the next run).
- One unplanned step: the saved RP-35 script was run once with the wrong CA (a CA of another domain of this forest), to see whether it
  refuses. It wrote its backup and stopped without changing anything (checked on every domain controller: unchanged since 2 December).
  The error text was not captured. It is in the private ledger.

## Part B3: a stopped CA (A6B-40, A6B-41, A6B-45, A6A-27)

Certificate Services on `sub-ca02` was stopped (a normal stop, exit code 0, start mode Automatic), with a ledger line first. Both
accounts ran (exit 4 each), the service was started again, and the restore was checked: the service is running and the CA answers.
For A6A-27 there were then two short start cycles, described below.

| Claim | What a live stop shows | Verdict |
|---|---|---|
| A6B-40: a CA that is down has its AIA and CDP design judged from a certificate it issued | Both accounts: the design is judged from a certificate on this computer that `sub-ca02` issued, whose signature verified against the CA certificate; the finding names that certificate. The false "no certificate it issued was found" is gone. **But the addresses read from that certificate are never fetched**: the AIA "order" finding says neither URL was tested (Skipped), the CDP order finding marks the HTTP URL "NotTested", and the HTTP AIA and CDP downloads that a healthy run makes are missing. Two findings still pass as Confirmed with "publishes its CRL (CDP) over HTTP ..., so clients that are not in the domain can fetch it", a claim nothing in that run tested. When the CA is down, the published HTTP CRL is exactly what clients depend on (V1-19) | **Holds, with a gap** |
| A6B-41: a stopped CA is ranked by its own exit code | Administrator: "Certificate Services ... stopped with exit code 0 (a normal stop)" read on the host; "stopped for maintenance" is ranked Most likely *because* of that exit code, and "stopped itself at start-up, revocation offline" drops to Possible, with the reason given. Normal user: "its exit code was not read (Access is denied)"; the start-up revocation failure is ranked first as Most common, with no negative weight from the root CRL being current now. The start-up error branch (exit 0x80092013) could not be proven: causing it would mean changing more than the service state | **Holds** (the stop branch is proven live, the start-up error branch only by unit test) |
| A6B-45: the services that depend on a stopped CA are named | The CA's Fail names the enrolment web service host that fronts it and lists the three CES addresses that serve it. Each of those CES findings, and the CEP finding, carries a "Linked:" line saying the CA behind it is not running and that requests through it fail. Those findings keep their normal status (two Pass, two Information), so the dependency appears in the evidence and not in a status. In this lab no NDES and no responder depends on `sub-ca02`, so those links could not be tested | **Holds** for the dependants that exist |
| A6A-27: a CA service that is starting is not reported as down (re-read after 3 s; "was starting", Warning, Inferred) | **The path cannot be reached live.** After a start, Certificate Services tells the service manager "Running" within 29 to 63 ms, but answers the CA interface only about 0.5 s later (measured). With the product's own CA read run straight after a start (attempt 1): the CA call failed in 19 ms with "RPC server unavailable", the state read said Running, and **the administrator was told: "The CA host turned down this account's request to read the CA ... this points to a permission on the CA host"** (Skipped, PERMISSION_DENIED, Inferred). Its advice is to compare the CA host's DCOM limits with a working host. The window is under a second here, but it is longer when the CA's start-up revocation check is slow. That happens after a site-wide restart, which is when people run a health check. A fast "RPC unavailable" while the service is running is never read again (V1-18). The pending-state branch exists and is unit-tested; with Certificate Services, StartPending lasts too briefly to be seen | **Fix ineffective for the real case** |

The stopped-CA Fail itself is right for both accounts: SERVICE_STOPPED, Confirmed, with the cause stamped and offered as RP-01 (proven
in earlier sessions; out of scope here). As in FIX-6, the CRL that the CA's start-up check needs was fetched and is current.

## Part C: the safety rules around the scripts

### C1. A live CA that only this computer cannot resolve (the audit's Blocker)

A local name-resolution policy rule on `web01` sent every lookup of `sub-ca02`'s host name to a server that refuses, with a ledger
line first. The rule also caught the product's direct questions to the forest's DNS servers, so the DNS half of the retirement proof
failed too ("connection forcibly closed") and only the directory half could decide. Both accounts ran; the rule was then removed and
the name resolved again.

| Surface | What it said (both accounts the same) | Verdict |
|---|---|---|
| Stale reference finding | Information: "this computer cannot resolve the name of its host ... That is a fact about this computer, not about the CA, so the CA is not judged a leftover." Evidence: both forest DNS servers "no answer about the name", the global catalog "holds 1 computer account", "Not proof of retirement". Notes: "Review only ... Check name resolution on this computer first." Third cause: "The CA was retired ... This run found no proof of that." | **Pass**: a plain note |
| Confirmed causes, fix map, fix sheet | No cause on any finding of that CA; zero script views; the fix card says "No fix script is offered for this finding" (CA Fail) or shows nothing. The only script offered anywhere in the run is RP-42 (Cert Publishers membership of another domain), unchanged from A2 and unrelated | **Pass** |
| Clipboard ("Copy details", the text the window copies) | The same texts; "retired" appears only in "no proof of that" and "Ask the PKI owner whether the CA is retired" | **Pass** |
| Saved files (report.html, findings.csv, the run log, decommission readiness) | The same note; decommission readiness lists the CA as "NotReady" (things still depend on it); no line calls it retired or left over | **Pass** |
| The CA's own Fail (DNS_FAIL) | Ranks "The DNS record was never created, or was removed (a decommissioned server ...)" as Most likely, **"because: DNS answered, but with no address for the name"**. That reason is a fixed text fired by the words "does not resolve" in the message. Here DNS never answered, and the same run's direct question to every forest DNS server had failed. The stale reference note also ranks "record missing" first, although "the DNS servers of the domain could not be asked from this computer", which points at this computer (ranked second) (V1-20) | **Wrong reason shown** (Medium) |

The Blocker is fixed: no surface calls the CA retired or a leftover, and no script is offered. The remaining defect is in the
diagnosis text, not in the safety rule.

### C2. Trying to get a script offered that should not be

| Attempt | What the product did | Verdict |
|---|---|---|
| Under-revision and withdrawn entries, with their causes forged into a results file (five causes, among them `ca-host-retired`, `ces-host-retired` and `ca-manager-broad-group`) | Nothing offered: the state gate holds even against a forged file | Pass |
| A finding whose cause was not confirmed (the FIX-6 final administrator run) | Four findings carry causes; two are offered RP-42; the two with `ca-audit-filter-incomplete` get nothing (RP-06 is under revision). Every finding without a cause gets nothing | Pass |
| A results file from an earlier build (six stored script ids, no causes) | No offers, no map entries | Pass |
| **A results file edited by hand** | Copy of a real run, with one cause added to two findings and the confidence set to Confirmed. The enrolment web service's sign-in finding plus `ces-pool-stopped`: **RP-28 is offered**. The live sub CA's own CA-certificate finding (an Information line) plus `ca-installation-retired`: **RP-04, a removal, is offered** with the typed-name confirmation. Reachable from Open results (Ctrl+O, any path), `-OpenResults` and History. The read-back (`Get-MspkiFindingConfirmedCause`) trusts any well-formed entry. Only the removal script's own live check stops harm (RP-04 refuses a certificate that is still in AIA), and the typed name. D23 and D25 rely on the run's own evidence; a file is not that evidence (V1-01) | **Fail** (High) |
| A removal entry without typing the CA name | Typed empty, wrong or blank: the sheet is Locked, Script, Copy and Command are empty, Save refuses. Right name (any case, trimmed): unlocked. Confirmed live in B2 (0 characters before typing) | Pass |

### C3. The partial score: the same PKI seen by both accounts (the A2 runs)

| Surface | Administrator | Normal user | Verdict |
|---|---|---|---|
| Overview (score model) | "86 or lower"; not read: CA-side settings of the second domain's CA, CA database of four CAs | "89 or lower"; not read: CA-side settings of four CAs, CA database, the NDES template settings | Pass: both marked, both say what was not read |
| History rows | "86 or lower", "89 or lower", with the same reasons | | Pass |
| Compare (both orders) | "Not comparable": the two runs differ in what an administrator can read; no score delta; the CA hierarchy and enrolment service areas "not compared" | | Pass |
| report.html | The "Administrator-only checks not read" paragraph in both | | Pass |
| Executive summary, score cell | "or lower" with the not-read list in both | | Pass |
| **History trend strip** | "86 → 89 over 2 runs", with the two points plotted as plain numbers | | **Fail** |
| **Executive summary, "Score over time"** | "from 86 to 89", plain numbers | | **Fail** |

The account that saw less (the user, 89) is shown as healthier than the administrator (86) on two surfaces, with no "or lower" mark and
no "not comparable" note. Both accounts write to the same default output folder (`<tool>\out`), so on a shared computer this is the
normal case, not a contrived one (V1-05, Medium; D27). Wording (Low): "the NDES template settings of" names the CA, but those settings
live on the NDES host (V1-11).

### C4. Can the product run catalog text?

No path found. The catalog files are read only with `Import-PowerShellDataFile`, and the script text stays a string. It is shown in a
read-only text box, copied with the window's clipboard helper, and written by `Save-MspkiGuiFixScript` as a `.ps1` under `out\`,
never opened afterwards. The only places that run code are the engine runspace (a fixed script block that imports the module), the map
worker (fixed text) and the time-limited probe runner (engine script blocks); none takes catalog or file text. The one hand-off to the
Windows shell (`Open-MspkiGuiPath`: the report, the output folder, the executive summary) gets the report path from the folder next to
`results.json` (`Find-MspkiGuiReportPath`), never from the content of a file, so a forged results file cannot point it at a script.
A source search found no `Invoke-Expression`, `[scriptblock]::Create`, `Start-Process` or dot-sourcing of a catalog path.
`tests\Fix3.FixScripts.Tests.ps1` holds the static proof. Opening the output folder shows saved scripts in Explorer, where the default
action for `.ps1` is to edit, not to run.

## Part D: the engine work of the last session

### D1. Code and tests, by risk

| Item | What the code does | Verdict |
|---|---|---|
| Responder explanations (A6B-21, A6B-10) | `Add-MspkiOcspServiceState` reads the Online Responder service only on hosts that hold an Enterprise CA object, and only for a failing responder. The cause is stamped only when the state is read as Stopped. A running service adds weight to "configuration" instead; an unreadable state is said. Live (B2, RP-18): an empty HTTP 200 from a stopped responder triggered it. A responder on a host without a CA, the usual enterprise layout, is never read, so RP-18 can never be offered there; the product says so | Sound; limit honest |
| The seven causes made confirmable | `dns-alias-missing` (RP-03): the forest's DNS servers, asked directly, must say "no such name" for a name in a forest zone; the NRPT test (C1) showed that a local rule gives "no answer", not this proof. **Confirmation** (it cannot tell a deleted alias from a misspelt URL, but RP-03 only adds a record the user names). `ndes-pool-stopped`, `ocsp-pool-stopped`, `ces-pool-stopped` (RP-15, RP-19, RP-28): HTTP 503 whose Server header is the Windows HTTP driver itself; a full request queue is named as the other reading. **Confirmation**. `crl-file-missing-on-web` (RP-20): a 404 while the same folder served another file of the same CA in this run, plus no double-escaping case or IIS 404.0. **Confirmation**. `web-site-stopped` (RP-24): TCP 80 refused while another port of the same address accepted. **A fit, not a confirmation**: no IIS, a binding moved to another port, or the web role moved elsewhere look the same. RP-24 only starts what is stopped and otherwise says "nothing to do: the cause is elsewhere", so the harm is small (V1-22). `ndes-template-unpublished` (RP-17): read but deliberately not stamped (held) | Six of seven sound; one fit |
| Rule names on findings (ruling G1-3) | Four rule names in `src\`, each mapped to a topic; the rule is written to `results.json` (seen in the B2 runs) and comes before the text rules. Every other finding still uses text rules: the `does not resolve` text rule is what gives C1 its false "DNS answered" reason (V1-20) | Sound, narrow coverage |
| Exit codes (A6B-27, A6B-49; D19, D27) | Every run of this session gave the code its findings call for: 3 with warnings only, 4 with a Fail, the same for both accounts, never changed by "needs rights" or by administrator-only checks (12 runs) | Holds |
| NDES group members (ruling G1-2) | From the RA template's access list, group members are read (direct members, limited count); only member computers whose object carries an HTTP service name get the two anonymous SCEP requests, at most five per run; every other member is listed as not contacted, with its reason, in a finding and in the run limits. A broad group such as Domain Computers has no direct members, so nothing is contacted | Bounded and evidence-based |
| Trust and forest items | Checked against the trust objects in the directory: the tree trust is bidirectional and inside the forest; the partner forest trust is inbound and forest-transitive; the partner forest's second tree is named from the trust information; Kerberos encryption types "not set" on both, as read | Correct |
| Overview off the window thread (A6A-12) | The Overview's model is worked out in a worker and handed back with a version number; a stale answer is dropped. Read only: nothing visibly resets "Working out the results ..." when an answer is dropped and no newer one arrives, and a worker failure falls back to the window thread. The tests for this are a source search plus two pure tests (V1-06). Checked live in E5 | No race found in reading; untested paths |
| A service that is starting (A6A-27) | See B3: unreachable for Certificate Services; the real start-up window gives a wrong "permission" answer (V1-18) | Ineffective |

### D2. Test quality (30 tests of FIX-6 and FINISH-1 read)

Strong: `Finish1.FixCause` (each gate condition false on its own; removal without proof; the chooser picks nothing), `Finish1.FixStates`
(the pin of the entry states, D26's safety net), `Finish1.Retirement` (eight non-proof fact sets, including the exact Blocker case),
`Fix6.RuleNames` (behaviour, and a two-way check that every rule name maps to a topic), `Fix6.PoolStopped`, `Fix6.DnsAlias` and
`Fix6.WebSiteStopped` (both sides of each rule; a real refused loopback port), `Fix6.NdesTemplates` (rights path, `-SkipNetwork`, once
per host), `Finish1.Honesty` (each case fails on the old behaviour).

Weak, or able to pass while the feature is broken:
- `Fix6.ServicePending` test 3 and `Fix6.OverviewOffThread` test 3 search the source for a comment or variable name; they prove nothing
  about behaviour. The first read StartPending, second read Running path is untested, and it is exactly the case B3 found broken
  (V1-18). A dropped Overview answer and a worker failure are untested (V1-07).
- `Fix6.RemoteReads` is one regular expression on a single line (`New-CimSession [^\r\n]*`): a session built over two lines or by
  splatting would pass it. Adequate for today's code.
- `Fix6.PoolStopped`: the helper's `-Constructed` switch (an address the run built itself, which must get no cause) has no test.
- `Fix6.Trusts` tests the formatting only; the directory read of the trust objects and a name mismatch are untested.
- `Fix6.WebSiteStopped` does not test that RP-24 itself refuses a host without a web server (the script side).
- `Finish1.FixCause` contains a test that the reader takes confirmed causes back from `results.json`. It is right for files the
  product wrote, but no test checks that a hand-edited file is not trusted (V1-01).

Expectations changed to fit new behaviour: `Fix6.NdesTemplates` test 1 now pins that the NDES template cause is not stamped (RP-17 held).
That is right for the engine, but `docs\FIX-MODE.md` section 11 still lists that status code as "offerable RP-17" (V1-10).
`Finish1.Honesty` keeps "Nothing is failing yet" for every CONFIG_MISMATCH warning, also for one whose message says the CA "cannot
publish" now (V1-16, Low). No changed expectation was found that hides a regression.

### D3. Accuracy of the A2 runs

Every Warning and Fail of both A2 runs is true (administrator 10 Warnings, user 8; no Fail): the legacy hierarchy's LDAP-only AIA and
CDP (four, a permanent fault by D7); auditing off on the two legacy CAs; the Cert Publishers gap across domains (Inferred, rightly);
three enrolment failures on this computer (2 and 1 December, each event read); the administrator's "needs rights" for the second
domain's CA (WinRM refused, measured). 25 other findings were checked against their own evidence and, where possible, against the
directory: the domain controller used; four Enrollment Services objects; 50 template objects, 19 published by no CA (both recounted over
LDAP); three templates on the legacy root (recounted); NTAuth with 4 certificates (recounted); four chain, CDP and AIA passes; the
responder's signed answer; a base and a delta CRL's lifetime; the CES and CEP answers; the CA database reader not installed (true: D14);
no Intune connector; a current reference "not confirmed"; a certificate's install event; Web Enrollment's 403/401; a host identity; the
CA-side settings of two CAs (the audit filter 127 matches B2's restore); the sub CA's certificate dates; the trust summary. All 25 are
supported. One wording (Low): the CEP evidence labels a 404 path "Unreachable (HTTP 404)" although the host answered (V1-21).

## Part E: the window

### E1. The render

The review set was rendered with the developer tool (`tools\dev\Render-MspkiReviewSet.ps1`) from the two A2 runs (normal user and
administrator), the simulator's estate sample (fictional names) and the five states of the issued-certificate view: 8 sources, each
in the light and dark theme at the window's minimum size (1080 x 700) and at 1920 x 1080, so 32 sets and **1,408 frames** (372 normal
user, 372 administrator, 388 sample, 276 issued-certificate states). The frames stay under `out\` (the lab sets show real names).

### E2. Looking at the frames

**Opened: 501 of 1,408 frames.** How:

- As contact sheets: four variants of one frame (light and dark, both sizes) side by side at half scale, made with in-box
  System.Drawing under `out\`. 125 sheets = 500 frames: normal user 58 sheets, administrator 29, sample 27, issued states 11.
- At full size: about 20 frames, almost all also on a sheet; one frame only at full size (a sample templates frame, light, minimum).
- Every frame of the key pages was opened for the normal-user, administrator and sample sets: the fix-script screens (25a to 25g and
  the frames around them), "Can I retire this CA?" (45b, 45c), Addresses (48, 48a, 48b), the Overview with the partial score (10, 11,
  50) and Findings (20 to 23). Every other page was opened in both themes at both sizes for the normal-user set. Issued states: the
  issued view (47) in all five states; retire and Addresses in the "not requested" state and 45b in the "capped" state. For the other
  states, a pixel comparison showed that their Addresses frames are identical to the "not requested" ones and that their retire frames
  differ only in the issued column.
- Not opened: 907 frames. Most are the administrator and sample copies of pages with the same layout as the normal-user set (map
  variants, timeline variants, palette, tour steps 2 to 5, build frames) and the other copies in the issued states.

**The render has no frame of the chooser (several scripts for one finding) or of the removal confirmation** (V1-28): the estate sample
offers one script per finding and no removal. Both were seen and driven in the live window in E5.

Four frames do not show what a user would see, because of how the review tool stages them (V1-24): History in the lab sets lists
fixture runs, the "running" frame says "Ready. Press Run" under "Checking your PKI", the "no CA" frame still draws CAs on the map, and
a live-map frame names a fixture address. They were not scored.

### E3. Scores (19 categories, as a demanding enterprise user)

Scored from the frames (E2) and the live drive (E5) before section 7 of `docs/GUI-DESIGN.md` was read. Said plainly: while E5 was
being written up, one search of the documents for palette timings matched three lines of section 7 (palette and keyboard notes, no
scores). After section 7 was read (E4), its list was checked against the frames: W-01 was corrected (two of the four Enterprise CAs, not
all), and W-32 and W-33 were added. No score was changed.

| # | Category | Score | What holds it back (scores below 9) |
|---|---|---|---|
| A1 | Visual hierarchy | 9 | |
| A2 | Alignment and layout | 8 | At the minimum size: the action chip and its sentence on the Overview wrap raggedly; the Addresses filters take two rows; the fix-script link under the actions is cut off ("... Show th"). At 1920 x 1080 the Welcome card, Learn and the empty Issued view float in large blank areas. |
| A3 | Typography | 8 | "Limits of this run" is set in body weight; long distinguished names and URLs break in the middle of a word in narrow detail columns (Objects, PKI services, retire pane). |
| A4 | Colour and contrast | 9 | |
| A5 | Density and white space | 8 | Very sparse detail panes at 1920 x 1080 (Learn, empty Issued); very dense Addresses at the minimum size (6 rows visible). |
| A6 | Control consistency | 9 | |
| A7 | Iconography | 8 | The lock glyph means "needs rights" and also "a component is missing on this computer"; three CEP and three CES nodes of the live map share one label and one icon. |
| A8 | Empty, loading, error and partial states | 8 | For a normal user each Enterprise CA with no warning reads "Could not check" in the hierarchy and in Objects (lock, purple) although each CA answered and only administrator-only settings were unread; the administrator sees "Healthy - 6 notes" for the same CA. The error page's actions sit below the fold at the minimum size. |
| A9 | Data readability | 8 | Messages cut to about 20 characters at the minimum size; "Found in" on Addresses is one run-on string of certificate names and thumbprints; an object is "Seen or named in 0 places" while its card says "Named in the SAN of ..."; Discovery coverage says "1 failed" with no failed item listed; some Failing rows have no severity (W-32). |
| A10 | Polish | 7 | A clipped link on the main page at the minimum size; internal ids and a development session name in the fix sheet ("Fix script - RP-42", "For finding F0054", "session BUILD-4"); the administrator is told "1 check needs an administrator"; the catalog's example names sit under real values. Each small, together visible. |
| B1 | First-run clarity | 9 | |
| B2 | Findability | 9 | |
| B3 | Task speed | 8 | The jobs are short (E5: chooser 26 key presses from Ctrl+K to the saved file; removal 79, of which 27 are the typed CA name; retire 13; Addresses 25), but after Enter in the palette the focus is on the window, so the chooser's buttons need four F6 presses (W-31), and one Tab from the page list changes the page (W-30). |
| B4 | Error recovery | 8 | The error page is excellent in content, but at the minimum size its three actions are below the fold; "Export filtered view" stays enabled with no rows. |
| B5 | Feedback and responsiveness | 8 | Every action says what happened, in words a screen reader is given ("Copied the script (54 lines).", "Saved to ... It was not opened and not run.", the removal box's locked and unlocked lines). But on the real lab files the Overview step is at the edge of the 50 ms rule (median 46 to 48 ms, worst 57 to 58 ms; V1-30). |
| C1 | Engagement | 8 | The live map and the replay engage; but the live map's duplicate CEP/CES nodes and the dense map at the minimum size (minimap and zoom bar over the nodes) take away. |
| C2 | Insight | 8 | Ranked causes, the retirement verdict and the chain proof are genuine insight; but the run's own reasons can be wrong (V1-19 a Pass for an address it never fetched while the CA was down; V1-20 "DNS answered" when it did not; V1-18 an administrator told "permission" for a CA that was starting), and the trend and the executive summary mix accounts (V1-05). |
| C3 | Motion | 8 | Judged from the live drive only (no recording was made; a human should watch it, F4): views change at once and the sheet opens without a jump. Held back by the map's "Only problems", which leaves the remaining nodes at the top edge instead of moving them into view (W-28). |
| C4 | Would show colleagues | 8 | Yes for the Overview, the map and the retire view at 1920 x 1080; no for a normal user's hierarchy, where the healthy CAs carry purple "Could not check" badges. |

**Verdict: not a pass.** A10 is 7, and the window has defects a Fortune 500 customer would notice at a glance (W-01, W-03, W-04, W-09,
W-30 for a keyboard user, and more below). No category is below 7.

#### Defects seen in the window

Severity is for a customer: Medium = misleads or alarms; Low = visibly unfinished or harder to read; nit = only a careful reader
notices. "At a glance" = a customer would notice it in the first seconds on that page, without reading closely.

| # | Page | Theme | Size | What | Severity | At a glance |
|---|---|---|---|---|---|---|
| W-01 | CAs and templates, Hierarchy; Objects (normal user) | both | both | Each Enterprise CA with no warning reads "Could not check" (lock, purple) although it answered (two of the four in the lab run; the two with warnings read Warning); the administrator sees "Healthy - 6 notes" for the same CA (V1-25) | Medium | Yes |
| W-02 | History, "Score over time" | both | both | Plain points across an administrator run and a normal-user run (seen: "84 -> 84 over 37 scored runs" above a comparison that says "not comparable") (V1-05) | Medium | No |
| W-03 | Overview (both accounts) | both | minimum | The fix-script link under the actions is cut off: "... Show th" (V1-26) | Low | Yes |
| W-04 | Fix-script sheet | both | both | Internal ids in the header ("Fix script - RP-42", "For finding F0054") and a development session name in the proof box ("session BUILD-4") (V1-27) | Low | Yes |
| W-05 | Overview (administrator) | both | both | "1 check needs an administrator" told to an administrator; the CA host refused remote management (V1-23) | Low | Yes, for an administrator |
| W-06 | Overview, Discovery coverage | both | both | "Limits of this run" in body weight, two sentences in a row that start the same way | Low | Yes |
| W-07 | Overview, Discovery coverage | both | both | "1 failed" in the summary line, but no item is marked failed (the badges say Unsupported and Access denied) | Low | No |
| W-08 | Overview (normal user) | both | both | The headline says "2 checks need an administrator", the score column lists 3 things not read (the CA database is counted apart) | Low | No |
| W-09 | Overview | both | minimum | The action's chip and its sentence wrap raggedly; the score column holds an 8-line "Held down by ... Not read ..." paragraph in a narrow column; the estate sample's "could not be read" sentence ends in an ellipsis | Low | Yes |
| W-10 | Findings | both | minimum | Message column cut to about 20 characters; column header "Sure" for confidence | Low | Yes |
| W-11 | Findings | both | both | "Export filtered view" stays enabled with 0 rows | Low | No |
| W-12 | Fix-script sheet, Values | both | both | The backup folder defaults to the user's temporary folder (V1-08); the help under a real value repeats the catalog's example name; RP-03's Alias is left to fill although the finding names it | Low | No |
| W-13 | Addresses | both | minimum | Filters take two rows; 6 rows visible; address and kind truncated | Low | Yes |
| W-14 | Addresses, details | both | minimum | "Found in" is one run-on string of certificate names and thumbprints in a narrow column | Low | No |
| W-15 | Can I retire this CA? | both | 1920 x 1080 | Certificate subjects break over 3 to 4 lines in a narrow column | Low | Yes |
| W-16 | Objects, PKI services | both | minimum | Distinguished names and URLs break in the middle of a word ("DC=exa" / "mple"; "http://root-" / "ca01..." with the generic names) | Low | Yes |
| W-17 | Several (coverage, findings) | both | both | The lock glyph means "needs rights" and also "a component is missing on this computer" | Low | No |
| W-18 | Objects, missing object | both | both | "Seen or named in 0 places" while the card says "Named in the SAN of <certificate>" | Low | No |
| W-19 | Live map (during a run); Overview map | both | both | Three CEP and three CES nodes carry the same label and icon; on the Overview map two "CDP over LDAP" nodes of one CA share one label | Low | Yes |
| W-20 | Error page | both | minimum | Its three actions sit below the fold | Low | Yes |
| W-21 | Welcome, Learn, Issued (empty) | both | 1920 x 1080 | A small card or three lines of text float in a large blank area | Low | Yes |
| W-22 | Map | both | minimum | Zoom bar and minimap cover nodes in the lower right | Low | Yes |
| W-23 | Timeline, chain | both | minimum | The chain picker's text is cut ("... on th") | Low | No |
| W-24 | Templates, Issued certificates | both | minimum | Findings, CA and template columns cut ("No object i...") | Low | No |
| W-28 | Map, "Only problems" | both | both | The view is not re-fitted: the remaining nodes sit at the top edge, partly cut off, over an empty canvas | Low | Yes |
| W-29 | Timeline, "Runs out first" | both | both | Three rows read the same "Certificate on this computer - This computer"; nothing tells them apart | Low | No |
| W-30 | Navigation (keyboard, E5) | both | both | F6 puts the focus on the page list; one Tab then selects the first page: the page changes on focus (WCAG 2.2, 3.2.1 On Focus). Seen live: Findings to Overview, and in a longer Tab walk an Overview button then opened a filtered Findings list (V1-29) | Medium | No |
| W-31 | Palette (keyboard, E5) | both | both | After Enter on a finding in Ctrl+K, the keyboard focus is on the window, not on the finding or its details: four F6 presses reach the fix scripts (close to the open roadmap item on Esc from a fix sheet) | Low | No |
| W-32 | Findings (a results file made before FIX-6, such as the estate sample) | both | both | Failing rows have an empty Severity cell beside rows that say High: FIX-6 gives a new Fail a severity and History compares old files that way (A6A-33), but the Findings table does not read an older file that way | Low | Yes |
| W-33 | Addresses, details | both | both | "Result: Pass (code OK)": a code in brackets after the word | nit | No |
| W-25 | Tour, step 1 | both | both | Mentions "Held down by", which is not on screen when no cap applies | nit | No |
| W-26 | Discovery coverage | both | both | "Why and what to do" on some rows only | nit | No |
| W-27 | Toasts | both | minimum | A toast covers part of the actions | nit | No |

Not scored (the review tool stages them; V1-24): History in the lab sets (fixture runs), the "running" frames (fixture log and "Ready"
stage line), the "no CA" map, a live-map status line with a fixture address.

### E4. Beside the earlier scores

Section 7 (FINISH-1) holds the AUDIT-6A judge's scores and the builder's after FINISH-1. Since then, FIX-6 moved the Overview off the
window's thread, gave a new Fail a severity and changed two pane wordings.

| # | Category | AUDIT-6A judge | Builder after FINISH-1 | VERIFY-1 | Why they differ (a point or more) |
|---|---|---|---|---|---|
| A1 | Visual hierarchy | 8 | 8 | 9 | The judge's item (Findings filters at the minimum size) is gone. The builder's remaining item (two filter lines in Addresses at the minimum size) is counted here under A2 and A5. Every page leads with one clear subject |
| A2 | Alignment and spacing | 8 | 8 | 8 | |
| A3 | Typography | 7 | 7 | 8 | The builder kept 7 for issued names cut at the minimum size. Here, a name cut with an ellipsis and a tooltip in a table is counted under data readability (A9, W-24). The type scale is consistent on every page; what holds A3 back is a body-weight heading and words broken mid-word |
| A4 | Colour and contrast | 8 | 8 | 9 | Neither theme showed a contrast fault in any frame opened (501). The suite measures 43 pairs in each palette. Neither earlier score names a fault |
| A5 | Information density | 6 | 7 | 8 | The judge's main item (eight Findings rows at the minimum size) is gone. The builder's remaining items (few issued rows at the minimum size, an empty Welcome at 1920) are still there and are the hold-backs here (W-21, W-24). They are on secondary views, so one point, not two |
| A6 | Control consistency | 8 | 8 | 9 | The builder's remaining item ("Critical" and "Failing" share the Status column) is a single status scale, not an inconsistency. The one overloaded meaning seen (the lock, W-17) is counted under A7 |
| A7 | Iconography | 8 | 8 | 8 | |
| A8 | Empty, loading, error, partial states | 8 | 8 | 8 | Same score, a different reason: the purple "Could not check" on the normal user's healthy CAs (W-01, V1-25) |
| A9 | Data readability | 6 | 8 | 8 | Judge: the three things named (both ends of every map-card link, the map at the minimum size opening on the CAs, the chosen CA's column first) are gone in the frames opened |
| A10 | Polish | 6 | 7 | 7 | Judge: links leaving the card and cells cut without an ellipsis are gone. New since then: the cut "Show th" (V1-26) and internal ids on the fix sheet (V1-27) |
| B1 | First-run clarity | 8 | 8 | 9 | The partial score names what was not read, in words. The welcome, the tour and Explain mode answer "where do I start". Neither earlier score names a fault |
| B2 | Findability | 8 | 8 | 9 | In E5 the palette found every target on the first query (both fix-script findings, the retirement question, the Addresses view) |
| B3 | Task-completion speed | 8 | 8 | 8 | |
| B4 | Error recovery | 8 | 8 | 8 | |
| B5 | Feedback and responsiveness | 8 (7) | 7 | 8 | The builder's 7 was for the Overview holding the window for about 1.4 s once per run. FIX-6 moved the Overview off the window's thread, and on the real files the part of a show on the window's thread now measures 0.3 ms. Held at 8 because the remaining Overview step is at the edge of 50 ms (V1-30) |
| C1 | Engagement | 7 | 7 | 8 | The builder's remaining item (History's "unknown" rows for older files) was not seen: the sample's History frames show every run with a score or a partial score. The live map and the replay engage |
| C2 | Moments of insight | 8 | 8 | 8 | |
| C3 | Motion quality | 8 | 8 | 8 | |
| C4 | Would users show it to colleagues | 7 | 8 | 8 | Judge: the map card and the cut severity are gone |

**The builder's "defects still visible" list, checked:**
- Gone: "Forest mode: Unknown" (now read, with the functional level); retire rows all labelled "Certificate" (now the subject); History
  "unknown" rows (not seen).
- Still there: zoom bar and minimap over the map (W-22); issued names cut at the minimum size (W-24); two Addresses filter lines (W-13);
  the Overview action wrapping round its pill (W-09); empty Severity on Failing rows of an older file (W-32); "Status code: OK", now
  "Pass (code OK)" (W-33).
- Gone (FIX-6, checked live): the 19 Tab presses of the removal confirmation. The box has the focus when the sheet opens; Enter with
  another text stays in the box, and Enter with the name moves to "Copy script". The harness still tabs, so it still counts 79 key
  presses for that job.

### E5. The real window, by keyboard

**Vehicle.** A copy of the estate sample (fictional names). Two causes were stamped into it by hand, so that one finding is offered two
scripts (F0069: RP-20 "CRL file missing from the web folder" and RP-24 "web site stopped") and one finding a removal (F0127: RP-04, a
leftover CA certificate of an earlier installation in NTAuth). This is the same hand edit as in C2, and it works only because a
results file is trusted (V1-01). Driven with the developer harness (steps FIXJOBS, RETIRE, ADDR, unchanged). The harness has no
chooser step (V1-31), so a private step reused its functions unchanged, plus one keyboard check of the page list. Evidence and
screenshots are under `out\`.

| Job | What happened (read with UI Automation) | Key presses from Ctrl+K |
|---|---|---|
| Find a finding with a proven fix | Ctrl+K "fix script": both findings are listed by name, first | - |
| Choose among several | Enter on F0069 shows the card "2 fix scripts, each for a cause this run confirmed. Choose by the cause each one repairs. Nothing is chosen for you." No script opens. F6 (four presses) reaches the details pane. Tab reaches each "Open", read as "Open the fix script that repairs this cause: The web site that serves the PKI publication folder is stopped. Script: Start the web site ...". Enter on the second opens exactly RP-24, and its sheet reads the cause and "Confirmed by this run" first | 26, to the saved file |
| Confirm a removal | Copy and Save are off and the sheet holds no script text. The box is read as "Name of the CA. Type <CA> to confirm that the earlier installation of <CA> is retired." Another text keeps it locked and says "That is not the name of the CA. Copy and Save are off." The name unlocks both and the screen says so | 79 by the harness's Tab path (27 are the CA name); Enter after the name goes straight to Copy |
| Copy | The clipboard equals the header (comment lines naming the finding, the cause and the confirmation) followed by the catalog script, unchanged (RP-24: 5,617 characters; RP-04 too). The screen says "Copied the script (54 lines)." | |
| Save | One new file, equal to the clipboard; "Saved to <output root>\fix-scripts\Fix-PkiWebSite-F0069.ps1. It was not opened and not run." A results file opened from outside the output root saves under the output root, by design | |
| Can I retire this CA? | A verdict in words, with no code or engine word in any text read; Alt+Left goes back | 13 |
| Addresses | The palette opens the view with the keyboard in the table. A row is read as address, kind and result in words. Ctrl+C copies the address alone; Ctrl+F reaches the search and Esc clears it | 25 |

**Counts.**
- Harness: 18 pass, 2 fail, 1 information. Both failures are the tool's (V1-31): F.2 expects a sheet where the product correctly
  shows the chooser; F.3-save looks for the file next to the results file on show.
- Private chooser step: 6 of 6 pass.

**Plain language.** Every answer was read as a plain sentence: the causes, the confirmations, the button names, the lock states, the
status lines, the retirement verdict and the address rows. The only codes read are the sheet's header, "Fix script · RP-24" and "For
finding F0069" (W-04, V1-27).

**Found by driving:**
- One Tab from the page list changes the page (W-30, V1-29).
- After Enter in the palette the focus is on the window (W-31).
- Timings the harness takes for the palette (0.9 to 2.1 s) include its own search of the UI Automation tree. They are not comparable
  with the suite's in-process measurement (TEST-ROUND-0B says the same). The window was up 6.6 to 11.2 s after its process started.

**The 50 ms rule, repeated.** The suite's own tests on their fixtures (`Finish1.StageTimes`, `Finish1.Addresses`) pass, 36 of 36.
But they do not hold the Overview to 50 ms: the page steps and the synchronous part of a show are held to 50 ms, while applying the
Overview is held to 600 ms (`tests/Finish1.StageTimes.Tests.ps1:99-103`, "The 50 ms rule is for the steps of the pages above"). The
ROADMAP strikes the Overview item through as done and itself records 51 to 56 ms. The same measurement was then run through the suite runner on the real A2 files: two warm-up shows, ten timed shows with every step
kept, then the Addresses actions (filters, rows with their pane, view switches). The window was off screen at 1360 x 860. That test is
kept privately: it names the private run folders. Worst values, two runs each:

| Measured on the window's thread | Administrator (216 findings, 65 addresses) | Normal user (211, 65) |
|---|---|---|
| Synchronous part of a show | 0.3 ms | 0.3 ms |
| Overview step | median 45.9 ms, worst 58.2 ms (2 of 10 over 50; the other run's worst 53.3) | median 47.9 ms, worst 57.3 ms (1 of 10 over 50; the other run's worst 56.2) |
| Findings, Objects, PKI services, map tree, Timeline | worst 25.4 ms | worst 20.5 ms |
| Addresses, 46 actions | median 17.6 ms, worst 36.7 ms (54.5 once in the other run) | median 16.6 ms, worst 27.2 ms |

The 1.4 s hold that FINISH-1 measured is gone. The Overview step on real data sits at the limit and goes over it on some shows
(V1-30). No user would feel 58 ms, but the stated rule is not met, and the suite's bound for this step (600 ms) would not notice a
tenfold growth.

## Part F: release readiness and verdict

### F1. Verdict

**Not ready to release Fix mode as it stands. The scan engine and the window are close, but neither is a pass yet.**

One High finding can be reached in the shipped product today (V1-01). A results file that was edited by hand, or brought from
elsewhere, is trusted, and it can make the window offer a script for a cause that no run confirmed, including a removal script. The
removal sheet's typed confirmation and the removal script's own proof still stand in the way of harm. But the rule "a script only for
a cause the run itself confirmed" (D23) does not hold across that boundary. The other High finding (V1-03, RP-33) cannot be reached:
that entry is Withdrawn and its cause is never stamped.

Medium findings that can be reached today:
- A normal user sees each healthy Enterprise CA as "Could not check" (V1-25).
- The score over time and the executive summary mix accounts (V1-05).
- An administrator is told "permission" for a CA that is starting (V1-18).
- A CA that is down keeps a Pass for an HTTP CRL that nobody fetched (V1-19).
- A diagnosis states a false reason (V1-20).
- One Tab from the page list changes the page (V1-29).

Not reachable today, because the state gate holds: V1-02 (RP-37) and V1-04 (RP-29).

The window is not a rubric pass (E3): A10 scores 7, and some defects are visible at a glance. Every other category scores 8 or 9.

What holds, proven live in this session:
- The audit's Blocker is fixed (C1): a CA that only this computer cannot resolve gets no script and no "retired".
- Every entry proven live did what its header says, printed a working undo, and said "nothing to do" on a healthy target.
- Both accounts get byte-identical scripts for the same cause.
- A normal user is offered nothing for a cause that only an administrator can read.
- The chooser names each script by the cause it repairs and picks nothing; it was driven by keyboard.
- A removal sheet holds no script until the CA's name is typed.
- No path in the product runs catalog text.
- The partial score is honest in the Overview, the report and the History comparison.

### F2. The findings of this verification (V1-xx)

| Id | Severity | Where | What was found | What would close it |
|---|---|---|---|---|
| V1-01 | **High** | Fix mode, trust boundary (C2) | A results file that was edited by hand, or came from elsewhere, is trusted: a made-up "confirmed cause" on a finding makes the window offer the script for it, including a removal script for a live CA's certificate. Reachable through Open results, `-OpenResults` and History. The typed CA name and the removal script's own checks still stand between the user and harm. | Offer a script only for a cause whose evidence the product can tie to its own run (for example a keyed digest of the confirmed causes written by the run, checked on read), or re-derive the confirmation on read; until then, say on screen that a results file from elsewhere offers no scripts. |
| V1-02 | Medium | Catalog, RP-37 (Withdrawn) | The script removes a CA's Enrollment Services object while AIA, CDP and KRA objects remain, and its note omits CDP; afterwards the product no longer reports those objects as leftovers, so the later removal scripts cannot prove retirement. | Refuse while the other objects remain, or order the steps; rebuild and re-prove before any state change. |
| V1-03 | **High** | Catalog, RP-33 (Withdrawn) | The retirement proof for an alias host is vacuous (one half is always true) and rests on DNS alone; a missing DNS alias would make a live enrolment service "proven gone". The cause is also never stamped by the engine. | Rebuild the proof on positive evidence that the service is retired (D25); keep Withdrawn until then. |
| V1-04 | Medium | Catalog, RP-29 (Under revision) | The script accepts any existing service account; the health check's name check then passes although Kerberos would still fail for the real account. | Check that the account given is the one the application pool runs as. |
| V1-05 | Medium | History, executive summary (C3) | The score-over-time strip and the executive summary's "score over time" show plain numbers across an administrator run and a normal-user run of the same PKI (86 to 89), with no "or lower" and no "not comparable" mark, while the History comparison itself says "not comparable" (D27). | Use the comparison's rule in the strip and the summary: mark partial scores and do not draw a line between runs that read different checks. |
| V1-06 | Low | Overview (D1) | When a newer show drops a pending Overview answer, nothing visibly resets the "Working out the results" line (code reading; not seen in the E5 drive). | Reset or replace the line when an answer is dropped. |
| V1-07 | Low | Tests (D2) | Some tests prove nothing (they grep the source for a comment); the path "start pending, then running" and the Overview worker's failure and drop paths are untested. | Replace the greps with behaviour tests; add the missing paths. |
| V1-08 | Low | Catalog, backups (B1, E2) | The move of backups from the user's temporary folder to `%ProgramData%\MspkiFixBackup` reached the entries under revision only: 14 of the 16 offerable entries (RP-01 to RP-04, RP-10, RP-12 to RP-15, RP-17, RP-19, RP-20, RP-24, RP-28, RP-42) and RP-16 and RP-35 still default to `%TEMP%`, where a clean-up can remove the backup that the printed undo reads. Seen on screen in the RP-42 sheet. | Apply the same default to every entry; re-prove the changed entries. |
| V1-09 | Low | Catalog notes (B1) | Script notes and small gaps: RP-35's risk check covers only three ESC classes; RP-31's LDAP filter is not escaped; RP-32 handles only the all-addresses binding; RP-18 prints no result line for paused or start-pending; RP-06 replaces an audit subset without saying so; a shared proof step throws when no domain controller is found. | Fix each before its entry is offered. |
| V1-10 | Low | Documents | FIX-MODE section 11 lists an NDES template code as offered by RP-17 (it is held); section 12.8 and section 11 count differently; PROGRESS does not record FIX-6's full-suite run. | Correct the documents. |
| V1-11 | Low | Wording (C3) | "The NDES template settings of <CA>" names a CA; the settings are on the NDES host. | Name the NDES host. |
| V1-12 | Low | Catalog, RP-41 (Withdrawn) | The sheet says "Nothing to fill", but the command refuses without `-NoValidCertificateLeft` while the CA certificate is still valid. | Show the switch as a value to decide. |
| V1-13 | Low | Wording (B2) | For a normal user, the Online Responder read shows the raw system text "Cannot find any service with service name 'OCSPSvc'" inside an otherwise plain sentence. | Translate it. |
| V1-14 | Low | Lab hygiene (B2) | IIS configuration backups made by fix runs (including one each from FIX-6) were left on `root-ca01` and `cepces01`; FIX-6 recorded that every backup was removed. | Remove them in an approved batch; correct the record. |
| V1-15 | Low | Engine (B2) | When the CA interface times out, the administrator run does not read the service state another way, so it cannot say "the service runs; the path is blocked". | Read the service state through the management interface when the CA does not answer. |
| V1-16 | Low | Wording (D2) | A configuration warning that states a present failure ("cannot publish") still carries "Nothing is failing yet". | Use the failing wording when the message states a failure. |
| V1-17 | Info | This session | Commit `aa1a50c` of this session used a different noreply author address than the repository's configured one. It was not rewritten (history of a public repository). | None needed; noted for the record. |
| V1-18 | Medium | Engine, a CA that is starting (B3) | Certificate Services reports "running" to the service manager within 30 to 60 ms of a start, before its interface answers (about half a second here, longer when the start-up revocation check is slow). A CA read in that window is reported to the **administrator** as "the CA host turned down this account's request" (Skipped, permission, Inferred). The fix for A6A-27 does not cover this window. | Treat "interface unavailable while the service has just started" as "starting", and retry once after a short wait. |
| V1-19 | Medium | Engine, a CA that is down (B3) | When a CA is down, its AIA and CDP addresses are taken from a verified certificate it issued (A6B-40 holds), but they are never fetched, yet "publishes its CRL over HTTP, so clients that are not in the domain can fetch it" stays a confirmed Pass. When the CA is down, the HTTP CRL is exactly what clients depend on. | Fetch those addresses, or downgrade the Pass to "not checked". |
| V1-20 | Medium | Diagnosis, C1 | For a CA host that only this computer cannot resolve, the diagnosis ranks "the record was never created or was removed (a decommissioned server)" as most likely "because DNS answered, but with no address for the name", while DNS never answered and the same run's direct question to every DNS server of the forest failed. No script is offered and nothing says "retired" (the Blocker holds), but the stated reason is false. | Fire that reason only when a DNS server answered "no such name"; when none answered, rank "this computer cannot reach DNS for that name" first. |
| V1-21 | Low | Wording (D3) | A CEP finding labels an HTTP 404 "Unreachable (HTTP 404)": the host answered; the path does not exist. | Say "answers, but the path does not exist". |
| V1-22 | Low | Engine, RP-24 cause (D1) | "Web site stopped" is stamped from "port 80 refused while another port answered": a fit, not a confirmation (no IIS, a moved binding or a moved role look the same). RP-24 itself checks and then says there is nothing to do, so harm is small. | Confirm with the site's state when the account can read it; otherwise do not stamp. |
| V1-23 | Low | Overview, administrator (E2) | The administrator's Overview says "1 check needs an administrator: the CA-side settings of <a CA of another domain>": the account is an administrator; the CA host refused remote management. | Say "the CA host refused this account". |
| V1-24 | Low | Review tooling (E2) | The History frames of the lab sets show fixture runs; the "running" frame shows "Ready. Press Run" inside "Checking your PKI"; the "no CA" frame still draws CAs on the map; a live-map frame names a fixture address. Those frames do not show what a user sees. | Stage those frames from the set's own data. |
| V1-25 | Medium | CAs and templates, Objects, normal user (E2) | For a normal user each Enterprise CA with no warning reads "Could not check" (lock, purple) in the hierarchy and in Objects (two of the four in the lab run; the two with warnings read Warning), although the CA answered and only the administrator-only settings were unread; the administrator sees "Healthy, 6 notes" for the same CA. Alarming and misleading at a glance for the product's first persona (D5); D19 and D27 call these "needs rights". | Show the CA's own state with a "needs rights" note, as the Overview does. |
| V1-26 | Low | Overview, minimum size (E2) | The line under the actions is cut off: "2 findings have a fix script for a cause this run confirmed. Show th". | Let it wrap. |
| V1-27 | Low | Fix sheet (E2) | Internal identifiers on screen: "Fix script - RP-42", "For finding F0054" and, in the proof box, a development session name ("session BUILD-4"). | Keep the ids for support in a quiet place; drop the session name. |
| V1-28 | Low | Review tooling (E2) | The review set has no frame of the chooser (several scripts) or of the removal confirmation, and its estate sample has no removal offer. | Add both frames from a sample that has them. |
| V1-29 | Medium | Keyboard, navigation (E5) | F6 puts the focus on the page list; one Tab then selects the first page, so the page changes on focus (WCAG 2.2 success criterion 3.2.1, On Focus). Seen live with UI Automation: the selected page went from Findings to Overview with one Tab; in a longer Tab walk an Overview button then opened a filtered Findings list. A keyboard or screen-reader user loses their place. | Let Tab enter the list without selecting; select with arrow keys plus Enter or Space (or keep the arrow-key selection and move Tab to the selected item). |
| V1-30 | Low | Responsiveness, tests (E5) | Applying the Overview on the window's thread is not held to the 50 ms rule: the suite bounds it at 600 ms (`tests/Finish1.StageTimes.Tests.ps1:99-103`) while the ROADMAP strikes the item through as done and records 51 to 56 ms. On the real A2 lab files it takes a median of 46 to 48 ms and a worst of 57 to 58 ms (1 to 2 of 10 shows over 50 ms, both accounts, two runs). Addresses: worst 27 to 37 ms, one 54 ms sample in one of two runs. A user does not feel 58 ms; the stated rule is not met and the test would not see it grow. | Split the Overview step or state the exception in REQUIREMENTS; bound the test near the rule. |
| V1-31 | Low | Review tooling (E5) | The tester's fix-script step expects Enter on a finding to open a sheet, so it cannot drive the chooser (a finding with several scripts), and it looks for the saved file next to the results file on show, while a file opened from outside the output root saves under the output root by design. Both of its failures in this session were the tool's, not the product's. | Add a chooser step; look in the folder the status line names. |

Defects of the window that have no V1 number of their own are listed in E3 (W-01 to W-33).

### F3. Recommended entry states (the owner decides; D26: a state changes only with an owner decision)

The B1 verdicts, with the state recommended for each entry. Nothing was changed.

| Entry | State now | Verdict (B1, B2) | Recommended state | Condition |
|---|---|---|---|---|
| RP-07, RP-22, RP-26, RP-36 | Under revision | Ready (read line by line; full or summary-line proof) | Offerable | First one live cycle of this build for RP-26 and RP-36 (only summary-line proofs exist) |
| RP-08 | Under revision | Ready | Offerable | After the note on non-Windows RPC clients |
| RP-09 | Under revision | Ready, proven live (detection needs an administrator) | Offerable | |
| RP-11 | Under revision | Ready, proven live (final text) | Offerable | |
| RP-16 | Under revision | Ready, proven live | Offerable | With V1-08 (backup default) |
| RP-18 | Under revision | Ready, proven live (the cause needs an administrator) | Offerable | With the result line for a paused or start-pending service (V1-09) |
| RP-34 | Under revision | Ready, proven live | Offerable | |
| RP-35 | Under revision | Ready, proven live | Offerable | With V1-08; extend the risk check (V1-09) |
| RP-06 | Under revision | After change | Under revision | Say that a chosen audit subset is replaced; prove on the CA's own finding |
| RP-25 | Under revision | After change | Under revision | A live run of this build must detect and stamp the fault |
| RP-29 | Under revision | After change (V1-04) | Under revision | Check that the account is the application pool's account |
| RP-05, RP-23, RP-30, RP-31, RP-32, RP-44 | Under revision | Not ready: the cause is never stamped | Under revision (guided steps) | An engine check that confirms the cause |
| RP-43 | Under revision | Not ready: a timeout is a symptom | Under revision (guided steps) | |
| RP-45 | Under revision | Not ready: no detection | Under revision | |
| RP-38, RP-39, RP-40 | Under revision | Ready (removal, typed confirmation) | Under revision | **Hold every new removal entry until V1-01 is closed** |
| RP-41 | Withdrawn | Ready, proven live (removal) | Withdrawn | Close V1-01 and fix V1-12, then an owner decision |
| RP-37 | Withdrawn | After change (V1-02) | Withdrawn | Rebuild and re-prove |
| RP-33 | Withdrawn | Not ready (V1-03) | Withdrawn | Rebuild the proof |
| RP-04 (already Offerable, removal) | Offerable | Can be reached through a forged file (V1-01) | The owner decides whether to hold it until V1-01 is closed | |
| The other 15 Offerable entries | Offerable | Out of scope (proven in earlier sessions) | Offerable | V1-08 for the 13 with a `%TEMP%` backup |

### F4. Good, and must not break

- **The gate:** an entry must be Offerable **and** its cause confirmed by the run. Nothing is offered on a status code or topic alone
  (D23). Proven live for both accounts and for forced states.
- **The chooser:** every script is named by the cause it repairs, and nothing is chosen for the user (D24). Each "Open" button is read
  by UI Automation as its cause.
- **The removal sheet:** no script text, and Copy and Save off, until the CA's name is typed. The phrase names what is retired, never
  the running CA (D25). The box has the focus when the sheet opens, and Enter with the name goes to Copy.
- **The Blocker fix:** a CA that only this computer cannot resolve gets no script and no "retired" (C1).
- **The partial score:** "or lower", "Partial score" and the named unread checks on the Overview, in the report and in the History
  comparison ("not comparable") (D27).
- **Every proven script:** it refuses before a change when its precheck fails, prints its backup and an undo, and says "nothing to do"
  on a healthy target.
- **The window:**
  - the Overview at 1920 x 1080;
  - the ranked causes with read-only checks;
  - the retirement verdict;
  - the chain proof on the Timeline;
  - the palette;
  - the Addresses table with what each step saw;
  - the error page;
  - both themes;
  - plain language for UI Automation;
  - the Overview off the window's thread (the synchronous part of a show is 0.3 ms on the real files).

### F5. Needs a human

- **The owner:**
  - the entry states above (D26), and whether RP-04 stays Offerable while V1-01 is open;
  - a design decision for V1-01: how a results file proves that its confirmed causes come from a run of this product.
- **A normal-user check from a separate standard-account window (D5):** the screens this session saw only from the scheduled task's
  results, that is the hierarchy statuses (V1-25) and the History strip (V1-05).
- **A person with a screen reader** on the fix-script screen, the chooser, the retirement view and Addresses. UI Automation names were
  read here; a screen reader's speech was not heard.
- **Real Windows high contrast, DPI above 100 percent, and focus visibility.** These are not judged from frames.
- **Motion:** the replay and the live map were judged from frames and from keyboard drives only. A person should watch a full live run.
- **The lab:** remove the IIS configuration backups left on `root-ca01` and `cepces01` (V1-14), in an approved batch.

### F6. End state

- **Ledger:** L1 to L11 are all RESTORED, each with its restore check; nothing is injected.
  - The local name-resolution rule of L11 is gone from `web01` (no rule left).
  - E5 made no lab change. It drove the window on a fictional sample under `out\`.
- **Final runs:** both accounts, with the same options as A2.
  - Administrator: 216 findings, exit 3. Normal user: 211 findings, exit 3.
  - Compared with A2 by key, status and code: 0 differences for each account. The lab is as it was at the start.
- **Leftover check:** "clean" at the start, after each suite run and before this Part was written.
- **Repository:** only `docs/VERIFY-1.md`, `docs/ROADMAP.md` and `docs/PROGRESS.md` were changed.
  - Commit `aa1a50c` of this session carries a different noreply author address than the repository's configured one (V1-17). It was
    not rewritten.
  - The scripts and evidence of this session stay private.
