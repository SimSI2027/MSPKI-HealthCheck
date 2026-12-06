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
