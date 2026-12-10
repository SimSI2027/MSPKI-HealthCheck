# CHECK-3A: independent check before a test release, everything except the window's look (2026-12-09)

This is a findings report only. No product code, test, catalog entry, entry state, version or tag was changed, and nothing was fixed.
Every "closed", "proven" and "Offerable" written by FIX-12, FIX-13, FIX-14 and PQC-1 was treated as a claim to test. The builders'
private ledgers were not read. Lab changes were made only for the three live items of Part C. Each change was first written down with
its exact restore command, then restored and checked. The real-name ledger is kept outside the repository. The window's look and the
Quantum Readiness page are judged in CHECK-3B.

Generic names (`docs/NAMING.md`):
- `web01` is the computer the tool runs on.
- `root-ca01` hosts Example-Root-CA (legacy hierarchy) and the legacy Online Responder.
- `sub-ca02` hosts Example-Sub-CA2, under the offline root Example-Root-CA2.
- `sub-ca03` hosts Example-Sub-CA3, in `branch.example.test`.
- `pqc-root01` (off) and `pqc-sub01` are the post-quantum pilot.
- `CORP\pki-admin` is the administrator account; `CORP\std-user` is the normal account of the scheduled task (IsAdmin false on every run).

Commit under test: **`c43032e`** (FIX-14). Only `docs/` changed after it.

## Verdict

**Not ready for a test release. One High finding blocks it, and it is small.**

- **C3-01. A wrong certificate can be used for the OCSP request, so the check gives a false Confirmed Fail.** The OCSP check builds its
  request from the newest currently valid certificate in the run whose common name matches the CA. It does not check whether that
  certificate is trusted, verified, or the CA's current one. The live NTAuth item (F12-7) proved this. One test certificate that copies
  Example-Sub-CA2's subject, with an unknown issuer, was added to NTAuth. Both accounts then got "The OCSP responder at
  http://root-ca01.corp.example.test/ocsp answers a valid OCSP request for Example-Sub-CA2 with the OCSP status 'unauthorized'", marked
  Fail and Confirmed, and the run ended with exit 4. The responder was healthy. The request named the wrong issuer key.

Everything else that FIX-12, FIX-13 and FIX-14 mark closed holds. The exceptions are listed under Part B:
- **D28, D39 and D40 hold.** Own-saved, foreign and edited files, both accounts, every route the product offers ("Open report", the
  palette, the read-only report) produce no fix-script text and no removal-script text, and the read-only line is shown. Live removal
  offers (RP-04, RP-40) put a note in the report, never the script.
- **D23 and the removal AppliesTo gate hold** on every offer seen in the detect, re-detect, verify and final runs of the live items, both accounts.
- **All three live cycles passed: RP-04, RP-40 and RP-19.** RP-19 also proved the D37 settle wait live. NTAuth, Public Key Services and
  the IIS configuration are byte-for-byte as before.
- **D41, D42, D49, D50 (with C3-06 as an edge), D53 and D54 hold.** All 77 algorithm identifiers match their registry or RFC.
- The full suite is green: 4,273 run, 4,269 passed, 0 failed, 4 skipped.

Once C3-01 is fixed and re-proven, the build is ready for a test release, the window's look aside. The Low and Info items can ship as
known issues.

## Findings

Severity follows the session prompt. "Reachable" means a user of the product can meet the finding in normal use.

| # | Severity | Reachable | Finding | Evidence |
|---|---|---|---|---|
| C3-01 | **High** | Yes, proven live | **False Confirmed OCSP Fail.** `Get-MspkiOcspIssuerCertificate` (`src/Analyzers/EndpointHealth.ps1`) picks the issuer for the OCSP request among all certificates the run knows: same common name as the CA, currently valid, newest `NotBefore` first. Its own comment says "a trusted CA certificate", but nothing checks trust, verification, or the run's own facts about which certificate is current or a leftover. One extra certificate is enough: it must carry a CA's subject, be newer, and sit in NTAuth or AIA (from a rolled-back renewal, another forest, or a test). The responder is then asked about the wrong issuer key, and its "unauthorized" answer is reported as a Confirmed Fail (exit 4). The same run's NTAuth finding already called that certificate a leftover, and its hierarchy finding said its issuer could not be found. | C4 detect, both accounts: exit 4. `OCSP / Fail / SERVICE_FAILING / Confirmed`: "...answers a valid OCSP request for Example-Sub-CA2 with the OCSP status 'unauthorized'". The verify runs after NTAuth was restored: exit 3 and 3 OCSP Pass (both accounts). No fix script is offered on this finding (D23 holds). |
| C3-02 | Low | Yes (C4) | A leftover NTAuth certificate with a live CA's exact subject is listed as "CA certificate generation 2 of Example-Sub-CA2", with a Confirmed Warning that "its issuer certificate was not found, so the chain cannot be checked". The NTAuth finding calls the same certificate a leftover, so the two findings disagree. Same root as C3-01: the CA-certificate merge ties a certificate to a CA by subject alone (`src/Discovery/CACertificates.ps1`, step 4). | C4 detect, both accounts: `Hierarchy / Warning / CONFIG_RISK`. |
| C3-03 | Low | Only with a hand-edited or foreign file | `Export-MspkiHtml` stops with "Cannot index into a null array" (line 107) when a loaded finding has a Diagnosis without `Causes`. The read-only report for such a file is then not built. No script text is exposed. | Part A probe: a forged finding with a bare Diagnosis. The report is built once `Causes = @()` is present. |
| C3-04 | Low | Yes | RP-38, RP-39 and RP-40 say their printed undo "re-creates the object with every value it had". It puts back the object class and the byte-valued attributes only. The re-created object gets a new GUID, the default access list and none of the other attributes. | C5: the undo, run as printed, brought the KRA object back with a byte-equal certificate. The product saw it as before, and the fix ran again cleanly. Public Key Services was equal to the snapshot only after the test objects were removed (new GUID and uSN). |
| C3-05 | Low | Not seen; confidence low | RP-38 to RP-40 build distinguished names from `-CAName` and `-HostName` without RFC 4514 escaping. AD CS stores a CA name with special characters (comma, plus, `#`) in a sanitised form. If an offer fills the display form, the script would look up the wrong DN and say "nothing to do" (exit 0) while the object stays. The LDAP filters are safe: the host name is checked against a strict DNS pattern first. | Static reading of the printed and run lines (scan of every entry). Not reproducible in the lab: no CA there has such a name. |
| C3-06 | Low | Admin runs | D50 edge: the CA-side settings check reports **Pass** with "CA auditing: every CA event category is selected in the CA's audit filter (the Windows audit policy that must also be on was not read)". The Pass covers only half of what auditing needs. The text is honest, but the status claims more than was checked. It is an administrator-only check and never changes the exit code (D19, D27). | Final run, administrator: CA findings for Example-Sub-CA2 and Example-PQC-Sub-CA. |
| C3-07 | Low | Yes | Q-class wording: the HOWTO and the class table call DSA "quantum-vulnerable … at an acceptable size today". FIPS 186-5 (2023) no longer approves DSA for new signatures; it remains for verifying old ones. "Weak today", or a note, would be more exact. | `docs/HOWTO/quantum-readiness.md` (classes). Data: `dsa-with-sha*` entries have `WeakToday = False`. |
| C3-08 | Info | Yes | RP-07, RP-08, RP-09, RP-26 and RP-36 restart Certificate Services with `Restart-Service` and no settle wait. RP-21, RP-22, RP-38 to RP-40 and others end with `throw`. A refusal printed a PowerShell error block (file, line, `+ ...`) after its plain sentence. The process exit code was 1, as D38 wants. Both items are after the release by owner decision D45. | Catalog scan. C5 refusal: the plain "Result: not fixed ..." line, then the error block, then exit 1. |
| C3-09 | Info | Not tested | RP-16 and RP-34 print an empty `sslFlags` value in their undo when the folder had none before. Whether `appcmd` accepts it as "no flags" was not tested live: IIS authentication is on this check's never-change list (DM-1 below). | Scan of printed lines. |
| C3-10 | Info | Unlikely | RP-21's printed `appcmd` lines put `-SitePath` in double quotes without escaping. A site path that contains a double quote would break the line. | Scan of printed lines. |
| C3-11 | Info | Yes | F13-1 is still open and visible (two checks of one LDAP address folded into one finding). It is known, and on the ROADMAP. | Final runs, both accounts. |
| C3-12 | Info | Yes | "Open the output folder" stays available for a loaded run. It opens the loaded file's folder, which may hold that run's old `report.html` (with fix-script text, if it was a live run of this app). It is the user's own file system, not a product route to script text (D39 is about "Open report"). | Part A, palette and button list for a loaded file. |
| C3-13 | Info | n/a | Timing helper (FIX-14): the median of five after a warm-up is honest about the usual case. It cannot see a regression that shows on only one or two samples in five, such as a rare long block of the window's thread. FIX-14 says so. | `tests/TestTiming.ps1`, `docs/FIX-14.md`. |
| C3-14 | Info | Normal user | PQ-06 for the normal user: "1 of 5 CA platform(s) can issue ML-DSA; 4 could not be checked", Information with status code `OK`. It is not a Pass and the text is plain (D52). A filter on the status code alone would read it as fine. | Final run, normal user. |
| C3-15 | Info | n/a | `QuantumInventory.json` items carry one field the HOWTO does not list (`ClassLabel`), and the hierarchy facts (`Root`, `Fact`, `WeakestLink`, `Note`, `Chain`) are not described. The CSV has exactly the 24 documented columns. | Final run exports, both accounts. |
| C3-16 | Info | n/a | `src/Knowledge/FixCauses.psd1`, line 177: a comment says the causes below it "cannot be confirmed yet". Several are confirmable and stamped (for example `ocsp-pool-stopped`, seen live in C6). Only the entries with `Confirmable = $false` are refused. The comment is stale. | Code reading; C6 detect. |
| C3-17 | Info | Lab | The legacy root CA host, which also runs the legacy Online Responder, follows a preview update channel with automatic updates. A preview upgrade already broke the responder once (PQ1-8). This is a risk for later live cycles. | Host facts read in Part B. |
| C3-18 | Info | n/a | NIST IR 8547 (final, October 2026) dates in PQ-01 and the learning cards, "deprecated after 2030, disallowed after 2035", were checked against secondary sources only. The final text itself could not be read in this session. | Part D. |

### Decision made in this check
- **DM-1.** The second-last hex digit of `c43032e` (`e` = 14, 14 mod 5 = 4) chose RP-34 from FIX-13's five entries. RP-34 changes
  Extended Protection and "Require SSL", which is IIS authentication, and this check may never change IIS authentication. Moving on in
  list order, RP-16 has the same problem. So the item went to RP-19, the Online Responder's application pool. RP-19 changes only a
  pool's run state, not a CA, its certificates, CRLs or settings, and not IIS authentication.

## Part A: safety boundary (V2-01 closure)

- **Harness.** `Fix12.LoadedReport`, `Fix7.LiveOnly`, `Fix12.OwnStatus`, `Finish1.Retirement` and `Finish1.FixStates` were run through
  `tests\Invoke-MspkiTestSuite.ps1`: 145 run, 144 passed, 0 failed, 1 skipped; leftover check clean.
- **Probe.** The read-only report was built from:
  - an own-saved administrator file;
  - an own-saved normal-user file;
  - an older foreign file;
  - an **edited** file in which 113 findings claim 40 confirmed causes and 10 forged findings claim removal causes.

  Each time the report had no fix-script text and no removal-script text, and it printed the read-only line. The search used lines unique
  to each entry, not shared boilerplate. `Test-MspkiGuiLiveShown` was false for every loaded file.
- **Control.** The same edited data was treated as if it were live: the gate printed only Offerable repair entries (23), and for removal
  only the four notes, never the text. So the boundary, not the data, is what keeps script text out.
- **Live removal offers, both accounts.**
  - C4: RP-04 on the NTAuth leftover.
  - C5: RP-40 on the KRA leftover.

  Each live report held one removal note and none of the script's lines (`DeleteTree`, `cACertificate].Remove`).

## Part B: FIX-12, FIX-13 and FIX-14 claims

| Claim | Holds? | Evidence |
|---|---|---|
| V2-01 read-only report for loaded files (D39) | Yes | Part A. |
| D40 no removal text in any report | Yes | Part A, C4, C5. |
| D41 watch-list never changes score or exit | Yes | Code: exit-neutral rules match on the watch-list source only; no source merging (correlation merges evidence only). |
| D42 OCSP cache note information only | Yes | Base and final runs: the note present (base) and absent (final); exit 3 both ways. |
| D43/D34 every listed address | Yes (code) | Every address is checked; the host is confirmed if any one passes. The lab has no SCEP reference (D36), so not live. |
| Removal AppliesTo gate (FIX-12 item 8) | Yes | C4 and C5 detect: each leftover offered only its own entry; the CA's own "host gone" finding offered nothing (RP-37 Under revision). |
| RP-03, RP-21, RP-22 back up to D32 only, cause-gated | Yes (static) | Unchanged since their FIX-12 cycles (`git diff cf1574d..c43032e` touches only RP-16, 19, 28, 32, 34). Causes stamped only from this run's own answers (`EndpointHealth.ps1`, the 404.11 substatus, the downloaded content type, the forest DNS "no such name"). |
| F12-1/D56 no IIS-store backups | Yes | Scan of every entry; C6: no new IIS-store backup, `applicationHost.config` hash unchanged on `root-ca01` after three fixes. |
| F12-2/D57 older IIS backups gone on `web01` | Yes | `appcmd list backup`: only IIS's own 10 history entries. |
| RP-32 printed undo keeps `$_` | Yes | Scan of every printed line: no variable lost or expanded in printed text in any entry. |
| PQ1-8/D58 legacy OCSP fixed | Yes | Base and final runs: 3 OCSP Pass, both accounts. |
| F13-1 | Open (as recorded) | C3-11. |
| FIX-14 timing helper; G7-10, F13-3 closed | Yes, see Part E | The helper is honest about what it measures (C3-13). |
| D53 Quantum Readiness never changes score or exit | Yes | Exit-neutral source `Analysis:QuantumReadiness`; the window's score areas hold no QR category; base and final runs: no Quantum Readiness difference. |

## Part C: the catalog

### Every Offerable entry
- **Cause gating (D23).** Every offer seen in the detect, re-detect, verify and final runs, both accounts, carried the confirmed cause of its entry, and no other entry
  was offered. In C6 the normal user, who cannot read IIS, was offered RP-19 on the strength of the HTTP driver's own 503 (`Server:
  Microsoft-HTTPAPI/2.0`), which is that cause's documented evidence.
- **D32 backups only.** Every entry that takes a backup writes to its D32 folder; none writes to IIS's store (also proven live in C6).
- **Settle wait.** RP-01, RP-18, RP-19, RP-24 and RP-28 wait. The CertSvc restarts do not (C3-08, D45).
- **Plain messages.** Every result line is one plain sentence. The `throw` endings add an error block (C3-08).
- **Printed lines.** Every printed undo line and command line was compared with what the script does. No variable is lost or expanded.
  The edge cases are C3-04, C3-05, C3-09 and C3-10.

### RP-03, RP-21, RP-22 and RP-38 to RP-40
- **RP-03, RP-21 and RP-22: keep Offerable.** The script text is unchanged since their passed FIX-12 cycles. Each is gated on this
  run's own evidence and backs up to D32 only. RP-03 uses the D38 exit codes; RP-21 and RP-22 end with `throw` (C3-08).
- **RP-38 and RP-39: keep Offerable.** They are unchanged since FIX-12's ghost-CA cycles and share RP-40's proof, backup and undo code,
  which passed again here. Their undo wording overstates (C3-04).
- **RP-40: keep Offerable.** The live cycle passed (below).

### Live items (all restored)
| Item | What was done | Result |
|---|---|---|
| (1) F12-7, RP-04 | One test certificate, issuer "CHECK-3A TEST LEFTOVER - SAFE TO DELETE", no private key kept, was added to NTAuth. | RP-04 was offered on that finding only, both accounts. Refusals: a live CA's thumbprint gave exit 1 with nothing changed; an absent thumbprint gave "nothing to do". Fix: exit 0. Second run: "nothing to do". The printed undo brought the value back exactly (NTAuth hash equal to the injected state). Re-detect, then fix again. Verify: exit 3, both accounts. **NTAuth before and after: 5 values, ordered and sorted SHA-256 equal.** Found C3-01 and C3-02. |
| (2) Removal ghost-CA cycle: `2` mod 3 = 2, so RP-40 | Two clearly named test objects of a CA that never existed (Enrollment Services and KRA; host `ghost-ca01` in the forest's zone, which no DNS server knows). | RP-40 was offered only on the KRA leftover, both accounts. Refusals: a live CA name gave exit 1 ("the name exists", one computer account), with nothing changed; an absent name gave "nothing to do". Fix: exit 0. Second run: "nothing to do". The printed undo, run as printed, brought the object back with a byte-equal certificate. Re-detect, then fix again. Verify: the leftover was gone, both accounts. **Public Key Services after removing the test objects: 147 objects, SHA-256 of DN, GUID and uSN equal to the snapshot taken before; 0 diff lines.** |
| (3) FIX-13 entry: `e` mod 5 = 4, RP-34, became RP-19 (DM-1) | The Online Responder's application pool on `root-ca01` was stopped. | Three OCSP Fails (HTTP 503 from the HTTP driver), RP-19 offered on each, both accounts. Fix: exit 0 (pool started; `/ocsp/` handed to the responder). Second run: "nothing to do". The printed undo (`Stop-WebAppPool`) stopped it again. Re-detect, then fix again. **D37 live:** stop, then fix at once: "still not Started or Stopped after 60 seconds (state: Stopping) … nothing was changed", exit 1 after 62 s. Once settled, the fix gave exit 0. **`applicationHost.config` SHA-256 equal before and after; no IIS-store backup; pool and site Started.** |

Every D32 folder the cycles made was copied privately, checked by SHA-256 and removed. The `Backups` parent folders were there before
this check (created 2026-12-07).

## Part D: Quantum Readiness engine

- **OIDs.** All 77 identifiers in `src/Knowledge/CryptoAlgorithms.psd1` match (table below).
- **D49.** Fifteen tampered inputs, built in-box: flipped signature bytes, flipped TBS bytes, a wrong issuer, a zeroed tail, and
  tampered CRLs. Each one read "does not verify" from Windows' verifier and was never Pass. The intact inputs verified.
- **D50.** No Pass without the check, except the edge in C3-06.
- **Classification, chains and stage.**
  - Fixtures: classified as the HOWTO says.
  - Lab, both accounts: three hierarchies; one post-quantum, two classical.
  - Stage: "Stage 3, Pilot (partial: …)". The administrator run has 1 of 5 CA hosts unread; the normal user has 5 of 5 unread (needs
    rights).
  - The stage is never raised by what was not read. The normal user's platform capability comes from proof by existence (a post-quantum
    CA certificate).
- **Claims.**
  - No "compliant" wording anywhere in `src`.
  - FIPS 203, 204 and 205, RFC 10073, KB5087539 and build 26100.32860 are cited consistently.
  - IR 8547: C3-18. DSA: C3-07.
- **D54.** Only equality filters on proven names: a global catalog search plus base reads. No forest-wide enumeration.
- **Report and exports.**
  - The executive line names the partial reason; the loaded read-only report shows the same section.
  - The CSV matches the 24 documented columns.
  - The JSON has the schema `MspkiHealthCheck.QuantumInventory` v1, the stage, counts, hierarchies and coverage (C3-15).

### OID verification table
Sources: NIST Computer Security Objects Register (sigAlgs, hashAlgs, kems; register updated 2026-09-09); RFC 10073; RFC 3279, 3370,
4055, 5480, 5758, 8017, 8410. "Match" means the identifier and the name agree with the source.

| OID | Name in the product | Source | Result |
|---|---|---|---|
| 1.2.840.113549.1.1.1 | RSA | RFC 3279 | Match |
| 1.2.840.113549.1.1.4 | md5WithRSAEncryption | RFC 3279 | Match |
| 1.2.840.113549.1.1.5 | sha1WithRSAEncryption | RFC 3279 | Match |
| 1.2.840.113549.1.1.10 | RSASSA-PSS | RFC 4055 | Match |
| 1.2.840.113549.1.1.11 / .12 / .13 / .14 | sha256 / sha384 / sha512 / sha224WithRSAEncryption | RFC 4055 | Match |
| 1.2.840.10045.2.1 | EC public key | RFC 5480 | Match |
| 1.2.840.10045.4.1 | ecdsa-with-SHA1 | RFC 3279 | Match |
| 1.2.840.10045.4.3.1 / .2 / .3 / .4 | ecdsa-with-SHA224 / 256 / 384 / 512 | RFC 5758 | Match |
| 1.2.840.10040.4.1 | DSA | RFC 3279 | Match |
| 1.2.840.10040.4.3 | dsa-with-sha1 | RFC 3279 | Match |
| 1.3.101.112 / .113 | Ed25519 / Ed448 | RFC 8410 | Match |
| 1.3.14.3.2.26 | SHA-1 | RFC 3370 | Match |
| 1.2.840.10045.3.1.7 | P-256 | RFC 5480 | Match |
| 1.3.132.0.34 / .35 | P-384 / P-521 | RFC 5480 | Match |
| 2.16.840.1.101.3.4.2.1 / .2 / .3 / .4 | SHA-256 / 384 / 512 / 224 | CSOR hashAlgs 1-4 | Match |
| 2.16.840.1.101.3.4.3.1 to .4 | dsa-with-sha224 / 256 / 384 / 512 | CSOR sigAlgs 1-4 | Match |
| 2.16.840.1.101.3.4.3.9 to .12 | ecdsa-with-SHA3-224 / 256 / 384 / 512 | CSOR sigAlgs 9-12 | Match |
| 2.16.840.1.101.3.4.3.13 to .16 | RSA PKCS#1 v1.5 with SHA3-224 / 256 / 384 / 512 | CSOR sigAlgs 13-16 | Match |
| 2.16.840.1.101.3.4.3.17 / .18 / .19 | ML-DSA-44 / 65 / 87 | CSOR sigAlgs 17-19 | Match |
| 2.16.840.1.101.3.4.3.20 to .25 | SLH-DSA-SHA2-128s, 128f, 192s, 192f, 256s, 256f | CSOR sigAlgs 20-25 | Match |
| 2.16.840.1.101.3.4.3.26 to .31 | SLH-DSA-SHAKE-128s, 128f, 192s, 192f, 256s, 256f | CSOR sigAlgs 26-31 | Match |
| 2.16.840.1.101.3.4.3.32 / .33 / .34 | HashML-DSA-44 / 65 / 87 with SHA-512 | CSOR sigAlgs 32-34 | Match |
| 2.16.840.1.101.3.4.4.1 / .2 / .3 | ML-KEM-512 / 768 / 1024 | CSOR kems 1-3 | Match |
| 1.3.6.1.5.5.7.6.37 to .40 | ML-DSA-44 + RSA-2048 PSS, RSA-2048 PKCS#1 v1.5, Ed25519, ECDSA P-256 | RFC 10073 | Match |
| 1.3.6.1.5.5.7.6.41 to .48 | ML-DSA-65 + RSA-3072 PSS, RSA-3072 v1.5, RSA-4096 PSS, RSA-4096 v1.5, ECDSA P-256, P-384, brainpoolP256r1, Ed25519 | RFC 10073 | Match |
| 1.3.6.1.5.5.7.6.49 to .54 | ML-DSA-87 + ECDSA P-384, brainpoolP384r1, Ed448, RSA-3072 PSS, RSA-4096 PSS, ECDSA P-521 | RFC 10073 | Match. The pre-hash of .51 is SHAKE256 with a 64-byte output; the product's label says "SHAKE256". |

Not in the table, so shown as unknown with the raw identifier and never guessed: CSOR sigAlgs 5-8 (DSA with SHA-3) and 35-46
(HashSLH-DSA). That is correct behaviour; add them when a CA can issue them.

## Part E: full suite

One timed run through `tests\Invoke-MspkiTestSuite.ps1` on `c43032e`, on a 3840 x 1080 desktop, with git on the path in the same process
(`git version 2.56.1.windows.1`). Result: **4,273 run, 4,269 passed, 0 failed, 4 skipped, 28 min 11 s; leftover check clean.** No timing
test failed, so no file needed a rerun alone. FIX-14's claim (G7-10 and F13-3 closed) holds for this run.

## Recommended entry states
No state change is recommended. C3-01 and C3-02 are engine defects; no catalog entry is offered on the findings they produce.

| Entries | Recommendation | Why |
|---|---|---|
| RP-04, RP-19, RP-40 | Offerable (keep) | Live cycle passed in this check, both accounts. |
| RP-03, RP-21, RP-22, RP-38, RP-39 | Offerable (keep) | Script text unchanged since their passed FIX-12 cycles; static review holds. |
| RP-16, RP-28, RP-34 | Offerable (keep) | FIX-13's passed cycles stand; text unchanged since. RP-34 and RP-16 could not be faulted here (DM-1). |
| All others | As they are | Nothing in this check bears on them. |

## Kind of session for each Blocker or High

| # | Kind of session |
|---|---|
| C3-01 | A short **engine fix session** (FIX type). Choose the OCSP request's issuer from the run's own facts: a CA certificate tied to the CA by its configuration or by a verified chain, not a leftover, then the newest of those. Write a red test with a same-subject, newer, unverifiable certificate. Fix C3-02's merge in the same place if the owner agrees. Prove it with one live cycle that repeats F12-7: the owner authorises one test certificate in NTAuth, the OCSP check stays Pass, and NTAuth hashes are equal before and after. |

## Lab changes and restore

| Ledger | Change | Restored and checked |
|---|---|---|
| L1 | One test certificate added to NTAuth (C4). | 2026-12-09 23:02 UTC. NTAuth 5 values, ordered and sorted hashes equal to before. |
| L2 | Two test objects of a CA that never existed (C5). | 2026-12-09 23:15 UTC. Public Key Services 147 objects, hash equal to before, 0 diff lines; NTAuth unchanged. |
| L3 | The Online Responder's application pool stopped on `root-ca01` (C6). | 2026-12-09 23:27 UTC. Pool and site Started, `applicationHost.config` hash equal to before, no IIS-store backup, D32 folders and the copied script removed. |

The final runs, both accounts, gave exit 3 with the same findings as the base runs. The only differences move with time: CRL ages, the
template-cache time and the OCSP cache note (D42).

**Every lab change made by this check was restored and checked.**
