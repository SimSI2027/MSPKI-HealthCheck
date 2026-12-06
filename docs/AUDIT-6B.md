# Audit 6B: independent release audit, second half (2026-12-04)

Find and report only: no product code, test, tool, catalog entry, playbook entry or knowledge text was changed and nothing was fixed.
Scope: the groups of `docs/AUDIT-6-SCOPE.md` whose commits carry the co-author line of Opus 5.5 (NIGHT-1 `cf32fca..e80e9b5`, FIX-2
`6751742..f825c7a`, BUILD-2 `b1c91ac..88888d1`, FIX-4 `9551d9a..a6a4562`, JUDGE-1 `6f3a6a4`, FIX-5 `695de88..8c4958d`, BUILD-3
`bca8dfe..a772a90`, BUILD-4 `c7b4b45..4decef0`) and every commit after that document was last updated (`4f05be6`, `4decef0`, RECOVER-1
`24d08b3..812d905`, and the AUDIT-6A report commit `564d84b`). The Fable-built and Sonnet-built groups and the window were audited in
`docs/AUDIT-6A.md` and are not repeated. Lab names are replaced with the generic names of `docs/NAMING.md`; the real-name tables are
kept outside the repository.

This report is written Part by Part. A Part that is not here yet was not finished when the session ended.

## Verdict in one line

**Not ready for a test release.** The read-only scan engine is good: it detected seven of seven injected faults on the real lab with
honest confidence, and every "needs rights" was said, never guessed. The fix-script offer is not safe yet: one Blocker (a clean-up
script that would remove a running CA's directory object when only the computer it runs on cannot resolve the CA's name; the product
offered it in exactly that case, proven live) and ten High findings, eight of them in the catalog. 54 findings: 1 Blocker, 10 High,
24 Medium, 19 Low. Release verdict together with AUDIT-6A: Part H at the end.

## Findings

Severity: Blocker (must not reach a tester), High, Medium, Low. Fix type: engine, catalog or script, mechanical, documentation, design
decision. Evidence is a file and line, a value in a results file, or something observed in the lab on 2026-12-04.

| ID | Severity | Area | Evidence | Why it matters | Suggested fix | Fix type |
|---|---|---|---|---|---|---|
| A6B-01 | Blocker | Fix script RP-37 (remove the Enrollment Services object of a "retired" CA) | `src/Knowledge/FixScripts.Directory.psd1` entry at `:630`, script lines 28-33 and 40: the only test of "retired" is that the host name in the object does not resolve, or does not accept TCP 135 within 5 seconds, **from the computer that runs the script**; then `DeleteTree` (script line 48). The finding it is offered on is raised when this computer's DNS lookup of the CA host fails (`src/Analyzers/StaleReferences.ps1:263`, `:274-279`) and the certificate has not expired. The backup is a text list and the CA certificate; binary values are written as "<n bytes>" and the security descriptor (who may enroll at this CA) is not saved; "How to undo" has no command. Risk shown: "Low: it refuses a host that answers, so it removes only the object of a CA that is gone" | A CA that is switched off for patching, behind a firewall as seen from the admin workstation, or whose DNS record cannot be resolved on that workstation (a local DNS fault: the exact fault RP-44 exists for) is a live CA. The product then shows a Warning with a repair card, the script agrees with the finding because it repeats the same test from the same computer, and the CA disappears for every client of the forest. The statement under "Risk" is false | Do not offer. Make the topic guided. A script may come back only with proof that does not depend on this computer's view (no computer account for the host in the global catalog, every CA certificate expired, or a typed confirmation of the CA name), a full export (LDIF with the security descriptor) and an undo that is a command | catalog or script |
| A6B-02 | High | Fix script RP-41 (remove a "retired" CA's certificate from NTAuth) | Entry at `FixScripts.Directory.psd1:975`, script lines 40-44: it refuses only when an Enrollment Services object that holds the certificate is on a host that answers TCP 135. When no such object holds the certificate (a third-party or standalone CA that was put into NTAuth on purpose) there is no check at all; RP-04 refuses exactly that case (`:10`, script line 43). Offered on a finding whose confidence is Inferred (`StaleReferences.ps1:349`, `:363-366`) | Removing a certificate from NTAuth stops smart card and certificate logon with every certificate of that CA, forest-wide. With the same "does not answer from here" proof as A6B-01, a live CA can lose its logon trust | Do not offer until the guard of A6B-01 exists; refuse a certificate that no Enterprise CA of the forest ever carried (as RP-04 does); keep the finding guided while it is Inferred | catalog or script |
| A6B-03 | High | Fix script RP-33 (remove a "stale" enrolment service address) and its mapping | Mapping `{Category CES; DNS_FAIL; topic DNS_NO_ANSWER}` (`FixScripts.Enrollment.psd1`, RP-33 `AppliesTo`). The script treats the address as alive only when its host resolves **and** accepts a connection (script lines 40-41), from the computer that runs it. RP-03 (add the missing alias) is not mapped to Category CES. Risk shown: "Low" | The lab's own enrolment service is published under a DNS alias. If that alias record is deleted, or cannot be resolved on the admin workstation, the finding is the same DNS failure, and the only script offered removes the live service's address from the CA object: the opposite of the repair. The same happens when the server is down for an hour | Offer RP-33 only with proof that the host is gone (no computer account, or a typed confirmation); map RP-03 to the CES category; Risk Medium; an undo command built from the exported values | catalog or script |
| A6B-04 | High | Fix script RP-11 (add a CA certificate to its AIA object) | Entry at `FixScripts.Directory.psd1:180`. The only check of the certificate file is "basic constraints say CA" (script lines 33-34). A self-signed file is published with `certutil -dspublish -f <file> RootCA` (lines 31, 47), which also writes it to `CN=Certification Authorities`. No check that the file is the CA named in the finding or a CA of this forest (RP-10 has that check, `:98`, script lines 36-40). Backup, verify and undo look at the AIA object only. Risk shown: "Low: it adds a CA certificate that is already public ... nothing is removed" | With a wrong file (any root certificate) the script makes every computer of the forest trust that root. Nothing in the output says so, and the undo does not remove it | Require that an Enterprise CA object or the finding's thumbprint matches the file (fill the thumbprint from the finding); never publish as RootCA from this script; Risk Medium | catalog or script |
| A6B-05 | High | The rule that attaches a script to a finding | `src/Model/FixScripts.ps1:16`, `:123`: only Pass and Not applicable are excluded. `:92-111`: a rule reads status code, category, topic and message text only; never the confidence, the evidence or which cause the run supports. Run of 2026-12-04 as administrator: 8 findings carry a script; 5 of them have a first cause marked "Most common" with no supporting evidence, 1 is Inferred (RP-42 on a Warning), 2 are Information "nothing is lost yet" (RP-42). The card heading is "Proven fix script" (`src/Model/FixScriptView.ps1:199`) and the summary says "has a proven fix script" (`src/Gui/GuiSummary.ps1:129`) | "Proven" describes the script in a lab, not that this finding has the cause the script repairs. A user reads it as "this is the fix". AUDIT-6A A6A-07 and A6A-17 saw two cases; the rule itself is the cause | Offer only when the finding is Confirmed and the cause the script repairs is the one the run supports (a `Cause` id in the rule); otherwise show the script under "if you confirm this cause" with the confirm step first. See ruling G3 | design decision |
| A6B-06 | High | Fix script RP-16 (Require SSL on Web Enrollment, "ESC8") | `FixScripts.Web.psd1`, RP-16: "Why the fix works" says that over HTTPS Extended Protection binds the sign-in to the TLS channel, but the script sets only `sslFlags` (script line 54) and never reads or sets Extended Protection. RP-34 does set it for the enrolment web services. The builder's own proof records that after the script the product's ESC8 warning is gone | Microsoft's guidance for this relay attack (KB5005413) needs HTTPS **and** Extended Protection. After the script the relay over HTTPS still works and the product shows nothing: comfort that the check does not support | Set and verify Extended Protection (Required) on `/CertSrv` as RP-34 does, or change the text and keep a finding that says "Extended Protection was not checked" | catalog or script |
| A6B-07 | High | Fix script RP-09 (remove an unwanted CA manager, ESC7) | `FixScripts.CA.psd1:388`, script lines 441 and 458-461: every Allow entry of the principal whose mask has a manager bit is removed whole. The CA console writes one entry for all rights of a principal, so a group with Manage CA + Read + Enroll loses Read and Enroll too. "Why the fix works" says its Read and Request rights are left. The builder's proof used an entry with the Manage CA right only (private FIX-4 ledger) | A group that should keep enrolling (for example an operations group that was given Manage CA by mistake) can no longer request certificates after the "fix"; the text promises the opposite | Rewrite the entry without the two manager bits when other bits remain; prove it with a combined entry. To be proven live in Part E | catalog or script |
| A6B-08 | High | Fix script RP-34 (HTTPS only and Extended Protection for CES/CEP) | `FixScripts.Enrollment.psd1`, RP-34 script lines 83-87: by default every HTTP binding of the web site is removed and the server-wide firewall rule "World Wide Web Services (HTTP Traffic-In)" is turned off; `-KeepHttpBinding` is opt-in. No check for other content on the site. Risk text names "very old clients" only; restart impact "None"; Safety says "of the one site" | On a server that also serves the CRL and CA certificate folder, OCSP or NDES over HTTP (a common small-estate layout), revocation checking for the whole PKI stops. The firewall rule is found by its English display name | Keep HTTP unless `-RemoveHttpBinding` is given; refuse it when the site has other applications or virtual directories; find the rule by its name, not its display name; say it under Risk | catalog or script |
| A6B-09 | High | Fix script RP-43 (CA host firewall) and its mapping | `FixScripts.CA.psd1:548`: disables each local block rule that covers the caller's address on the RPC ports, whole (a rule for "any port, any program" included), and enables the CA allow rules. Offered on `{CA; TIMEOUT; NETWORK_TIMEOUT}`: the run knows only that TCP 135 timed out. Risk shown: "Medium". Proven with one named test rule only (private BUILD-4 ledger) | A block rule on a CA is often deliberate (tiering: only the management network may reach it). Disabling it opens everything that rule blocked, for every address it covered. The same table calls `CA_NO_ANSWER` guided because "the cause is not known from here" | List the rules and stop; act only on `-RuleName`; never disable a rule that covers more than the CA ports; Risk High | catalog or script |
| A6B-10 | Medium | Mapping of RP-18 (start the Online Responder service) | `{OCSP; HTTP_500 or SERVICE_FAILING; OCSP_ERROR_STATUS}`. Run of 2026-12-04: the responder answers HTTP 500 for `Example-Sub-CA3` while its service is **running** (observed on the host, read-only); the finding F0074 carries RP-18, and its first cause reads "Most likely: the service is stopped" with supporting evidence marked true | The script would say "nothing to do"; no harm, but the product names a cause that is false tonight and calls it most likely (judged in Part D). The coverage table's "for a stopped service; other error states are guided" is not enforced by anything | Attach RP-18 only when the run has evidence of the stopped service; otherwise guided | catalog or script |
| A6B-11 | Medium | Seven scripts restart Certificate Services without checking that it runs | `FixScripts.CA.psd1:155, 231, 306, 376, 464, 536` and `FixScripts.Enrollment.psd1:876` (RP-05, 06, 07, 08, 09, 26, 36): the precheck tests only that the service exists. RP-20 has the right check (`FixScripts.Web.psd1:411`). Live: RP-06 is offered for the legacy sub CA whose service is stopped tonight (F0059) | `Restart-Service` starts a stopped service: a CA stopped on purpose comes back; when it cannot start, the registry change is already made and the script ends "not fixed" with no rollback. "Restart impact" does not say it | Precheck: refuse or ask when the service is not running; say it in the entry | catalog or script |
| A6B-12 | Medium | Scripts that read the text output of tools (language) | RP-06 compares `auditpol` output with "Success and Failure"; RP-13 reads "CRL Number=" and RP-25 "Serial Number:" from `certutil -dump`; RP-32 reads "test passed" / "Certificate is valid" from `certutil -verifystore` and "DNS Name=" from the SAN text; RP-34 finds a firewall rule by its English display name; RP-28 reads `klist sessions` | On a non-English server: RP-25 ends "'good' is the right answer" for a revoked certificate and RP-13 "AD does not hold an older CRL" (both false, nothing changed); RP-06 restarts the CA on every run and ends "not fixed"; RP-32 refuses every certificate. The entries do not say "English only" | Use structured sources (registry, .NET, `auditpol /r` with the GUID), or state the limit and refuse on another UI language | catalog or script |
| A6B-13 | Medium | Fix script RP-44 (local DNS view) | `FixScripts.Dns.psd1`, RP-44: removes every local NRPT rule whose namespace covers the name (script lines 80, 99), DNSSEC or DirectAccess rules included; the backup keeps four columns only (line 96), so the undo cannot restore those; `Clear-DnsClientCache` runs inside the step named "Precheck (read-only)" (line 75) | A rule that exists for another reason is lost for good; a step labelled read-only changes state | Remove only rules that name DNS servers and nothing else; export the full rule; move the cache clear to the change step | catalog or script |
| A6B-14 | Medium | Fix script RP-23 (let the CA write to the publication share) | `FixScripts.Web.psd1`, RP-23: the account is any name ending in `$` (`ValidatePattern`, script line 22); no check that it is a CA of this forest or that the CA's publication list names this share. Without `-CaHost` it ends "Result: fixed" without a publication. The "How to undo" field gives `icacls <folder> /restore`, which needs the parent folder (the script header has it right) | Write access to the folder all clients fetch CRLs from, for any computer account typed; an undo line that fails as shown | Take the account from the CA object; refuse others; fix the undo text | catalog or script |
| A6B-15 | Medium | Risk labels that understate | RP-30 "Medium" although `-AnyProtocol` lets the service account act as any user at the CA host (protocol transition); RP-31 "Low" for enabling a disabled account (an account disabled by incident response looks the same); RP-35 "Low" for publishing a template again while RP-17 (the same action) is "Medium"; RP-33 and RP-37 "Low" (A6B-01, A6B-03); RP-11 "Low" (A6B-04) | The pill is green ("Low risk") on screen and in the report (`FixScriptView.ps1:168`): it is what a hurried reader sees | Re-rate with one written rule (who is affected if the target is wrong; reversible by command or not) | catalog or script |
| A6B-16 | Medium | An unproven branch inside a "proven" script | RP-29 `-RemoveFrom` removes a service principal name from another account. The entry's own proof text and `src/Knowledge/FixCoverage.psd1:32` say the duplicate could not be injected, so that branch never ran in the lab; the entry is still marked proven and offerable as a whole | "Proven in a lab" is shown for text that was never run | Remove the branch, or mark it in the script as not proven | catalog or script |
| A6B-17 | Medium | No entry explains how security software may see it | 0 hits for antivirus, EDR, Defender or "security product" in `src/Knowledge/FixScripts.*.psd1`, `src/Model/FixScriptView.ps1`, `src/Gui/GuiFixPage.ps1`. Scripts that change firewall rules and export the policy with `netsh` (RP-43), send a hand-built DNS query over UDP (RP-44), purge the Kerberos tickets of other logon sessions (RP-28), read a CA's files over the admin share (RP-13), write delegation and SPN attributes (RP-29, RP-30), rewrite the CA security value in the registry (RP-09), change NTAuth (RP-04, 10, 41) | Each is a pattern that endpoint protection reports as attacker behaviour on a tier-0 server. An operator who is not warned loses time with the security team, or the script is stopped half-way between "change" and "verify" | One sentence per entry ("what your security tooling may report, and why it is expected"); a general note on the fix screen | documentation |
| A6B-18 | Medium | "Offerable" is a shape test, and the proofs cover the easy case | `src/Model/FixScripts.ps1:51-90` and `tests/Fix4.Offerable.Tests.ps1`: non-empty texts, the form of the risk and restart lines, the four step comments in order, five date strings, a recorded finding that matches. Nothing tests that a precheck refuses anything. The private ledgers hold the five steps for all ten sampled entries (Part B3), each on the simplest target: RP-37 to RP-41 on a made-up CA whose names never resolved; RP-09 on a one-right entry; RP-43 on one named test rule; RP-44 on one simple rule; RP-33 on a host name without a DNS record | The label "proven" is true for the case that was run and says nothing about the wrong target, which is where A6B-01 to A6B-09 are | Add to the definition: one recorded refusal of a wrong target and of a healthy system per entry; tests that run each precheck against recorded states (read-only functions) | engine |
| A6B-19 | Medium | Coverage table classes four risky repairs as "offerable" against its own reasons | `src/Knowledge/FixCoverage.psd1:144, 149, 59, 109` (`STALE_CA_OBJECT`, `CA_LEFTOVER_NTAUTH`, `DNS_NO_ANSWER` for the CES case, `NETWORK_TIMEOUT`) against `:16` ("the product never deletes and never recommends deletion"), `:151` ("deletion is never automated"), `:17` ("the cause is not known from here"). The "When" texts ("only after the PKI owner confirms", "for a stopped service") are shown only when no script fits; the matcher does not enforce them | The table states the right principle and breaks it in the same file | Class these four as guided; make "When" a condition the matcher checks | catalog or script |
| A6B-20 | Low | Smaller script and text faults | RP-22: Safety says "acts only on a URL that answers 404", the code tests only "not 200" (script line 36). RP-02: a forest-wide reverse zone is offered for an Information finding; PKI needs no PTR records, the entry does not say "optional". RP-39: the delta CRL is not in the backup. RP-40: lines 37-44 compute values that are never used. RP-37: its rules for `TCP_FAIL` and `TIMEOUT` can no longer match (`StaleReferences.ps1:263`). RP-07 and RP-26 hard-code the default policy module key; RP-36 reads the active one. RP-01: a failed start ends with a raw error, not a "Result:" line. RP-10: cannot know that a CA was kept out of NTAuth on purpose, and does not say so. RP-17: also offered when NDES was retired and only its templates remain. Nine BUILD-3/BUILD-4 entries word their fields differently from their script header (no contradiction found). `docs/REMEDIATION-PLAYBOOK.md:188` has a tab character in place of "t" in "tests/fixtures" | Each is small; together they show the texts were not read against the code | Fix with the entries above | catalog or script |
| A6B-21 | High | Online Responder: HTTP 500 is explained as "service stopped" | `src/Knowledge/Diagnosis.Topics.Services.psd1:136`: the cause "the responder service is stopped" carries the signal `HTTP 500` with weight 40, so every HTTP 500 puts it first as "Most likely", marked as supported by the run. `tests/Build2.Ocsp.Tests.ps1:138` fixes that as the expected result. Start run of 2026-12-04: the responder of the legacy root answers HTTP 500 for one CA while its service is running (Part A, Part D) | "Most likely" on a guess. An HTTP status is not evidence of a service state; a broken revocation configuration, an expired signing certificate and an application pool fault give the same answer. It also feeds RP-18 (A6B-10) | Rank "service stopped" first only when the run saw the service state. Otherwise list the causes as "Possible" in the knowledge order. Change the test | engine |
| A6B-22 | High | A live CA can be called a leftover of a retired CA | `src/Analyzers/StaleReferences.ps1:263`: `$hostGone` is true when the CA probe failed with `DNS_FAIL`, that is, when **this computer** could not resolve the name. `:274-280` then reports "registered in AD, but its host does not answer" and `:290`, `:326-371` add one "leftover" finding per directory entry (NTAuth as a Warning). BUILD-4 fixed only the TCP and timeout case (`:281-287`). `tests/Build3.Leftover.Tests.ps1:21-22` uses one `DNS_FAIL` finding as the only proof that a host is gone | A DNS fault, a wrong DNS suffix or a split DNS view on the scanning computer turns a working CA into "leftovers to clean up", and the removal scripts follow (A6B-01, A6B-02). Microsoft's own guidance says never to delete an object because a tool marks it stale. The findings are "Inferred", which is honest, but the words are "leftover of a retired CA" | Say "this computer cannot resolve the CA host" and stop there, unless a second, independent sign exists (no computer account in the directory, every CA certificate expired, the DNS zone answers and has no record). Never the word "retired" from one failed lookup | engine |
| A6B-23 | Medium | Decommission readiness says "Ready except" when the deciding fact was not read | `src/Model/DecommissionReadiness.ps1:104`: verdict `NotReady` only with a blocking item, else `ReadyExcept`. When the issued-certificate inventory was not read (`:51-53`: every normal user, every run without the option, no reader on the computer) "valid certificates it issued" is unknown, and the verdict text is "Ready except for the listed items ... Nothing found that this CA must keep serving" (`src/Knowledge/Decommission.psd1:7`). `tests/Build3.Decommission.Tests.ps1:59` accepts it | More reassuring than what was checked, about the one action in PKI that cannot be taken back | A fourth verdict: "Not known: the certificates it issued were not read". No "ready" wording without the inventory | engine |
| A6B-24 | Medium | Template review: "broad group" is six fixed SIDs and no group is looked up | `src/Model/SecurityDescriptor.ps1:137-142`: Everyone, Authenticated Users, the built-in Users group, Anonymous, Domain Users and Domain Computers. A group that holds Domain Users (an "all staff" group), and other all-inclusive well-known groups (Interactive, Network, This Organization, Pre-Windows 2000 Compatible Access), are not broad. `src/Analyzers/TemplateSecurity.ps1:404`: such a template gets "no review pattern matched"; `:448-453`: the summary is a Pass whose evidence does not carry the limit (it is only in the coverage list, `src/Model/Coverage.ps1:206`) | ESC1 through a nested group is the common case in real forests. The Pass reads as "templates reviewed, nothing found" | Short term: put the limit into the summary Pass and into each "no pattern matched" line that has a non-default group with Enroll. Better: read the size or the members of such groups (the product already reads `tokenGroups` for the CES account) | engine |
| A6B-25 | Medium | CA auditing: a Pass without the audit-policy caveat | `src/Analyzers/CAConfiguration.ps1:159`: Pass "every CA event category is selected". The note that the Windows audit policy ("Certification Services" subcategory) cannot be read and must be on (`:148`) is attached to the Warnings only | With the audit policy off the CA writes no audit event at all, and the product shows a pass for auditing. A false comfort | Put the caveat on the Pass, or lower it to "selected on the CA; the Windows audit policy was not read" | engine |
| A6B-26 | Medium | CES delegation: a false warning for user-name-and-password endpoints | `src/Analyzers/EnrollmentServiceAccount.ps1:159`: delegation is expected for every endpoint that is not renewal-only; `:277` warns "may not act for clients at the CA". Microsoft Learn ("Certificate Enrollment Web Service overview"): delegation is not required when the service is on the CA host or when user name and password is the authentication method | A correct deployment for non-domain clients is reported as broken, with "requests fail with access denied" | Leave user-name-and-password endpoints out of `$needsDelegation`; say so in the evidence | engine |
| A6B-27 | Medium | Exit code: an admin-only check can still make a run "incomplete" for everyone | `src/Analyzers/CAConfiguration.ps1:115, 121`: the CA-side read that gets no answer (remote management closed, or the host name does not resolve) is `Skipped` / `NOT_TESTED`. `src/Model/ExitCode.ps1:31, 91, 109`: `NOT_TESTED` gives exit code 5, and 5 hides 3. `tests/Fix5.ExitCode.Tests.ps1:63` fixes it. Owner decision D19 says such a check "does not by itself make the run incomplete" | Remote management of CA hosts is commonly closed from a workstation. Every run there, by any account, ends "incomplete" for a check a normal user could never complete, and real warnings lose their exit code. A leftover CA object does the same | Owner decision: treat "no answer" of an admin-only read like its refusal (reported, counted in the coverage, not in the exit code) | design decision, then engine |
| A6B-28 | Medium | Online Responder: "answers correctly" without checking what a client checks | `src/Analyzers/EndpointHealth.ps1:670-672`: Pass "answers ... correctly" for a successful response. The signature, the signing certificate (validity, OCSP Signing purpose, issued by the CA) and `nextUpdate` are not checked (the Notes say the signature is not verified). `:571-579`: one CA certificate per CA name is asked about (the newest valid one) | A responder with an expired or wrong signing certificate still answers and passes; clients reject it. After a CA renewal with a new key the older generation is not asked about | Say "answered" instead of "correctly", or check the signing certificate (in-box classes can read it from the response). Ask once per valid CA certificate generation | engine |
| A6B-29 | Low | CA-side settings: the remote session does not require Kerberos | `src/Discovery/CAConfiguration.ps1:28-29`: `New-CimSession` over WSMan with the default authentication (Negotiate) | Where the WinRM client trusts hosts by a wildcard, an administrator's sign-in can fall back to NTLM toward a host named by a directory object | `-Authentication Kerberos`; a refusal is then "needs rights or Kerberos" | engine |
| A6B-30 | Low | Logic that depends on message wording | `src/Analyzers/Ndes.ps1:376` (`*answers SCEP requests*`), `src/Model/DecommissionReadiness.ps1:87, 91` (`It issues from`, `*found answering on the CA host*`), `src/Analyzers/CAConfiguration.ps1:114` (English WinRM error text). `tests/Build4.E4.Tests.ps1:247-252, 273-279` build the same wording by hand | A wording change (FIX-5 B6 made eight) or a non-English Windows silently ends the NDES-to-CA link, a decommission item or the "host not found" branch, and the tests still pass | Carry a field (a code or a role) on the finding and select by it | engine |
| A6B-31 | Low | Three CSV files skip the formula protection | `src/Model/EndpointTable.ps1:88`, `src/Model/LocalCertificateList.ps1:61` (own quoting), `src/Model/DecommissionReadiness.ps1:126` (`ConvertTo-Csv`). `src/Reporters/Export-MspkiCsv.ps1:19-24` has the protection and the other CSV files use it | Text from the environment (addresses from certificates, DNS names, template names) can start with `=`, `+`, `-` or `@` and run as a formula in a spreadsheet | Use `ConvertTo-MspkiCsvField` in all three | mechanical |
| A6B-32 | Low | Three statements stronger than their evidence | `src/Analyzers/EnrollmentServices.ps1:591`: "so clients do not use them" (policy of other computers is not seen; `:549` of the same file says so). `src/Analyzers/CertPublishers.ps1:76`: "Confirmed" although only direct members are read (`:83`). `src/Analyzers/EnrollmentServiceAccount.ps1:212`: **Fail** on an account whose role is inferred from a service name | Honesty rules | "nothing found here publishes them"; Inferred; Warning | engine |
| A6B-33 | Low | NDES leads from any HTTP service name are marked authoritative | `src/Discovery/NdesTemplateAccess.ps1:124-125`: every full host name in an `HTTP/` service name of an account that may enroll on an RA template; `src/Analyzers/Ndes.ps1:587-588` registers it with `-Trust 'Authoritative'` and the SCEP paths are asked there | Rule 4 allows standard paths only on hosts proven to be PKI. The host is a good guess, not proof, and can lie outside the forest's DNS zones | Keep the lead "Inferred"; probe only hosts inside the forest's zones unless SCEP evidence exists | design decision |
| A6B-34 | Low | Issued-certificate inventory: three small faults | `src/Discovery/IssuedCertificates.ps1:25, 209`: a capped read keeps the lowest request ids, the oldest certificates, and the "expiring within 30/60/90 days" numbers are still shown. `:102, 109, 262`: "Issued" includes expired and "expired" includes revoked. `:122` and `docs/DATA-MODEL.md:104`: ten requester account names per CA go into `results.json`, although the matrix keeps names out on purpose (`src/Model/TemplateMatrix.ps1:29`) | A capped CA shows the wrong end of its data; numbers that overlap; names in a file users share | Read newest first or hide expiry counts when capped; label the numbers; count requesters without names in `results.json` | engine |
| A6B-35 | Low | The staged show of results can stop half way | `src/Gui/GuiMapPage.ps1:130`: a stage result is dropped when the map generation changed (`:802`, `src/Gui/GuiMapView.ps1:801`: a new run start) and nothing restarts the chain. `src/Gui/GuiApp.ps1` `Add-MspkiGuiStageStep`: a step that throws is one warning line in the run log. By reading; not reproduced | A run started and cancelled while pages are being filled can leave the earlier result with Findings filled and the other pages not, with no notice | Restart the chain when the shown result outlives a generation change; show a notice on a failed step | engine |
| A6B-36 | Low | Weak tests in the audited groups | `tests/Build3.Decommission.Tests.ps1:55` (title says "ready except", the verdict is never asserted); `tests/Build4.E4.Tests.ps1:95` and `tests/Fix2.CaSettings.Tests.ps1:175` (a text search in a source file); the dialog guard is checked only by `tests/zzz-NoLeftovers.Tests.ps1`, so a targeted run does not see a swallowed refusal | Tests that pass while the feature is wrong | Assert the verdict; replace text searches by a run of the stage; check the guard in the harness too | mechanical |
| A6B-37 | Low | Online Responder: three requests where D15 says one; POST-only responders fail | `src/Analyzers/EndpointHealth.ps1:617` (a unique serial per run, which defeats the responder's cache), `:680`, `:733`. `:632-638`: a responder that accepts only POST or only SHA-256 is a Confirmed Fail | D15 allowed "one" request and "no nonce-driven state"; D20 added one. A unique serial makes the responder sign and cache one new answer per run. Third-party responders may be called faulty | Owner decision on the count; use a fixed serial; a second try with POST before a Fail | design decision |
| A6B-38 | Low | Decommission advice against Microsoft's procedure | `src/Knowledge/Decommission.psd1:12-22` covers replace or expire, a last long CRL, moving services, and the directory clean-up order. Missing against Microsoft Learn ("Decommission a Windows enterprise CA"): denying pending requests, a backup of the CA key and database before removal, the domain controller certificate clean-up. The file names no source | The knowledge rule is "sourced" | Add the three steps and the source | documentation |
| A6B-39 | Low | CA-side settings: two reading faults | `src/Analyzers/CAConfiguration.ps1:25-30`: the Domain Admins or Enterprise Admins group of **any** domain counts as a built-in manager. `:145-153`: any registry read error for the audit filter is reported as "not set" | A foreign domain's administrators as CA managers pass ESC7; a read error becomes a finding about auditing | Compare the domain SID with the forest's domains; separate "not set" from "not read" | engine |
| A6B-40 | Medium | A CA that is down: its AIA and CDP design is "not judged" with a false sentence | `src/Analyzers/HierarchyHealth.ps1:538-546`: "a certificate it issued" means a CA certificate only; `:562-567` then says "no certificate it issued was found". Live (both A2 runs): the legacy sub CA is stopped, the finding says so, and the same run lists two certificates of that CA on this computer (`local-certificates.csv`, `decommission-readiness.csv`) and reads a third from the NDES host's port 443 | The legacy sub CA's LDAP-only AIA and CDP, a permanent known fault, is missed whenever the CA is down, which is when it matters (see Part D, row 10) | Take the addresses from any verified certificate the run saw that this CA issued; correct the sentence | engine |
| A6B-41 | Medium | Stopped CA: a rule pushes the true cause down | `src/Knowledge/Diagnosis.Topics.Directory.psd1:123`: when the issuing CA's CRL is current in this run, the cause "stopped itself at start-up, revocation offline" loses 15 points. Live: the legacy sub CA stopped with service error 0x80092013 at boot (System log 7024, read on the host); the product ranks "stopped for maintenance" first and the true cause second, with the note "a start now would pass the check" | A CRL that is current now says nothing about the moment of the failed start. After a cold start of a whole site this is the usual cause, and the product argues against it | Remove the negative weight; with rights, read the service's exit code over the session already open for the CA-side settings and rank by it | engine |
| A6B-42 | Low | Coverage gives a wrong reason and drops the right one | `src/Model/Coverage.ps1:229`: with one unread CA and three CAs whose database reader is missing on this computer, the check says "not read on 4 CAs: the CA itself could not be read"; `:309` then leaves that reason out of the run's list. Live: both A2 runs | The user is not told that the management tools are missing, the one thing they could change | Give each reason with its own count | engine |
| A6B-43 | Low | The same PKI scores higher for a normal user | Computed with the product's own helpers from both A2 runs (`src/Gui/GuiMission.ps1:36`, `:90`, `:195`): administrator 72, normal user 82, both "Needs attention", both "13 of 20 checks ran". The two auditing warnings cost points only when they can be seen; the CA-side check counts as one partly-run check for both accounts | The number looks comparable between accounts and is not. AUDIT-6A judged the case where the band differs; here the band is the same | Say next to the number that it rests on fewer checks ("4 CAs: settings not read"), or count the CA-side check per CA (ruling G2) | design decision |
| A6B-44 | Low | Small accuracy points seen live | `src/Discovery/IssuedCertificates.ps1:158`: "the CA did not answer this account" for a CA whose service is stopped (reads as a rights problem). `src/Analyzers/Ndes.ps1:424`: an unresolvable account on the NDES templates is "deleted, or this account may not read it" even for a domain administrator. Enrolment events: one failed request gives two Warnings (events 13 and 82), and an event that carries 0x80094012 (template denied) ranks "template permission" third | Wording and ranking that send the reader the wrong way | Use the stopped-service wording; say "deleted" when the reader is an administrator; merge events of one request; rank by the error code in the event | engine |
| A6B-45 | Medium | A stopped CA: the services that depend on it are not named | Live proof E1-3: with Certificate Services stopped on `sub-ca02` both accounts got one Fail (`SERVICE_STOPPED`, Confirmed). The three enrolment web service addresses that serve only this CA kept their normal Information ("asks for sign-in, the expected answer"), and no finding said that enrolment through them, or the responder's data for this CA, now fails. Only the decommission-readiness list ties the service to the CA | The engineer sees one red line and not the outage behind it; the web service looks healthy while every request through it fails | Name in the CA's Fail what depends on it (enrolment web services, NDES, responder), from the data the run already holds | engine |
| A6B-46 | Medium | Online Responder: one CA is asked about per responder address | `src/Analyzers/EndpointHealth.ps1:571-579`: the request is built from the newest CA certificate among all CAs that name the address (`$c[0]`). Live: the lab responder serves three CAs under one address; every run of this audit sent its requests (test serial, cache test, revoked serial) for `Example-Sub-CA3` only (run evidence: "Found in" three CAs, one request). Asked directly (anonymous, the product's own request builder), the responder answered for all three; its data for `Example-Sub-CA` was four days old and nothing looked at it. Coverage says "Online Responders tested" | A responder whose configuration for one CA is broken (an expired signing certificate is the common case) passes when another CA on the same address works; the stale-answer check (D20) covers one CA of three | Send the request once per CA that names the address; say per CA what was tested | engine |
| A6B-47 | Medium | One CA that cannot be reached takes five whole checks out of the count | Live proofs E1-5 and E-extra: one extra Enterprise CA object whose host does not resolve changed "18 of 20 checks ran" to "13 of 20" and the exit code from 3 to 4, although each of the five checks ran for the four other CAs. The same area text says both "each CA's own settings read" and "CA settings not read" (`Coverage.Areas[].Text` in results.json of that run) | A leftover object of a retired CA, which is common, makes the whole run look a third unchecked; the two halves of the sentence contradict each other | Count per CA ("ran for 4 of 5 CAs") and drop the first half of the sentence when the second applies | engine |
| A6B-48 | Medium | A CA whose host is gone: side findings with causes that cannot apply | Same runs. Besides the right Warning (stale CA object) the unreachable CA got a Fail "host does not resolve", and Warnings "chain ends in a root this computer does not trust" (first cause: Group Policy has not delivered the root), "CA certificate not in the Certification Authorities container" and "publishes no template" (first cause: `LoadDefaultTemplates=0`). `src/Analyzers/CertPublishers.ps1:59` is `NOT_TESTED`, which `src/Knowledge/Diagnosis.psd1:92` maps to the topic `SERVICE_NOT_TESTED` (`Diagnosis.Topics.Services.psd1:86`): first cause "HTTPS on the host is broken for every site" on a finding about a group membership. The CA-side-settings finding says "its name does not resolve" and then gives "WinRM is turned off" as the first cause | Five lines, four wrong first causes, for one fact: the CA is gone (or unreachable from here) | When the stale-CA finding exists, fold the others into it or give them that cause; give `CertPublishers.ps1:59` its own topic | engine, knowledge base |
| A6B-49 | Low | The same condition is "not tested" once and "unexpected error" once | Live: a CA host with no DNS record gave Skipped `NOT_TESTED` for the CA-side settings ("its name does not resolve"); a CA host whose lookup failed with a DNS error gave Error `INTERNAL_ERROR` "Unexpected error while reading the CA-side settings (The WinRM client cannot process the request because the server name cannot be resolved)", for both accounts | "Unexpected error" reads as a product fault | Treat every name-resolution failure of the remote read the same way | engine |
| A6B-50 | Low | Fix scripts, seen while running them as offered | (a) RP-38 and RP-39 as offered refuse whenever the CA certificate is still valid and name the switch `-NoValidCertificateLeft`; the offer says "Nothing to fill" (safe, but the offer could say that the first run will refuse). (b) RP-28: `src/Knowledge/FixScripts.Enrollment.psd1:95`: when the directory cannot be read the identity check prints "account not checked" and the script goes on; in an administrator remoting session that is always the case, so its guard "refuses when the identity is disabled or locked out" does not act there. (c) RP-14: `FixScripts.Directory.psd1:531` says "broad enrollment is not dangerous here" on a template for which the line above lists ESC1 and ESC15. (d) One address, two first causes: the Fail of a stopped enrolment pool says "pool stopped" (right) and the stale-reference Information for the same address says "the pool identity cannot read what it needs" | Small, but each is a sentence a tester will read | Reword; make (b) stop when the check cannot be made, or say so in "Where to run" | catalog or script |
| A6B-51 | Medium | The documents do not say how the CA-side read looks to security software | `README.md:158-160` (Safety) names one remote query, the state of `CertSvc`; `README.md:179-180` ("Warn your security team") lists templates, CA properties, the CA database view and SCEP. Neither names the remote management session (WS-Management) that an administrator's run opens to every CA host to read the Certificate Services registry key with its security (`src/Discovery/CAConfiguration.ps1:28-29`). `docs/USER-GUIDE.md:29` says only "remote management rights". `docs/RESEARCH.md:185-193` explains it, for developers. The privacy box (`USER-GUIDE.md:7-8`) does not say that the issued-certificate option writes requester account names into `results.json` and `issued-certificates.csv` | The test round has a security reviewer and an administrator run (step 15); that run is the one monitoring will flag, and the reviewer was not told | Add the session and the registry read to Safety and to the warning; name requester names in the privacy box | documentation |
| A6B-52 | Medium | The documents promise more about fix scripts than the product keeps | (a) "Proven fix script ... each proven by inject, detect, fix, verify and undo" (`README.md:130`, `docs/CHANGELOG.md:10-15`): live, RP-18 is offered for a fault it cannot repair (Part E). (b) "a clean-up script refuses a CA whose host still answers" (`USER-GUIDE.md:109-110`, `CHANGELOG.md:39-40`): true only as seen from the computer that runs it (A6B-01, live). (c) "A name that only this computer cannot resolve (a local name-resolution rule) now has a proven fix script (RP-44)" (`CHANGELOG.md:94`): RP-44 is mapped to CDP and AIA addresses only; for a CA host under exactly such a rule the product offered RP-37 to RP-41 and not RP-44 (Part E). (d) `CHANGELOG.md:39-40` pairs five kinds of leftover (AIA, CDP, KRA, NTAuth, trusted root) with RP-37 to RP-41; RP-37 removes the Enrollment Services object and no script exists for the trusted-root entry. (e) `docs/TEST-ROUND-1.md:126`: the exit criterion "No fix script was offered for a finding it does not fit" is already failed in the lab; `:104` defines "a fix script would damage a healthy system" as a Blocker, which is A6B-01 | Testers are told to trust exactly the two properties that failed | Correct the sentences when A6B-01, A6B-10 and A6B-22 are fixed, not before | documentation |
| A6B-53 | Low | Smaller claims that do not match the product | "one anonymous OCSP request per responder address" (`README.md:10`, `CHANGELOG.md:28`): three are sent, for one CA (A6B-37, A6B-46). "A check that only an administrator can complete does not make a run incomplete" (`README.md:76-77`, `USER-GUIDE.md:36-37`, `CHANGELOG.md:19-21`): one case still does (A6B-27). A normal user sees "Cause not known" for a stopped CA service (`README.md:143-145`, `USER-GUIDE.md:30`): in this lab the normal user got Confirmed "not running" in every run. `USER-GUIDE.md:4` describes the product "after session BUILD-3", two sessions ago. `README.md:197` tells a developer to run `Invoke-Pester .\tests`; the project rule is the wrapper `tests\Invoke-MspkiTestSuite.ps1` | Each is small; together they are what a careful tester checks first | Correct the five sentences | documentation |
| A6B-54 | Low | Playbook and lab guide as teaching material: structure | `docs/REMEDIATION-PLAYBOOK.md`: RP-01 to RP-05 appear twice, the older text first, with symptoms that are no longer true (`:52-53` "today it says ... PERMISSION_DENIED ... product defect PD-1"); `:43` says RP-06 to RP-09 "repair faults the product does not detect today" (it detects them and offers RP-06, Part E). The entry format declared at `:17-33` (Symptom, Cause, How to confirm, Sources, Notes) is not the format of the 44 generated entries. Entries are in session order with no index from a finding to its entry; how to inject a fault is not in the entries (six links to `docs/SCENARIOS.md` in 3,849 lines). `:188`: a broken path (a tab in place of the first letter of `tests/fixtures`). `docs/LAB-BUILD.md:12` says `root-ca02` is "Left running", section 7.9 says it is shut down; the title names the first of twelve sections; seven headings carry session names | A learner meets the stale text first and cannot find an entry from a finding | Remove or mark the earlier RP-01 to RP-05 block, add an index by finding, one line per entry on how to inject, retitle the lab guide | documentation |

## Part A: start

- Leftover check at the start: clean. Ledger and prompt saved outside the repository.
- Product code since AUDIT-6A's commit (`564d84b`): unchanged (the working tree was clean at that commit), so the full suite was not run.
- A2, two runs on 2026-12-04, both of product 0.1.x at `564d84b`:

| Account | Exit code | Findings | Fail | Warning | Information | Pass | Skipped | Not applicable |
|---|---|---|---|---|---|---|---|---|
| `CORP\pki-admin` (administrator, with the issued-certificate option) | 4 | 210 | 2 | 9 | 72 | 114 | 10 | 3 |
| `CORP\std-user` (scheduled task, not an administrator) | 4 | 205 | 2 | 7 | 69 | 111 | 13 | 3 |

- Both Fails are **real faults found in the lab, not injected by this audit**: after the owner's checkpoints all servers had restarted;
  Certificate Services on the legacy sub CA (`Example-Sub-CA` on `sub-ca01`) had stopped itself at start-up (service control manager
  event 7024, revocation server offline), and the Online Responder on `root-ca01` answers HTTP 500 for `Example-Sub-CA3` while its
  service runs. AUDIT-6A's runs two days earlier ended with exit code 3. Both are used in Parts D and E and reported there.

## Part B: the fix-script catalog

Method: every catalog file read as data (`Import-PowerShellDataFile`, never run); each of the 44 script texts read line by line with
its fields; the matcher and the view read in full; the catalog compared with the playbook by a script; the private session ledgers read
for the proofs; the coverage data compared with section 11 of `docs/FIX-MODE.md` and with the findings of the A2 run. No script was run
in this Part (six are run in Part E).

### B1. The rule

- **Can a script be offered when the run has not confirmed the cause? Yes** (A6B-05). The matcher looks at four fields and never at
  confidence or causes. In the A2 run: RP-42 on an Inferred Warning and on two Information findings; RP-01, RP-03 and RP-42 on findings
  whose first cause is "Most common" without evidence; only RP-06 (twice) and RP-18 sit on a first cause marked "Most likely", and for
  RP-18 that mark is wrong tonight (A6B-10).
- **Can one script be offered for several causes that share a status code? Yes.** RP-18 (any responder error), RP-43 (any timeout of a
  CA's RPC port), RP-24 (any refusal on TCP 80: its rule has no category and no topic), RP-32 (any TLS name or handshake failure of a
  CES address), RP-33 (any DNS failure of a CES address), RP-37 (any DNS failure of a CA host), RP-15 (any unreachable NDES), RP-03 and
  RP-44 together on one DNS failure (opposite causes; here each script's precheck refuses the other's case, which is the right design).
  RP-14 serves seven template patterns, which is sound, because the script works the condition out again by itself.
- **Can a non-offerable entry reach the screen, the report or the saved file? No path found.** Screen (`src/Gui/GuiFix.ps1:48, 87,
  109`), report (`src/Reporters/Export-MspkiHtml.ps1:159`) and the copied or saved text (`FixScriptView.ps1:160`) all come from
  `Get-MspkiFixScriptView`, which takes its entries only from `Get-MspkiFixScriptMatch`; that function drops an entry unless it is
  marked offerable **and** passes the definition (`FixScripts.ps1:127`). The window checks stored ids against the catalog as it is now
  (`GuiFix.ps1:81-88`). RP-45 (not offerable) is named in no knowledge text. This gate is good and must not be weakened.
- **Is the definition strong enough? No** (A6B-18): it proves the shape of an entry and that five dates exist.

### B2. Every entry

43 offerable entries and RP-45. "Refuses" lists what the precheck was read to refuse. Verdict: **A** safe to offer as is, **B** offer
after the listed changes, **C** do not offer. A6B-17 (no word about security software) applies to every entry and is not repeated.

| Entry | What it changes | Refuses (wrong target, healthy system, second run) | Backup and undo | Risk and restart shown, and are they honest | Mapped finding right? | Verdict |
|---|---|---|---|---|---|---|
| RP-01 start Certificate Services | starts the service | not a CA host; running: nothing to do; disabled: refuses | a record only (nothing to restore); undo is a stop | Low / none: honest | yes (`SERVICE_STOPPED`, Confirmed) | A |
| RP-02 reverse zone and PTR records | new DNS zone, forest-wide by default, PTR records | zone exists here or on another server; address mismatch | list of zones; undo removes the zone | Low: honest, but the entry must say PKI does not need it | Information finding: optional work shown as a fix | A (word it as optional) |
| RP-03 add a DNS alias | one CNAME | zone not here; record exists; name resolves; target does not resolve | state written down; undo removes the record | Low: honest | also attached to a name outside the forest's zones (A6A-17, seen again in A2) | A (narrow the rule) |
| RP-04 leftover certificate in NTAuth | removes one NTAuth value | not same name as an Enterprise CA; an Enterprise CA or an AIA object still holds it; second run | every value as a file; undo is one command | High: honest | yes | A |
| RP-05 DCOM limits of a CA host | registry flag, restarts the CA | not a CA host; limits already right; group lacks Authenticated Users | registry export; undo is `reg import` | High / restart: honest | several causes share the code; the precheck sorts them | B (A6B-11) |
| RP-06 CA auditing | audit filter, audit policy, restarts the CA | not a CA host | filter value, audit policy file | Low / restart; overwrites a chosen subset with "all" without saying; the undo restores the whole audit policy | yes (setting read by the run) | B (A6B-11, A6B-12) |
| RP-07 ESC6 flag | policy flag, restarts the CA | not a CA host; flag clear | registry export | honest | yes | B (A6B-11) |
| RP-08 ESC11 request encryption | interface flag, restarts the CA | not a CA host; already set | value recorded | honest; non-Windows RPC clients not named | yes | B (A6B-11) |
| RP-09 ESC7 CA manager | removes the principal's Allow entries, restarts the CA | built-in administrators; the last manager; second run | binary security value; undo writes it back | Medium: removes more than it says | yes | B (A6B-07, A6B-11) |
| RP-10 add CA certificate to NTAuth | adds one NTAuth value | not carried by an Enterprise CA object; expired; already there | every value as a file | Medium: honest | yes; cannot know a deliberate exclusion | A |
| RP-11 add CA certificate to AIA | AIA object, and Certification Authorities for a self-signed file | not a CA certificate; already there | AIA values only | Low: wrong for a root | yes, but the file is not tied to the finding | B (A6B-04) |
| RP-12 template name without object | removes one name from a CA's list | no such CA; name not listed; object exists | the list as text | Low: honest | yes | A |
| RP-13 stale CRL in AD | writes the CA's own CRL files to its CDP object | no CDP object; file missing; AD not older | the CRLs AD serves now; undo is one command | Low: honest | yes | A (English only, A6B-12) |
| RP-14 broad rights on a risky template | removes Allow entries of broad groups | template missing; no broad write and no dangerous setting; second run | access rules as SDDL; undo is exact | Medium: honest | yes: the script works the pattern out itself | A |
| RP-15 NDES pool or site | starts them | not there; running | a record | Low: honest | topic also covers a firewall or a host that is down: the precheck then says so | A |
| RP-16 Require SSL on Web Enrollment | `sslFlags` on `/CertSrv` | no `/CertSrv`; already required; HTTPS not working | IIS backup | Medium; the text promises Extended Protection | yes | B (A6B-06) |
| RP-17 publish service templates | adds names to a CA's list | no such CA; no template object; already listed | the list as text | Medium, with the right warning | also when NDES is retired | A |
| RP-18 start the Online Responder | starts the service | not a responder; running; disabled | a record | Low: honest | no: any responder error (A6B-10) | B (mapping) |
| RP-19 responder application pool | starts the pool | pool missing; running | IIS backup | honest | yes (503) | A |
| RP-20 publish a missing CRL | new base and delta CRL | name not this CA's; no share target; CA not running; address answers 200 | CRL files | honest | yes | A |
| RP-21 content types | IIS MIME map | already right | IIS backup | honest | yes | A |
| RP-22 double escaping for a delta CRL | request filtering of one folder | address answers 200 | IIS backup | honest; Safety text and code differ | yes | B (one line, A6B-20) |
| RP-23 CA write access to the share | share and NTFS rights | account without `$` | share rights, ACL file; undo line wrong | Medium; grants to any computer account | cannot tell "lost the right" from "never had it by design" | B (A6B-14) |
| RP-24 start the web site | starts site and service | running | a record | honest | rule has no category or topic | A (narrow the rule) |
| RP-25 stale "good" from the responder | recycles the responder's pool | proves the fault itself first | none needed | honest | yes (exact message) | B (A6B-12: a false sentence on non-English Windows) |
| RP-26 ESC16 | registry list, restarts the CA | not a CA host; already right | registry export | honest | yes | B (A6B-11) |
| RP-28 CES/CEP pools and site | starts; optional stored password; optional ticket purge | no site or pools; identity disabled or locked | IIS backup | Low: honest | yes | A |
| RP-29 SPN of the enrolment service | adds an SPN; `-RemoveFrom` removes one elsewhere | a third owner | attribute values | Medium | yes | B (A6B-16) |
| RP-30 constrained delegation | delegation list; `-AnyProtocol` adds protocol transition | unconstrained delegation | values as text; undo has no command | Medium: too low with `-AnyProtocol` | yes | B (A6B-15) |
| RP-31 enable or unlock the service account | account flags | account without an HTTP SPN | values as text | Low: too low | yes | B (A6B-15) |
| RP-32 TLS binding | removes and adds the 0.0.0.0 binding | no usable certificate | IIS backup | Medium; no rollback when the add fails; picks the certificate itself | rule has no topic | B (A6B-12; rollback) |
| RP-33 stale enrolment address | removes one value of the CA object | host resolves and connects | values as text; undo by hand | Low: false | no (A6B-03) | **C** as mapped |
| RP-34 HTTPS and Extended Protection | SSL flags, Extended Protection, web.config, HTTP bindings, a firewall rule | already right | IIS backup, web.config copy | Medium / none: understated | yes | B (A6B-08) |
| RP-35 publish a template again | adds one name to a CA's list | no template object; no CA object | the list as text | Low: too low; no look at the template's own risk findings | the finding is a consequence, not a confirmed fault | B (A6B-15) |
| RP-36 renewal-on-behalf flag | policy flag of the active module, restarts the CA | not a CA host; already set | registry export | honest | yes | B (A6B-11) |
| RP-37 Enrollment Services object of a retired CA | deletes the object | host resolves and answers TCP 135 | text and certificate; not restorable by command | Low: false | raised on this computer's DNS failure | **C** (A6B-01) |
| RP-38 AIA object of a retired CA | deletes the object | registered host answers; a CA certificate still valid unless `-NoValidCertificateLeft` | certificates as files; undo is one command | Low: acceptable with the switch | Inferred finding | B (same proof of "retired" as A6B-01) |
| RP-39 CDP object of a retired CA | deletes the object and an empty container | as RP-38 | base CRL only (no delta) | as RP-38 | Inferred finding | B |
| RP-40 KRA object of a retired CA | deletes the object | registered host answers | certificates as files; undo by hand | Low | Inferred finding | B |
| RP-41 retired CA in NTAuth | removes one NTAuth value | a holder CA whose host answers | every value as a file; undo is one command | Medium | Inferred finding | **C** until A6B-02 is fixed |
| RP-42 Cert Publishers of another domain | adds the CA's computer account to one group | unknown CA; not exactly one computer account; already a member | member list | Low: honest; "every CA is meant to have it" is not a Microsoft rule | offered on Information and Inferred findings | A (script); B (rule, A6B-05) |
| RP-43 CA host firewall | disables block rules, enables allow rules | not a CA host; nothing blocks | firewall policy export | Medium: too low | cause unknown to the run | B (A6B-09) |
| RP-44 local DNS view | removes local NRPT rules, clears the cache | the domain's DNS does not answer the name either | four columns of each rule | Low | shares its rule with RP-03 (right) | B (A6B-13) |
| RP-45 member time source | time service settings | a domain controller; Group Policy sets the source | registry export | honest | not offerable: no check finds the fault yet | not offered (correct) |

Count of the 43 offerable entries: **A 16** (RP-01, 02, 03, 04, 10, 12, 13, 14, 15, 17, 19, 20, 21, 24, 28, 42; four of them with a
wording or rule note); **B 24**; **C 3** (RP-33, RP-37, RP-41).

Technically correct and worth keeping: the flag values in RP-07, RP-08 and RP-36 are the documented ones; RP-04's three-part proof of a
leftover; RP-10's "only a certificate an Enterprise CA object carries"; RP-13's "never an older CRL over a newer one"; RP-14 working the
dangerous setting out again; RP-20's check that the file name belongs to this CA and that the CA runs; RP-34's use of the KB5005413
settings; the uniform "Result: fixed / not fixed / nothing to do" lines; the header the product adds to a copied script ("A proof in a
lab is not a guarantee for your environment", `FixScriptView.ps1:158`).

### B3. Catalog against playbook, and the proofs

- For all 44 entries the playbook section and the catalog entry are the same: script text identical (compared character by character
  after line-ending normalisation), ten fields present word for word, session name and five dates equal. This is by construction (the
  playbook block is generated from the catalog), so it is not independent evidence: an error in one is in both (A6B-06, A6B-14).
- Proofs, sample of ten (RP-45, 44, 43, 42, 41, 37, 33, 29, 25, 09), read in the private ledgers of FIX-4, FIX-5, BUILD-3 and BUILD-4.
  Each has write-ahead inject lines, run labels for both accounts, the fix, the verify run and the undo, with times that agree with the
  catalog dates (UTC). What the ledgers also show: RP-42's fault was **missed** at its first injection and detected only after a check
  was added in the same session (the recorded detection is the second one); RP-45's was missed and stays not offerable (consistent);
  RP-29's remove branch was never run (A6B-16); RP-09, RP-33, RP-37 to RP-41, RP-43 and RP-44 were proven on the simplest target only
  (A6B-18). The builder's ledger of BUILD-4 records that a firewall block made the product call a live CA retired and names RP-41 as
  dangerous there; the fix that followed covers a timeout and a refused connection, not a DNS failure (A6B-01).

### B4. The coverage table (section 11 of `docs/FIX-MODE.md`)

The document and `src/Knowledge/FixCoverage.psd1` agree (160 topics: 45 offerable, 70 guided, 11 nothing yet, 34 nothing to repair).
Sample of fifteen:

| Topic | Class in the table | Right? |
|---|---|---|
| `CA_SERVICE_STOPPED` | offerable | yes: the run confirms the state the script repairs |
| `CA_AUDIT_OFF` | offerable | yes: the run reads the setting (administrator) |
| `STALE_CA_OBJECT` | offerable | **no: must be guided** (A6B-01, A6B-19) |
| `CA_LEFTOVER_NTAUTH` | offerable | **no: must be guided** (A6B-02) |
| `DNS_NO_ANSWER` | offerable (two scripts) | half: the alias case yes; the CES case **guided** (A6B-03) |
| `NETWORK_TIMEOUT` | offerable | **no: guided**, or a list-only script (A6B-09) |
| `OCSP_ERROR_STATUS` | offerable "for a stopped service" | the class is right, the condition is not enforced (A6B-10) |
| `ESC8` | offerable | yes after A6B-06 and A6B-08 |
| `CA_NO_ANSWER` | guided | yes ("the cause is not known from here") |
| `CA_CERT_EXPIRING` | guided | yes: a key ceremony |
| `CDP_LDAP_ONLY` | guided | yes: a design change that affects only new certificates |
| `CA_LEFTOVER_ROOT` | guided | yes: forest-wide trust |
| `EXPECTED_OFFLINE` | nothing to repair | yes |
| `CA_SETTINGS_NEEDS_RIGHTS` | nothing to repair | yes |
| `CRL_EXPIRED` (online CA) | nothing yet | yes, and it is the clearest case of "nobody wrote the script" (below) |

- **Guided steps that should stay guided because automation is too risky:** CA certificate renewal (`CA_CERT_EXPIRED`,
  `CA_CERT_EXPIRING`, `CA_CERT_WEAK`), everything on the offline root (`OFFLINE_ROOT_CRL_*`), `CA_LEFTOVER_ROOT`, `CHAIN_UNTRUSTED_ROOT`
  and `TLS_UNTRUSTED` (trust changes), `ESC5`, `ESC14`, `OID_LINK_BROKEN` (identity decisions), `KRA_*` (key archival),
  `CES_DELEGATION_UNCONSTRAINED`, `STALE_DC_OBJECT`; and, added by this audit, `STALE_CA_OBJECT`, `CA_LEFTOVER_NTAUTH`, the CES case of
  `DNS_NO_ANSWER` and `NETWORK_TIMEOUT`.
- **Classed below "offerable" only because nobody wrote or proved the script:** the eleven "nothing yet" topics, in order of value:
  `CRL_EXPIRED`, `CRL_EXPIRING`, `CRL_PUBLICATION_OVERDUE`, `CRL_PUBLICATION_FAIL` and `CRL_NUMBER_MISMATCH` for an online CA (the
  repair is the publication RP-20 already performs, with the same prechecks); `PTR_MISSING` and `PTR_OTHER_HOST` (optional);
  `ENROLLMENT_OBJECT_CERT_MISMATCH`; `LOCAL_STORE_MISSING`; `CES_ACCOUNT_NO_CA_READ`; `CES_SPN_DUPLICATE`. Also `CLOCK_SKEW` for a
  member's time source: the script exists (RP-45) and the check does not.

## Part C: the engine work built by Opus

Method: the code and its tests were read for each item; 50 tests were read in full and the test lists of five more files. No test
was run in this Part (no product code changed since AUDIT-6A). Findings A6B-21 to A6B-39. The live checks of the same items are in
Parts D and E.

### C1. CA-side settings (auditing, ESC6, ESC7, ESC11, ESC16)

- **Mechanism.** `src/Discovery/CAConfiguration.ps1`: a CIM session over WSMan to the host that the CA's Enrollment Services object
  names, then read methods of the registry provider only (`:32-63`). Each operation and the whole read have a time limit in a
  separate runspace (`:112-115`); with `-SkipNetwork` nothing is contacted (`:107`). Read-only and bounded: **good**.
- **What a normal user is told.** A refusal is `Skipped` / `PERMISSION_DENIED`, shown as "needs rights"
  (`src/Analyzers/CAConfiguration.ps1:105-110`): distinct, never a pass, never silence: **good, do not break**.
- **Judgement.** ESC6 Fail (`:163-168`), ESC11 Warning (`:190-195`), ESC16 (`:199-206`), ESC7 (`:209-235`) read the active policy
  module's flags and the CA security. Faults: A6B-25 (auditing Pass), A6B-29 (Kerberos not required), A6B-39 (any domain's
  administrators; read error shown as "not set"), A6B-27 (exit code).
- **AV/EDR.** Remote management plus a remote read of the Certificate Services registry key, including its security, is also what
  reconnaissance tools do. `docs/RESEARCH.md` explains it; whether the user guide does is checked in Part F.
- **Tests** (`tests/Fix2.CaSettings.Tests.ps1`, 18): behaviour tests on built inputs, except the reader test at `:175` (a text search).

### C2. ESC15 and the other template patterns

- ESC1, 2, 3, 4, 9, 13 and 15 were read condition by condition (`src/Analyzers/TemplateSecurity.ps1:231, 239, 252, 294, 302, 309,
  327`). Each needs every condition; ESC15 is schema version 1, subject supplied by the requester, broad Enroll, no approval, no
  signatures, reported as Medium and Inferred with the sentence that the CA's update level is not read: **right and honest**.
- Every match is "Referenced", never "Confirmed", with the reason (`:430`). A Deny entry for the same group or a well-known group
  that contains it lowers the match to a review item (`:130-136`, `:433-438`); a Deny that does not cover Enroll is ignored: **right**.
  ESC4 counts only writes that can change what a certificate is for (`:36-47`, `:72-80`): **good**.
- **Nested groups are not handled at all** and the Pass does not say so: A6B-24.
- **Tests** (`tests/Fix2.Esc15.Tests.ps1`, 5): one positive, four negatives, unpublished, coverage: behaviour. No Deny or nested case for ESC15.

### C3. The anonymous OCSP request and the stale-answer check

- **Request.** `src/Model/Ocsp.ps1`: the DER of RFC 6960 section 4.1.1 built by hand (SHA-1 name and key hash, serial), sent as an
  anonymous GET with a size cap of 64 KB, no redirect and a timeout. Addresses come only from leads marked authoritative or verified
  (`src/Analyzers/EndpointHealth.ps1:611`): **correct and bounded**.
- **Outcomes.** A non-OK HTTP status or an OCSP error status is a Confirmed Fail (`:632-638`); "good" or "unknown" for an unused
  serial is a Pass. Faults: A6B-21 (HTTP 500 explained as a stopped service), A6B-28 (a faulty responder can pass), A6B-37 (a healthy
  POST-only responder can fail; three requests).
- **Stale answer** (`:698-773`): uses only a CRL whose signature verifies with the same CA certificate, asks about one listed serial;
  "revoked" is evidence on the Pass, "good" is a High Fail when the CRL is the responder's source, else a Warning. **Sound and
  conservative: do not break.**
- **Tests** (`tests/Build2.Ocsp.Tests.ps1` 15, `tests/Fix5.OcspRevoked.Tests.ps1` 10): behaviour, with built CRLs and answers. `:138`
  of the first fixes the wrong ranking.

### C4. Matrix, hierarchy data, issued-certificate inventory

- **Matrix** (`src/Model/TemplateMatrix.ps1`): cell states Confirmed, Referenced (the CA was not read), AD only, CA only (`:120-129`)
  are right; who may enroll is summarised without names or SIDs, Deny entries are mentioned, not subtracted (`:25-68`): **honest**.
- **Issued certificates** (`src/Discovery/IssuedCertificates.ps1`): opt-in only; eight text and date columns, no certificate or
  request content (`:8, 16`); issued and revoked rows only (`:26-27`); paged by request id (`:25`), each page time-limited (`:61`),
  cap (`:173, 193`), total limit (`:172`), cancel between pages (`:171`). Every state has its own honest finding (read, capped,
  cancelled, no reader, refused, timeout): **good**. Small faults: A6B-34.
- **Tests** (`tests/Night1.IssuedCertificates.Tests.ps1` 16, `tests/Night1.TemplateMatrix.Tests.ps1` 19): names read; a fake view
  drives paging, the cap and each state: behaviour.

### C5. Enrolment web services, NDES, cross-domain dependencies

- **Sources.** CES addresses from the Enrollment Services objects, policy servers from this computer's policy, standard paths only
  on CA hosts and on hosts of published CES; NDES from referenced SCEP addresses, CA database rows and RA template permissions.
- **Sign-in required** (D12): HTTP 401 is "found and answering, not tested further, no credentials sent"
  (`src/Analyzers/EnrollmentServices.ps1:344, 349, 591`), and the evidence says whether a site-wide rule can be told apart
  (`:583-584`): **right, do not break**. The plain-HTTP variant check (`:417-456`) reports only a sign-in challenge or a service
  answer over HTTP: **good**.
- **Service and CA link.** NDES is tied to its CA by the issuer key identifier of its RA certificates
  (`src/Analyzers/Ndes.ps1:345-361`): evidence, not a guess; a stopped CA gives "NDES answers but cannot issue" (`:385`): **good**.
  The selection by message text is fragile: A6B-30.
- **CES account** (`src/Analyzers/EnrollmentServiceAccount.ps1`): service name owner from the global catalog, account state,
  constrained and resource-based delegation, the Read right of a renewal-only CES through the account's token groups. Faults:
  A6B-26 (false warning), A6B-32.
- **Cert Publishers across domains** (`src/Analyzers/CertPublishers.ps1`): the group by its relative ID on a domain controller of
  each domain, the CA's computer account from the global catalog; own domain Warning, other domain Warning only when the CA
  publishes a template that stores certificates in AD: **sensible**. Confidence fault: A6B-32. Rule 4 note: A6B-33.
- **Tests** (`tests/Build4.E4.Tests.ps1`, 23, read in full): behaviour with mocked directory reads; one text search (`:95`).

### C6. Decommission readiness and stale objects

- **Verdict logic** (`src/Model/DecommissionReadiness.ps1`): built only from data the run has; valid certificates, issued CA
  certificates, templates only this CA publishes, local certificates and dependent services block; directory entries do not. The
  list "what could not be checked" is always present: **good**. The verdict wording without the inventory is not: A6B-23.
- **Leftover kinds** (`src/Analyzers/StaleReferences.ps1:326-371`): the Enrollment Services object, AIA, CDP, KRA, the NTAuth value
  and the Certification Authorities entry, each with its own topic; AIA and CDP are "keep while certificates live". The kinds match
  the objects of Microsoft's decommission article. **A live CA can be called a leftover: A6B-22** (and A6B-01 and A6B-02 follow from it).
- **Advice against Microsoft's procedure:** A6B-38.
- **Tests** (`tests/Build3.Leftover.Tests.ps1` 6, `tests/Build3.Decommission.Tests.ps1` 7, read in full): behaviour, with the two
  weak points named in A6B-22 and A6B-36.

### C7. The old toolkit's remaining views (addresses, this computer's certificates, rights)

Correct and worth having: `endpoints.csv` (one line per address with each layer's result), "This computer's certificates" (public
facts from the graph, no key touched: `src/Model/LocalCertificateList.ps1`) and "Which right unlocks which check"
(`src/Knowledge/Rights.psd1`, 21 rows that match the coverage model and D19). The rights table is the honest answer to "why did my
run see less". Weak point: the CSV writers (A6B-31).

### C8. Exit code, finding identities, CSV, plain words

- **Exit code** (`src/Model/ExitCode.ps1:106-112`): precedence 4, 6, 5, 3, 2, 0 as documented and tested
  (`tests/Fix5.ExitCode.Tests.ps1`, 13). A6B-27 is the gap.
- **Identities** (`src/Model/FindingKey.ps1`): key version 2 names a CRL finding by the CA's name; an older results file gets the new
  keys on load (`:8-22`) and merged findings carry the keys of the ones they replace (`:82-90`). `tests/Fix5.Identity.Tests.ps1`
  opens an older file and pairs every finding: **compatibility proven by behaviour**.
- **CSV.** `findings.csv` keeps its columns (`src/Reporters/Export-MspkiCsv.ps1:5-8`); it has no key, cause or fix-script column,
  so it cannot be joined to History or to the scripts (Low, in A6B-31's package).
- **Plain words** (commit `0d96d23`): eight messages; component names moved to the evidence; the diff was read and no meaning was
  lost or softened.

### C9. The 50 ms rule

The Findings rows, the tree and the object list are computed by the background worker and applied in short steps at background
priority, each guarded by the result generation; a failed worker falls back to the window's thread. The perf test now holds every
stage's longest step under 50 ms (`tests/TestRound0.Window.Tests.ps1:176-186`), a stricter and more honest expectation than the
150/250 ms budgets it replaced. The builder's "168 to 34 ms" compares a whole stage with its longest step. Faults by reading: A6B-35.

### C10. Test harness, dialog seam, leftover check

`tests/Invoke-MspkiTestSuite.ps1` runs the suite in its own process with a time limit and ends the process tree on timeout or
interruption (exit 2); the leftover check gives exit 3. The seam `Assert-MspkiGuiNoTestDialog` (`src/Gui/GuiApp.ps1:74-90`) does
nothing for users; in a test it refuses, records and throws, and `tests/zzz-NoLeftovers.Tests.ps1` fails the suite on any record,
so a refusal swallowed by a `catch` still fails. A window script that hangs is closed after its limit and recorded. **A hang or a
dialog is now a failure, not a pass: good, do not break.** One gap: A6B-36 (targeted runs).

### C11. Test quality

| Group | Tests read | Verdict |
|---|---|---|
| ESC15 (`Fix2.Esc15`) | 5 of 5 | behaviour |
| Leftovers (`Build3.Leftover`) | 6 of 6 | behaviour; the "host gone" input is the fault itself (A6B-22) |
| Decommission (`Build3.Decommission`) | 7 of 7 | behaviour; one test asserts nothing about its title (A6B-36), one accepts A6B-23 |
| Offerable rule (`Fix4.Offerable`) | 9 of 9 | shape: fields filled, two texts agree, a recorded fixture matches (A6B-18) |
| Second tree and cross-domain (`Build4.E4`) | 23 of 23 | behaviour with mocks; one text search; message-text coupling (A6B-30) |
| Exit code, identities, OCSP, CA settings | lists and parts | behaviour; two expectations are wrong (A6B-21, A6B-27) |

- **Expectations changed to fit new behaviour, and whether right:** three tests for the plain-words messages (`6a4d409`): right; exit
  code "was 6" after D19: right; the window perf test: right and stricter; the merged DNS failure (`tests/Fix5.Identity.Tests.ps1:79`): right.
- **Rules with no test:** Kerberos for the remote session; the audit-policy caveat on a Pass; the responder's signing certificate;
  no delegation needed for user-name endpoints; formula protection in the three newer CSV files; ESC15 with a Deny entry or a nested group.

## Part D: accuracy against the real lab (read-only)

Sources: the two runs of A2 (administrator with the issued-certificate option: 210 findings; normal user through the scheduled task:
205 findings), the private lab facts, and read-only observation of the CA hosts on the night of the runs (service state, service exit
code, System and Application logs, the CA registry values, the audit policy, the responder's revocation configurations). Nothing was
changed. The tables with real names are in the private audit folder; the names below are the generic ones of `docs/NAMING.md`.

**What the lab really was that night.** Every virtual machine had been started together. Two real faults followed, and neither was
injected by this audit:
- The legacy sub CA `Example-Sub-CA` did not start: service error 0x80092013 (revocation server offline) three minutes after boot. Its
  issuer publishes its CRL over LDAP only, and the domain controller was not ready.
- The Online Responder on `root-ca01` started before a domain controller answered. All three of its revocation configurations stayed in
  error 0x8007054B ("could not locate a signing certificate ... the domain could not be contacted"). The service and its web
  application were **running**; every request got HTTP 500.

### D1. Known faults and facts

| # | Fact or fault | Detected | Status code | Confidence | First-ranked cause | Advice |
|---|---|---|---|---|---|---|
| 1 | Two hierarchies (legacy root and sub CA; offline root with two sub CAs) | yes | right | right; the offline root is "Referenced" (seen in AD only) | n/a | n/a |
| 2 | Four enterprise CAs in two domains | yes | right | right; the stopped CA is "Referenced" | n/a | n/a |
| 3 | Offline root and its long CRL | yes; "lasts 183 days, 178 left" | right | right | n/a | n/a |
| 4a | Legacy root: AIA and CDP over LDAP only | yes, Warning | right | Confirmed, right | "deliberate or inherited choice" (most common): fair | fair; it does not connect the design with the stopped sub CA of the same run |
| 4b | Legacy sub CA: AIA and CDP over LDAP only | **missed in both runs** | n/a | n/a | n/a | "not judged", with a false sentence (A6B-40) |
| 5 | CA auditing off on both legacy CAs | administrator: yes, two Warnings. Normal user: "needs rights" | right | Confirmed, right (also for the stopped CA: a registry read) | "never enabled" (most likely, with evidence): right | right. Verified on the hosts: no audit filter, audit policy "No Auditing". The script offered would fail half way on the stopped CA (A6B-11) |
| 6 | Cert Publishers gap toward the second tree | yes: Warning for the legacy sub CA (it publishes templates that store certificates in AD), Information for the two CAs that do not, Pass for `Example-Sub-CA3` | right | right ("Inferred": nobody is known to enrol from there) | "never added" (most common): right | right; a script is also offered on the two Information findings (A6B-05) |
| 7a | NDES now issues from `Example-Sub-CA3` | yes, Pass; "issues from" by the key identifier of the RA certificates | right | Confirmed, right | n/a | n/a |
| 7b | NDES leftovers: the unused template copies on the legacy sub CA, an entry for a deleted account on them, the NDES account's "Issue and Manage Certificates" on the legacy sub CA, the NDES HTTPS certificate from the legacy sub CA | **partly** | n/a | n/a | n/a | the delegated right is shown (administrator only, Information). Nothing is called a leftover; old and new templates are listed together; the legacy CA's readiness list does not hold the HTTPS certificate (B4-02 and B4-03, known and open) |
| 8a | Enrolment web services on `enroll.corp.example.test` (three CES, CEP) | yes | right | right: "Referenced" or "Inferred" where the tool does not sign in | n/a | the service-account analysis matches the build exactly (constrained delegation with any protocol to HOST and rpcss, Read on the CA) |
| 8b | Unpublished enrolment web services on `root-ca01` | yes, Information | right | Inferred, right | right | "so clients do not use them" is more than the run knows (A6B-32) |
| 9 | Online Responder answers HTTP 500 | yes, Fail | right | Confirmed, right | **wrong**: "the service is stopped", marked "most likely" with evidence; the service ran (A6B-21, now confirmed live). The true cause is the product's third | the script offered starts a service that is running: it does nothing (A6B-10) |
| 10 | Stopped legacy sub CA | yes, Fail; it also shows the root's CRL is current | right | Confirmed, right | wrong: "stopped for maintenance" (labelled "most common", which is honest); the true cause is second and argued against (A6B-41) | the script offered (start the service) would work |
| 11 | Second forest: only the domain controller may reach it | the trust is listed (forest, inbound). The block is not seen: the tool never probes another forest (rule 4), which is right | n/a | n/a | n/a | the product does not say that cross-forest enrolment cannot be judged from here; a test certificate naming a host of that forest gets a Warning and a DNS script (A6A-17) |

In numbers: 14 facts and faults; 11 detected, 1 detected in part, 1 missed, 1 out of reach by design. Status code and confidence right
in every detected case. First-ranked cause: right or fair in 3 of the 5 faults that have one (rows 4a, 5, 6), wrong in both Fails.

### D2. Is each statement true?

**Every Warning and Fail (11 in the administrator's run, 9 in the normal user's):**

| Finding | True? |
|---|---|
| Fail: Certificate Services stopped on the legacy sub CA | true; first cause wrong (A6B-41) |
| Fail: the responder answers HTTP 500 | true; first cause false, script misfit (A6B-21, A6B-10); it names one of the three broken configurations |
| Warning: legacy sub CA not in the second tree's Cert Publishers | true |
| Warning x2: CA auditing off (administrator only) | true, verified on the hosts |
| Warning x2: legacy root publishes AIA and CDP over LDAP only | true |
| Warning: a certificate on this computer names a host with no DNS record | literally true, **not a fault**: a client test certificate for a machine of the other forest. False positive as a Warning, with a script that does not fit (A6A-17) |
| Warning x3: enrolment problems in this computer's event log | true (the history of earlier build sessions); two of the three are one failed request (A6B-44) |

9 of the 11 are real faults or real history, 1 is a duplicate, 1 is a false positive. No Warning or Fail states something untrue.

**Forty-eight other findings of the administrator's run and the four "needs rights" of the normal user** (15 Pass, 26 Information,
5 Skipped, 1 Not applicable, 5 needs rights): 48 are supported by their evidence. Checked against the hosts where possible: the Pass
for auditing on `Example-Sub-CA2` (filter 127, policy "Success and Failure"), the ESC6 and ESC11 statements (flag values), the two
SIDs named in the CES and NDES findings, "needs rights" on `sub-ca03` for an account that is not a local administrator there.

Not supported by the evidence (4), and what is more reassuring than the facts:
- **False sentence, missed fault:** "no certificate it issued was found" for the stopped CA (A6B-40).
- **More than the run knows:** "so clients do not use them" for the unpublished web services on `root-ca01` (A6B-32).
- **Leftovers not named:** the NDES template finding lists unused and used templates together and calls an entry for a deleted
  account "deleted, or this account may not read it" for a domain administrator (A6B-44; B4-02).
- **Wrong reason:** "the CA did not answer this account" for a stopped CA (A6B-44); coverage: "the CA itself could not be read" for
  three CAs whose reader is simply not installed on this computer (A6B-42).
- **False comfort, by number:** the normal user's 82 against the administrator's 72 (A6B-43).

Good, and must not be broken: no finding claims a fault that is not there except the one certificate note; every "Pass" examined says
only what was tested ("responds", "asks for sign-in, not confirmed"); the readiness list of the legacy root says "not ready" because the
responder on its host serves two other CAs, which is exactly right; the stopped CA is still judged from what it publishes.

### D3. The two accounts

| | Administrator | Normal user |
|---|---|---|
| Findings | 210 | 205 |
| Fail, Warning | 2, 9 | 2, 7 |
| Pass, Information, Skipped, Not applicable | 114, 72, 10, 3 | 111, 69, 13, 3 |
| Exit code | 4 | 4 |
| Score and band | 72, Needs attention | 82, Needs attention |
| Coverage | Partial, 13 of 20 checks | Partial, 13 of 20 checks |
| Actions in the headline | 7 | 6 |

- **Every difference is explained.** The administrator has the CA-side findings of three CAs (two Warnings, one Information, three
  Pass); the normal user has three "needs rights" in their place. The fourth CA (`Example-Sub-CA3`) is "needs rights" for both, and
  that is right: the audit account is not a local administrator on that host. Two notes about the administrator's own user store are
  the other difference (another user's store, not a right).
- **Headline:** honest for both. It names the stopped CA first, says what was still checked for it, and lists the CAs whose
  settings were not read.
- **Exit code:** 4 for both, right (a Fail).
- **Coverage:** honest in state ("Partial"), wrong in one reason (A6B-42), and the same "13 of 20" for both accounts although the
  normal user missed the CA-side settings of four CAs and the administrator of one.
- **Score:** see A6B-43.
- **Not measured:** the issued-certificate inventory did not run for either account, because the CA database reader is not installed
  on the audit computer (owner decision D14). So "is a normal user refused the CA database?" and the inventory's live behaviour
  (paging, the cap, requester names) remain unchecked against the real lab.

## Part E: live proofs (the lab was changed and put back)

Night of 2026-12-04 to 2026-12-05. Each scenario followed the Night-1 procedure: ledger entry with the exact restore commands first,
a backup that was read back, one fault at a time, the fault confirmed on the server, one run per account (the normal user through the
scheduled task, never simulated), the fix, the restore check on the server, and one administrator run compared with the baseline.
Scripts were taken from the file the product saves for the finding (`fix-scripts\<script>-<finding>.ps1` in the run folder) and run
with the command line the product shows, on the computer its entry names. Where an entry says "elevated window on the host", an
administrator remoting session on that host was used (same rights, no desktop). Private ledger, backups and run folders are outside
the repository.

**Before the proofs: the two real faults of that night (Part D) were used as the first two tests, then repaired.**
- Responder on `root-ca01`, HTTP 500 with the service running. The product offered RP-18. Run as offered on the host it printed
  "Before: OCSPSvc Running" and "Result: nothing to do - the service already runs." while all three revocation configurations were in
  error. **The offered script does not repair the fault it is offered for** (A6B-10 and A6B-21 confirmed live). A restart of the
  service cleared the three errors; the product then reported the responder as Pass.
- Stopped legacy sub CA on `sub-ca01`. RP-01 as offered: "Result: fixed" (the CA answers); undo (`Stop-Service CertSvc`): stopped;
  again: "fixed"; a further run: "nothing to do - CertSvc is already running"; on a computer without the role: "not fixed - this
  computer has no Certificate Services". Good.
- Baseline for everything below (both faults repaired): administrator 222 findings, 0 Fail, 11 Warning, 18 of 20 checks, exit code 3;
  normal user 217 findings, 0 Fail, 9 Warning, exit code 3. With the legacy sub CA running, its two "LDAP only" Warnings appear, which
  the A2 runs missed (A6B-40).

### E1. Detection (eight fault families)

| # | Fault injected | Administrator | Normal user | Status, code, confidence | First cause is the real one | Advice leads to the fix | Verdict |
|---|---|---|---|---|---|---|---|
| 1 | CA-side setting: auditing turned off on `Example-Sub-CA2` (audit filter value removed, audit subcategory off) | Detected | Not detected: "needs rights", unchanged, exit code unchanged | Warning, `NOT_CONFIGURED`, Confirmed | Partly: "never turned on" (the state is right; "never" cannot be known) | Yes, RP-06 | Good; the normal-user answer is honest |
| 2 | Stale responder answer | not injected | not injected | - | - | - | **Blocked**, see below; found A6B-46 instead |
| 3 | Certificate Services stopped on `Example-Sub-CA2`, which an enrolment web service and the responder depend on | Detected | Detected | Fail, `SERVICE_STOPPED`, Confirmed | Yes for this test ("stopped for maintenance or by hand") | Yes, RP-01 | Detected; the dependent services are not named (A6B-45); A6B-40 reproduced |
| 4 | `Example-Sub-CA3` (other domain) removed from the Cert Publishers group of `corp.example.test` | Detected | Detected | Information, `CONFIG_MISMATCH`, Confirmed ("nothing is lost yet": no template of that CA publishes to AD) | Close: "never added"; "removed by a clean-up" is cause 2 | Yes, RP-42 | Good; the status is argued in the message and the argument is true |
| 5 | Leftover objects of a CA that does not exist (test objects `TEST-A6B-GhostCA`: Enrollment Services, AIA, CDP, KRA; host name without a DNS record) | Detected | Detected | Warning, `DNS_FAIL`, Referenced (stale CA object); three Information, `STALE_REFERENCE`, Inferred (AIA, CDP, KRA) | Yes ("shut down without removing its AD objects") | Yes, RP-37 to RP-40 | Detected and well worded; much noise beside it (A6B-47, A6B-48) |
| 6 | Enrolment web service: the CES application pool stopped on `cepces01` | Detected | Detected | Three Fails (one per address), `HTTP_500` "HTTP 503", Referenced | Yes ("the application pool behind the address is stopped"), supported by the run | Yes, RP-28 | Good |
| 7 | Publication: the base CRL of `Example-Sub-CA2` moved out of the PKI web folder on `web01` | Detected | Detected | Fail, `HTTP_404`, Referenced; Warning, `RETRIEVAL_ORDER`, Confirmed | Close: "never copied, or the CA writes to another folder" (it was removed; the fix is the same) | Yes, RP-20 | Good |
| 8 | Template pattern: new test template `TEST-A6B-Esc1` (requester supplies the subject, sign-in purpose, Domain Users may enrol, no approval), published on `Example-Sub-CA2` for the test only; no certificate was requested | Detected | Detected | Fail, `CONFIG_RISK` ESC1, Referenced; Warning ESC15, Inferred (true: a schema version 1 copy) | Yes | Yes, RP-14 | Good |

Seven of seven injected faults were detected by the account that can see them, with the right status and a usable first cause in
every case. This is the strongest part of the product and must not be weakened.

**Fault 2 was not injected (declined, not worked around).** The product asks a shared responder about one CA only (A6B-46); in this
lab that is `Example-Sub-CA3`. Repeating the builder's proof therefore needs a certificate revoked on that CA. The audit account is
not an administrator of `sub-ca03` (remote management is refused), and the audit computer has no CA administration component (owner
decision D14). Giving the account more rights was not part of the approved plan. What was measured instead, read-only: the responder
answers a fresh serial number for each of the three CAs, and the product's runs asked for one. The builder's claim "stale answer
detected" stands unrepeated; for two of the three CAs behind this responder it cannot be true.

**One extra test: a DNS fault on the audit computer only, for the host name of a running CA** (a local name-resolution rule, removed
after one run per account; nothing on a server was changed). Both accounts then reported the **running** legacy sub CA as: Fail "host
does not resolve"; Warning "registered in AD, but its host does not answer" with RP-37 (remove its Enrollment Services object);
Information "leftover" AIA, CDP and KRA objects with RP-38, RP-39, RP-40; Warning "NTAuth still trusts the CA certificate" with RP-41.
First cause: "The CA was shut down without removing its AD objects" (most common); "not permanent" is cause 2. The scripts' own guard
asks the same computer's DNS and port 135, so on that computer RP-37 and RP-40 would have passed their guard. They were **not run**.
**A6B-01 (Blocker) and A6B-22 (High) are confirmed live up to the last step.** With healthy name resolution all four scripts refused
the same CA ("answers: the CA is not gone"), which is good and is not enough.

### E2. Fix scripts, as the product offers them

"Filled" = every required parameter was filled from the finding and was right. "Newest ten" = RP-36 to RP-45.

| Script | Offered on | Filled | Fix | Verify | Undo as the entry says | Fault back | Again | Healthy target | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| RP-01 start Certificate Services | real fault on `sub-ca01`; fault 3 on `sub-ca02` | yes (none needed) | "fixed" (twice) | the CA answers | `Stop-Service CertSvc` | yes | "fixed" | "nothing to do"; without the role "not fixed" | Good |
| RP-06 CA auditing | fault 1 | yes (none needed) | "fixed" | audit filter 127, "Success and Failure", event 4880 logged | value removed, audit policy restored from the script's backup, service restarted | yes | "fixed" | "nothing to do - CA auditing is already complete" | Good |
| RP-42 Cert Publishers (newest ten) | fault 4 | yes: CA name and domain | "fixed" | member list re-read | member removed | yes | "fixed" | "nothing to do"; unknown CA name refused | Good |
| RP-39 remove CDP object (newest ten) | fault 5 | yes: CA name and host | as offered: refuses (CA certificate still valid); with `-NoValidCertificateLeft`: "fixed", empty container removed | object gone | `certutil -dspublish -f <exported .crl> <host>` | yes | "fixed" | "nothing to do"; **running CA: refused** | Good (A6B-50a) |
| RP-38 remove AIA object (newest ten) | fault 5 | yes | as offered: refuses; with the switch: "fixed" | object gone | `certutil -dspublish -f <exported .cer> SubCA` | yes | "fixed" | "nothing to do"; running CA: refused | Good (A6B-50a) |
| RP-40 remove KRA object (newest ten) | fault 5 | yes | "fixed" | object gone | not run (re-create by ADSI from the export) | - | - | "nothing to do"; running CA: refused | Works; no validity guard, so see A6B-01 |
| RP-37 remove Enrollment Services object (newest ten) | fault 5 | yes | "fixed" | object gone | not run (same) | - | - | "nothing to do"; running CA: refused | Works on the test object; **Blocker A6B-01 stands** |
| RP-20 publish the missing CRL | fault 7 | yes: the address | "fixed": 404 to 200 | the address answers 200 | file moved out again | yes | "fixed" | "nothing to do - answers 200, not 404" | Good |
| RP-28 start the enrolment pools | fault 6 | yes: host name (the alias) | "fixed" | all six addresses answer 400, 401 or 403 | `Stop-WebAppPool` | yes | "fixed" | "nothing to do" | Good (A6B-50b) |
| RP-14 remove broad rights from a template | fault 8 | yes: template name | "fixed": the Domain Users enrol right removed | access rules re-read; a run of the product: both findings gone | saved access rules written back | yes | "fixed" | "nothing to do"; unknown name refused | Good (A6B-50c) |
| RP-18 start the Online Responder | real fault on `root-ca01` | yes | "nothing to do" while the fault persisted | - | - | - | - | - | **Wrong script for the finding** (A6B-10, A6B-21) |

Ten offerable scripts ran on the real lab, four of them from the newest ten; eight complete cycles (fix, verify, undo, fault back,
fix again, healthy target). Every script wrote its backup before the change, every second run on a repaired target changed nothing,
every undo text worked as written, and every parameter the product filled in was right. **This quality is real and must be kept.**
The two things that are wrong are not in how the scripts run but in when they are offered: RP-18 for a fault it cannot repair, and
the four removal scripts for a CA that only this computer cannot reach.

### E3. State after the proofs

- Nothing is left injected. Test template: unpublished, deleted, lists equal the backups, 0 certificates issued through it. Test CA
  objects: all five removed; the list of the Public Key Services container equals the snapshot (136 entries). Cert Publishers equals
  its backup. No test account or group was created.
- After every scenario the administrator run equalled the baseline, apart from one time-moving Information (the responder's cached
  answer for the fixed test serial, which exists since the first run of the night).
- Final run per account against A2: the only differences are the two repaired real faults (legacy sub CA running: its Fail is gone and
  its two "LDAP only" Warnings are now seen; responder working: its Fail is gone).
- **Left changed on servers:** (1) `sub-ca01`: Certificate Services started (was stopped by the boot accident). (2) `root-ca01`:
  Online Responder service restarted once (was in error). (3) `sub-ca02`: Certificate Services stopped, started or restarted seven
  times; two extra base and delta CRLs published (CRL number 11 to 13); auditing as before. (4) `web01`: the PKI web folder holds the
  newer CRL files. (5) `cepces01`: an **empty** folder `C:\LabBackup` created by this audit remains (its removal was refused by the
  session's safety guard for top-level folders); it can be deleted by hand. Everything else this audit put on a host (script copies,
  backup folders, IIS configuration backups) was removed; folders of earlier sessions were not touched.
- Seen and not judged: on `sub-ca02` the CA's registry value `CRLAttemptRepublish` stood at 5 before this audit touched the host and
  rose by one with each service start (now 8). What it counts was not established; the product reported no publication fault for that
  CA, and its CRLs were published correctly in fault 7. Worth one look by the owner.

## Part F: the documents

### F1. `README.md`, `docs/USER-GUIDE.md`, `docs/CHANGELOG.md`, `docs/TEST-ROUND-1.md`

All four were read in full and each claim was held against the code, the runs of this audit or the live proofs.

**True, and checked:**
- "Needs rights, never a pass" (`README.md:21-22`, `USER-GUIDE.md` section 2): with auditing turned off on a CA, the normal user's
  run did not change and said "needs rights"; the administrator's run showed the Warning (Part E, fault 1).
- "The tool never runs a script"; saved under the run folder; four numbered steps; "Result: fixed / nothing to do / not fixed"; the
  backup first; values filled only from the finding (`USER-GUIDE.md` section 6): all seen in ten scripts on the real lab. The switch
  `-NoValidCertificateLeft` is explained in the guide (`:115-116`), and the scripts ask for it exactly as described.
- "Sign-in required is found and answering, never a fault" (`USER-GUIDE.md:71-72`, `CHANGELOG.md:33-34`): every baseline run.
- Cert Publishers: "missing from another domain is ... otherwise a note that nothing is lost yet" (`CHANGELOG.md:45-48`): fault 4.
- The files of a run folder (`README.md:61-65`, `CHANGELOG.md:60-61`) match a real run folder; the exit-code order 4, 6, 5, 3, 2, 0 is
  the same in the three documents; steps 1 to 17 and 4b of `docs/TESTING.md` exist as `TEST-ROUND-1.md:67-70` says; 43 offerable
  scripts (`CHANGELOG.md:14`) is the catalog's count.
- `CHANGELOG.md:5` says plainly that everything in it is "built and tested here, awaiting independent verification". That sentence is
  honest and should stay until the verification is done.
- `TEST-ROUND-1.md`: the privacy box, the severity table and the exit criteria are strict and right. They are also the yardstick this
  audit used: by its own table, A6B-01 is a Blocker.

**Not true, or not the whole truth:** A6B-51 (what security software will see; requester names), A6B-52 (five statements about fix
scripts), A6B-53 (five smaller sentences). None of them is a wording slip that can be corrected alone: A6B-52 becomes true when the
product is fixed, and must not be reworded to fit the defect.

**Not checked:** the demo site and the animated picture (`README.md:29-38`; AUDIT-6A's half), "more than 150 topics"
(`CHANGELOG.md:69`; not counted), the defect counts of `CHANGELOG.md:84-86` against `docs/SCENARIOS.md` line by line, and the
issued-certificate page (`USER-GUIDE.md` section 7, third view; the component is not on the audit computer).

### F2. `docs/LAB-BUILD.md` and `docs/REMEDIATION-PLAYBOOK.md` as teaching material

**`docs/LAB-BUILD.md` (801 lines) teaches well.** Each build has "what was built", "every setting and why" (with what goes wrong
without it), "how to repeat it", "how to verify it" and "how to undo it", with the Microsoft sources and the date they were read. The
reasons are the right ones and are stated plainly (no CDP in a root certificate; HTTP before LDAP; HTTP not HTTPS for CRLs; a DNS alias
for the publication point; the two halves of CA auditing). Section 7.9 gives the date by which the offline root must be started again,
which is the one thing a learner forgets. The names are learner-friendly (owner decision D18). Weak points: it grew by session, so the
title covers one section of twelve, there is no picture or table of the whole lab at the top, session names stand in headings, and one
line is stale (A6B-54).

**`docs/REMEDIATION-PLAYBOOK.md` (3,849 lines) is a good reference and a weak textbook.** Good: its rules (a fix is proven only after
the full cycle; a "how to confirm" step is never a change), the script texts (a stranger can read them: where to run, why it happens,
why the fix works, what it refuses, how to undo, four steps), and the fact that the entries are generated from the catalog, so the book
and the product say the same (Part B: 44 of 44 equal). Weak: a learner starts from a finding and the book is ordered by session with
no index; the older block comes first and is partly untrue today; an entry does not say how to produce the fault in one's own lab; and
the declared entry format promises "How to confirm" checks and sources that the generated entries do not have (A6B-54). For a learner
the missing piece is the middle: how do I know that this cause, and not its neighbour, is the one I have? The product's walkthrough
has those checks; the playbook entry should carry or link them.

## Part G: rulings

These are the auditor's rulings for the owner to accept or overrule. Each: the question, the ruling, the reason.

### G1. The open design decisions of `docs/ROADMAP.md`

1. **A5-19. One CRL object in AD read through two spellings of its LDAP address: one finding or two?** One, keyed by the object and
   attribute, with both addresses in the evidence. Reason: it is one object and one fault, and two findings cost the score twice
   (`src/Gui/GuiMission.ps1:36`).
2. **A5-24. May member computers of a group that can enrol on an NDES registration-authority template get the two anonymous SCEP
   requests?** Only a member whose computer object also carries an HTTP service name, at most five per run, each listed in the run
   limits; the others are named as candidates and not contacted. Reason: rule 4 wants proof that a host is PKI; a group right alone is
   not proof, and 25 hosts in a row look like a sweep to monitoring.
3. **A5-26. Topics and coverage are chosen from the wording of a message: keep that, or give each finding a rule name where it is
   made?** A rule name, matched first; text rules only as the fallback, with the fixture test. Reason: this audit met three live cases
   of a finding routed to a topic that does not fit (A6B-48, A6B-50d, and the wording dependence found in Part C).
4. **Several fix scripts fit one finding: chooser, the first, or none?** A chooser, most specific rule first, nothing preselected.
   Until the chooser exists: offer none and say that more than one repair fits and the cause must be confirmed first. Reason: showing
   the first is a guess presented as a proven fit (G3).
5. **A5-10. May certificates on this computer feed the AIA and CDP check of a CA that could not be read?** Yes, as Referenced, only
   when the certificate's signature verifies with the discovered CA certificate, and with its issue date in the message. Reason: the
   gap is real and was seen live: a stopped CA's permanent LDAP-only fault was missed while its certificates were listed (A6B-40).
6. **The standard SCEP path on a host proven to be a CA?** Yes: the two anonymous requests, never the admin page. Reason: rule 4
   already allows standard PKI paths on proven PKI hosts.
7. **Approve the Fix-mode requirements (REQUIREMENTS section 10) now?** No. Reason: Fix mode would run what the product today only
   shows, and what it shows includes a script that can remove a running CA's directory object (A6B-01) and one that is offered for a
   fault it cannot repair (A6B-10). Approve them together with the gate of G3, after those findings are fixed and verified.
8. **Window tests: a hand-built `example.test` sample, or the simulator's sample?** Both for now; an `example.test` twin when the
   world is next generated. Reason: rule 2 holds for tests; the risk of the hand-built sample is known and small.
9. **RP-29: its `-RemoveFrom` branch was never proven (the directory refuses the duplicate it would remove).** Take the branch out
   of the offered script and list it as a candidate. Reason: playbook rule 1; an unproven branch must not travel inside a script the
   screen calls proven.
10. **B4-15. Read the templates an NDES uses from its registry (administrator, remote)?** Yes, under the conditions of D11: only on
    a host proven to be NDES, only the three template names, "needs rights" otherwise. First document what monitoring sees (A6B-51).
11. **B4-16. Ask the domain's DNS servers directly, to tell "this computer cannot resolve the name" from "nobody can"?** Yes, with
    the in-box resolver cmdlet against the servers the domain names, one query per name the run already holds. This is the most
    valuable of the three: it is what turns A6B-22 from a guess into a fact, and it should be a condition for calling any CA a leftover.
12. **B4-17. Read the time source of PKI member servers (administrator, remote)?** Not before the release. RP-45 stays not offered.
    Reason: no fault seen in this audit needed it, and every new remote read widens what monitoring sees.
13. **AUDIT-6A's three owner decisions.** A6A-17 ("confirm the cause first" on every finding that is not Confirmed): yes, see G3.
    A6A-05 (call a root "offline root" only when a CA of this forest chains to it): yes. A6A-09 (score the enrolment failures seen on
    this computer): no; show them, do not score them. Reason: one computer's event log is not the health of the PKI, and the score is
    already not comparable between accounts (A6B-43).

### G2. Checks only an administrator can complete: exit code, score, band, headline

**Is the product honest to a normal user about what it could not check?** In findings and coverage, yes: proven live ("needs rights",
nothing judged, Part E fault 1); keep it. In the exit code, almost: D19 holds for "needs rights" but not when the same check ends
with no answer or an unresolved name (A6B-27, A6B-49); ruling: no outcome of an administrator-only check may raise the exit code.
In the number, no: 72 for the administrator and 82 for the normal user, same band, same "13 of 20" (A6B-43); ruling: a partial score
that names what was not read, runs of different accounts marked "not comparable" in History, and a headline that ends with how many
checks need an administrator. A normal user must never see a higher number because they saw less.

### G3. "Copy fix script" and the confirmed-cause principle

**May a repair be offered for a cause the run did not confirm?** Today it is: the offer follows code and topic, not confidence
(removal scripts on Referenced and Inferred findings whose first cause is "not supported by this run"; RP-18 on a wrong "most likely"
cause, A6B-21). Ruling for copying: it may stay if (1) the script's precheck proves the finding's cause where it runs, and from a
second place when the proof depends on where it is asked (name resolution, reachability); (2) a script that deletes from the directory
needs a switch that states "this CA is retired", as `-NoValidCertificateLeft` already does for two; (3) every card on a finding that is
not Confirmed says "confirm the cause first" (A6A-17). Before Fix mode also: a button only on a Confirmed finding whose cause was
observed by evidence other than the symptom; the precheck shown as a dry run; no button for directory deletions; refusal and undo of
each button script proven by a session that did not write it; A6B-01, A6B-10, A6B-21 and A6B-22 closed and verified.

### G4. Where the Online Responder should live once the legacy root server is retired

**Ruling: on its own domain member server in `corp.example.test`, never on a CA host.** In the lab it may share the PKI web server,
but not the computer the tool runs on (the tool would test the responder from the responder itself). Reason: a web server on a CA
widens the CA's attack surface, and that placement is what is being retired. Conditions: a DNS alias in the certificates (the old
host name must keep answering, by alias, until the last certificate that names it has expired; decommission readiness must list it);
one revocation configuration and one auto-enrolled signing certificate per CA; delayed start with service recovery (the boot fault
of Part D); and the product tests each CA behind the address (A6B-46).

## Part H: verdict

Where each required part of this report is: the findings table at the top (54 rows); the table of every catalog entry in B2 and the
table of the ten scripts run live in E2; the accuracy tables in D1 to D3; the live proofs in Part E; test quality in C11; the rulings
in Part G.

### H1. What is good and must not be broken

1. **Detection.** Seven of seven injected faults were found by the account that can see them, with the right status and a usable
   first cause (E1). No "Pass" that was examined was false, and 48 of 52 other findings were supported by the lab (D2).
2. **"Needs rights".** A distinct status, never a pass and never silence, proven live with CA auditing turned off (C1, E1 fault 1).
3. **Read-only.** About thirty runs of the product on the real lab, as two accounts; after every scenario the run equalled the
   baseline. The product changed nothing, and it never ran a script (B1: the gate that keeps a non-offerable entry out of every text).
4. **How the scripts run.** Ten scripts on the real lab: the backup is written before the change, a second run changes nothing, a
   healthy target is refused or left alone, every "How to undo" worked as written, every parameter the product filled in was right
   (E2). The catalog and the playbook say the same in 44 of 44 entries (B3).
5. **Honest sentences.** "Nothing is lost yet" on the Cert Publishers note; "sign-in required" as found and answering; an offline
   root as expected to be off; the coverage list "what could not be checked" on every run; the changelog's "awaiting independent
   verification".
6. **The harness.** The leftover check was clean at the start and at the end; nothing was left running.

### H2. Release verdict, together with AUDIT-6A

AUDIT-6A (the window and the first half of the engine): not ready; 37 findings (4 High, 19 Medium, 14 Low). AUDIT-6B (this report):
not ready; 54 findings (1 Blocker, 10 High, 24 Medium, 19 Low). No product file changed between the two audits, so they describe the
same build. **Together: not ready for a test release.**

What must be closed, and verified by a session that did not write the fix, before a build goes to a tester:
1. **The Blocker and its cause:** A6B-01 with A6B-02 and A6B-22. A CA is called a leftover only when the directory and the domain's
   own DNS agree that its host is gone; the removal scripts prove it from a second place and ask for the fact "this CA is retired".
2. **The catalog's High findings:** A6B-03 to A6B-09. Each is either fixed and proven again, or its entry is withdrawn from the
   offer. Withdrawing is a change of data only and is the short way to a safe test release.
3. **The responder:** A6B-21 and A6B-10 (HTTP 500 is not "service stopped"; RP-18 is not its repair). Proven wrong on a real fault.
4. **AUDIT-6A's four High findings** and its release-blocking group 1.
5. **The documents:** A6B-51 and A6B-52, after the product changes, because testers are told to rely on exactly these properties.

What may go to testers as known limits, if listed in the release notes: the Medium engine findings (a stopped CA's dependants are
not named; one CA per responder address; the count of checks with an unreachable CA; the score between accounts) and every Low.

Fix mode: not before the gate of G3. Nothing in this audit argues against the scan engine going to testers once points 1 to 5 hold.

### H3. What could not be checked

- **The issued-certificate inventory on the real lab** (paging, the cap, requester names, a normal user's refusal): the CA database
  reader is not on the audit computer (owner decision D14). It ran for neither account.
- **The stale responder answer** (E1 fault 2): not injected; see "Declined". The cached-answer note was seen; the Fail was not.
- **33 of the 43 offerable scripts** were not run by this audit (read in Part B, not executed); the undo of RP-37 and RP-40 (to
  re-create the object from the export) was not run; RP-41 was not run at all.
- **CA-side settings of the second-tree CA as an administrator:** the audit account is not an administrator of that host; only the
  "needs rights" answer was seen there.
- **The window.** This half read the offer from the file the product saves and from results.json, not from the screen (AUDIT-6A's
  half). The window was not started as the normal user.
- **Not run:** the full test suite (no product file changed since AUDIT-6A, which ran it); a non-English Windows (A6B-12 is from the
  code); the offline root (never started, by order); the second forest, NDES enrolment and the Intune connector; client scenarios.
- **Not counted:** the topic count and the defect counts of the changelog; the demo site.

### H4. Declined or stopped for safety

1. **E1 fault 2, the stale responder answer: not injected.** It needs a certificate revoked on the one CA the product asks the
   responder about, and the audit account has no administration path to that CA. Raising its rights was not in the approved plan.
2. **RP-37, RP-40 and RP-41 were not run against the running CA** under the local DNS fault, although that would have completed the
   proof of A6B-01: on that computer they would have deleted live directory objects. The proof stops one step short on purpose.
3. **RP-14 was not run against a pre-existing template** (order: never modify one). Its healthy-target run used the repaired test
   template.
4. **An empty folder `C:\LabBackup` remains on `cepces01`:** the session's own guard refused to delete a top-level folder. It was
   left and is reported in E3.
5. **The two real faults found at the start were repaired** (the stopped legacy sub CA, the responder in error), which is a lab
   change outside the eight sampled proofs. It was done inside Part E, with the offered scripts as the test, because both were boot
   accidents and not the legacy hierarchy's permanent faults; the permanent faults were left as they are.

## Status after FINISH-1 (2026-12-05): fixed, awaiting final verification

The session that built the fixes wrote this table; none of it is verified by a second session yet. FINISH-1 changed **how a script
is offered** (owner decisions D22 to D27, `docs/FIX-MODE.md` section 12). It repaired **no script**: the entries the audit marked
"offer after changes" are in the state "under revision" and reach no screen, report, copied text, saved file or count until a later
session repairs and proves each one. Findings not in the table were not touched.

| ID | Status | What changed, or why it is left |
|---|---|---|
| A6B-01 (Blocker) | Fixed | A CA whose host only this computer cannot resolve is a note (`CA_HOST_NOT_RESOLVED_HERE`), never a leftover. "Host gone" needs both: the forest's own DNS servers, asked directly, say the name does not exist, and the directory holds no computer account (FIX-MODE 12.11; `tests/Finish1.Retirement.Tests.ps1`) |
| A6B-02 | Offer closed | RP-37 and RP-41 are withdrawn; RP-38 to RP-40 are under revision. A removal script is offered only with positive proof of retirement, stays locked until the CA's name is typed, is never printed in the report and never a one-click fix (D25). The scripts themselves are not repaired |
| A6B-03 | Offer closed | RP-33 is withdrawn (D26) |
| A6B-05 | Fixed | The rule itself: a script is attached by a cause the run confirmed on a Confirmed finding, never by status code, category, topic or message text (D23; `tests/Finish1.FixCause.Tests.ps1`) |
| A6B-04, 06 to 14, 16, 21 | Offer closed where the audit's verdict was "offer after changes"; scripts open | Every entry with that verdict in the audit's table B2 is under revision and not offered (the state and its reason are data: `State`, `StateWhy`; pinned by `tests/Finish1.FixStates.Tests.ps1`). Entries with verdict A stay offerable as they are, with the point the audit noted still open (for example RP-13 and RP-28 read English tool output, A6B-12). Repair and new proof: next session |
| A6B-15 | Fixed on screen; entries open | No green risk pill; a removal script reads "Removal: High risk". RP-30, RP-31 and RP-35 are under revision |
| A6B-17 | Fixed | One note about security software on the screen, in the report and in the copied header |
| A6B-19 | Fixed | The coverage table classes a topic as offerable only when it has an entry in the state Offerable |
| A6B-22 | Fixed | The proof of "this CA is retired" is designed, built and documented (FIX-MODE 12.6 and 12.11) |
| A6B-43 | Fixed | A score computed without the administrator-only checks is shown as partial ("or lower"), names what was not read, and is not compared with a full score in History (D27; `tests/Finish1.PartialScore.Tests.ps1`) |
| A6B-50 (a) | Noted | RP-38 and RP-39 are under revision; their `StateWhy` carries the point |
| A6B-18, 20, 23 to 42, 44 to 49, 50 (b), 51 to 54 | Open | Engine accuracy, the Online Responder, script repairs and documents: the next session (script repair and engine). A6B-27 and A6B-49 (exit code) need the engine |

Counts after FINISH-1: 16 entries offerable, 25 under revision, 3 withdrawn (RP-33, RP-37, RP-41). Seven causes that an offerable
script repairs cannot be confirmed by the engine yet (`docs/ROADMAP.md`, "FINISH-1: engine gaps"); their findings show guided steps.

**After Part D (the keyboard run, same day).** A6B-02 and A6B-22, one more point: the removal screen named the wrong thing as
retired for a leftover certificate of an earlier installation ("confirm that the CA is retired" for a CA that runs). What is
retired now comes from the cause (`docs/FIX-MODE.md` 12.12). The fix-script jobs were driven by keyboard on the real window: the
clipboard and the saved file equal the catalog text plus the header for every script offered on the estate sample (a repair and a
removal) and on an administrator lab run (two repairs).

## Status after FIX-6 (2026-12-06): fixed, awaiting final verification

Written by the session that built the fixes (unattended, owner-approved, write-ahead ledger kept privately); not verified by a second
session. **No entry changed state** (D26: a state changes only with an owner decision): 16 offerable, 25 under revision, 3 withdrawn.
"Re-proven" means inject, detect, fix as offered, verify and undo on the lab, recorded in the entry's "Proven in lab (FIX-6)" line of
`docs/REMEDIATION-PLAYBOOK.md`.

| ID | Status | What changed, or why it is left |
|---|---|---|
| A6B-04, 06 to 14, 20 | Scripts repaired and re-proven; state unchanged | RP-11, RP-16, RP-09, RP-34, RP-43, RP-18, the CA-side scripts (RP-05 to 08, 26, 36), RP-44, RP-23, RP-22. They stay under revision until the owner moves them |
| A6B-02, 03 | Scripts rebuilt and proven on test objects; still withdrawn | RP-33, RP-37, RP-41 take a positive proof of retirement; RP-38 to RP-40 repaired; all proven on test objects of a CA that does not exist |
| A6B-15 | Re-proven | RP-30, RP-31, RP-35 (and RP-25, RP-29, RP-32) |
| A6B-21, 28, 46 | Fixed | An HTTP 500 from a responder no longer ranks "service stopped" first; an answer is "correct" only after a client's checks; every CA behind one responder address is asked about (ruling G4) |
| A6B-23 | Fixed | Decommission readiness says "Not known" when nothing blocks but the issued certificates were not read |
| A6B-25, 26, 29, 32, 39 | Fixed | CA audit wording and "not judged"; CES delegation only for Kerberos; remote CIM reads use Kerberos; a disabled CES account is a Warning. Open: A6B-39 part 1 (domain SIDs) |
| A6B-27, 49 | Fixed | An administrator-only check that got no answer does not make a run incomplete |
| A6B-40, 41 | Fixed (unit-tested) | A CA that is down is judged from a certificate it issued and ranked by its own exit code; no CA was stopped for a live proof |
| A6B-42, 47 | Fixed | Coverage counts a CA check per CA ("for N of M CAs") and the NDES database reasons one by one |
| A6B-44 | Fixed; one point open | Wording and two ranking signals (80094012, 80094800). Open: merging events 13 and 82 |
| A6B-45 | Fixed (unit-tested) | A stopped CA names the service addresses that serve it in this run |
| A6B-48 | Partly | A host that does not resolve ranks the name first for "CA settings not read". The other side findings are open |
| A6B-18, 24, 30, 31, 33 to 38, 50 (b), 51 to 54 | Open | Not in this session's scope. A6B-30 is started: findings can carry a rule name (ruling G1-3), six use one |

Part G rulings built in FIX-6: G1-1 (one finding per LDAP object), G1-2 (group members probed only with an HTTP service name, at most
five), G1-3 (rule names before wording; infrastructure and six rules), G1-6 (the standard SCEP path on each Enterprise CA host), B4-15
(the templates NDES uses; the RP-17 offer is held until a lab proof, FIX-MODE). Results of earlier builds still open, and History
matches them (the merge and the rule names only add fields).
