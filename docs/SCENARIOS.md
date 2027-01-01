# Break/fix scenarios for the lab

Status: catalog (session DESIGN-1, 2026-11-29). **Batch 1, steps 1 to 5, ran on 2026-11-29 (session LAB-BATCH-1A, approved by the
owner): results in section 3.0.** Nothing else here has been run. Names are the generic ones of
`docs/NAMING.md`: `dc01`, `root-ca01` (Example-Root-CA), `sub-ca01` (Example-Sub-CA), `ndes01`, `web01` (the computer the tool runs on),
`CORP\pki-admin`, `CORP\std-user`. The plan with the real names of a batch lives outside the repository.

## 1. Rules

1. **A lab server is changed only inside a batch whose written plan the owner approved** (CLAUDE.md, D2). A scenario listed here is not
   an approval. Outside an approved batch the lab is observed only.
2. Every scenario is run as: checkpoint and backups, **inject**, run the product (expected findings), **diagnose** (the product's causes
   against the truth), **fix**, **verify** (run again), **restore** (when the fix was only for the test), **restore check**.
3. A normal-user run is part of "run the product" wherever rights matter. The owner makes it from a non-elevated standard-account
   window; it is never simulated from an admin account (D5).
4. Injects are made by the owner or by an approved session with ordinary admin tools. The product's own code never injects.
5. Risk: **Low** (one host or one AD value, undone by one command, no restart beyond one service), **Medium** (a service restart, a
   forest-wide AD object, or a web server setting), **High** (machine-wide security settings, trust for sign-in, or anything that is not
   put back without a checkpoint).
6. "Checkpoint" names the servers whose virtual-machine checkpoint must exist before the step. AD-only changes are backed up by an
   export of the object instead; `dc01` gets a checkpoint only where said.
7. Every real fault that is repaired keeps a **re-inject recipe**, so detection can be re-tested after the lab is healthy.
8. A fix counts as proven only when all five steps ran and were written into `docs/REMEDIATION-PLAYBOOK.md` with the date.

## 2. The real lab faults: what the read-only investigation found (2026-11-29)

One product run as a Domain Admin plus read-only reads on the lab servers (service state, event logs, registry, IIS configuration, AD,
group membership). Nothing was changed. Evidence with real names is kept outside the repository.

### 2.1 What admin rights added to the run

Compared with the newest standard-user run of the same day (89 findings, exit 4), the Domain Admin run (94 findings, exit 4):

- **Added (7 findings, all for Example-Root-CA):** CA properties read; template list in AD equals the CA's; the Enrollment Services object
  carries every CA certificate; the CA's own base and delta CRL; the AD copy equals the CA's copy for both.
- **Changed:** six findings about Example-Root-CA go from `Referenced` to `Confirmed`. The "refused" finding for the root CA is gone.
- **Not changed:** Example-Sub-CA is still unread (same instant `0x800706BA`); the CA database view is still unavailable (the component is
  not on this client); the CA flags behind ESC6, ESC7 and ESC11 are still not read; the same 1 Fail and 7 Warnings.
- **Looks wrong:** the run tells a Domain Admin that the issuing CA "turned down this account ... not a network or CA outage". It is a CA
  outage (2.2, fault c).

### 2.2 Root cause of each fault

| # | Fault | Root cause | Evidence (read-only) | Confidence | Does the product's diagnosis match? |
|---|---|---|---|---|---|
| a1 | Root CA refuses reads by normal users | The machine-wide DCOM limits on `root-ca01` (access, and launch and activation) have **no entry for the group "Certificate Service DCOM Access"**; Everyone has only local launch and activation. The group itself is correct (it contains Authenticated Users). | The two limit values on `root-ca01` compared with `sub-ca01`, which has both entries; group members; the CA's own COM and CA security are default; admin reads work. Both CA hosts were upgraded in place on 2026-11-21. | High for the mechanism; Medium for how the entry was lost | **No.** Cause ranked first and marked "Observed" (the group lacks Authenticated Users) is false. The true cause is ranked second. Its confirm step names events that do not exist on the host. |
| a2 | Issuing CA refuses reads | **Not a permission.** The CA service on `sub-ca01` is stopped (fault c). A Domain Admin gets the same error. | Service state; `certutil -ping` as admin fails in the same way. | High | **No.** The product says "this account was refused, not a CA outage" (`PERMISSION_DENIED`, Inferred). |
| b | AIA/CDP over LDAP only, both CAs | Root CA: the setup defaults were never changed (LDAP ticked; the HTTP entries exist, unticked). Issuing CA: the CRL list was edited to local file plus one LDAP entry (written without the attribute part). No web publication point was ever set up. | The two URL lists in each CA's configuration. | High | Yes for the root CA ("inherited choice"). The issuing CA is not judged (A5-10). The knowledge text misses the consequence seen in fault c. |
| c | Issuing CA delta CRL overdue | **The CA service on `sub-ca01` has been stopped since the lab was powered on (2026-11-27 23:26 UTC).** At start it could not reach AD (the domain controller had been up for 80 seconds), could not check the revocation of its own CA certificate, because that CRL is published over LDAP only (fault b), and stopped with `0x80092013`. Recovery actions only cover crashes, so it stayed stopped. | Service exit code; CA events 91, 94, 48, 100; Kerberos "service unavailable" events at the same second; boot times of the four servers; next-publish time of the delta CRL (passed), of the base CRL (2026-12-03). | High | **Not detected as a finding** (A5-02). Timeline only. |
| d1 | OCSP responder nothing names | The Online Responder role is installed and running on `root-ca01` but has **no revocation configuration at all**, and no CA lists an OCSP address. Installed, never configured. | Responder configuration key (empty); CA URL lists; role list. | High | Yes ("role installed, URL never added"). Wording "answers" is too kind (A5-20). |
| d2 | Port 443 on the root CA host resets TLS | The HTTPS binding names a certificate (by thumbprint) that **is no longer in the computer store**. | TLS binding of the host against the list of certificates in the store. | High | Yes: cause 1, "the selected certificate was deleted". |
| e | Older issuing CA generation in NTAuth, not in AIA | The issuing CA was installed on 2026-07-09, removed, and installed again with a new key on 2026-07-20. AIA was cleaned a day later; NTAuth was not. | Creation and change dates of the AIA, Enrollment Services and CDP objects; attribute metadata of NTAuth and AIA; the CA's own certificate list holds one certificate. | High (leftover of a reinstall); Medium (who cleaned AIA) | Yes: cause 1. Two sentences overstate (A5-09). |
| f | NDES answers HTTP 500 | **Downstream of c.** NDES is configured for Example-Sub-CA, whose service is stopped. Application pool, service account, both RA certificates and the TLS certificate are fine. | NDES events 8 ("cannot retrieve information about the certification authority") and 2, one pair per request, first on the day after the CA stopped; NDES configuration; IIS log. | High | **No.** All four ranked causes (RA key access, RA expired, service account, IIS rights) are wrong. "Its CA is not running" is not in the list, although the same run failed to read that CA. |
| g | Web Enrollment 403, broken HTTPS; is sign-in over HTTP offered? | `/certsrv` requires SSL, allows Windows sign-in only, with Extended Protection required. Over HTTP the server answers 403.4 (SSL required) **before** any sign-in, so **no sign-in is offered over HTTP**. HTTPS fails because of d2. | IIS access settings; IIS log `403 4`. | High | Yes: cause 1 ("SSL required but no usable HTTPS certificate"), as "most common". |
| h | No PTR records | The DNS server has **no reverse lookup zone for the server subnet** (one exists for another subnet). | Zone list in AD. | High | Partly: five separate Information findings; none says that the zone itself is missing. |
| i | SAN alias with no DNS record | No record of that name exists in the zone (also no tombstone). The certificate was requested by hand with the alias in its SAN. | Zone content in AD; local enrollment event. | High (no record); Medium (never existed) | Yes ("planned alias never added"). |

Also found, outside the nine: the root CA host carries **every** AD CS role service (CA, Web Enrollment, CES, CEP, NDES, Online Responder).
CES, CEP and NDES there require SSL, so they are unusable while HTTPS is broken; the CES address is not published in AD; two leftover
entries of older CES applications remain in the web configuration. The product reports none of them (2.3, PD-6).

### 2.3 Product defects recorded for later sessions (not fixed here)

**Status after session FIX-1 (2026-11-29).** No lab server was changed. "Fixed" below always means **fixed, awaiting independent
verification**: the author of a fix does not certify it; a separate session verifies each item against live faults (re-inject recipes in
§3.0). Every fix has a test that failed on the old behaviour (`tests/Fix1.*.Tests.ps1`).

| Id | Status | Commit | What the product does now |
|---|---|---|---|
| PD-1 | Fixed, awaiting independent verification | `6fff2eb` | A quick 0x800706BA no longer means "this account was turned down". The state of Certificate Services is read on that CA host (read-only, only after the CA read failed): `SERVICE_STOPPED` (Fail, Confirmed), `PERMISSION_DENIED` only when the service is known to run, otherwise `CA_NO_ANSWER` (Warning, cause not known, ranked causes). The sentence "not a network or CA outage" is gone. With `1a95f32` an overdue CRL of the same CA makes "service not running" the first cause, "Most likely" |
| PD-2 | Fixed, awaiting independent verification | `89b6879` | Cause proven in the lab (machine-wide DCOM limits lack the group's entry while the group is intact) is first; nothing is "Most likely / Observed" on the timing or on "another CA answered"; the confirm steps no longer promise DCOM events |
| PD-3 | Fixed, awaiting independent verification | `73bdd9a` | NDES cause "its CA is not available": first and "Most likely" only when that CA was stopped or unread in the same run; both findings carry a "Linked:" evidence line naming the other |
| PD-4 | Fixed, awaiting independent verification | `1a95f32` | `PUBLICATION_OVERDUE` (Warning, Medium) for a base or delta CRL past its next-publish time (grace period) with no newer CRL seen; first cause "the CA service is not running"; Timeline, CA card, report and summary read the finding |
| PD-5 | Fixed, awaiting independent verification | `89b6879` | The LDAP-only text says that a subordinate CA whose own certificate names only LDAP CRL addresses needs a reachable directory to start |
| PD-6 | Fixed in part, awaiting independent verification | `4398c94` | CES and CEP on a CA host whose HTTPS is broken are "could not be tested" (`NOT_TESTED`, one finding per host, coverage Partial), apart from "did not answer". **Open:** trying the standard SCEP path on a proven CA host is an owner decision (D1-WP3); NDES on a CA host that no evidence names is still not looked for |
| PD-7 | Fixed, awaiting independent verification | `53df595` | The DNS server is asked for the reverse zone of the subnet (SOA, DNS only). No zone at /24, /16 and /8: one finding per subnet that says so and names the hosts. Zone exists or no answer: one finding per host as before, nothing claimed about the zone |
| PD-8 | Investigated: not a product fault; wording fixed, awaiting independent verification | `7d1b012` | An independent client gets `HTTP/1.1 500` for the same request; the web server's log records 200 because its status is set before the responder's handler fails (`docs/RESEARCH.md`). The finding says "installed but returns a server error" and that the status is the one received |
| PD-9 | Fixed, awaiting independent verification | `6fff2eb` | The method outcome has the class of the finding (`PermissionDenied`, `ServiceStopped`, `NoAnswer`); the coverage list never shows "Unreachable ... RPC server is unavailable" beside "refused", also for results written before the fix |
| PD-10 | Fixed, awaiting independent verification | `19a90d2` | A certificate in AD that the CA (read in the run) does not list is Historical, confirmed by the CA's list, marked as a leftover of an earlier installation: one NTAuth finding that says so, no second warning, and the CA line counts the CA's own certificates |
| PD-11 | Fixed, awaiting independent verification | `604e64e` | Exit code 5 means "a check could not be completed" (Error, `UNSUPPORTED`, `CA_NO_ANSWER`, `NOT_TESTED`, interrupted). The Intune connector question about another host is skipped by design (`NOT_APPLICABLE`) and no longer makes a run incomplete. Table in REQUIREMENTS §2 |
| PD-12 | Fixed, awaiting independent verification | `89b6879` | The refused-CA advice names the setup flag, the comparison with a working CA host and the repair that worked in the lab (flag reset, service restart), as an action for the owner of the CA host with backup and risk |
| PD-13 | (evidence, no defect) | | The kept baseline runs were the model for the test fixtures; every fixture was rebuilt with generic names |

| Id | Defect | Severity (proposed) |
|---|---|---|
| PD-1 | A stopped CA service is reported as "the CA host turned down this account" (`PERMISSION_DENIED`), even for a Domain Admin, with the sentence "not a network or CA outage". The timing rule (quick `0x800706BA` after TCP 135 answered) cannot tell a stopped service from an access refusal; the refusal topic has no "service not running" cause. Signals a normal user does have: the same CA's CRL is overdue, a service that depends on that CA fails, and the account is an administrator. | High (wrong diagnosis of an outage) |
| PD-2 | For the root CA the cause ranked first and marked "Most likely / Observed" is false; the true cause is second. Its confirm step promises events that are not written. Confirms A5-09. | Medium |
| PD-3 | NDES server error: the cause list has no "the CA that NDES uses is not running or not reachable from the NDES host", and the run does not connect the failing NDES with the CA it could not read. | Medium |
| PD-4 | Overdue CRL publication is not a finding (A5-02). When it is built, its first cause must be "the CA service is not running", tied to PD-1. | High (known) |
| PD-5 | The knowledge text for LDAP-only CDP does not say that a subordinate CA then needs a reachable directory to **start** (its own certificate's revocation check), which turns a slow domain controller at boot into a CA outage. | Low |
| PD-6 | CES, CEP and NDES on a CA host are reported as "not discovered / did not answer" when the real state is "could not be tested: HTTPS on this host is broken"; the standard SCEP path is not tried on a proven CA host. Coverage is therefore overstated. | Medium |
| PD-7 | No-PTR findings: one finding per host; the common cause (no reverse zone) is never stated. | Low |
| PD-8 | The product logged HTTP 500 for the OCSP path while the web server's log recorded 200 for the same request. Not explained; needs a look at how the answer is read. | Low (to investigate) |
| PD-9 | An administrator run still shows the CA read method as "Unreachable" beside a "refused" finding (A5-04). | Medium (known) |
| PD-10 | Found in Batch 1A. Once the issuing CA could be read (its own list holds **one** signing certificate), the leftover certificate in NTAuth was described **worse**, not better: its lifecycle went from "Historical" to "Unknown", the CA line said "2 CA certificate(s)", and a new Warning appeared (`NOT_DISCOVERED`, Inferred: "has 2 CA certificates ... could not tell whether the other one is historical") whose Remediation field is empty. "Published in AD, same CA name, not among the CA's own signing certificates" is the strongest evidence of a leftover and should give one finding (the NTAuth one), not two. | Medium |
| PD-11 | Found in Batch 1A. With no failure left, the run still exits with code 5 ("incomplete: unsupported or error") for both accounts, because the check "does the NDES host run the Intune connector" is always Skipped/`UNSUPPORTED`. Wherever a working NDES host exists the exit code can therefore never be 0, 2 or 3, although nothing the tool can do was left undone. | Medium (automation reads the exit code) |
| PD-12 | Found in Batch 1A (adds to PD-2). The advice for a CA that refuses normal users names neither the confirmed cause (the group's entry is missing from the machine-wide limits **while** the CA's setup flag says its DCOM security was applied, so the CA never repairs it) nor the repair that worked (clear that flag, restart the CA service). It points to events that are not written and to the Component Services dialog only. | Medium |
| PD-13 | Found in Batch 1A (confirms PD-1, PD-3, PD-4 by repair). Starting the one service removed the "refused" finding for **both** accounts and the NDES failure, and the CA published its overdue delta CRL within seconds. None of the three baseline findings pointed at the service. The baseline run folders of both accounts are kept (outside the repository) as the faulty-state evidence for the tests of D1-WP1 and D1-WP2. | (evidence, no new defect) |

**Found in NIGHT-1 (2026-11-30).** Status "Open" unless Part E of that session or session FIX-2 (2026-11-30) fixed it (then "Fixed, awaiting independent verification").

| Id | Defect | Severity | Status |
|---|---|---|---|
| N1-01 | An offline standalone root that is in AD but has issued no CA certificate in the forest and has no Enrollment Services object is never described as such ("trusted root, nothing issued here yet, meant to be offline") | Low (new requirement) | Fixed `9e98adb`, awaiting independent verification |
| N1-02 | One directly read certificate fact carries mixed confidence: validity "Inferred", chain "Referenced", generation "Confirmed" | Low | Fixed `9e98adb`, awaiting independent verification |
| N1-04 | While an issuing CA cannot be read, its "AIA/CDP over LDAP only" warnings disappear (they need its URL lists), so the run shows fewer warnings while the PKI is worse | Low | Fixed `9e98adb`, awaiting independent verification ("design not judged" finding) |
| N1-05 | `CA_SERVICE_STOPPED` ranks "stopped itself at start-up (0x80092013)" first and "Most common" even with no overdue CRL and no boot evidence | Low | Fixed `508f530`, awaiting independent verification (live: first cause right) |
| N1-06 | The no-reverse-zone finding counts a DNS alias (same address as its host) as one more PKI host needing a PTR | Low | Fixed `9e98adb`, awaiting independent verification |
| N1-07 | CES and CEP on a CA host answer 401 on their exact standard paths (installed), yet the summary says "0 answered"; they are installed but not published in AD | Medium | Fixed `a003a62` (owner decision D12), awaiting independent verification (live: both accounts) |
| N1-09 | For a stopped **root** CA the first cause is "could not check the revocation of its own CA certificate", which never happens for a self-signed root | Medium | Fixed `9d53156`, awaiting independent verification |
| N1-10 | CA auditing off (no audit filter) is never reported and is not listed as "not covered by this tool" | Medium | Fixed `c05d007` (owner decision D11), awaiting independent verification (live: admin detects; normal user "needs rights") |
| N1-11 | A current CA certificate missing from NTAuth only gets the generic "never published to AD" topic instead of the NTAuth topic (sign-in impact) | Low | Fixed `524b37b`, awaiting independent verification |
| N1-12 | When the **current** generation is missing from AIA, the NTAuth/AIA topic's first cause speaks of an old generation removed after a renewal | Low | Fixed `508f530`, awaiting independent verification (live: first cause right) |
| N1-13 | One template name without an object on a CA's list makes the CA return that name with an empty OID line; the parser drops empty lines and every later name/OID pair shifts: "22 only in AD, 22 only on the CA", "23 names without an object" instead of 1; the template matrix is corrupted too | **High** | Fixed `9d53156`, awaiting independent verification |
| N1-14 | ESC15 (schema 1 template, enrollee-supplied subject, broad Enroll, no client-auth EKU) gets no finding (A5-12 confirmed live) | Medium | Fixed `c05d007`, awaiting independent verification (live: both accounts, Inferred) |
| N1-15 | NDES answering HTTP 503 (application pool stopped) gets "RA key access" (a 500 cause) as the first cause | Medium | Fixed `9d53156`, awaiting independent verification |
| N1-16 | A proven NDES host whose web site is stopped is reported only as Information "did not answer"; nothing warns that SCEP is down | Medium | Fixed `67056c2`, awaiting independent verification |
| N1-17 | With the NDES RA templates unpublished the working NDES server disappears from the run ("no NDES server found") and the RA-template finding is only Information | Medium | Fixed `606fecf`, awaiting independent verification (live: both accounts) |
| N1-18 | A configured CEP URL whose host does not resolve gets "the web server or pool is stopped" as the first cause | Low | Fixed `524b37b`, awaiting independent verification |
| N1-19 | "Reverse DNS for an address names another host" gets the template-list topic | Medium | Fixed `9d53156`, awaiting independent verification |


**Found in FIX-2 (2026-11-30).**

| Id | Defect | Severity | Status |
|---|---|---|---|
| F2-01 | A referenced OCSP responder is graded Pass from a plain GET of `/ocsp/`, which answers 500 whether the responder works or its service is stopped | Medium | Fixed in BUILD-2 D3 (`61199b7`, `43dc4cb`, `b431e60`; owner decision D15), awaiting independent verification: a real anonymous OCSP request; live: working responder Pass, stopped service Fail with "service stopped" first, both accounts |
| F2-02 | A referenced OCSP responder whose address answers 503 (application pool or site stopped) is graded Pass | Medium | Fixed `01faa88`, awaiting independent verification (live: both accounts) |
| F2-03 | `AD_CA_CERT_NOT_PUBLISHED` ranks "never published (offline root ...)" first also for a subordinate CA whose current certificate was removed from AIA | Low | Fixed in FIX-4 (`a06c0b5`), awaiting independent verification: the root signal matched the word "root" in an evidence line; signals now read the finding's role (subordinate: "removed" first) |

**Found in BUILD-2 (2026-11-30)**, from the runs on the finished two-hierarchy lab (B8: `Example-Root-CA` -> `Example-Sub-CA` and
`Example-Root-CA2` (offline) -> `Example-Sub-CA2`). What the product shows: the summary says "3 Enterprise CA(s) (3 answered), 4 CA
certificate(s)"; the Discovery Map lists the three Enterprise CAs as siblings under the forest and the offline root under "CA certificates
seen only in AD, no CA data"; the CA and template matrix has one column per Enterprise CA and the three new templates are "Published (the
CA confirms)" on `Example-Sub-CA2` only; the template review reports 0 findings for them; the new HTTP publication is checked end to end
(AIA and CDP "HTTP first" Pass, base and delta CRL on the web "serve the same CRL number as the CA", LDAP Pass); both accounts read the
new CA.

| Id | Defect | Severity | Status |
|---|---|---|---|
| B2-01 | Two hierarchies are never shown as such: no view groups each Enterprise CA under its root, nothing counts the trust anchors ("2 hierarchies"), and the offline root sits in a "seen only in AD" group instead of at the top of its own tree. A reader cannot see that `Example-Sub-CA2` belongs to `Example-Root-CA2` without opening chain findings. (New requirement: a hierarchy tree per root, in results.json, the report and the window) | Medium | Fixed in GUI-1 (2026-11-30): `Inventory.Hierarchy` in results.json, the discovery tree grouped per root, the Hierarchy view of the "CAs and templates" page, the Overview cards in hierarchy order; awaiting independent verification. Not yet in report.html (ROADMAP) |
| B2-02 | A healthy CA's map node shows **Skipped** as its headline status, only because the optional NDES-database check was not attempted (the database reader is not installed); a reader sees "Skipped" on the one CA that has no problem | Low | Fixed in GUI-1 (2026-11-30): an optional database read that was not made is no longer a CA's headline status on the map, the CA card or the tree (it is listed as an optional read); awaiting independent verification |
| B2-03 | A CA certificate added to NTAuth minutes earlier gives Warning `PUBLICATION_FAIL` "not in this computer's NTAuth store" with first cause "Group Policy has not applied (a recent join ...)"; the run could tell from the NTAuth object's change time that it is simply not yet copied (it arrives with the next policy refresh) | Low | Fixed in FIX-4 (`13522fb`), awaiting independent verification: the finding says when AD changed the object and a change younger than one policy cycle ranks "published recently, not copied yet" first |
| B2-04 | Matrix column "May auto-enroll" says "3 other account(s) or group(s)" for a template where only the administrator groups (full control) can auto-enroll, which reads as if auto-enrolment were open; the names are hidden | Low | Fixed in FIX-5 B4, awaiting independent verification: the matrix (results.json, CSV, report, window) names the built-in administrator groups; other principals are still only counted (DATA-MODEL "FIX-5 B4") |
| B2-05 | The same CA is named two ways in one run: "Example-Sub-CA2" (CA findings) and its full subject "CN=Example-Sub-CA2, DC=corp, DC=example, DC=test" (CRL targets) | Low | Fixed in FIX-5 B4, awaiting independent verification: CRL findings name the CA by its name; older results keep matching (key rules 2, DATA-MODEL) |
| B2-06 | (Fixed `9640777`, awaiting independent verification) `RETRIEVAL_ORDER` ("Windows clients try 1 failing URL before the one that works") ranks "an old or unreachable URL is still listed before the working HTTP URL" first, also when the failing URL is the HTTP one that just broke and LDAP is the one working; it should point at the failing address's own finding | Medium | Fixed `9640777`, awaiting independent verification (status column corrected in BUILD-3 I2) |
| B2-07 | One missing DNS record of the publication alias gives 14 findings, five of them identical Fails ("does not resolve") for AIA and CDP | Low | Fixed in FIX-5 B4, awaiting independent verification: one Fail per unresolvable host (MergedKeys keep History matching); the reference-review lines are notes |
| B2-08 | (Fixed `6e7f75e`, awaiting independent verification) A CRL or CA certificate served with a wrong Content-Type (`text/plain`) is never reported: the type is read into the evidence and not judged (RFC 5280 and RFC 2585) | Medium | Fixed `6e7f75e`, awaiting independent verification (status column corrected in BUILD-3 I2) |
| B2-09 | (Fixed `9640777`, awaiting independent verification) Delta CRL blocked by IIS double escaping answers 404 (substatus 11), and the HTTP 404 topic has no double-escaping cause (it exists only under HTTP 400), so "never copied" ranks first although the URL ends in `+.crl` and the base CRL in the same folder downloads | Medium | Fixed `9640777`, awaiting independent verification (status column corrected in BUILD-3 I2) |
| B2-10 | For one stopped web site the stale-reference findings rank "the host is switched off" first while the endpoint findings of the same run say "the host answers and refuses" | Low | Fixed in FIX-4 (`a06c0b5`), awaiting independent verification: the host-down signal matched the class name "UnreachableReference"; it now needs a network-reported unreachability, and the stale reference carries the probe's TCP answer |
| B2-11 | (Fixed `6e7f75e`, awaiting independent verification) An HTTP AIA file that is Base64 text instead of DER is accepted silently (RFC 5280 asks for DER) | Low | Fixed `6e7f75e`, awaiting independent verification (status column corrected in BUILD-3 I2) |
| B2-12 | (Fixed `9640777`, awaiting independent verification) `NTAUTH_MISSING` ranks "the CA issues nothing used to sign in, so it needs no NTAuth entry" first although the run knows the CA publishes client-authentication templates | Medium | Fixed `9640777`, awaiting independent verification (status column corrected in BUILD-3 I2) |
**Found in FIX-4 (2026-12-01)**, while every fix script was proven again (section 3.4). Status "Open" unless noted.

| Id | Defect | Severity | Status |
|---|---|---|---|
| F4-01 | While an issuing CA's service is stopped, the Online Responder that this CA names gets Warning `OCSP_UNUSED` "no certificate or CA names it": the CA's URL list was not read, so "not named" is not known (like N1-04) | Low | Fixed in FIX-5 B3, awaiting independent verification: with a CA unread, the responder is Information "whether that CA names it is not known" |
| F4-02 | One stopped Online Responder application pool gives a Fail and a Warning that both say "HTTP 503", plus a stale-reference Warning (like B2-07) | Low | Fixed in FIX-5 B3, awaiting independent verification: the plain-path 503 Warning is dropped when the real OCSP request already reported it; the stale-reference line is a note |
| F4-03 | A CRL served as `text/plain` also raises `RETRIEVAL_ORDER` ("Windows clients try 1 failing URL first"), although the same run says Windows clients still read that CRL | Low | Fixed in FIX-5 B3, awaiting independent verification: a wrong label no longer makes the URL "failing" in the retrieval order |
| F4-04 | "the CA created its newer CRL only 10 minutes ago" for a CRL created a minute earlier: the CA back-dates a CRL's this-update by its clock-skew allowance (10 minutes by default) | Low | Fixed in FIX-5 B3, awaiting independent verification: the message says when the CRL was made (this-update minus the 10-minute clock-skew allowance), and the grace period counts from then |
| F4-05 | An Online Responder that still answers "good" for a revoked certificate (its response cache, playbook RP-25) is never reported: the product asks only about a serial number unique to each run, so it passes while a Windows client accepts the revoked certificate (seen live) | Medium | Fixed in FIX-5 B2, awaiting independent verification: the responder is asked about the most recent revocation on a verified CRL; "good" from its cache is a Fail (High) with the cache first and RP-25 offered; proven live with both accounts (section 3.5) |
| B2-04, B2-05, B2-07 | (from BUILD-2) not changed in FIX-4; fixed in FIX-5 B4 with the History compatibility (DATA-MODEL "Finding identity changes of FIX-5 B4") | Low | Fixed in FIX-5 B4, awaiting independent verification |

Confirmed live in FIX-4 (fixes of earlier sessions, still awaiting independent verification): B2-08 (a wrong content type is reported, both
accounts), B2-09 (a delta CRL refused by IIS double escaping ranks "double escaping" first), F2-01 (a stopped responder service is a Fail
with "service stopped" first, both accounts), N1-07/N1-17/N1-10 behaviour as recorded in section 3.4.

**Found in BUILD-3 (2026-12-01)**, from the runs on the new enrolment web services (`docs/LAB-BUILD.md` §9; what the product showed is in
section 3.6). Status "Open" unless noted.

| Id | Defect | Severity | Status |
|---|---|---|---|
| C3-01 | The two healthy published CES addresses that ask for sign-in (Kerberos: 401 `Negotiate`; client certificate: 403) get the failure topic `CES_CEP_ENDPOINT_FAIL`, whose first cause is "the CES service account is not trusted for constrained delegation ... or its SPN is missing" on an Information finding that is the expected anonymous answer for their published authentication type | Medium (a working service is described with failure causes) | Fixed in BUILD-3 C2, awaiting independent verification |
| C3-02 | An alias with its own A record (same address as its host, PTR naming the host, TLS certificate naming both) gets Warning `CONFIG_MISMATCH` "Reverse DNS names another host", first cause "the address belonged to another server earlier" (like N1-06, for the identity check) | Medium (false Warning on a correct, Microsoft-recommended setup) | Fixed in BUILD-3 C2, awaiting independent verification |
| C3-03 | The policy service (CEP) on the host of a published CES is never found: CEP addresses are looked for only in this computer's policy (which Windows refuses for the forest's own CEP: same policy ID as the AD policy) and as standard paths on CA hosts. The key-based-renewal CEP path (`KeyBasedRenewal_ADPolicyProvider_CEP_Certificate`) is not among the standard paths at all (now tried on CES hosts) | Medium (half of the service is invisible) | Fixed in BUILD-3 C2, awaiting independent verification |
| C3-04 | The three CES findings for one host read the same ("Discovered CES endpoint `<host>` ..."): the message names neither the authentication type (only the evidence does) nor the CA it fronts | Low | Fixed in BUILD-3 C2, awaiting independent verification |
| C3-05 | Nothing reports what makes CES work or fail behind the anonymous answer, although a normal user can read it in AD: which account owns `HTTP/<host>` (none, one, or a duplicate), whether that account is enabled, and whether it may act for clients at the CA it fronts (constrained delegation to `HOST`/`rpcss` of the CA host, with or without protocol transition, or unconstrained). The faults D5 to D7 of Part D would all be invisible | Medium (new requirement) | Fixed in BUILD-3 C2, awaiting independent verification |
| C3-06 | With `-IncludeIssuedCertificates` on a computer without the CA database reader, both accounts get exit code 5 (`UNSUPPORTED` from the CA database read), although REQUIREMENTS §2 says the missing reader does not make a run incomplete and D19 says CA database reads never decide 5 or 6 | Low (automation reads the exit code) | Fixed in BUILD-3 C2 (`8ca9061`), awaiting independent verification |
| C3-07 | The template matrix does not say that a template allows key-based renewal or re-enrolment approved by a valid existing certificate, and the CA-side settings do not show the renew-on-behalf-of flag that key-based renewal needs | Low (requirement) | Fixed, awaiting independent verification (BUILD-4 E4: the template matrix says "key-based renewal allowed" (msPKI-Enrollment-Flag 0x10000, new field KeyBasedRenewal); the CA-side settings evidence names EDITF_ENABLERENEWONBEHALFOF set or not set) |
| C3-08 | Found in Part D (D1): a CES whose application pool is stopped (HTTP 503) got the first cause "the TLS certificate is untrusted": that cause's signal matched the word "TLS" in any evidence line ("TLS trust: trusted") | Medium (wrong first cause) | Fixed in BUILD-3 D1, awaiting independent verification (`tests/Build3.Diagnosis.Tests.ps1`) |
| C3-09 | Found in Part D (D2): with the web site stopped the alias's reverse-DNS Warning (C3-02) came back: the host name the PTR record gives was known to the run only from the TLS certificate, which could no longer be read | Low | Fixed in BUILD-3 D2, awaiting independent verification: a PTR name the run does not know is looked up in DNS only (`Add-MspkiPtrHostIdentity`); live: no Warning with the site stopped |
| C3-10 | Found in Part D (D3): a published CES whose server closes every TLS handshake (no usable certificate) is a Warning per address, although no client can connect; the TLS-layer finding of the host names the cause | Low (status) | Fixed, awaiting independent verification (BUILD-4 E4: a handshake that ends before any server certificate is a Fail, "no client can connect"; an untrusted certificate stays a Warning; unit-tested, not re-injected) |
| C3-11 | Found in Part D (D6): this computer's own enrolment that failed at a CES ("a fault was received from the remote endpoint") ranked "the CA could not be reached over RPC" first | Low | Fixed in BUILD-3 D6, awaiting independent verification (`tests/Build3.Diagnosis.Tests.ps1`) |
| C3-12 | Found in Part D (D8): a published CES address on a retired host (no DNS record) also got "No account holds HTTP/<host>" (Warning, SPN topic), which sends an engineer to register an SPN for a host that is gone | Low | Fixed in BUILD-3 D8, awaiting independent verification: no account verdict for a host that does not resolve (`tests/Build3.CesAccount.Tests.ps1`) |
| C3-13 | Found in Part D (D9): Extended Protection off, "Require SSL" off and an HTTP binding on the CES Kerberos application (Windows sign-in over plain HTTP: the relay exposure behind ESC8) was **missed** by both accounts: only the published https address was asked | High (a missed relay exposure) | Fixed in BUILD-3 D9, awaiting independent verification: the plain-HTTP variant of each published https CES/CEP address is asked once (TCP 80 first, anonymous GET); Windows sign-in or a service answer there is a Warning CONFIG_RISK (topic ESC8); live: both accounts. Extended Protection itself stays invisible to an anonymous request (stated in the evidence) |
| C3-14 | Found in Part D (D10): the cross-forest template taken off its CA's list only moved the count "templates published by no CA" (Information); nothing said that certificates from it can no longer be renewed | Medium | Fixed in BUILD-3 D10, awaiting independent verification: a valid certificate in a personal store of this computer whose template no Enterprise CA publishes is a Warning "cannot be renewed" (topic `LOCAL_CERT_TEMPLATE_UNPUBLISHED`); live: both accounts. Other computers' certificates are visible only through the issued-certificate inventory |
| C3-15 | Found in Part D (D11): **regression** of N1-05 by FIX-5 B4: a stopped sub CA whose issuer's CRL is current ranked "stopped itself at start-up (revocation check)" first again, because the correlation looked for CRL findings under the issuer's full subject while CRL findings now name the CA | Medium | Fixed in BUILD-3 D11, awaiting independent verification: both spellings matched; live: "stopped for maintenance" first, both accounts |
| C3-16 | Found in Part D (D11): with the CA behind a CES stopped, nothing on the CES side said so (its service finding stayed a plain Pass) | Low | Fixed in BUILD-3 D11, awaiting independent verification: a "Linked:" line on the CES service finding and on the CA finding (as for NDES, PD-3) |
| C3-17 | Found in Part D (D12): a CES published for key-based renewal while the CA lacks the renew-on-behalf-of flag (every key-based renewal fails) was **missed**, also with administrator rights (the CA's edit flags are read for ESC6) | Medium | Fixed in BUILD-3 D12, awaiting independent verification: the fifth line of `msPKI-Enrollment-Servers` (key-based renewal) is parsed; with the CA-side settings read, the missing flag is a Warning (topic `CA_KBR_FLAG_MISSING`); live: administrator (a normal user gets "needs rights" for CA-side settings) |
| C3-18 | Found in B8 and D12: a renewal-only CES reads the CA's configuration as its own account and needs Read on the CA (event 8 otherwise); the product does not check that right, and after a CA-side change the CES keeps what it read until its pool restarts | Low (requirement) | Fixed, awaiting independent verification (BUILD-4 E4: the CA security read with the CA-side settings gives the entries with Read; a renewal-only CES account without Read (itself, Everyone, Authenticated Users or a token group) is a Warning, topic CES_ACCOUNT_NO_CA_READ; live: granted through the account itself. The fault was not injected live. Found on the way: the account reader lost objectSid, fixed) |
| C3-19 | Found in Part E (E2/E4, the run on the CA server): the NDES evidence from the CA database asked only for the two standard RA templates and said "0 issued certificates from the NDES templates" on the legacy sub CA, whose valid RA certificates come from copies of them that the same run counts as NDES RA templates | Medium | Fixed in BUILD-3 E4, awaiting independent verification: the copies' OIDs are queried too (`tests/Build3.NdesEvidence.Tests.ps1`) |
| C3-20 | Found in Part F4 (stale-object test): the AIA, CDP, KRA and NTAuth entries of a CA whose host does not resolve were not named as leftovers of that CA (the KRA object even showed Pass, the NTAuth entry only as "missing from the local store", the CDP object as a healthy CRL) | Medium | Fixed in BUILD-3 F4, awaiting independent verification: one review finding per leftover entry ("Leftover kind" in the evidence; topics `CA_LEFTOVER_AIA`, `_CDP`, `_KRA`, `_NTAUTH`, `_ROOT`; NTAuth is a Warning), with owner-run clean-up scripts RP-37 to RP-41 (`tests/Build3.Leftover.Tests.ps1`) |
| C3-21 | Found in Part F4: the Enterprise CA object whose host does not answer got the generic "DNS name does not answer" advice instead of the stale-CA topic | Low | Fixed in BUILD-3 F4, awaiting independent verification: mapped to `STALE_CA_OBJECT` (same test) |
| C3-22 | Found in Part F4: the CA-side settings note for a CA whose host name does not exist blamed remote management (WinRM) | Low | Fixed in BUILD-3 F4, awaiting independent verification: it says the host was not found (same test) |

**Found in BUILD-4 (2026-12-02)**, from the runs before and after NDES moved from `Example-Sub-CA` to `Example-Sub-CA3` (migration stage 1,
`docs/LAB-BUILD.md` §12; both accounts, the administrator with `-IncludeIssuedCertificates`). What the product shows after the move: the
NDES host answers (Pass, both accounts) and its `GetCACert` evidence lists the **new** chain (two RA certificates issued by
`Example-Sub-CA3` from the standard templates, `Example-Sub-CA3`, `Example-Root-CA2`); 219 / 214 findings, exit 3 both, the only other
changes being `Example-Sub-CA3`'s sixth template (`IPSECIntermediateOffline`, published by NDES setup). Status "Open" unless noted.

| Id | Defect | Severity | Status |
|---|---|---|---|
| B4-01 | NDES is never tied to the CA it enrols from. The RA certificates that `GetCACert` returns name their issuer, and that issuer is an Enterprise CA of the run (matched by certificate), yet no finding says "NDES on `ndes01` issues from `Example-Sub-CA3`", and the decommission readiness lists NDES as a dependent service of neither CA: before the move `Example-Sub-CA` was "not ready" without NDES among its reasons, after it `Example-Sub-CA3` is "not ready" without NDES. Retiring a CA that NDES uses is therefore not flagged | Medium (a missing dependency in a retirement verdict) | Fixed, awaiting independent verification (BUILD-4 E4: the NDES finding names the CA that issued its RA certificates and the decommission readiness lists "NDES (SCEP) that issues from this CA"; live, both accounts) |
| B4-02 | Leftover RA templates are not named as such. After the move, the NDES host's RA certificates come from the standard templates on `Example-Sub-CA3`, but the copies `Example-NDES-01`/`-02` are still published on `Example-Sub-CA` with Enroll for `svc-ndes`, and the product still uses them as the discovery evidence for this host ("Enroll on the NDES RA template(s) ... is held by svc-ndes") without saying that the host no longer serves certificates from them | Low | Open |
| B4-03 | The HTTPS certificate of a PKI service (here NDES on `ndes01`, issued by `Example-Sub-CA`, read in the TLS evidence of the same run) is not an item of the issuing CA's decommission readiness; only certificates in this computer's stores are. The same applies to every PKI web endpoint whose TLS certificate the run reads | Medium | Open |
| B4-04 | (a limit, not a defect) The old RA certificates still in the NDES host's store, the template names NDES requests (`MSCEP` registry) and the old device template `Example-NDES-DeviceClient`, still published on `Example-Sub-CA` but no longer used, cannot be seen: the product reads no remote store or registry of a non-CA host (bounded discovery), and the issued-certificate inventory needs the CA database reader, which is not installed on the dev VM (D14). Stated in the run's Skipped findings | - | Recorded |
| B4-05 | Every directory `whenChanged` time is shown shifted by the local UTC offset (5 hours late on an Eastern-time computer): `DirectorySearcher` returns UTC with no time kind and `ConvertTo-MspkiIsoTime` converts it as local time. The NTAuth finding then says "changed more than one policy cycle ago" for a change 27 minutes old and ranks "Group Policy has not applied" first (B2-03 undone outside UTC); template, CA object and container change times are wrong in every view | Medium (wrong time, wrong first cause) | Fixed, awaiting independent verification (BUILD-4 E4) |
| B4-06 | With two domains in the forest, the matrix columns "May enroll" / "May auto-enroll" show "Domain Computers" for a template that grants the `Domain Computers` group of both domains (or of only one): the domain is never named, so the reader cannot tell whose computers may enrol | Low | Open |
| B4-07 | The offline root `Example-Root-CA2` has no decommission-readiness entry: its CA certificate carries no CA name in the inventory, and the readiness lists CAs by name only (BUILD-3 F3 did not notice because the root was never a target) | Low | Open |
| B4-08 | Found in E2 (run on a computer of the second tree): the CES service account, which lives in the root domain, is looked up on the computer's own domain controller; LDAP answers with a referral that is not followed, so the CES account check is `NOT_TESTED` for both accounts (exit 5) with the first cause "HTTPS on the host is broken" | Medium (every run from another domain is incomplete) | Fixed, awaiting independent verification (BUILD-4 E4: unit-tested with a referral; not re-run from the branch domain) |
| B4-09 | Found in E2: for a plain user on a server, the Intune connector check's CIM services query is refused ("Access denied") and becomes `Error/INTERNAL_ERROR`, so a normal user's run is incomplete (exit 5); a refusal is a "needs rights" outcome for an optional local check | Medium (D5, D19) | Fixed, awaiting independent verification (BUILD-4 E4: unit-tested; not re-run from the branch domain) |
| B4-10 | Found in E2: an administrator of the computer and of its own domain, refused on CA hosts of another domain, gets the first cause "the run was made by a normal user (the expected case)" for "needs rights" on CA-side settings | Low | Open |
| B4-11 | Found in E2: a single-label name in a TLS certificate (Pass on a computer of the root domain) is a Warning "does not resolve" on a computer of the second tree, first cause "never added to DNS"; the finding does not say that a short name depends on the computer's DNS suffix search list | Low | Open |
| B4-12 | Found in E3 #1: an Enterprise CA missing from the Cert Publishers group of a domain of the forest is not detected (it cannot publish certificates to that domain's users and computers) | Medium | Fixed, awaiting independent verification (BUILD-4 E4: new Cert Publishers check, graded by templates that publish to AD; live inject, detect, RP-42 fix, verify for both accounts; RP-42 offered) |
| B4-13 | Found in E3 #2: NDES is Pass "answers SCEP requests" while the CA it uses is stopped; nothing ties the NDES host to its CA (GetCACert returns the CA certificate, so the link is available) | Medium | Fixed, awaiting independent verification (BUILD-4 E4: Warning CA_NO_ANSWER, topic NDES_CA_NO_ANSWER; live with CertSvc stopped, both accounts) |
| B4-14 | Found in E3 #3: a live CA whose RPC ports are blocked by a firewall (its host resolves and answers on other ports) is treated as retired: `STALE_CA_OBJECT`, leftover AIA/CDP/KRA objects and a Warning `CA_LEFTOVER_NTAUTH`, which offer the removal scripts RP-37 to RP-41 for a CA that is in use | High | Fixed, awaiting independent verification (BUILD-4 E4: a CA whose host resolves but does not answer is never judged a leftover; residual: the RP-37 to RP-41 removal scripts' own safety check tests TCP 135 only) |
| B4-15 | Found in E3 #5: the template NDES asks for is unpublished from its CA and nothing is reported; the product never reads which templates NDES uses | Medium | Open |
| B4-16 | Found in E3 #6: a name that this computer cannot resolve but the domain's DNS server answers gets the first cause "the record was never created"; the product does not compare with the domain's DNS server | Medium | Open |
| B4-17 | Found in E3 #7: a member (here a CA host) that follows a manual time source instead of the domain hierarchy is not detected; the product has no time-source check | Low (until the clock drifts) | Open |

**Found in TRUST-FW (2026-12-05)**, from one administrator and one normal-user run (exit 3 both; 219 / 214 findings) while the router
still let only `dc01` reach the trusted outside forest (`docs/LAB-BUILD.md` §13; the router rules were designed but not applied in that
session) (applied and proven later the same day, `docs/LAB-BUILD.md` §13.9). The product's whole view of the trust is one evidence line, "Trust (Forest): partner.example.test Forest Inbound", the same
before and after; it never contacts the other forest (correct, rule 4).

| Id | Defect | Severity | Status |
|---|---|---|---|
| TF-01 | The forest-trust evidence names only the partner's root domain. This forest's own trusted domain object holds the partner forest's namespaces (`msDS-TrustForestTrustInfo`): here two trees, `partner.example.test` and `partner2.example.test`. A PKI that enrols clients of the partner forest (the cross-forest CES, §9 of LAB-BUILD) serves both trees, and the second one is never named | Low | Fixed in FIX-6, awaiting final verification: the trust line names every namespace of the partner forest (TopLevelNames of this forest's own trust object; no contact with the partner); checked live, read-only (`tests/Fix6.Trusts.Tests.ps1`) |
| TF-02 | The trust's Kerberos encryption setting is not reported: `msDS-SupportedEncryptionTypes` is not set on the trusted domain object, so the encryption of referral tickets rests on domain controller defaults that Microsoft is changing while it retires RC4 (measured: AES-256 on 2026-12-05) | Low (security posture; outside the PKI core) | Fixed in FIX-6, awaiting final verification: the trust line gives the encryption types, or says they are not set and the domain controllers' defaults apply (0 and empty alike); read on the trust objects of this domain only; checked live |
| TF-03 | Nothing says the forest trust cannot be used from this computer: a domain controller of the partner forest cannot be located (`ERROR_NO_SUCH_DOMAIN`) and the second tree's DNS server cannot resolve the partner's zones. Checking it would send a DC-locator ping (anonymous CLDAP, no bind) to hosts of another forest | Low | Open (owner decision: contact with another forest's hosts, rule 4) |
| TF-04 | "Forest mode: Unknown" (same symptom as A6A-31). Root cause measured: the .NET Framework `Forest.ForestMode` enum has no member for functional level 10 (Windows Server 2025) and returns `Unknown`; `ForestModeLevel` (and `msDS-Behavior-Version` on the Partitions container) give 10 | Low | Fixed in FIX-6, awaiting final verification: "Windows Server 2025 (functional level 10)" from `ForestModeLevel` when the enum says Unknown; checked live |
| TF-05 | (a limit, not a defect) Whether clients of the partner forest can reach this forest's enrolment address (HTTPS) and CRL/AIA web addresses depends on the router's rules toward this forest; the product runs inside this forest and cannot see it. The CES "user name and password" endpoint answers from here | - | Recorded |

**BUILD-4 E4: why the other BUILD-4 defects stay Open.** B4-16 needs a DNS question sent straight to the domain's DNS server; `Resolve-DnsName -Server` obeys the computer's name-resolution policy (NRPT), so it would see the same wrong answer, and a raw DNS query is a new kind of network probe (owner decision). B4-15 needs the NDES registry on the NDES host and B4-17 the time settings of each CA host: remote reads with administrator rights that the product does not make yet (a D11-style owner decision). B4-02, B4-03, B4-06, B4-07, B4-10 and B4-11 are Low or report-only and were left for the next build to keep E4 to the defects that change a verdict.

## 3. Batch 1: repair the real lab faults (safest first)

Order and exact commands: the private plan. Each scenario lists the re-inject recipe that brings the fault back afterwards.

### 3.0 Results of Batch 1A (2026-11-29 local; 00:39 to 00:49 UTC on 2026-11-30)

Approved by the owner: plan steps 1 (with the delayed start), 2, 3, 4 and 5, in that order. Steps 6, 7 and 8 were **not** approved and
were not started. Checkpoints of all lab servers existed. Each step: backup taken and read back, change exactly as planned, direct check
on the server, product run as `CORP\pki-admin` and as `CORP\std-user` (a real non-elevated run of that account, `IsAdmin` false in
`results.json`). No product file was changed. Product commit `bf1879c`. Log, backups and run folders with real names: outside the repository.

| Step | Scenario | Result | Verification on the server | In the product (both accounts unless said) |
|---|---|---|---|---|
| 1 | S-01 | **Done, verified** | Service Running, event 26; `certutil -ping` answers; delta CRL number +1 in AD 16 s after the start (published by the CA itself); base CRL was not due, so a new base and delta were published by hand (`certutil -CRL`), both in AD; NDES GetCACaps and GetCACert answer 200 with no change on `ndes01` | "Refused" for Example-Sub-CA gone; NDES Fail gone; CA read (14 more Pass). New, correct: AIA and CDP LDAP-only warnings for Example-Sub-CA (fault b is now judged for it). New, wrong: PD-10. Standard user still refused by the root CA (expected) |
| 1b | S-01 | **Applied**; effect unproven | `sc.exe qc` shows `AUTO_START (DELAYED)` | n/a (shows only at the next cold start) |
| 2 | S-07 | **Done, verified** | Zone exists (directory-integrated, forest scope, secure updates); five PTR lookups answer | The five no-PTR findings are gone |
| 3 | S-08 | **Done, verified** (option: add the alias) | The alias resolves to `web01` and its address | `DNS_FAIL` warning and identity note gone; new Pass "every DNS name in the certificate resolves" |
| 4 | S-06 | **Done, verified** | NTAuth holds two values (current Example-Sub-CA certificate, root); the leftover is saved as a file | `CONFIG_MISMATCH` warning gone; PD-10's warning gone; new Pass "every CA certificate in NTAuth ... is also in AIA"; each CA shows one certificate |
| 5 | S-02 | **Done, verified** (flag method only) | Both machine-wide limits now carry the group's entries, equal to `sub-ca01`; the setup flag is set again; CA service Running | Standard user: "refused" for Example-Root-CA gone, the CA is read (6 more Pass). Administrator: unchanged |
| 6, 7, 8 | S-05, S-04, S-09, S-03 | **Not approved, not started** | | Their seven warnings remain (below) |

Nothing was restored; no step failed. One deviation from the plan's text: in step 4 the plan's guard line stopped the script before any
change (it counted the bytes of the one matching value); the matches were then counted one by one and the same single value was removed.
In step 5 the plan's caution "the flag method may do nothing" was wrong: it had read the per-CA value; the service-level value had the flag set.

**Findings before and after**

| Run | Administrator | Standard user |
|---|---|---|
| Baseline | 94: Fail 1, Warning 7, Skipped 3, Pass 36; exit 4 | 89: Fail 1, Warning 7, Skipped 4, Pass 30; exit 4 |
| After step 1 | 110: Fail 0, Warning 10, Skipped 3, Pass 50; exit 5 | 105: Fail 0, Warning 10, Skipped 4, Pass 44; exit 6 |
| After steps 2 to 4 | 100: Fail 0, Warning 7, Skipped 3, Pass 49; exit 5 | 95: Fail 0, Warning 7, Skipped 4, Pass 43; exit 6 |
| After step 5 | 100: Fail 0, Warning 7, Skipped 3, Pass 49; exit 5 | 100: Fail 0, Warning 7, Skipped 3, Pass 49; exit 5 |

After step 5 both accounts get the same 100 findings. Faults of section 2.2 now cleared in the tool: a1, a2, c (it never was a
finding), e, f, h, i. Not cleared, because their steps were not approved: b (four warnings: AIA and CDP over LDAP only, both CAs), d1
(OCSP responder nothing names), d2 (port 443 resets TLS), g (Web Enrollment not usable). The three Skipped are two "CA database reader
not installed on this computer" and the Intune connector check (PD-11). Nothing that should have changed stayed unchanged.

**Re-inject recipes after the repair (all untested: nothing was re-injected in this batch)**

| Scenario | Recipe | What to expect | Tested |
|---|---|---|---|
| S-01 | On `sub-ca01`: `Stop-Service CertSvc`. | CA read fails for every account, NDES answers 500 on the next request. The "overdue CRL" part needs the delta CRL's next-publish time to pass (now two weeks away), or a shortened delta period first. | No |
| S-01 (start type) | On `sub-ca01`: `sc.exe config CertSvc start= auto`. | Only visible at a cold start of the whole lab. | No |
| S-07 | On `dc01`: remove the reverse zone of the server subnet. | Five `NOT_CONFIGURED` findings. | No |
| S-08 | On `dc01`: remove the alias record. | `DNS_FAIL` warning and identity note (clients cache the old answer for a while). | No |
| S-06 | Publish the saved leftover certificate to NTAuth again (`certutil -dspublish -f <file> NTAuthCA`). | `CONFIG_MISMATCH` warning; with the CA readable also PD-10's second warning. | No |
| S-02 | On `root-ca01`: import the saved export of the machine-wide COM settings (the faulty values), restart the CA service. The setup flag stays set, so the CA does not repair it by itself. | Standard user refused (`PERMISSION_DENIED`); administrator reads. | No |

### 3.1 NIGHT-1 (2026-11-30, unattended, owner-approved): results per scenario

Each scenario: write-ahead ledger with the restore commands, backup read back, inject, direct check on the server, product run as
`CORP\std-user` (real non-elevated run, `IsAdmin` false) and as `CORP\pki-admin`, fix by a tested script (`docs/REMEDIATION-PLAYBOOK.md`,
"Tested fix scripts"), verify on the server and with both runs, rollback where it differs from the inject, restore check (the run must
equal the baseline apart from time-moving values). Baseline (D1): both accounts 108 findings, Warning 7, exit 5, identical.

**D1: re-inject of the Batch 1A repairs, checking the FIX-1 changes against live faults**

| Scenario | Detected (std / admin) | Code, confidence | First cause right? | Advice leads to the fix? | Fix script | Rollback | Restore check |
|---|---|---|---|---|---|---|---|
| S-01 issuing CA service stopped | yes / yes | `SERVICE_STOPPED` Fail, Confirmed (PD-1 holds, also for the standard user) | Partly: "stopped itself at start-up (0x80092013)" is ranked first although the CRLs were not overdue (N1-05) | Yes | RP-01 OK | = inject | equal |
| S-02 root CA host DCOM limits | std yes; admin reads (correct) | `PERMISSION_DENIED` Skipped, Inferred | Yes (PD-2 and PD-12 hold) | Yes | RP-05 OK | proven: `reg import` of the script's backup, refused again | equal |
| S-06 NTAuth leftover | yes / yes | `CONFIG_MISMATCH` Warning, Confirmed: one finding (PD-10 holds) plus a correct "not yet in this computer's NTAuth store" | Yes | Yes | RP-04 OK (after a script bug, no change made) | = inject | equal |
| S-07 reverse zone removed | yes / yes | `NOT_CONFIGURED` Information, Confirmed: one finding for the subnet (PD-7 holds) | Yes | Yes | RP-02 OK | = inject | equal |
| S-08 alias record removed | yes / yes | `DNS_FAIL` Warning, Confirmed | Yes ("planned alias never added"; here deleted) | Yes | RP-03 OK | = inject | equal |

Also seen: with the issuing CA stopped, NDES kept answering GetCACaps and GetCACert with 200 (it serves cached CA data), so no NDES
finding is right; the CA's "LDAP only" warnings disappear while it cannot be read (N1-04).
**D2: approved repair of the HTTPS binding on `root-ca01` (kept repaired)**

A web server certificate for the host was requested on the host itself (key not exportable), issued through the default `WebServer`
template of `Example-Sub-CA`, accepted on the host and bound to port 443 (IIS configuration and the old binding backed up first).
Product afterwards (both accounts identical, 107 findings, Warning 5, exit 3; this is the baseline for D3 onwards): the TLS reset
warning, "Web Enrollment installed but not usable" and "CES/CEP could not be tested" are gone; Web Enrollment "answers"
(HTTP 403.4 over plain HTTP before any sign-in, Windows sign-in over HTTPS: no ESC8 exposure); a new Pass for the served
certificate's names. **New defect N1-07:** CES and CEP now answer 401 on their exact standard paths, yet the summary says
"0 answered" (they are installed, not published in AD).

**D3: CA configuration**

| Scenario | Detected (std / admin) | Code, confidence | First cause right? | Advice leads to the fix? | Fix script | Rollback | Restore check |
|---|---|---|---|---|---|---|---|
| Root CA service stopped | yes / yes | `SERVICE_STOPPED` Fail, Confirmed | **No**: own-certificate revocation at start-up, impossible for a root (N1-09) | Yes | RP-01 | = inject | equal |
| CA auditing off (the real state of both legacy CAs) | **missed / missed** | none; not listed as "not covered" either (N1-10) | - | - | RP-06 | proven | equal |
| ESC6 flag | missed / missed (expected: CA-side, listed as not covered) | - | - | - | RP-07 | = inject | equal |
| ESC11 encryption not enforced | missed / missed (expected, same) | - | - | - | RP-08 | = inject | equal |
| ESC7: empty test group with Manage CA | missed / missed (expected, same) | - | - | - | RP-09 | proven | equal |
| Issuing CA certificate missing from NTAuth | yes / yes | `NOT_DISCOVERED` Warning, Confirmed | Partly: generic topic (N1-11) | Yes | RP-10 | = inject | equal |
| Issuing CA certificate missing from AIA (AD refuses an empty value: the object held only the older generation) | yes / yes | `NOT_DISCOVERED` + `CONFIG_MISMATCH` + local store, Confirmed | Partly: NTAuth/AIA topic speaks of an old generation (N1-12) | Yes | RP-11 | = inject | equal |
| Template name on the CA list without an object | yes / yes, **wrong scale** | "23 names without an object", "22 only in AD, 22 only on the CA" | **No**: parser defect (N1-13, High) | Partly | RP-12 | = inject | equal |
| Stale delta CRL written back to AD | yes / yes | `STALE_DATA` Warning, Confirmed (twice, two URL spellings) | Plausible (replication first; here a write-back) | Yes | RP-13 | = inject | equal |
**D4: templates (new test templates only, published on `Example-Sub-CA` only during the test, then unpublished and deleted; no certificate was requested)**

| Scenario | Detected (std / admin) | Code | First cause right? | Fix | Rollback | Restore check |
|---|---|---|---|---|---|---|
| ESC1 | yes / yes | `CONFIG_RISK` Fail, Referenced | Yes | RP-14 (broad rights removed) | proven (saved SDDL back: finding back) | equal |
| ESC2 (Any Purpose) | yes / yes | `CONFIG_RISK` Fail | Yes | RP-14 | - | equal |
| ESC3 (request agent, broad Enroll; schema 1 templates accept agents) | yes / yes | `CONFIG_RISK` Fail | Yes | RP-14 | - | equal |
| ESC4 (Domain Users write) | yes / yes | `CONFIG_RISK` Fail | Yes | RP-14 | - | equal |
| ESC9 (no security extension) | yes / yes | `CONFIG_RISK` Warning (review) | Yes | RP-14 | - | equal |
| ESC13 (issuance policy linked to an empty universal test group) | yes / yes | `CONFIG_RISK` Warning | Yes | RP-14 | - | equal after the OID object and group were deleted |
| ESC15, schema 1 copy with client authentication | yes / yes, as ESC1 | `CONFIG_RISK` Fail | ESC1 is true; ESC15 is not named | RP-14 | - | equal |
| ESC15, schema 1, server authentication only | **missed / missed** (A5-12 confirmed live, N1-14) | - | - | not run | - | equal |
**D5: web and NDES**

| Scenario | Detected (std / admin) | Code | First cause right? | Fix | Restore check |
|---|---|---|---|---|---|
| NDES (SCEP) application pool stopped on `ndes01` | yes / yes | `SERVICE_FAILING` Fail, Inferred (HTTP 503) | **No**: RA key access first, which gives 500 (N1-15) | RP-15 | equal |
| NDES service account removed from IIS_IUSRS, pool recycled | not testable: SCEP kept answering 200 | - | - | restored by hand | server equal |
| Web site stopped on `ndes01` | **weak**: one Information "did not answer" for a proven NDES host (N1-16) | `TIMEOUT` Information | - | RP-15 | equal |
| ESC8: "Require SSL" cleared on /certsrv (Windows sign-in over HTTP) | yes / yes | `CONFIG_RISK` Warning, Inferred | Yes | RP-16 | equal |
| Duplicate SPN on a test account | **blocked**: the domain controller refuses duplicate SPNs (its uniqueness check); not bypassed | - | - | test account deleted | - |
| New HTTP publishing point (alias removed, 404, wrong MIME type) | **skipped**: nothing the tool may read names those addresses yet (only the offline root's own configuration), so bounded discovery never probes them; testable once the new issuing CA certificate exists | - | - | - | - |
**D6: other scenarios, safest first**

| Scenario | Detected (std / admin) | Code | First cause right? | Fix | Restore check |
|---|---|---|---|---|---|
| S-71 risky (ESC1) test template, not published | yes / yes | `CONFIG_RISK` Warning, "[Unpublished]", one step lower | Yes | template deleted | equal |
| S-44 NDES RA templates removed from `Example-Sub-CA`'s list | **partly**: an Information only, and the working NDES server disappears from the run (N1-17) | `NOT_CONFIGURED` Information | - | RP-17 | equal |
| S-49 enrollment policy (CEP) entry on `web01` for a host with no DNS record | yes / yes | `DNS_FAIL` Fail + stale reference Warning | Partly: CEP topic says "pool stopped" (N1-18) | entry removed | equal |
| S-81 PTR of a PKI host names another host | yes / yes | `CONFIG_MISMATCH` Warning, Confirmed | **No**: template-list topic (N1-19) | record restored | equal |

**Not run tonight (reasons):** S-03 and HTTP AIA/CDP on the legacy CAs, S-04, S-09 (excluded by the owner or attended decisions);
S-20 to S-22, S-24 to S-30 beyond those above (time-boxed; S-21/22 need waiting); S-40/41 (no configured responder); S-43 (RA key ACLs,
High; the service-account variant above had no effect); S-45 (an open admin page creates a challenge password); S-47, S-48, S-50;
batch 5 client scenarios and S-83 clock (excluded); batch 6 (needs the owner present).
### 3.2 FIX-2 (2026-11-30, unattended, owner-approved): re-injects for the fixed detections

Same procedure as NIGHT-1 (write-ahead ledger, one fault at a time, backup, inject, direct check, runs as `CORP\std-user` and
`CORP\pki-admin`, fix by the tested script, restore check against the baseline). Baseline after the FIX-2 code: administrator 112
findings (Warning 7, exit 3), standard user 109 (two "needs rights", exit 6); with B3 one more Information each.

| Scenario | NIGHT-1 | FIX-2 (std / admin) | First cause | Fix | Restore |
|---|---|---|---|---|---|
| CA auditing off (real state of both legacy CAs) | missed | needs rights / **detected**, Warning `NOT_CONFIGURED` per CA | "never turned on", Most likely (filter read as empty) | RP-06, then rolled back to the baseline | equal |
| ESC6 flag on `Example-Sub-CA` | missed | needs rights / **detected**, Fail High, Confirmed | right (topic ESC6) | RP-07 | equal |
| ESC11 encryption not enforced | missed | needs rights / **detected**, Warning High | right (topic ESC11) | RP-08 | equal |
| ESC7 test group with Manage CA | missed | needs rights / **detected**, Warning ReviewRequired | "test or leftover entry" (test-like name) | RP-09; group deleted | equal |
| ESC15 test template (schema 1, server authentication) | missed | **detected / detected**, Warning, Inferred | right (topic ESC15) | RP-14; template deleted | equal |
| S-44 NDES RA templates unpublished | partly (NDES server lost) | **Warning naming the NDES server / same**; NDES server kept | "unpublished after setup", Most likely | RP-17 | equal |
| Web site stopped on `ndes01` | weak (Information) | **Warning "SCEP is not reachable" / same** | site or IIS stopped (Most common) | RP-15 | equal |
| S-01 issuing CA service stopped | partly (N1-05) | detected / detected | **right**: stopped for maintenance; start-up revocation steps down (root CRL current) | RP-01 | equal |
| Current issuing CA certificate out of AIA | partly (N1-12) | detected | **right**: "current certificate never published or removed", Most likely | RP-11 | equal |
| CES/CEP on `root-ca01` answering 401 (real state) | "0 answered" (N1-07) | **found and answering, sign-in required / same** | installed, not published | none (decision for the owner) | n/a |

**Scoreboard (the 29 NIGHT-1 scenarios)**

| | NIGHT-1 | after FIX-2 |
|---|---|---|
| Detected by both accounts | 22 | 25 |
| Detected as administrator; the normal user is told "needs rights" | 0 | 4 (auditing, ESC6, ESC7, ESC11) |
| Weak or partial | 2 | 0 |
| Missed | 5 | 0 |
| First cause right (live) | 14 | 14 + 9 re-run live in FIX-2, all right; N1-09/11/15/16/18/19 fixed in NIGHT-1 E1 and not re-run live |
| Fix scripts proven | 17 | 17 (all re-used; see C3 for the OCSP ones) |

Not changed, because the run has no evidence that separates the causes: the stale delta CRL written back (replication ranks first,
"plausible") and the deleted alias (the text says "never added"). The duplicate SPN (refused by the DC) and the NDES service-account
rights (no effect) stay not testable.

**Part C (FIX-2): OCSP on the legacy issuing CA.** The responder on `root-ca01` was configured for `Example-Sub-CA` (`docs/LAB-BUILD.md`
section 6); it answers OCSP for new certificates. Scenarios (procedure as above; base = the run after the build):

| Scenario | Detected (std / admin) | First cause | Fix script | Rollback | Restore |
|---|---|---|---|---|---|
| S-40 Online Responder service stopped | **missed / missed**: a plain request to `/ocsp/` answers 500 whether the responder works or not, and the referenced responder was graded Pass (F2-01; since the fix it is no longer called healthy, but a stopped service is still not detectable without a real OCSP request) | - | `Fix-OcspService.ps1` (RP-18) | = inject | equal |
| Responder address not reachable: application pool stopped (HTTP 503) | **missed / missed**, then fixed (F2-02): Warning `SERVICE_FAILING` High, topic `OCSP_UNAVAILABLE`, both accounts | pool stopped (Most common) | `Fix-OcspAppPool.ps1` (RP-19) | = inject | equal |
| Signing certificate missing or unusable | **blocked**: the responder's auto-enrolled signing certificate is not in any computer certificate store and its service store could not be opened with in-box means in the time box; nothing was changed | - | candidate only | - | - |

Lab observation, explained in BUILD-2 D1: after the test certificate was revoked (both CRLs in AD list it), the responder kept answering
"good" for at least ten minutes, through two service restarts and a chain-cache resync. Cause (proven): the responder's response cache in
its IIS worker keeps signed answers until their next update; a service restart does not clear it, an application pool recycle does (RP-25).

### S-01 Issuing CA service stopped (faults a2, c, f)
- **Inject (re-inject recipe):** on `sub-ca01`: `Stop-Service CertSvc`. For the overdue-CRL part, wait until the delta CRL's
  next-publish time has passed (or first shorten the delta period, restart, publish, then stop). Variant to prove later: block the
  directory from `sub-ca01` at boot so the service fails by itself with `0x80092013`.
- **Expected findings:** CA read fails (today: "refused", wrong, PD-1); delta CRL overdue (today: Timeline only, PD-4); NDES
  `SERVICE_FAILING`; after the base CRL's next update: `OBJECT_EXPIRED`.
- **Diagnose:** service state on the CA host; CA events 100, 48, 91; NDES events 8 and 2.
- **Fix:** start the service. Then decide the boot-order hardening (delayed automatic start, or HTTP CDP from S-03).
- **Verify:** `certutil -ping` works; a new delta CRL (higher number) is in AD within minutes; NDES answers GetCACaps with 200; run the
  product as admin and as a standard user.
- **Restore / restore check:** not needed (it is a repair). For a test cycle: stop the service again; the three findings come back.
- **Rights:** local administrator on `sub-ca01`. **Risk:** Low. **Restart:** none (service start). **Checkpoint:** `sub-ca01`.

### S-02 Root CA host refuses non-admin DCOM (fault a1)
- **Inject (re-inject recipe):** write back the two machine-wide limit values saved before the repair (they are the faulty state).
- **Expected findings:** standard user: CA read refused (`PERMISSION_DENIED`, Inferred); admin: CA read works.
- **Diagnose:** compare the two limit values with a healthy CA host; group members.
- **Fix:** give "Certificate Service DCOM Access" Local and Remote Access, and Local and Remote Launch and Activation, in the machine
  limits (Component Services, "Edit Limits"), or the documented `SetupStatus` flag reset followed by a CA service restart.
- **Verify:** the owner's standard-user run reads the root CA; `certutil -ping` as the standard user.
- **Restore / restore check:** import the saved values; the standard user is refused again.
- **Rights:** local administrator on `root-ca01`. **Risk:** High (machine-wide COM security on a CA). **Restart:** CA service restart
  for the flag method; possibly none for the dialog method (to be measured). **Checkpoint:** `root-ca01`.

### S-03 AIA and CDP over LDAP only (fault b)
- **Inject (re-inject recipe):** restore the saved URL lists (LDAP only) on the CA, restart the CA service, publish a CRL.
- **Expected findings:** `CONFIG_RISK` Warning for AIA and for CDP, per CA (issuing CA only once it can be read).
- **Diagnose:** the CA's two URL lists.
- **Fix:** create a web publication point (alias `pki`, a web folder, the files copied there), add HTTP entries to both lists on both
  CAs, restart each CA service, publish CRLs. Certificates already issued keep the old addresses; the issuing CA's own certificate
  keeps its LDAP-only CDP until it is renewed (S-90, not in this batch).
- **Verify:** the product downloads CRL and CA certificate over HTTP; a newly issued test certificate carries both addresses.
- **Restore / restore check:** as the re-inject; the warnings return.
- **Rights:** CA administrator and local administrator on both CA hosts; DNS and web server rights. **Risk:** Medium to High (CA
  extensions, two restarts). **Restart:** both CA services. **Checkpoint:** `root-ca01`, `sub-ca01`, the web host.

### S-04 OCSP responder installed, never configured (fault d1)
- **Inject (re-inject recipe):** install the Online Responder role service and configure nothing.
- **Expected findings:** `CONFIG_MISMATCH` Warning (responder that nothing names).
- **Diagnose:** responder has no revocation configuration; no CA lists an OCSP address.
- **Fix (a decision):** remove the role service (simplest), or configure it fully (signing template, revocation configuration, OCSP
  address in the CA's AIA list, CA restart).
- **Verify:** the finding is gone; with the second option, the product reaches a responder that a certificate names.
- **Restore / restore check:** reinstall the role without configuring it; the warning returns.
- **Rights:** local administrator on `root-ca01` (and CA administrator for the second option). **Risk:** Medium.
  **Restart:** role removal may ask for a restart of the host. **Checkpoint:** `root-ca01` (role removal is not undone otherwise).

### S-05 HTTPS binding names a missing certificate; Web Enrollment unusable (faults d2, g)
- **Inject (re-inject recipe):** bind port 443 to a temporary certificate, then delete that certificate from the store; the binding
  stays and every handshake is reset.
- **Expected findings:** `TLS_HANDSHAKE_FAIL` Warning on port 443; Web Enrollment `HTTP_401_403` "installed but not usable".
- **Diagnose:** TLS binding against the certificates in the computer store; IIS log sub-status 403.4.
- **Fix (a decision):** remove the web roles a root CA should not carry (S-09) and the binding; or enroll a web server certificate and
  bind it. Keep "require SSL" and Extended Protection.
- **Verify:** port 443 either closed or serving a trusted certificate with the right name; the two findings are gone or pass.
- **Restore / restore check:** restore the saved web configuration; the reset returns.
- **Rights:** local administrator on `root-ca01`; enrollment rights for a certificate. **Risk:** Medium. **Restart:** none (a site
  restart at most). **Checkpoint:** `root-ca01`.

### S-06 Leftover CA certificate in NTAuth (fault e)
- **Inject (re-inject recipe):** publish the saved old certificate to NTAuth again.
- **Expected findings:** `CONFIG_MISMATCH` Warning (generation in NTAuth, not in AIA); cause "earlier installation".
- **Diagnose:** the CA's own certificate list does not hold it; object dates.
- **Fix:** remove that one certificate from NTAuth (keep a copy of it first).
- **Verify:** the finding is gone; NTAuth holds the two current CA certificates; sign-in with certificates still works.
- **Restore / restore check:** as the re-inject; the warning returns.
- **Rights:** Enterprise Admins. **Risk:** Medium (forest-wide trust object; here a certificate no CA uses). **Restart:** none
  (computers pick it up at their next policy refresh). **Checkpoint:** none; export of the object.

### S-07 No reverse lookup zone (fault h)
- **Inject (re-inject recipe):** delete the reverse zone (or only the PTR records).
- **Expected findings:** `NOT_CONFIGURED` Information per host.
- **Fix:** create the reverse zone for the server subnet and the PTR records of the PKI hosts.
- **Verify:** the five findings are gone; `Resolve-DnsName <address> -Type PTR` answers.
- **Rights:** DNS administrator. **Risk:** Low (additive). **Restart:** none. **Checkpoint:** none; the zone can be removed.

### S-08 SAN alias with no DNS record (fault i)
- **Inject (re-inject recipe):** delete the alias record.
- **Expected findings:** `DNS_FAIL` Warning on the alias; identity note.
- **Fix (a decision):** add the alias (CNAME to `web01`), or reissue the certificate without it.
- **Verify:** the finding is gone; the alias resolves.
- **Rights:** DNS administrator. **Risk:** Low. **Restart:** none. **Checkpoint:** none.

### S-09 Enrollment roles on the root CA host (found in the investigation)
- **Inject:** not applicable (existing state). Re-inject after removal: install CES, CEP and NDES role services on the CA host again.
- **Expected findings:** today none (PD-6). After PD-6: "installed, could not be tested" or a failing service.
- **Fix (a decision):** remove CES, CEP, NDES and Web Enrollment from the root CA host, and the leftover web entries; or repair HTTPS
  (S-05) and publish the CES address.
- **Verify:** role list; the product's services page.
- **Rights:** local administrator, Enterprise Admins for role changes. **Risk:** Medium to High. **Restart:** possible.
  **Checkpoint:** `root-ca01` (not undone otherwise).

### 3.3 BUILD-2 (2026-11-30, unattended, owner-approved): the new sub CA and its HTTP publication point

Same procedure as NIGHT-1 (write-ahead ledger, one fault at a time, backup, inject, direct check, runs as `CORP\std-user` and
`CORP\pki-admin`, fix by a tested script, verify, rollback proof where it differs from the inject, restore check). Faults on `sub-ca02`
(`Example-Sub-CA2`), its share and the `/pki` folder on `web01`; the offline root was not changed. Baseline: the run after the build
(administrator 161 findings, Warning 7, exit 3; standard user 157, Warning 5, exit 6). Every restore run equalled it.

| Scenario | Detected (std / admin) | Code, confidence | First cause right? | Fix script | Rollback | Restore |
|---|---|---|---|---|---|---|
| C1 `pki` alias removed from DNS | yes / yes | `DNS_FAIL` Fail, Referenced (5 identical findings, 14 in all) | Yes; the "retrieval order" warnings blame an old URL before the working HTTP one, but here HTTP broke and LDAP works (B2-06); noise (B2-07) | RP-03 (re-proven) | = inject | equal |
| C2 base CRL file missing (404) | yes / yes | `HTTP_404` Fail, Referenced | Yes ("never copied, or the CA writes elsewhere") | RP-20 (new) | nothing to undo | equal |
| C3 `.crl` served as `text/plain` | **missed / missed** | none (B2-08) | - | RP-21 (new) | proven | equal |
| C4 double escaping off (delta CRL 404) | yes / yes | `HTTP_404` Fail, Referenced | **No**: "never copied"; the double-escaping cause exists only for HTTP 400 (B2-09) | RP-22 (new) | proven | equal |
| C5 CA cannot write to its share (web copy stale) | yes / yes | `STALE_DATA` Warning, Confirmed ("serves 04, the CA holds 05") | Yes ("one publication location failed") | RP-23 (new) | = inject | equal |
| C6 web site stopped | yes / yes | `TCP_FAIL` Fail, Referenced | Yes (listener stopped); the stale-reference companions say "host switched off" (B2-10) | RP-24 (new) | = inject | equal |
| C7 sub CA service stopped | yes / yes | `SERVICE_STOPPED` Fail, Confirmed | Yes (stopped for maintenance) | RP-01 (re-proven) | = inject | equal |
| C8a CA certificate's AIA object deleted (AD keeps no empty object) | yes / yes | `NOT_DISCOVERED` Warning + LDAP AIA Fail + NTAuth/AIA mismatch, Confirmed | Partly: the AIA topic ranks "never published (offline root)" first (F2-03, now seen on a second CA) | RP-11 (re-proven; permissions restored from the export) | = inject | equal |
| C8b CA certificate removed from NTAuth | yes / yes | `NOT_DISCOVERED` Warning, Confirmed | **No**: "the CA issues nothing used for sign-in", although it publishes two client-authentication templates (B2-12) | RP-10 (re-proven) | = inject | equal |

**D3 live proof (F2-01):** the Online Responder service stopped on `root-ca01` (the FIX-2 S-40 fault that both accounts missed). First run with the new request: still Pass, because the responder answered the fixed test number from its response cache although its service was stopped; the request now uses a number unique to each run. Then: administrator Fail (HTTP 500), standard user Fail (empty HTTP 200), both "service stopped" first after the empty-answer fix; RP-18 restored it; the next run is Pass.

Also found: the `.crt` file of the new CA on the web folder was Base64 text (`certreq -retrieve` output), not DER, for about an hour;
Windows and the product accepted it (B2-11). Corrected in the lab (`docs/LAB-BUILD.md` 7.3).

**Scoreboard**

| | NIGHT-1 (29) | after FIX-2 (29) | BUILD-2 Part C (9) |
|---|---|---|---|
| Detected by both accounts | 22 | 25 | 8 |
| Admin detects, normal user told "needs rights" | 0 | 4 | 0 |
| Weak or partial | 2 | 0 | 0 |
| Missed | 5 | 0 | 1 (wrong content type) |
| First cause right (live) | 14 | 23 | 5 (+1 partly, 2 wrong) |
| Fix scripts proven (playbook) | 17 | 19 | 24 (5 new: RP-20 to RP-24; 4 re-proven) |
### 3.4 FIX-4 (2026-11-30 to 2026-12-01, unattended, owner-approved): every fix script proven again with its final text

Each fault was injected once more, one at a time, with the NIGHT-1 procedure: write-ahead ledger, inject, check on the server, product
run as `CORP\std-user` (scheduled task, `IsAdmin` false) and as `CORP\pki-admin`, fix with the catalog text itself, check on the server,
a second run of the script ("Result: nothing to do"), the undo as the entry says, the script again, and a final run compared with the
baseline (`out\fix-4\base-*`: administrator 162 findings, 6 Warning, exit 3; normal user 158, 4 Warning, exit 6). Every final run equalled
the baseline apart from time-moving values. The findings below are the ones each entry is now mapped to (`tests/fixtures/fix-findings.json`).

| Entry | Fault | Detected (both accounts unless noted) | Script run (lab) | Undo proven |
|---|---|---|---|---|
| RP-01 | Certificate Services stopped on `sub-ca01` | Fail `SERVICE_STOPPED`, topic `CA_SERVICE_STOPPED`, first cause right | 3 s | `Stop-Service`, then the script again |
| RP-02 | Reverse zone of the lab subnet deleted on `dc01` (after an export) | Information `NOT_CONFIGURED`, topic `REVERSE_ZONE_MISSING` | 1.4 s, 7 PTR records; a wrong host/address pair refused | zone removed again |
| RP-03 | SAN alias removed; second fault: the `pki` publication alias removed | Warning `DNS_FAIL` / `SAN_NO_DNS`; Fail `DNS_FAIL` / `DNS_NO_ANSWER` on 3 CDP and 2 AIA addresses | 1.2 to 1.8 s | record removed again |
| RP-04 | Leftover CA certificate published to NTAuth again | Warning `CONFIG_MISMATCH`, topic `NTAUTH_AIA_MISMATCH` ("a leftover of an earlier installation") | the current CA certificate refused; the leftover removed | `certutil -dspublish` of the backup |
| RP-05 | Faulty machine-wide DCOM limits on `root-ca01` | normal user: Skipped `PERMISSION_DENIED`, topic `RPC_ACCESS_DENIED` (the administrator is not refused) | 11.7 s (the CA answers 0.6 s after its restart) | `reg import` of the backup: refused again |
| RP-06 | CA auditing off on `sub-ca01` (the real, permanent fault) | administrator: Warning `NOT_CONFIGURED`, topic `CA_AUDIT_OFF`; normal user: needs rights | 6.7 s; CA restart 0.5 s | backup restored: the permanent fault is back |
| RP-07 | ESC6 flag set on `sub-ca01` | administrator: Fail `CONFIG_RISK`, topic `ESC6`; normal user: needs rights | 6 s | `reg import` of the backup |
| RP-08 | ESC11 flag cleared on `sub-ca01` | administrator: Warning `CONFIG_RISK`, topic `ESC11` | 6 s | the old value from the backup |
| RP-09 | An empty test group given "Manage CA" on `sub-ca01` | administrator: Warning `CONFIG_RISK`, topic `ESC7`, naming the group | 6.3 s; the Domain Admins SID refused; security byte-equal to the original afterwards | the saved value written back |
| RP-10 | The current `Example-Sub-CA` certificate removed from NTAuth | Warning `NOT_DISCOVERED`, topic `NTAUTH_MISSING` | 0.2 s; a certificate no Enterprise CA carries refused | value removed again |
| RP-11 | `Example-Sub-CA`'s AIA object holds only the older generation | Warning `NOT_DISCOVERED` / `AD_CA_CERT_NOT_PUBLISHED` and Warning `CONFIG_MISMATCH` (current certificate in NTAuth, not in AIA) | 0.2 s | value removed again |
| RP-12 | A template name with no object on `Example-Sub-CA`'s list | Warning `NOT_DISCOVERED`, topic `TEMPLATE_OBJECT_MISSING` (the name in the evidence) | a real template name refused | name added again |
| RP-13 | A newer delta CRL published, the older one written back to AD | Warning `STALE_DATA`, topic `CRL_STALE`, on the LDAP addresses | 0.3 s (numbers now shown in hexadecimal, as in the finding) | `certutil -dspublish` of the backup |
| RP-14 | Seven unpublished test templates (ESC1, 2, 3, 4, 9, 13, 15) and one harmless one | ESC1/2/3/4/9 Warning, ESC13/15 Information (unpublished); the harmless one: no finding | one broad grant removed from each; the harmless one left alone | saved SDDL written back (ESC1 and ESC4) |
| RP-15 | NDES pool stopped; second fault: its web site stopped | Fail `SERVICE_FAILING` / `NDES_SERVER_ERROR` (503); Warning `TIMEOUT` / `NDES_UNREACHABLE` | 3.9 s / 7.5 s | pool stopped again |
| RP-16 | "Require SSL" cleared on `/certsrv` of `root-ca01` | Warning `CONFIG_RISK`, topic `ESC8` | 5.8 s; HTTPS checked first | `appcmd restore backup` (it reloads all of IIS on that host: the responder's response cache emptied too) |
| RP-17 | The four NDES RA templates removed from `Example-Sub-CA` | Warning `NOT_CONFIGURED`, topic `NDES_RA_TEMPLATE_UNPUBLISHED` | a name without a template object refused | names removed again |
| RP-18 | Online Responder service stopped on `root-ca01` | Fail, topic `OCSP_ERROR_STATUS` (administrator `HTTP_500`, normal user `SERVICE_FAILING`: an empty answer), first cause right | 6.3 s | `Stop-Service` |
| RP-19 | Responder application pool stopped | Fail and Warning `SERVICE_FAILING`, topic `OCSP_UNAVAILABLE` (F4-02) | 3.6 s | pool stopped again (72 s to stop) |
| RP-20 | Base CRL of `Example-Sub-CA2` moved out of the web folder | Fail `HTTP_404`, topic `HTTP_NOT_FOUND` | 3.7 s; a URL answering 200 left alone | file moved out again (**first undo ever run for RP-20**) |
| RP-21 | `.crl` served as `text/plain` at `/pki` | Warning `CONTENT_WRONG_TYPE`, topic `HTTP_CONTENT_LABEL` (F4-03) | 2.4 s | `appcmd restore backup` |
| RP-22 | Double escaping off at `/pki` | Fail `HTTP_404` "The delta CRL could not be downloaded", first cause double escaping | 2.2 s; a URL without "+" refused | `appcmd restore backup` |
| RP-23 | The CA's share right removed, then a CRL published | Warning `STALE_DATA`, topic `CRL_STALE`, on the HTTP addresses (F4-04) | 3.9 s with `-CaHost` | right revoked again |
| RP-24 | `Default Web Site` stopped on `web01` | Fail `TCP_FAIL` "does not accept connections on TCP 80" | 4.2 s | site stopped again |
| RP-25 | A revoked test certificate still answered "good" from the responder's cache | **not detected** (F4-05); a Windows client accepted the revoked certificate | 5.8 s: "revoked"; a valid certificate and one without an OCSP address left alone | none possible (a cache) |
| RP-26 (new) | ESC16: the SID extension disabled on `sub-ca01` | administrator: Warning `CONFIG_RISK`, topic `ESC16` | proven like RP-07 | `reg import` of the backup |
| RP-27 (new, disproven) | One certificate removed from this computer's Enterprise NTAuth store | Warning `PUBLICATION_FAIL`, topic `LOCAL_STORE_MISSING` | `certutil -pulse` did not bring it back (three tries) | the export imported again |

Lab build kept (approved, LAB-NEEDS 11): `Example-Sub-CA2` on the Online Responder, its certificates name it (`docs/LAB-BUILD.md` section 8).
### 3.5 FIX-5 (2026-12-01, unattended, owner-approved): the stale OCSP answer (F4-05) detected, RP-25 offered

The only lab change of the session (owner decision D20). Procedure of section 3.4: write-ahead ledger, inject, check on the server, product
runs as `CORP\std-user` (scheduled task, `IsAdmin` false) and as `CORP\pki-admin`, fix with the catalog text, check, the script again, clean up.

| Step | What happened |
|---|---|
| Inject | A test certificate from `Example-UserAuth` on `Example-Sub-CA2` (the session's own identity) was asked about once (the responder on `root-ca01` cached "good"), then revoked and the CRLs published; about 8 minutes later the responder had loaded the new CRL and still answered the cached "good" |
| Detected (both accounts) | Fail, High, `STALE_DATA`, topic `OCSP_REVOKED_ANSWERED_GOOD`, first cause the response cache; exit code 4 for both (a Pass in FIX-4) |
| Fix | RP-25 (catalog text) on `root-ca01`: 5.9 s, the same question answered "revoked"; the script again: "nothing to do"; both accounts back to exit 3, with the evidence line "Revocation check: ... Answer: revoked" on the responder's Pass |
| Undo | The cache cannot be put back; proven like RP-01: the fault created again with a second test certificate, detected again (administrator, Fail), RP-25 again (5.7 s, "revoked") |
| Clean up | Both test certificates deleted with their keys from the dev VM; the copied files removed from `root-ca01`; the two revoked serial numbers stay in the CA database and its CRL (normal) |

### 3.6 BUILD-3 (2026-12-01, unattended, owner-approved): the enrolment web services as the product sees them (Part C1)

Runs as `CORP\std-user` (scheduled task, `IsAdmin` false) and `CORP\pki-admin`, both with `-IncludeIssuedCertificates`, after the build of
`docs/LAB-BUILD.md` §9. Both accounts see the services identically. Baseline (Part A): administrator 162 findings, exit 3; normal user 158,
exit 3. After the build: administrator 180 (Warning 9), normal user 175 (Warning 7), exit 5 for both (C3-06).

| Aspect | What the product shows | Judgement |
|---|---|---|
| Discovery | The three CES addresses from the CA's Enrollment Services object (`msPKI-Enrollment-Servers`), each a "Discovered" lead with its authentication type, priority and renewal-only flag in the evidence. The CEP is not found (C3-03) | CES right; CEP missing |
| Which CA they front | Only in the evidence ("Found in: Enrollment Services object of `Example-Sub-CA2`"); not in the message (C3-04) | Partly |
| Authentication types | Kerberos: Information `HTTP_401_403` "reachable, authentication required (HTTP 401)"; user name: **Pass** "responds (HTTP 400)" (Confirmed); certificate: Information "authentication required (HTTP 403)". The two sign-in answers carry a failure diagnosis (C3-01) | Honest about what an anonymous probe can prove; wrong diagnosis |
| TLS | Trusted, name matches, issuer `Example-Sub-CA2`, until 2027-12-01, TLS 1.3, per address; the alias certificate's DNS names all resolve (Pass) | Right |
| Extended Protection, plain HTTP | Not shown. An anonymous request cannot see Extended Protection; the http variant of a published address is not tried | Gap (scenario D9) |
| Delegation, service account, SPN | Not shown (C3-05) | Gap |
| Legacy services next to the new | The legacy root CA host's CES and CEP stay one Information "found answering ... nothing publishes them"; the new ones are three separate findings | Right, but the two pictures are not side by side |
| Hierarchy | Unchanged: the enrolment services are not part of the hierarchy view (they are endpoints) | As designed |
| Template and CA matrix | `Example-CrossForestAuth`: schema 2, client and server authentication, 1 year / 6 weeks, "subject from the request", manager approval yes, 2048, Enroll "administrator groups, 1 other account or group", published on `Example-Sub-CA2` only (the CA confirms); template review: 0 findings (correct: approval guards the supplied subject). Key-based renewal not shown (C3-07) | Right |
| Identity | Alias: false Warning "reverse DNS names another host" (C3-02) | Wrong |
| Side effects of the build seen on this computer | Warning `ENROLLMENT_FAIL` for the two refused renewal attempts of B8 (correct: the CA refused them); Warning `SAN_NO_DNS` for the test certificate of an outside name (correct: that name has no DNS record here) | Right |

### 3.7 BUILD-3 Part D (2026-12-01 to 2026-12-02, unattended, owner-approved): break and fix the enrolment web services

NIGHT-1 procedure on the build of `docs/LAB-BUILD.md` §9: write-ahead ledger, one fault at a time, backup, inject, check on the server
(and, where it is cheap, the real effect: a Kerberos enrolment or a key-based renewal), product runs as `CORP\std-user` (scheduled task,
`IsAdmin` false) and `CORP\pki-admin`, the fix script, the script again ("nothing to do"), the undo (the inject again, then the script
again), a final run equal to the baseline. Every proven script is an offerable catalog entry (RP-28 to RP-36, playbook section "BUILD-3").

| Scenario | Fault | Detected (std / admin) | Status, confidence | First cause right? | Fix script (lab) | Undo proven |
|---|---|---|---|---|---|---|
| D1a | CES application pool stopped | yes / yes | Fail `HTTP_500` x3, Referenced | **No** ("TLS certificate"): C3-08, fixed live | RP-28, 8.8 s | yes (D1b) |
| D1b | CEP application pool stopped | yes / yes | Warning `HTTP_500`, Inferred (C3-03) | Yes (pool stopped) | RP-28, 8.9 s | yes |
| D2 | Web site stopped | yes / yes | Fail `TIMEOUT` x3 (TCP 443), Referenced | Yes; the alias's reverse-DNS Warning came back (C3-09, fixed) | RP-28, 32 s | yes |
| D3 | TLS binding names a deleted certificate (after the server restarted) | yes / yes | Warning `TLS_HANDSHAKE_FAIL` x3 + host TLS Warning "closes every handshake" | Yes (host finding: "the selected certificate was deleted") | RP-32, 7.6 s | yes |
| D4 | TLS certificate names only the server, not the alias | yes / yes | Warning `TLS_NAME_MISMATCH` x3, Referenced | Yes | RP-32, 6.1 s (final text 5.9 s) | yes |
| D5a | SPN `HTTP/<alias>` removed from the service account | yes / yes (only after C3-05) | Warning `NOT_CONFIGURED`, Confirmed | Yes | RP-29, 5.1 s | yes |
| D5b | Duplicate SPN on a test account | **not injectable**: the directory refuses a second owner (SPN uniqueness) | - | - | RP-29 `-RemoveFrom` (not proven) | - |
| D6 | Constrained delegation removed | yes / yes (only after C3-05) | Warning `NOT_CONFIGURED`, Inferred | Yes | RP-30 0.1 s + RP-28 `-PurgeKerberosTickets` 8.7 s | yes |
| D7a | Service account disabled | yes / yes (only after C3-05) | Fail `SERVICE_FAILING`, Inferred + CES 503 Fails | Yes | RP-31 0.1 s + RP-28 8.5 s | yes |
| D7b | Service account password out of step with the pools | yes / yes | CES 503 Fails, CEP Warning | Yes ("identity cannot sign in (password out of step)") | RP-28 `-PoolCredential`, 6.6 s | yes (back to the lab password) |
| D8 | Published CES address on a retired host (no DNS) | yes / yes | Fail `DNS_FAIL`, Referenced (+ a misleading SPN Warning: C3-12, fixed) | Yes ("decommissioned server") | RP-33, 0.1 s; refuses a live address | yes |
| D9 | Extended Protection off, Require SSL off, HTTP binding and firewall rule (relay exposure) | **missed / missed** (C3-13, fixed live: Warning `CONFIG_RISK`, Confirmed, topic ESC8) | - | Yes after the fix | RP-34, 17.8 s | yes |
| D10 | Cross-forest template unpublished from its CA | **weak** (only the "published by no CA" count) (C3-14, fixed live: Warning "cannot be renewed", Confirmed) | - | Yes after the fix | RP-35; refuses an unknown template | yes |
| D11 | CA behind the CES stopped | yes / yes | Fail `SERVICE_STOPPED`, Confirmed | **No** (start-up revocation; regression C3-15 of FIX-5 B4, fixed live); CES side silent (C3-16, fixed) | RP-01 (catalog), 3.3 s | = inject |
| D12 | Key-based renewal: the CA's renew-on-behalf-of flag removed (renewals fail) | **missed** by the administrator (C3-17, fixed live: Warning `CONFIG_MISMATCH`, Confirmed) / normal user: CA-side settings "need rights" | - | Yes after the fix | RP-36 2.0 s + RP-28 `-Recycle` | yes |

**What surprised us (now in the scripts and in `docs/LAB-BUILD.md` §9).** A deleted TLS certificate keeps being served from memory until
the server restarts; a disabled or out-of-step pool identity keeps working until IIS signs in again (the logon is cached); after a
delegation change the pool identity keeps Kerberos tickets issued before it (purge them); after a CA-side change a renewal-only CES keeps
what it read at its start (recycle it). A pool that is still stopping refuses a start for a few seconds (the script waits).

**Scoreboard (BUILD-3 Part D, 13 scenarios run, 1 not injectable)**

| | Before the Part D fixes | After (live) |
|---|---|---|
| Detected by both accounts (admin-only where only an administrator can see it) | 8 of 13 | 13 of 13 |
| Missed or weak | 3 (D9, D10, D12) plus 3 that C3-05 made visible in Part C (D5a, D6, D7a) | 0 |
| First cause right | 10 of 13 | 13 of 13 |
| Fix script proven (offerable) | - | 9 new entries (RP-28 to RP-36) + RP-01 re-used |

Catalog: before 26 entries (all offerable; RP-27 is a disproven candidate outside the catalog); after 35 entries, all offerable. Coverage
(FIX-MODE §11): before the session 144 topics, 32 offerable; after 152 topics, 38 offerable, 70 guided, 10 nothing yet, 34 nothing to repair.

### 3.8 BUILD-3 Part E (2026-12-02): the product on other machines

**E1.** Release-style package from the release builder (`tools/dev/New-MspkiRelease.ps1`, into `out\` only, no tag, no publication, the
module version unchanged): 131 files, about 930 KB, its own checks (names, hygiene patterns, no private key) passed.

**E2, on the sub CA server `sub-ca02`** (Windows Server 2025, Windows PowerShell 5.1, the AD CS management tools present). The package
(hash checked on the server) ran as `CORP\pki-admin`, elevated, with `-IncludeIssuedCertificates`: 57 to 59 seconds, exit 3. The
issued-certificate inventory read all three Enterprise CAs and matched an independent `certutil -view` count on each CA host exactly
(`Example-Root-CA` 11 rows: 3 issued, 8 revoked; `Example-Sub-CA` 22: 18 / 4; `Example-Sub-CA2` 18: 10 / 8). The copy, the run folder and
the temporary task were removed afterwards.

**E3, a clean Windows 11 client: not done.** No lab client answered remote management: five client objects have stale DNS records in
another subnet and do not answer; the one recently active client answers neither WinRM nor SMB and its role is not known. The owner's
steps are written down (private); Part G (client-side faults) waits for that client.

**E4, the views compared** (dev VM as administrator, dev VM as normal user, CA server as administrator). Every difference is explained:

| Difference | Why | Defect? |
|---|---|---|
| Issued certificates and NDES database evidence only on the CA server | The CA database reader exists only there; on the dev VM the inventory is "not read: the reader is not installed" (no longer exit 5, C3-06) | No |
| "Local evidence" (this computer's certificates, enrolment events, policy, Intune connector) differs | Each run describes its own computer | No |
| CA-side settings: Pass for the administrator on both computers, "needs rights" for the normal user | Remote management rights on the CA hosts (D19) | No |
| NDES evidence on the CA server said "0 issued certificates from the NDES templates" for the legacy sub CA | Only the standard RA templates were queried; the lab's valid RA certificates come from copies | **C3-19**, fixed and confirmed live (2 found) |
| Everything else (CAs, CRLs, AIA/CDP, templates, matrix, enrolment web services, OCSP, identities) | Read from the same directory and the same servers | Equal |

### 3.9 BUILD-3 Part F (2026-12-02): decommission readiness and the stale-object test
- **F3, decommission readiness (live, as the administrator):** every Enterprise CA of the lab is "Not ready" with its real dependencies: the
  legacy root (the sub CA it issued, the templates only it publishes, the Online Responder on its host that serves the two sub CAs, Web
  Enrollment and unpublished CES on its host); the legacy sub CA (21 templates only there, this computer's RDP certificate, the responder);
  the new sub CA (4 templates, the three CES addresses, the responder). Directory entries are listed as clean-up, never as blockers.
- **F4, stale-object test (owner-approved, write-ahead ledger):** a throwaway CA `Example-Ghost-CA` (self-signed certificate and CRL made
  in memory for the test; the key was discarded) was registered with an Enrollment Services object (host `ghost-ca01`, no DNS record; a CES
  address on `ghost-ces01`, no DNS record; a template name that does not exist), an AIA object, a CDP object under `CN=ghost-ca01`, a KRA
  object and one more NTAuth value. It was NOT added to Certification Authorities (it would make every computer trust a new root).
- **Before the fixes:** found and named: the CA object (host does not resolve), the CES address, both DNS names. Not named as leftovers:
  AIA, CDP, KRA (Pass), NTAuth (only "not in the local store"). Defects C3-20 to C3-22.
- **After the fixes (both accounts, identical):** every entry is a review finding named for its kind, with its own topic and an offered
  clean-up script: RP-37 Enrollment Services object, RP-38 AIA, RP-39 CDP (and its empty host container), RP-40 KRA, RP-41 NTAuth value;
  the CES address keeps RP-33. Each script was proven: fixed, again ("nothing to do"), undone (re-created from its own export, or
  `certutil -dspublish`), fixed again; RP-37 and RP-41 refused a live CA, RP-38 and RP-39 refused while the CA certificate was valid
  until `-NoValidCertificateLeft` was given.
- **Directory as before:** a snapshot of Public Key Services (every object, class, certificates, templates, CES addresses, host) taken
  before the test equals the snapshot after it, and NTAuth holds exactly its three original values.

### 3.10 BUILD-4 Part E1 (2026-12-02): the product against the bigger forest (dev VM, both accounts)
Runs after migration stage 1 (`d4-after`, administrator with `-IncludeIssuedCertificates`): administrator 219 findings, normal user 214,
exit 3 both, no Fail. What the product shows:
- **Two domains, one forest:** `Inventory.AdContext` lists both domains, both domain controllers and the trusts (the tree-root trust to
  `branch.example.test`, two-way, and the inbound forest trust from `partner.example.test`).
- **Four Enterprise CAs, two hierarchies:** `Example-Root-CA` with `Example-Sub-CA` (online, legacy), and the offline root `Example-Root-CA2`
  (2 Enterprise CAs under it: `Example-Sub-CA2` and `Example-Sub-CA3`, the latter on a host of the other tree). Each issuer is confirmed by
  certificate; the hierarchy data, the discovery tree and the CA cards follow it.
- **Template and CA matrix:** four columns; `Example-DeviceAuth` and `Example-SCEPDevice` "Published (the CA confirms)" on `Example-Sub-CA3`
  only; the built-in NDES templates on both `Example-Sub-CA` and `Example-Sub-CA3`; 0 template review findings.
- **The new CA:** HTTP-first AIA and CDP Pass, base and delta CRL on the web match the CA, OCSP for it Pass, its CA certificate in NTAuth.
  The administrator gets "needs rights" for its CA-side settings: an Enterprise Admin is not a local administrator of a member server in the
  other tree (true; reported honestly, not as a failure).
- **Enrolment web services:** unchanged from BUILD-3 (published CES for `Example-Sub-CA2`, its CEP, the unpublished pair on the legacy
  root's host).
- **Decommission readiness:** all four Enterprise CAs "Not ready" with real dependencies; NDES is missing from every list (B4-01). The
  offline root has no readiness entry (its certificate carries no CA name in the inventory): B4-07.
- **Defects found here:** B4-05 (every `whenChanged` shown 5 hours late: the directory gives UTC time without a kind and the product
  converts it as local time, so the NTAuth finding said "changed more than one policy cycle ago" for a change made 27 minutes earlier and
  ranked "Group Policy has not applied" first, undoing B2-03); B4-06 (the matrix shows "Domain Computers" for a template that grants the
  `Domain Computers` group of **both** domains; with two domains the reader cannot tell which domain's computers may enrol).

### 3.11 BUILD-4 Part E2 (2026-12-02): the product run from the second tree (on `sub-ca03`)
A release-style package (release builder into `out\` only, no tag, version unchanged; 133 files) was copied to `sub-ca03`, its SHA-256
checked there, and run twice through one-off scheduled tasks: as `BRANCH\branch-admin` (a Domain Admin of the second tree, local
administrator) with `-IncludeIssuedCertificates`, 77 s; and as `BRANCH\std-user`, a plain user of the second tree created for this
(no administrator anywhere; given only "log on as a batch job" on that server for the task), 67 s. Both exited **5** (incomplete). The
copies were removed afterwards (results kept outside the repository).

| Difference from the dev VM's views | Why | Defect? |
|---|---|---|
| The domain controller used is the second tree's own; its domain is the second tree | The run starts from the computer's own domain | No |
| Issued certificates: `Example-Sub-CA3` read (5 rows: equal to `certutil -view` on the CA, templates right); the three CAs of the root domain "the CA refused to let this account read its database" | The second tree's administrator has rights on `Example-Sub-CA3` only | No |
| CA-side settings: read on `Example-Sub-CA3` (auditing on, every check Pass); "needs rights" on the three root-domain CAs | Same reason; for the plain user "needs rights" everywhere, NDES database "permission denied" on all four CAs | No; but the first cause for the administrator is wrong (B4-10) |
| The CES service account of `enroll` "could not be read: a referral was returned" (`NOT_TESTED`), both accounts; first cause "HTTPS on the host is broken" | The account lives in the root domain; it was looked up on the second tree's domain controller, which answers with a referral that is not followed | **B4-08** (makes every run from another domain incomplete, exit 5) |
| Plain user only: `Error/INTERNAL_ERROR` "Unexpected error while reading the Windows services of this computer (Access denied)" (Intune connector check) | The CIM services query is refused for a non-administrator on this server; the error is classified as an internal error, not "needs rights" | **B4-09** (exit 5 for a normal user, against D5/D19) |
| Warning `DNS_FAIL` for the short name `root-ca01` in the legacy root's TLS certificate (Pass on the dev VM), first cause "the name was never added to DNS" | A single-label name resolves only through the DNS suffix search list; the second tree's computers search their own suffix | **B4-11** (the vantage point is not explained) |
| Local evidence (this computer's certificates, events, connector) differs | Each run describes its own computer | No |
| NTAuth local-store Warning absent | The CA host had already received the NTAuth update | No |

### 3.12 BUILD-4 Part E3 (2026-12-02): seven scenarios on the third sub CA, across the two trees
NIGHT-1 procedure for each (ledger first, inject, check on the server, product runs as `CORP\std-user` and `CORP\pki-admin`, the fix
script, the script again, the undo where it differs, a final administrator run equal to the baseline: 219 findings, same counts each
time). Fix scripts: `docs/REMEDIATION-PLAYBOOK.md`, BUILD-4 section.

| # | Fault (on what) | Detected? (both accounts) | First cause right? | Fix (time) | Defect |
|---|---|---|---|---|---|
| 1 | `sub-ca03`'s computer account removed from the root domain's Cert Publishers group | **No**: nothing names the group | - | RP-42 `Add-CaToCertPublishers.ps1` (0.1 s) | B4-12 |
| 2 | Certificate Services stopped on `sub-ca03` (NDES on `ndes01` uses it, across the trees) | Yes: Fail `SERVICE_STOPPED`, Confirmed | Yes | RP-01 (3 s), unchanged | B4-13: NDES stays Pass "answers SCEP requests" (it serves stored certificates; enrolments would fail): NDES is not tied to the CA it uses |
| 3 | Windows Firewall block rule on `sub-ca03` for TCP 135 and the RPC range from the root domain's subnet | Yes: Fail `TIMEOUT` "does not accept RPC connections (TCP 135)" | Yes (firewall) | RP-43 `Fix-CaFirewallBlock.ps1` (2 s); also proven: a CA allow rule turned off | **B4-14 (High)**: the same run calls the live CA retired (`STALE_CA_OBJECT`, leftover AIA/CDP/KRA, Warning `CA_LEFTOVER_NTAUTH`) and so points at the removal scripts RP-37 to RP-41 |
| 4 | NDES application pool stopped on `ndes01` | Yes: Fail `SERVICE_FAILING` (HTTP 503) | Yes | RP-15 (5 s), unchanged | - |
| 5 | The device template NDES uses unpublished from `sub-ca03` | **No**: only "20 of 50 templates published by no CA" (was 19) | - | RP-35 (0.1 s), unchanged | B4-15 |
| 6 | One NRPT rule on the dev VM (a member) sends `pki.corp.example.test` to a public resolver; the domain's DNS is untouched | Yes: Fail `DNS_FAIL` (8 addresses) | **No**: "the record was never created" | RP-44 `Fix-DnsClientView.ps1` (0.2 s) | B4-16 |
| 7 | `sub-ca03` set to a manual outside time source (`w32tm /syncfromflags:manual`) | **No**: the product has no time-source check | - | RP-45 `Fix-MemberTimeSource.ps1` (4 s; refuses on a domain controller) | B4-17 |

Learned: `Resolve-DnsName -Server` obeys an NRPT rule too, so RP-44 asks the domain's DNS server with one plain UDP query of its own.

### 3.13 LAB-7, second half (2026-12-23 to 2026-12-24, unattended, owner-approved): the grand lab test

Result of every scenario, for both accounts: `docs/LAB-8.md`. Each fault was planted alone, seen by two runs, restored, and the state of the lab was compared with the state before; then the
faults were planted again in combinations with the repaired product. The web faults were made on a test bench: a virtual directory of its own on `root-ca01` with copies of a CRL and a CA
certificate, reached through a test DNS name that a test certificate carries, so no real publication point was touched.

| Id | Fault | Where |
|---|---|---|
| X-01 | the CRL copy on the web server is a few hours older than the one in the directory | `root-ca01` |
| X-02 | the CRL copy on the web server is an older one, still valid | `root-ca01` |
| X-03 | the CRL file on the web server is cut off in the middle | `root-ca01` |
| X-04 | a web page is served instead of the CRL (status 200) | `root-ca01` |
| X-05 | the CRL of another CA lies at the address | `root-ca01` |
| X-06 | the CRL file on the web server is empty (0 bytes) | `root-ca01` |
| X-07 | the CRL is served with the content type text/html (harmless) | `root-ca01` |
| X-08 | the CRL file is missing on the web server (404) | `root-ca01` |
| X-09 | the CRL folder asks for a sign-in (401) | `root-ca01` |
| X-10 | the CRL folder requires HTTPS (403.4) | `root-ca01` |
| X-11 | a broken web.config in the CRL folder (500) | `root-ca01` |
| X-12 | the web server redirects the CRL address to HTTPS (302) | `root-ca01` |
| X-13 | the web server refuses the plus sign of the delta CRL name (404.11) | `root-ca01` |
| X-14 | the CA certificate address holds the certificate of another CA | `root-ca01` |
| X-15 | the CA certificate file is missing on the web server (404) | `root-ca01` |
| X-16 | the delta CRL file is missing on the web server (404) | `root-ca01` |
| X-17 | the web server answers each request only after 12 seconds | `root-ca01` |
| X-18 | the web server takes the connection and never answers | `root-ca01` |
| X-19 | the web server says it is too busy (503) | `root-ca01` |
| X-20 | the address redirects to itself for ever | `root-ca01` |
| X-21 | the CRL arrives one byte at a time | `root-ca01` |
| X-22 | the name of the web server is missing in DNS | DNS, test record |
| X-23 | the name points to the wrong web server | DNS, test record |
| X-24 | the name points to an address where no computer is | DNS, test record |
| X-25 | the web certificate of the enrolment service has expired | `cepces01` |
| X-26 | the web certificate of the enrolment service has another name | `cepces01` |
| X-27 | the web certificate of the enrolment service is self-signed | `cepces01` |
| X-28 | no certificate is bound to port 443 | `cepces01` |
| X-29 | the OCSP responder service is stopped | `root-ca01` |
| X-30 | the web pool of the OCSP responder is stopped | `root-ca01` |
| X-31 | the web pool of the certificate enrolment web service is stopped | `cepces01` |
| X-32 | the web server service of the enrolment host is stopped | `cepces01` |
| X-33 | the web pool of NDES is stopped | `ndes01` |
| X-34 | Certificate Services of the modern sub CA is stopped | `sub-ca02` |
| X-35 | Certificate Services of the child domain sub CA is stopped | `sub-ca03` |
| X-36 | the enrolment web pool runs as an account that does not exist | `cepces01` |
| X-37 | the NDES service account is not in IIS_IUSRS | `ndes01` |
| X-38 | NDES names a certificate template that does not exist | `ndes01` |
| X-39 | the firewall rules of the modern sub CA are off | `sub-ca02` |
| X-40 | the firewall blocks port 443 of the enrolment host | `cepces01` |
| X-41 | Authenticated Users is missing in the group Certificate Service DCOM Access | `sub-ca02` |
| X-42 | the CA takes extra names from the request (ESC6) | `sub-ca02` |
| X-43 | the CA takes requests that are not encrypted (ESC11) | `sub-ca02` |
| X-44 | the CA leaves out the account identifier in every certificate (ESC16) | `sub-ca02` |
| X-45 | the CA audits nothing | `sub-ca02` |
| X-46 | a group of ordinary users may manage the CA (ESC7) | `sub-ca02` |
| X-47 | delta CRLs are switched off (a choice, not a fault) | `sub-ca02` |
| X-48 | the CA cannot write to its publication share | `sub-ca01` |
| X-49 | the CA writes no web address for its CRL into new certificates | `sub-ca02` |
| X-50 | any user may enrol and choose the name (ESC1) | `sub-ca02`, test template |
| X-51 | any user may enrol for any purpose (ESC2) | `sub-ca02`, test template |
| X-52 | any user may become an enrolment agent (ESC3) | `sub-ca02`, test template |
| X-53 | any user may change the template (ESC4) | `sub-ca02`, test template |
| X-54 | the template leaves out the account identifier (ESC9) | `sub-ca02`, test template |
| X-55 | the template allows 1024-bit RSA keys | `sub-ca02`, test template |
| X-56 | the CA offers a template that no longer exists | `sub-ca02`, test template |
| X-57 | the CRL copy on the web server has expired | `root-ca01` |

| Id | Rough weather | Where |
|---|---|---|
| R-01 | the root CA is off while its CRL is valid, then its delta CRL runs out, then its base CRL; the CA below starts each time | `root-ca01`, `sub-ca01` |
| R-02 | a CA stops in the middle of a run | `sub-ca02` |
| R-03 | a server restarts during a run | `ndes01` |
| R-04 | a name server answers only after 7 seconds | test zone |
| R-05 | the run is cancelled and started again at once; two runs at the same time; no network checks; time limits of 2 and of 30 seconds | `web01` |
| R-06 | the root signs a base CRL for seven months and no delta CRL, then goes off; the CA below starts | `root-ca01`, `sub-ca01` |
| R-07 | a run is killed and started again at once | `web01` |

## 4. Batch 2: CA service, CRL and AIA publication, NTAuth and containers (Low to Medium)

All AD injects: export the object first (`ldifde` or a saved copy of the attribute). "Std" = also a standard-user run by the owner.

| Id | Inject | Expected findings | Diagnose | Fix | Verify | Restore and restore check | Rights | Risk | Checkpoint |
|---|---|---|---|---|---|---|---|---|---|
| S-20 | After the CA published a new delta CRL, write the previous delta CRL (saved bytes) back into its AD location | `STALE_DATA` or `PUBLICATION_FAIL` on the LDAP location (needs the CA read) | CRL numbers: AD copy against the CA's own | Write the CA's current CRL into AD (candidate fix 3), or publish again | Same CRL number in both; Pass | Publish again; Pass returns | CA administrator or write on the CDP object | Low | none |
| S-21 | Set the base CRL period to 1 hour without overlap, restart the CA service, publish, stop the service, wait until it ran out | `OBJECT_EXPIRED` Fail on the CRL; CA read fails | Next update in the past; service stopped | Start the service; publish | New CRL; Pass | Put the saved periods back, restart, publish; lifetimes as before | Local administrator on `sub-ca01` | Medium (enrollment and revocation checks fail meanwhile) | `sub-ca01` |
| S-22 | As S-21 but run the product at 80 % and at 96 % of the lifetime | Warning (75 to 95 %), then Critical | Lifetime used | Publish | Pass | As S-21 | as S-21 | Medium | `sub-ca01` |
| S-23 | Add the name `Example-Ghost` to the template list of Example-Sub-CA in AD (no such template object) | `TEMPLATE_OBJECT_MISSING` | Template list against template objects | Remove the name (candidate fix 2) | Finding gone | Not needed; re-add to repeat | Write on the Enrollment Services object | Low | none |
| S-24 | Remove the current certificate of Example-Sub-CA from its AIA object (value saved) | `AD_CA_CERT_NOT_PUBLISHED`; "expected, missing" place | AIA object against the CA's certificate | Add the value (candidate fix 4) | Finding gone | Not needed | Enterprise Admins | Low to Medium (chain building over LDAP fails meanwhile) | none |
| S-25 | Remove the current certificate of Example-Sub-CA from NTAuth (value saved) | `NTAUTH_MISSING` | NTAuth content | Add the value (candidate fix 5) | Finding gone | Not needed | Enterprise Admins | Medium (certificate sign-in fails meanwhile) | none |
| S-26 | Replace the certificate on the Enrollment Services object of Example-Sub-CA with the saved older generation | `CONFIG_MISMATCH` (Enrollment Services certificate) | Object against the CA's certificate | Write the current certificate back | Finding gone | Not needed | Enterprise Admins | Medium (enrollment clients may refuse the CA) | none |
| S-27 | Remove Authenticated Users from "Certificate Service DCOM Access" on `sub-ca01` | Std: CA read refused; admin: works | Group members | Add the member (candidate fix 6); restart the CA service if needed | Std run reads the CA | Not needed | Local administrator on `sub-ca01` | Medium | `sub-ca01` |
| S-28 | Disable the inbound firewall rules of the CA role for dynamic RPC on `sub-ca01` (leave remote management open) | `RPC_FAIL`, slow, "ports blocked" | Slow failure after TCP 135 | Enable the rules | CA read works | Not needed | Local administrator on `sub-ca01` | Medium | `sub-ca01` |
| S-29 | Add an HTTP CDP entry for a host that does not exist as the first address, restart, publish | `RETRIEVAL_ORDER`; `DNS_FAIL` on the address | The CA's URL list and order | Remove the entry, restart, publish | Finding gone | As the fix | CA administrator, local administrator | Medium (CA restart; test certificates issued meanwhile carry the dead address) | `sub-ca01` |
| S-30 | Turn delta CRLs off (delta period 0), restart, publish | No error: a configuration fact (`NOT_APPLICABLE` for delta) | CA settings | Put the period back, restart, publish | Delta CRL back | As the fix | as S-29 | Medium | `sub-ca01` |

## 5. Batch 3: OCSP, NDES/SCEP, Web Enrollment, CES/CEP (Medium)

Before each: a backup of the web configuration of the host. S-40 and S-41 need the "configure" option of S-04 first.

| Id | Inject | Expected findings | Diagnose | Fix | Verify | Restore and restore check | Rights | Risk | Checkpoint |
|---|---|---|---|---|---|---|---|---|---|
| S-40 | Stop the Online Responder service (responder configured and named in AIA) | `OCSP_ENDPOINT_FAIL` / HTTP 5xx on the OCSP address | Service state | Start the service | Responder answers | Not needed | Local administrator | Low | none |
| S-41 | Delete the responder's revocation configuration (exported first) | OCSP address answers an error | Responder console: no configuration | Import the configuration | Responder answers | Not needed | Local administrator | Medium | OCSP host |
| S-42 | Stop the SCEP application pool on `ndes01` | NDES `SERVICE_FAILING` or HTTP 503 | Pool state; HTTP error log | Start the pool | GetCACaps 200 | Not needed | Local administrator on `ndes01` | Low | none |
| S-43 | Remove the NDES service account's read access to the RA certificates' keys (access list saved) | NDES `SERVICE_FAILING` (500); cause "RA key access" | NDES events | Put the access back; recycle the pool | GetCACaps and GetCACert 200 | Not needed | Local administrator on `ndes01` | High (key access lists) | `ndes01` |
| S-44 | Remove the NDES RA templates from the template list of Example-Sub-CA | `NDES_RA_TEMPLATE_UNPUBLISHED` | Template list | Add them back | Finding gone | Not needed | CA administrator | Low | none |
| S-45 | Allow anonymous access to the NDES admin page; run the product with the admin-page switch | `NDES_ADMIN_OPEN` | IIS authentication | Turn anonymous off | Finding gone | Not needed | Local administrator on `ndes01` | Medium (each probe makes the page create a challenge password) | `ndes01` |
| S-46 | Clear "require SSL" on `/certsrv` (HTTPS repaired first) | Web Enrollment: Windows sign-in offered over HTTP (ESC8 note) | `WWW-Authenticate` header over HTTP | Require SSL again | No sign-in over HTTP | Not needed | Local administrator on the CA host | Medium (relay exposure while open) | CA host |
| S-47 | Bind HTTPS to a self-signed certificate with another name | `TLS_UNTRUSTED_ROOT`, `TLS_NAME_MISMATCH` | Served certificate | Bind the right certificate | TLS passes | Not needed | Local administrator | Low | none |
| S-48 | Publish the CES address in AD, then stop its application pool | `CES_CEP_ENDPOINT_FAIL` (HTTP 503) | Pool state | Start the pool | CES answers (HTTP 400 or a service page) | Remove the published address if it was only for the test | Local administrator; Enterprise Admins | Medium | CES host |
| S-49 | Add an enrollment policy address for a host that does not exist to the local policy of `web01` | CEP finding with `DNS_FAIL` | Policy key | Remove the entry | Finding gone | Not needed | Local administrator on `web01` | Low | none |
| S-50 | Leave a published CES address in AD after removing the CES application | `HTTP_404` on a published address; stale-reference review | AD value against the web server | Remove the value (owner) | Finding gone | Not needed | Enterprise Admins | Low | none |

## 6. Batch 4: template and CA security (Medium to High)

Only on **copies** of templates made for the test, named `Example-Scn-<pattern>`, published on Example-Sub-CA and removed afterwards.
Never change a template that is in use. No certificate is requested from them. "Broad group" = Domain Users.

| Id | Inject | Expected findings | Diagnose | Fix (guided) | Verify | Restore and restore check | Rights | Risk | Checkpoint |
|---|---|---|---|---|---|---|---|---|---|
| S-60 | ESC1: enrollee supplies the subject, Client Authentication, broad Enroll, no approval | `CONFIG_RISK` High, every condition in the evidence, `Referenced` | Template flags and permissions | Remove the flag, or require approval, or narrow Enroll | Finding gone | Delete the copy, unpublish; no finding | Enterprise Admins | Medium (a real escalation path while published) | none; keep the time short |
| S-61 | ESC2: Any Purpose or no EKU, broad Enroll | `CONFIG_RISK` | as S-60 | Give it a real EKU, narrow Enroll | gone | as S-60 | as S-60 | Medium | none |
| S-62 | ESC3: an enrollment agent template with broad Enroll, plus a template that accepts agent signatures | `CONFIG_RISK` naming both templates | Both templates | Narrow the agent template; restrict agents on the CA | gone | as S-60 | as S-60 | Medium | none |
| S-63 | ESC4: broad group gets Write on the template | `CONFIG_RISK` (template permissions) | Template permissions | Remove the entry | gone | as S-60 | as S-60 | Medium | none |
| S-64 | ESC9: "no security extension" flag, client authentication, broad Enroll | `CONFIG_RISK`, `ReviewRequired` | Flag | Remove the flag | gone | as S-60 | as S-60 | Medium | none |
| S-65 | ESC13: issuance policy linked to a group, template carries the policy, broad Enroll | `CONFIG_RISK` | OID object link | Remove the link or narrow Enroll | gone | Remove link and copy | as S-60 | Medium | none |
| S-66 | ESC15: schema version 1 template copy with enrollee-supplied subject | Today: not checked and not listed (A5-12); the scenario records the gap | Template version and flags | Use a version 2 template; patch level of the CA | n/a | as S-60 | as S-60 | Medium | none |
| S-67 | ESC6: set the "SAN from request attributes" flag on Example-Sub-CA, restart | Today: "not covered by this tool"; later a finding | CA policy flags | Clear the flag, restart | Flag clear | As the fix | CA administrator, local administrator | High (every template that allows it becomes a path) | `sub-ca01` |
| S-68 | ESC7: give a test account "Manage CA" on Example-Sub-CA | Today: not covered | CA security | Remove the entry | Entry gone | As the fix | CA administrator | High | `sub-ca01` |
| S-69 | ESC11: clear "enforce encryption for requests" on Example-Sub-CA, restart | Today: not covered | CA interface flags | Set the flag, restart | Flag set | As the fix | CA administrator, local administrator | High | `sub-ca01` |
| S-70 | ESC8: see S-46 | | | | | | | | |
| S-71 | A risky copy (as S-60) that is **not** published | Same pattern one severity step lower, marked Unpublished | Template list | Delete the copy | gone | Delete the copy | as S-60 | Low | none |
| S-72 | As S-60 plus a Deny entry for a group that contains the broad group's members | `Inferred`, `ReviewRequired` | Deny entry in the evidence | as S-60 | gone | as S-60 | as S-60 | Medium | none |

## 7. Batch 5: DNS, network, time, clients (Low to Medium)

Test names and test clients only. Never change the DNS record or the clock of a domain controller or a CA.

| Id | Inject | Expected findings | Diagnose | Fix | Verify | Restore and restore check | Rights | Risk | Checkpoint |
|---|---|---|---|---|---|---|---|---|---|
| S-80 | Create an alias that points at a name with no record, and name it in a test certificate's SAN or a test CDP entry | `CNAME_DANGLING` / `DNS_FAIL` | Alias chain | Point the alias at a real host | Resolves | Delete the alias | DNS administrator | Low | none |
| S-81 | Create a PTR record for a PKI host's address that names another host | `PTR_OTHER_HOST` | PTR against A | Correct the PTR | Finding gone | As the fix | DNS administrator | Low | none |
| S-82 | Block inbound TCP 80 on the CRL web host (after S-03) | `TCP_FAIL` or `TIMEOUT` on HTTP addresses; LDAP still passes | Layer results | Remove the rule | HTTP passes | As the fix | Local administrator on the web host | Low | none |
| S-83 | Set a test client's clock 10 minutes ahead and run the product there | `CLOCK_SKEW` (a CRL dated in the future) or sign-in errors | Time offset to the DC | Resync the clock | Finding gone | As the fix | Local administrator on the test client | Medium for that client | test client |
| S-84 | Remove the root CA certificate from the test client's computer root store (policy puts it back) | `CHAIN_UNTRUSTED_ROOT`, `LOCAL_STORE_MISSING` | Local store | Policy refresh | Finding gone | As the fix | Local administrator on the test client | Low | none |
| S-85 | Remove the test client's Enroll right on an autoenrollment template, trigger autoenrollment | `ENROLLMENT_FAIL` (event) | Event text | Put the right back | No new error event | As the fix | Enterprise Admins | Low | none |
| S-86 | Template copy with a 2-day validity; enroll one test certificate on the test client | `LOCAL_CERT_EXPIRING` | Not After | Renew or remove | Finding gone | Delete the certificate and the copy | Enterprise Admins; local user | Low | none |
| S-87 | Run with `-SkipNetwork`, and once off the network | Honest coverage: nothing claimed that was not tested | Coverage section | n/a | n/a | n/a | none | Low | none |
| S-88 | Block outbound LDAP on the test client | `DIRECTORY_UNAVAILABLE` / `DC_NOT_FOUND`; local evidence still shown | Layer results | Remove the rule | Directory read works | As the fix | Local administrator on the test client | Low | none |

## 8. Batch 6: not reversible without a checkpoint (High)

Checkpoints of **all** PKI servers and `dc01`, taken together with the servers shut down, and an agreed point to roll back to.

| Id | Inject | Expected findings | Diagnose | Fix | Verify | Restore and restore check | Rights | Risk | Checkpoint |
|---|---|---|---|---|---|---|---|---|---|
| S-90 | Renew the issuing CA certificate with a new key | Two generations, clear current and replaced; AIA and NTAuth hold both; CRLs per key | Generations on the Timeline | n/a (a healthy renewal) | No false finding | Roll back to the checkpoints; one generation again | Enterprise Admins | High | all |
| S-91 | Remove the issuing CA role and install it again with the same name and a new key | Leftover generation (as S-06), stale CRL objects | Object dates, CA certificate list | Clean NTAuth, AIA, CDP by hand | Findings gone | Roll back | Enterprise Admins | High | all |
| S-92 | Let the root CA's CRL run out (root CA service stopped), then restart the issuing CA service | Issuing CA does not start (`0x80092013`); root CRL `OBJECT_EXPIRED` | CA events 100, 48 | Publish the root CRL, start the issuing CA | Both CAs answer | Roll back or repair | Local administrator on both | High | all |
| S-93 | Remove a test CA role without cleaning AD | `STALE_CA_OBJECT`, stale references (review items, never "delete") | AD objects against a host that has no CA | Owner cleans AD by hand | Review items gone | Roll back | Enterprise Admins | High | all |
| S-94 | Root CA switched off for the whole test (offline-root behaviour) | `EXPECTED_OFFLINE` while its CRL is valid; offline-root CRL warnings by lifetime | CRL lifetime | Start it, publish | Pass | Start the root CA | Hypervisor | Medium | `root-ca01` |

## 9. Batches and their gate

| Batch | Content | Risk | Gate before it starts |
|---|---|---|---|
| 1 | The real lab faults (S-01 to S-09) | Low to High, safest first | The owner approves the private plan; checkpoints of the three PKI servers. **Steps 1 to 5 done 2026-11-29 (section 3.0).** Open: steps 6 to 8 (S-03, S-04, S-05, S-09) and one re-inject cycle per repaired fault |
| 2 | CA service, CRL and AIA publication, NTAuth and containers (S-20 to S-30) | Low to Medium | Batch 1 done and the lab healthy; PD-1 and PD-4 fixed, or their wrong output accepted as "expected today" |
| 3 | OCSP, NDES/SCEP, Web Enrollment, CES/CEP (S-40 to S-50) | Medium | Decisions of S-04, S-05 and S-09 made |
| 4 | Template and CA security (S-60 to S-72) | Medium to High | Test templates only; time-boxed |
| 5 | DNS, network, time, clients (S-80 to S-88) | Low to Medium | A test client exists |
| 6 | Not reversible without a checkpoint (S-90 to S-94) | High | Full checkpoints; the owner present |

**BUILD-4 end state (G1, 2026-12-02).** Every E3/E4 injection restored; the plain user of the second tree and its batch right removed; the offline root off. Final runs: administrator 219 findings, normal user 214 (not an administrator), exit 3 both, no Fail. Against the A2 baseline only intended changes: the issued-certificate option was off; `Example-Sub-CA3` appears (CA-side settings "needs rights" from the other tree, no CA database reader here); and the new Cert Publishers check finds a real gap in the lab, `Example-Sub-CA` is not in the Cert Publishers group of `branch.example.test` while it publishes templates that store certificates in AD (left as found).

## 10. Staged plan: migrate the legacy hierarchy and decommission it (owner decision D21; written in BUILD-3 F2, 2026-12-02; stage 1 in part done in BUILD-4)

A recorded scenario; each further stage needs its own approved plan (D2). Generic names: the legacy hierarchy is `Example-Root-CA`
(online Enterprise root on `root-ca01`) with `Example-Sub-CA` (`sub-ca01`); the new one is the offline root `Example-Root-CA2`
(`root-ca02`) with `Example-Sub-CA2` (`sub-ca02`) and its enrolment web services (`cepces01`, alias `enroll`), and since BUILD-4
`Example-Sub-CA3` on `sub-ca03.branch.example.test` for devices and NDES. **Changed against the first draft:** the forest's second domain
turned out to be a second tree (`branch.example.test`), not a child of `corp`; and NDES was moved by re-pointing the existing `ndes01`
(same host, account and HTTPS address, so no device profile had to change) instead of building `ndes02`. The old CA virtual machines are
exported, never destroyed.

**Stage 1 as done in BUILD-4 (2026-12-02).** Done: 1(b) `Example-Sub-CA3` (`docs/LAB-BUILD.md` §11), 1(c) in part (the device template
`Example-DeviceAuth` for the computers of both domains and the NDES device template `Example-SCEPDevice`), 1(d) and 2(e) together: NDES on
`ndes01` now issues from `Example-Sub-CA3` with new RA certificates (`docs/LAB-BUILD.md` §12). Not done: 1(a) (the second responder),
the Remote Desktop, domain controller and Kerberos replacement templates of 1(c). What was learned, for the remaining stages:
- Re-pointing NDES is an uninstall and install of the role configuration; plan for its two traps (leftover IIS metabase key, and the
  installing account needing local administrator rights on a CA host in another domain) and for about 10 minutes without SCEP.
- The old RA certificates stay in the NDES host's store and the old RA and device templates stay published on `Example-Sub-CA`; they are
  removed in stage 3 (unpublish) and stage 5 (delete the RA certificates when `ndes01`'s old configuration is no longer a fallback). The
  product does not yet name them as leftovers or tie NDES to its CA in the readiness (defects B4-01 to B4-03): fix before stage 3, so that
  stage 3's "before" run shows the dependency.
- The NDES host's HTTPS certificate still comes from `Example-Sub-CA` (template `Example-NDES-04`): it needs a new certificate from
  `Example-TLSWebServer` in stage 2(c) before `Example-Sub-CA` can retire.
- A CA in the second tree needs `CORP\Cert Publishers`, both domains' `Domain Computers` on its templates, and an SMB path across the router
  for HTTP publication; the same will hold for any later CA there.
- Still unproven: a real SCEP enrolment through the moved NDES (no in-box SCEP client; `private\LAB-NEEDS.md`). At every stage the tool runs twice (normal user
and administrator; the administrator also with `-IncludeIssuedCertificates` on a computer with the CA database reader) and the results are
kept as that stage's baseline; the product's "Decommission readiness" section (F3) is read for `Example-Sub-CA` and `Example-Root-CA`.

**What the lab inventory found (BUILD-3 F1, private file `MIGRATION-INVENTORY.md`; numbers only here).** `Example-Root-CA`: 3 valid
certificates, all CA certificates (the current and an older `Example-Sub-CA` generation, and **an issuing CA of a cloud PKI service
(bring-your-own-CA) signed by the legacy root**, valid to 2028). `Example-Sub-CA`: 17 valid certificates: Remote Desktop server
certificates of 7 servers (a GPO names a template that only `Example-Sub-CA` publishes), the 2 NDES registration-authority certificates
and 2 NDES HTTPS certificates, the Online Responder's signing certificate, a domain controller certificate of the second tree, 2 web
server certificates and 2 lab application certificates. 24 templates are published only on a legacy CA. The Online Responder on
`root-ca01` also serves `Example-Sub-CA2`, whose certificates name its address. Legacy AIA and CDP are LDAP only (the permanent fault).

| Stage | Steps | Risks | How to undo | Product: before -> after |
|---|---|---|---|---|
| 0. Baseline | Runs as both accounts; read "Decommission readiness" for both legacy CAs; export every legacy directory object (Enrollment Services, AIA, CDP, KRA, NTAuth values) | none | - | Two hierarchies; the permanent legacy faults; readiness "not ready" for both legacy CAs with the dependencies listed |
| 1. Build the replacement services | (a) An Online Responder for `Example-Sub-CA2` on a new host (`ocsp01`) or on `sub-ca02`'s web server; change `Example-Sub-CA2`'s OCSP address to it (new certificates only); keep `root-ca01`'s responder until every certificate that names it has expired or been reissued. (b) `sub-ca03` in the child domain, signed by the offline root (ceremony as in `docs/LAB-BUILD.md` §7), with HTTP AIA/CDP. (c) Replacement templates on `Example-Sub-CA2`/`Example-Sub-CA3`: Remote Desktop, domain controller and Kerberos authentication, NDES RA (copies), device certificates. (d) `ndes02` against `Example-Sub-CA3`. | A second responder answering for one CA with different signing certificates confuses nobody, but a missing revocation configuration answers "unauthorized"; templates published on two CAs at once give clients a choice (by priority) | Remove the new roles and templates (they are additive) | New: a third Enterprise CA under `Example-Root-CA2`, its HTTP CDP/AIA Pass; NDES found on `ndes02` and `ndes01`; the matrix shows the replacement templates; readiness of `Example-Sub-CA` unchanged ("not ready") |
| 2. Re-issue | (a) Change the Remote Desktop GPO to the new template; let servers renew (or `certutil -pulse`). (b) Domain controllers enrol from the new CA (autoenrolment of the DC template on `Example-Sub-CA2`). (c) Web servers (`web01`, `root-ca01`, `ndes01`) get certificates from `Example-TLSWebServer`. (d) The cloud PKI service: anchor a new issuing CA under `Example-Root-CA2` in the cloud service (its own procedure) and move devices to it. (e) NDES: new RA certificates from `Example-Sub-CA3` on `ndes02`; point device profiles at `ndes02`. | Services that pin a certificate thumbprint break; clients that do not trust `Example-Root-CA2` yet (outside the forest) reject the new certificates; the cloud PKI move is the longest and riskiest step | Re-enable the old template in the GPO; the old certificates stay valid until they expire | "This computer's certificates" move to the new CA; the issued-certificate summaries show the new templates growing; readiness of `Example-Sub-CA` lists fewer valid certificates (only those not yet replaced) |
| 3. Stop issuing on the old CAs | Unpublish every template from `Example-Sub-CA` and `Example-Root-CA` (the CAs keep running to publish CRLs and answer OCSP) | A forgotten client or service tries to enrol or renew and fails | Publish the templates again (RP-35 does one) | Warning "CA publishing nothing" (by design here); readiness "ready except for" the remaining valid certificates and directory entries; local certificates from unpublished templates: "cannot be renewed" (C3-14) on computers that still hold one |
| 4. Final long CRL | On `sub-ca01`: set the CRL validity beyond the last expiry of a still-valid certificate (or the CA certificate's own end), publish one base CRL, disable delta CRLs; copy it to every CDP location (LDAP here). Revoke what must not outlive the CA. | A CRL valid for years cannot be replaced once the CA is gone: everything that must be revoked has to be revoked before this step | Publish a normal CRL again (the CA still exists until stage 5) | `Example-Sub-CA`'s CRL "lasts N days" as Information, no overdue warnings later; readiness unchanged |
| 5. Remove the roles | Back up the CA (database and key, kept offline); uninstall Certificate Services on `sub-ca01`; remove NDES from `ndes01`, Web Enrollment, CES, CEP and the Online Responder (only after stage 1a's clients moved) from `root-ca01` | Removing the responder before its certificates expire makes OCSP fail (clients fall back to the CRL, slower); removing the CA does not remove its directory objects | Restore the CA from its backup on a rebuilt host with the same name (Microsoft's CA restore procedure) | `Example-Sub-CA` "did not answer"; its Enrollment Services object becomes a stale reference; NDES `ndes01` gone (expected once AD no longer names it) |
| 6. Clean the directory | Export, then remove: the Enrollment Services object and KRA entry of `Example-Sub-CA`, its NTAuth value, its CES/CEP addresses; **keep** its AIA and CDP objects until the last certificate it issued has expired (the CRL must stay reachable) | Removing AIA/CDP too early breaks revocation checks of every still-valid certificate; removing the NTAuth value breaks smart card logon with its certificates | Re-import the exported objects (`ldifde` or ADSI) | Stale-object findings gone (each kind tested in BUILD-3 F4 with a clean-up script); readiness "nothing found" except the kept AIA/CDP, which it names as needed until a date |
| 7. Export the old machines | Shut down `sub-ca01` (and `ndes01`), export the virtual machines to the agreed storage, keep the CA backup offline | Space on the host; the export must be tested once | Import the export | Unreachable references for the old host names in still-valid certificates (expected while they live); DNS A and PTR records of the removed hosts reported until removed |
| 8. Retire the legacy root (later, attended) | Once nothing valid chains to `Example-Root-CA` (the cloud PKI anchor moved, `Example-Sub-CA`'s certificate and all its children expired or revoked): final root CRL, remove the root from Certification Authorities, AIA, CDP and NTAuth (export first), uninstall, export `root-ca01` | Anything still chaining to the root fails at once on every computer | Re-publish the root certificate (`certutil -dspublish`) | One hierarchy left; readiness of `Example-Root-CA` "nothing found"; any certificate in a local store that still chains to it reported as an orphan |

Open before the next attended stage: the target host of the new responder (1a), the replacement templates of 1(c), the cloud PKI
service's own re-anchoring procedure, a SCEP test client, the product defects B4-01 to B4-03, and export space on the Hyper-V host
(`private\LAB-NEEDS.md` item 14). (The DNS names for `sub-ca03` are settled; `ndes02` is no longer needed.)

## 11. A move with a throw-away CA, and CRLs while a CA is off (LAB-9, 2026-12-25)

Done, restored and proven; the record is `docs/LAB-9.md`. For the move of section 10: the runbook has now been followed in a real move, there, back and there again.

**Second move (FIX-5, 2027-01-01).** The same with a CA whose name holds the name of its server, forward only, by the corrected runbook; retired afterwards, nothing left. For section 10 this matters: the names of both legacy
CAs must be compared with the names of their servers before the plan is made, and the key must be deleted from the old server by hand, because removing the role does not do it. Record: `docs/FIX-5.md` section 5.
