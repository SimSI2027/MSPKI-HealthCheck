# VERIFY-1: independent final verification (2026-12-06)

Find and report only: no product code, test, tool, catalog entry, playbook entry or entry state was changed, and nothing was fixed.
Every "Fixed", "proven" and score written by an earlier session was treated as a claim to test. Lab names are replaced with the
generic names of `docs/NAMING.md`; the real-name ledger is kept outside the repository. Lab changes were made only for the proofs of
Parts B and C, one fault at a time, each written down with its restore command before it was made, restored and checked.

Generic names used here: `sub-ca02` (Example-Sub-CA2, the first new sub CA), `root-ca01` (the legacy root CA host, which also runs
Web Enrollment and the Online Responder), `cepces01` (the enrolment web services, reached through the alias
`enroll.corp.example.test`), `web01` (the computer the tool runs on), `CORP\std-user` (the normal account of the scheduled task).

This report is written Part by Part. A Part that is not here yet was not finished when the session ended.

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
