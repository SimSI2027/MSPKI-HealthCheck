# FIX-15: CA identity by keys, damaged results files, removal undo, auditing, DSA (2026-12-09)

Session prompt: the owner's decisions D59 to D63 (recorded in `CLAUDE.md`) and four items from the CHECK-3A work package, in order, each
red then green and committed on its own. Every lab change was written down with its exact restore commands before it was made, and each
was removed and checked by hash. The record with real names stays private. Generic lab names are used here (`docs/NAMING.md`).

## 1. C3-01 and C3-02: a CA is identified by its keys, not by its subject (D59)

**Defect.** The OCSP request took as its issuer the newest valid certificate carrying the CA's common name. A newer certificate that only
copied a sub CA's subject (a leftover in NTAuth or AIA) became the issuer, and the responder's correct "unauthorized" answer turned into a
false Confirmed Fail (exit 4). The same certificate was shown as the CA's "generation 2" with an "issuer not found" Warning.

**Fix.**
- A certificate is tied to a CA only by its keys: the same public key as a certificate the CA itself publishes (Enrollment Services object,
  CA configuration where readable), or named as the previous CA certificate by one of them. A certificate that only copies the subject is
  a **lookalike leftover**: its own Warning (topic `CA_CERT_LOOKALIKE`), never a generation, never "historical".
- The OCSP request is built only from the CA's current certificate that is valid now and chains, every signature verified, to a root this
  computer trusts. The evidence says which certificate was used and why; with none, no request is sent and the finding says why.
- The NTAuth leftover finding and its retirement proof (RP-04) are unchanged.

**Tests.** `tests/Fix15.CaIdentity.Tests.ps1`: 15 tests, 13 red on the old code, all green.

**Live cycle (F12-7 repeated).** One test certificate copying the modern sub CA's subject (`Example-Sub-CA2`), self-made with throw-away keys,
was published to NTAuth.
- Both accounts: exit 3 (CHECK-3A: 4). The three OCSP checks Pass, and the request named the sub CA's current certificate.
- The test certificate showed as a lookalike leftover. RP-04 was offered only on the NTAuth leftover finding, and the report held no
  removal text.
- Restored: NTAuth has 5 values, and both its ordered and sorted hashes equal those taken before. The dev VM's local NTAuth cache never
  held the test certificate.

## 2. C3-03: a damaged results file still gets a read-only report (D61)

**Defect.** A loaded results file whose diagnosis had no causes (edited or foreign) stopped `Export-MspkiHtml`: no report.

**Fix.** The loaded data is copied and repaired before it is rendered (`ConvertTo-MspkiReportInput`). Things it handles:
- missing run details
- an inventory that is not an object
- entries that are not findings
- text fields that are not text
- a diagnosis that is not an object

A finding that still cannot be shown in full gets a plain fallback. One line under the summary names what could not be read; everything
else is shown as saved. The report still never holds fix-script or removal-script text (D28, D39, D40).

**Tests.** `tests/Fix15.LoadedReport.Tests.ps1`: 7 tests, 6 red on the old code, all green. One of them goes through the window's
"Open report" route.

## 3. C3-04 and C3-05: removal undo restores every value; CA names are escaped (D60)

**Defect.** For RP-38, RP-39 and RP-40, the undo re-created only an object's class and byte values, and the access list came back as the
default. The scripts built directory paths from the CA name without RFC 4514 escaping.

**Fix (script text, so the three entries went Under revision first, D33).**
- Before any change, each script records every value of each object it will remove in a backup file (D32 folder): strings, numbers,
  flags, binary values, and the security descriptor (owner, group, access list, and the audit list when it can be read). RP-39 also
  records the host container it removes.
- Before the backup and the change, it prints two lines. "Undo restores:" lists what comes back. "Undo cannot restore:" lists what the
  directory itself sets (the object GUID, creation and change stamps, USNs), each with its reason. A value of any other kind makes the
  script refuse and change nothing.
- The printed undo line re-creates each object from that file, values and security descriptor included.
- CA names are escaped in every directory path (RFC 4514, plus `/` for ADSI paths) and in every search filter (RFC 4515). The CA is
  found by display name or directory name, and more than one match makes the script refuse.
- The engine was changed to match:
  - `ConvertTo-MspkiLdapRdnValue`
  - leftover CDP and KRA objects are tied to a CA by either name
  - escaped paths in leftover findings
  - the CDP host container is read past an escaped comma

**Tests.** `tests/Fix15.RemovalUndo.Tests.ps1`: 18 tests, red then green. The FIX-3 and FIX-6 catalog tests were updated for the new undo
form and the FIX-15 proof.

**Ghost-CA cycle, one per entry, on this build.**
- **Inject.** Test objects only were created for a retired CA whose name holds a comma and a plus sign: Enrollment Services, AIA, a CDP
  object in its own host container, and KRA. The CA host was a test computer name that does not resolve.
- **Detect, both accounts:** exit 4. The AIA, CDP and KRA leftovers were Confirmed with the cause "CA host retired", and their paths
  were escaped. The offer filled the CA name with the comma and the plus sign intact.
- **Refusal:** with the test host pointed at a live computer, RP-40 refused (exit 1). Nothing changed and no backup was taken.
- **Fix:** all three scripts exit 0, each naming what it cannot restore. Verify run: the leftovers are gone.
- **Undo:** all three undo lines exit 0. Each object's state hash equals the injected state: every value, the non-default owner, the
  explicit access entries and the audit list.
- **Re-detect:** the three leftovers are back. **Fix again:** exit 0. **A second run:** "nothing to do".
- **Restored:**
  - All test objects were removed. The Public Key Services subtree is equal to before: 147 objects, the same hash, and 0 differences
    in DN, GUID and USN.
  - NTAuth is unchanged.
  - The D32 backup folders were copied privately, then removed from the dev VM.

A first attempt stopped partway in the private injection tool (an ADSI property read the wrong way). The two objects it had made were
removed at once, and the subtree was checked equal before the cycle was run again. The same mistake was then found in the catalog's new
undo lines and fixed before the cycle. RP-37's older undo line probably has it too (ROADMAP F15-2).

## 4. C3-06, C3-07 and F13-1

- **C3-06, CA auditing (D62).** A complete CA audit filter was part of the CA-side Pass while the Windows audit policy was never read.
  Now it is its own finding, "Partly checked: CA auditing on <CA>". It names what was not read (the "Audit Certification Services" policy
  on the CA host) and the read-only check to make there. It is Information from an administrator-only read: it never changes the exit
  code, never makes a run "incomplete", and costs no score points (D19, D27). New diagnosis topic: `CA_AUDIT_PARTLY_CHECKED`.
- **C3-07, DSA (D63).** Every DSA entry of the algorithm table (DSA keys, and DSA signatures with SHA-1 to SHA-512) is "Weak today: not
  approved for new signatures (FIPS 186-5)". A DSA key is weak today at every size. The PQ-03 finding and the Quantum Readiness how-to
  say so.
- **F13-1, LDAP correlation.** The step that folds one LDAP object read through two address spellings also folded two different checks
  of one address once both passed. It now folds only the same check: the message with the address taken out. On CHECK-3A's own
  administrator results, 9 findings carried 11 fold lines. Nine of those lines named the finding's own address (this defect); the other
  two were genuine folds of two spellings, and those still happen.
- **Tests.** `tests/Fix15.Item4.Tests.ps1`: 12 tests, 10 red on the old code, all green. The FIX-2 and PQC-1 tests were updated to the
  owner's decisions.

## 5. Catalog entry states

| Entry | Before FIX-15 | During | After FIX-15 | Why |
|---|---|---|---|---|
| RP-38 | Offerable | Under revision | **Offerable** | Script changed (D60); passed ghost-CA cycle of this build (D33) |
| RP-39 | Offerable | Under revision | **Offerable** | Same |
| RP-40 | Offerable | Under revision | **Offerable** | Same |

Counts: **27 Offerable, 16 Under revision, 1 Withdrawn** (44 entries), the same as before. No other entry changed.

## 6. Final runs compared with CHECK-3A's

Both accounts, after all four items, on the final build. Exit code **3 for both**, the same as CHECK-3A's final runs. Administrator: 267
findings, now 281. Normal user: 262, now 274. Nothing disappeared. Every new finding:
1. **D62 (item 4), administrator only: 2.** "Partly checked: CA auditing" for the two CAs whose audit filter is complete
   (`Example-Sub-CA2` and the pilot sub CA, `Example-PQC-Sub-CA`). Before, this was a line inside their CA-side Pass, which is still there without it. The normal
   user cannot read CA-side settings, so that account has no such finding (D19).
2. **F13-1 (item 4), both accounts: 11.** Pass findings that the old correlation hid: the "serves the same CRL number as the CA" checks
   of the LDAP CDP locations, plus a delta CRL health check and a CDP check folded into another check of the same address. In this run 3
   fold lines remain, and each names a different spelling of the address (genuine folds).
3. **Time, both accounts: 1.** The OCSP response-cache note: the legacy responder answered from its cache. Information only (D42).

There was no lookalike in the lab at the time of the final runs (the test certificate of section 1 was removed). Every CA certificate
in the inventory has `Lookalike: false`, and the OCSP checks Pass for both accounts. Quantum Readiness has no DSA items in the lab, so
D63 changes nothing there.

## 7. Finish

- **Full suite**, through the harness on a 3840 x 1080 desktop, with git on the path in the same process.
  - The first run had 2 failures, both from this session's own changes. Both were fixed:
    - The report's unread-line marker used a random id that the demo's simulation boundary does not allow. The report now keeps only
      the insertion point, with no marker text and no random id.
    - The two new diagnosis topics had no rows in the fix coverage table (`docs/FIX-MODE.md` section 11).
  - The second run had 1 failure: the window's copy of that table (`src/Knowledge/FixCoverage.psd1`) lacked the same two rows. Fixed.
  - Final run: 4,329 run, 4,325 passed, **0 failed**, 4 skipped, 27 min 46 s; leftover check clean.
- **Files changed outside the prompt's list, as consequences of allowed changes:**
  - `docs/FIX-MODE.md` section 11 and `src/Knowledge/FixCoverage.psd1`: one row per new topic, and the counts line (173 topics).
  - `docs/HOWTO/quantum-readiness.md`: the class table follows D63.
  - Nothing in the window's layout or styling changed.
- **Lab state left:** nothing from this session. Both lab changes (L1, the NTAuth test certificate; L2, the ghost-CA test objects) were
  removed and checked by hash. NTAuth has 5 values, with ordered and sorted hashes equal to before. The Public Key Services subtree has
  147 objects and is equal to before. The D32 backup folders were copied privately and removed. No CA, template, GPO, DNS record, SPN,
  IIS setting, trust or clock was touched. The pilot root stayed off.
- **Follow-ups:** ROADMAP F15-1 to F15-4. C3-08 to C3-18 stay as CHECK-3A listed them, except C3-11 (F13-1), which is closed.
- **Commit note:** item 4's commit subject starts with an invisible byte-order mark (how the message file was written). It was already
  pushed, so it was left as it is; the later commits do not have it.
