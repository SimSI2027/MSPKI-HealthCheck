# FIX-8: the script work VERIFY-1 left open, re-proven in the lab (2026-12-06)

Session FIX-8 closes the catalog items that VERIFY-1 (`docs/VERIFY-1.md`) left to a script session (V1-02, V1-03, V1-04, V1-08, V1-09,
V1-12). It also gives the engine the IIS read that makes RP-24 reachable again, and proves every entry it touched with a live cycle
in the lab. Generic names only (`docs/NAMING.md`); the write-ahead ledger with real names is private.

## 1. Owner decisions (recorded in CLAUDE.md)

- **D31. IIS read.** The engine may read IIS site and application-pool state on a host that is not a CA, only when this run's own
  evidence shows that host serving a PKI address (CRL, CA certificate, OCSP, CEP, CES, NDES). It uses in-box methods only and is
  read-only. It is an administrator-only check that never changes the exit code, and it says "Could not check" when it cannot read.
  "Web site stopped" is a confirmed cause only when this read saw the site stopped.
- **D32. Fix-script backups.** Every catalog script that takes a backup writes it to
  `%ProgramData%\MSPKI-HealthCheck\Backups\<RP-id>-<yyyyMMdd-HHmmss>\` by default, with `-BackupPath` to override. The folder grants
  access to Administrators and SYSTEM only. The script prints the path, and it stops before changing anything if the backup fails.
- **D33. Entry states after a script change.** A changed entry goes Under revision and returns to Offerable only after a passed live
  cycle of this build in this session. RP-26 and RP-36 become Offerable after a passed live cycle. The rebuilds (RP-29, RP-33, RP-37)
  keep their states whatever the result.

## 2. Session decisions

| # | Decision |
|---|---|
| DM-1 | **IIS read method.** The IIS COM administration object would need `InvokeMember`, which the hygiene rule bans as private reflection. So another computer is read over CIM (WinRM, Kerberos: the `root/WebAdministration` site and pool `GetState`, applications, and the W3SVC service). This computer is read through CIM if present, else through the in-box WebAdministration module in the time-limited runspace. Only hosts that are not CA hosts are read, each named by an authoritative or verified lead, and only inside the forest's DNS domains when the host is remote. |
| DM-2 | D32 covers all 42 entries with a backup folder parameter, not only V1-08's list. |
| DM-3 | RP-16, RP-18 and RP-35 were held only for the V1-08 and V1-09 script text; after a passed live cycle they return to Offerable (D33). |
| DM-4 | For a live cycle of an entry under revision, the product's own gate is asked with that one entry treated as Offerable in memory; the text run is the product's copy text, and the finding must carry the confirmed cause. |
| DM-5 | Every refused-port finding of a real run is Referenced, so no cause was stamped. A site read as Stopped by D31 raises a Referenced finding to Confirmed, as the IIS substatus 404.11 does since FIX-6. Inferred findings stay as they are. |
| DM-6 | The D32 block used `$sid` as a loop variable and overwrote the script's own `$Sid` in RP-05, RP-09, RP-23 and RP-35 (PowerShell names ignore case). The first RP-09 cycle caught it: the script's own check refused, and nothing was changed. The variable was renamed in those four, and a test now proves that no variable of the block is used elsewhere in any script. |
| DM-7 | **RP-14 stays Under revision.** Template risk findings are Referenced by design (effective access is not computed), so the gate never gives them a cause. Raising the confidence would break hard rule 8. The script text itself ran correctly from the catalog. Owner item. |
| DM-8 | **RP-17 has no live cycle.** Its cause is stamped only for a template that an NDES server uses but its own CA does not publish. The lab's only NDES issues from a CA of another domain tree (sub-ca03), outside the host of RP-17's earlier proof. Test only; it stays Under revision. |
| DM-9 | **RP-15 is not passed.** Its cause needs a Referenced NDES host (a published SCEP address); the lab NDES is only Probable. Unit-tested; it stays Under revision. Owner item. |
| DM-10 | **RP-35 guard bug.** RP-35's new risk check (V1-09) compared rights with .NET's composite GenericAll and GenericWrite, which contain the read bits, so it refused any template that Authenticated Users may read. Red test, then the guard compares bits: full control, write DACL or owner, and write-property on all properties or on the attributes the health check counts; inherit-only entries are ignored. Green, and a new live cycle passed. |
| DM-11 | **RP-02 has no live cycle.** Removing the lab's reverse zone would delete and recreate the PTR record of the Cloud PKI client (D30) and turn a dynamic PTR into a static one. Test only; it stays Under revision. Owner item. |

## 3. Work items

| Item | Finding | Change | Test (red, then green) | Live proof | Result |
|---|---|---|---|---|---|
| D31, RP-24 | V1-22 (FIX-7): a refused port no longer stamped "web site stopped", so RP-24 was unreachable | `src/Discovery/WebServerState.ps1` reads the site, pool and W3SVC state (DM-1). `EndpointHealth.ps1` stamps `web-site-stopped` only when that read saw the site stopped (DM-5). A normal user gets "Could not check" with no change to the exit code. | `tests/Fix8.IisRead.Tests.ps1` (21; red 18 of 18, then green) | Site on web01 stopped, then the admin run read it Stopped: Confirmed with the cause, and RP-24 was offered. The copied text started the site, the undo and refix were proven, and the restore check gave CRL HTTP 200. Measured read times: web01 225 ms, cepces01 412 ms. | **Passed** |
| V1-08 (D32) | 14 offerable entries and RP-16 and RP-35 still backed up under `%TEMP%` | All 42 entries with a backup: the D32 folder, `-BackupPath`, the Administrators and SYSTEM access list, the printed path, and a stop before any change when the backup fails | `tests/Fix8.Backups.Tests.ps1` (red, then green across the catalog) | Each live cycle below wrote and printed its D32 folder; every folder was removed after its restore check (ledger) | Done |
| V1-09 | Script notes: RP-35's risk check covered three ESC classes; RP-31's LDAP filter was not escaped; RP-32 handled the all-addresses binding only; RP-18 printed no result for paused or start-pending; RP-06 replaced an audit subset silently; the shared proof step threw without a domain controller | Each one fixed in its script | Catalog tests; `tests/Fix8.Rp35Guard.Tests.ps1` (5, DM-10) | RP-18 and RP-35 passed (below); RP-06, RP-30, RP-31 and RP-32 stay Under revision (not offerable before FIX-8) | Done |
| V1-12 | RP-41's sheet said "Nothing to fill", but the command refuses without `-NoValidCertificateLeft` | A new parameter kind, Decide: a switch the user must decide is shown and counted as left to fill | `tests/Fix8.DecideSwitch.Tests.ps1` (red 3 of 4, then 4 of 4) | None: RP-41 is withdrawn | Done |
| V1-04, RP-29 | The script trusted the account name given and never checked the CES/CEP pools | New mandatory `-CesServer`; it reads (over remoting) the identity of the pools that serve the `_CES`/`_CEP` applications, never a password, and refuses unless they run as the account given (compared by SID) | `tests/Fix8.Rebuilds.Tests.ps1` (5) | Run from the catalog on cepces01: refusals proven, then the fix with its check | Rebuilt; **stays Under revision** (D33) |
| V1-02, RP-37 | It could remove the Enrollment Services object while the CA's other objects remained | It refuses, before the backup, while the AIA, KRA or CDP objects or the CA certificate in NTAuth remain ("run this script last") | `tests/Fix8.Rebuilds.Tests.ps1` (4) | A ghost CA's objects (created for the test, removed after): refusal with leftovers, removal without | Rebuilt; **stays Withdrawn** |
| V1-03, RP-33 | For an alias, the directory half of the retirement proof was always true | Proof now needs all of: the forest's DNS servers say no such name; no account of the forest holds `HTTP/<host>` or `HOST/<host>`; and a Kerberos address of that host is published | `tests/Fix8.Rebuilds.Tests.ps1` (5) | Ghost CES address: refusal while an account holds the name, then removal once proven | Rebuilt; **stays Withdrawn**; the engine still cannot confirm `ces-host-retired` (`docs/ROADMAP.md`) |

## 4. Live cycles (D33)

Each cycle followed the same procedure:

1. The write-ahead ledger line.
2. The fault, injected and confirmed.
3. Product runs with the normal user and with the administrator.
4. The finding carried the confirmed cause and the script was offered.
5. The copied text was run, and its second run said "nothing to do".
6. The undo was proven, then the fix again.
7. The restore check, and a final admin run equal to the baseline.

The undo step was left out where an entry has no undo. A fault touched only the component its entry repairs, on the host of the
entry's earlier proof.

| Result | Entries |
|---|---|
| Passed (21) | RP-01, RP-03, RP-04, RP-07, RP-08, RP-09, RP-10, RP-11, RP-12, RP-13, RP-16, RP-18, RP-19, RP-20, RP-24, RP-26, RP-28, RP-34, RP-35 (second cycle, after DM-10), RP-36, RP-42 |
| Not passed (2) | RP-14 (DM-7), RP-15 (DM-9) |
| No cycle (2) | RP-02 (DM-11), RP-17 (DM-8) |
| Rebuilds run with their refusals, states kept (3) | RP-29, RP-33, RP-37 |

Notes on individual cycles:

- **RP-09.** Its first cycle stopped safely (DM-6) and passed after the fix.
- **RP-35.** Its first cycle was refused by its own guard (DM-10) and passed after the fix.
- **RP-03.** A name found only in a certificate's alternative names gives no `dns-alias-missing` cause, so the cycle used a published
  CRL alias.
- **RP-20.** The script runs on sub-ca02, but its undo is a file move on the web server; it was done by hand.
- **RP-42 and RP-03.** These print no undo line; their written undo was used.

Lab state that differed from earlier reports was recorded, not counted as a failure. The ledger lists every
`%ProgramData%\MSPKI-HealthCheck\Backups` folder; each was removed after its restore check. The empty parent folders were removed at
the end, on web01, sub-ca02, sub-ca01, root-ca01 and cepces01.

## 5. Entry states

Offerable 23, Under revision 18, Withdrawn 3 (FIX-7: 22, 19, 3). Every Offerable entry whose script text changed passed a live cycle
of this build. RP-21 and RP-22 take no backup and their text did not change.

| Entry | FIX-7 | FIX-8 | Why |
|---|---|---|---|
| RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 19, 20, 24, 28, 34, 42 | Offerable | **Offerable** | Script text changed (D32, V1-09); passed a live cycle (D33) |
| RP-16, 18, 26, 35, 36 | Under revision | **Offerable** | Script text changed; passed a live cycle (D33, DM-3) |
| RP-21, 22 | Offerable | **Offerable** | Unchanged |
| RP-02, 14, 15, 17 | Offerable | **Under revision** | Script text changed (D32); no passed live cycle (DM-11, DM-7, DM-9, DM-8) |
| RP-05, 06, 23, 25, 30, 31, 32, 38, 39, 40, 43, 44, 45 | Under revision | Under revision | Changed (D32, V1-09) but not offerable before; no cycle in scope |
| RP-29 | Under revision | Under revision | Rebuilt (V1-04); state kept (D33) |
| RP-33, 37 | Withdrawn | Withdrawn | Rebuilt (V1-03, V1-02); state kept (D33) |
| RP-41 | Withdrawn | Withdrawn | V1-12 sheet fix only |

The coverage table (`src/Knowledge/FixCoverage.psd1`, `docs/FIX-MODE.md` section 11) follows: 167 topics; offerable 22, guided 95,
nothing yet 12, nothing to repair 38.

## 6. Final runs (both accounts, compared with FIX-7's final runs)

Both runs exited with code 3, as in FIX-7: the administrator run had 216 findings and the normal user's 211. Compared finding by
finding with FIX-7:

- No finding was added or lost, and no status, confidence, confirmed cause or offered script changed. RP-42 is offered on the same
  two findings for both accounts.
- Every difference is newer revocation data: new CRL numbers of sub-ca01 (delta) and sub-ca02 (base and delta, among them the
  RP-20 cycle's publication), and CRL lifetime percentages that grew (root-ca01, sub-ca01). One OCSP evidence line differs only because
  the responder's answer now cites sub-ca01's newer delta CRL. Nothing else changed.

## 7. Test suite

The full suite ran through the harness with git on the path, four times; each run ended with the leftover check clean.

| Run | Tests | Passed | Failed | Skipped | Time | Failures |
|---|---|---|---|---|---|---|
| 1 | 3,751 | 3,748 | 1 | 2 | 21 min 23 s | DS1 (see below) |
| 2 | 3,751 | 3,746 | 3 | 2 | 21 min 0 s | Three wide-screen GUI checks (see below) |
| 3 | 3,751 | 3,746 | 3 | 2 | 21 min 12 s | The same three |
| 4 (final) | 3,751 | 3,746 | 3 | 2 | 21 min 26 s | The same three |

- **DS1, run 1.** The demo's simulation boundary did not list the new `Get-MspkiWebHostReadTarget`. It reads only this computer's own
  name and addresses, so it was added to the boundary's exemptions with that reason (`tools/dev/demo-site/Boundary.psd1`), and DS1
  passed (14 of 14).
- **Wide-screen GUI checks, runs 2 to 4.** The three checks are in `tests/Gui2.PolishWindow.Tests.ps1` C2: the four cards under the
  hierarchy, the card that selects a CA, and the two service columns. The test sizes the window to 1920 x 1080, and Windows limits a
  window to the size of the desktop. During runs 2 to 4 the shared desktop session was 1366 x 768; it changed between runs.
- The same checks passed in run 1. The same file passed 19 of 19 between runs 3 and 4, when the desktop was 3840 x 1080.
- No window code changed in this session. These three failures come from the environment; the product did not regress.

## 8. Open for the owner

- **RP-14:** offering it needs effective template access computed, or a ruling on confidence (DM-7).
- **RP-15:** a published SCEP reference in the lab, or acceptance of the unit proof (DM-9).
- **RP-17:** a cycle on the NDES's own CA, which is outside its earlier proof host (DM-8).
- **RP-02:** a cycle would touch the Cloud PKI client's PTR record (DM-11).
- **RP-33:** the engine cannot confirm `ces-host-retired` yet.
- **RP-29, RP-33 and RP-37** wait for an independent check.
