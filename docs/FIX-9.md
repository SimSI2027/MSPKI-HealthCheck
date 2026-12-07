# FIX-9 (2026-12-07): a listed SCEP address as an NDES reference (L5-G3), and the RP-15 live cycle

An unattended session with the owner's written plan (the session prompt; D2, D10). Every lab change was written into a private
write-ahead ledger, with its exact restore commands, before it was made. Generic names only (`docs/NAMING.md`); the lab's real names stay
in the private folder.

| Step | What | Result |
|---|---|---|
| 1 | L5-G3 in the engine | Done (red 18/18, then green 18/18); proven live for both accounts |
| 2 | RP-15 live cycle on `ndes01` with a listed SCEP address | Run in full; **not passed**: RP-15 stays Under revision (reasons below) |
| F | Full suite, final runs, record | See "Test suite" and "Final runs" |

## Owner decisions given for this session (next free numbers)
- **D34. A listed address as an NDES reference (L5-G3).** A watch-list entry may be a full URL. A listed address can serve as the
  reference that names an NDES host only when THIS live run (a) resolves it, (b) gets valid NDES answers there (GetCACaps and GetCACert;
  the CA certificates chain to an Enterprise CA this run found), and (c) the host matches the probable NDES host by DNS name and AD
  computer object. Only then is the host confirmed, and the finding says "Confirmed through an address you listed". Any failure of (a) to
  (c) leaves the host probable and says which step failed. A results file opened from disk never offers scripts (D28 unchanged).
  Exit-code rules unchanged.
- **D35. RP-02 and the NDES Kerberos fault.** RP-02 stays Under revision this release. The NDES admin-page Kerberos fault stays in the lab
  as a teaching fault; "detection + fix script for the NDES HTTP SPN / kernel-mode authentication fault" goes to the ROADMAP for after the
  release (F9-3). SPNs and IIS authentication are not changed.

These two decisions are recorded here, in `docs/ROADMAP.md` and in `docs/PROGRESS.md`. `CLAUDE.md` was outside this session's list of files
it may change, so its list of standing decisions does not name them yet.

## 1. L5-G3 in the engine
**What a user sees.** A user who lists the SCEP address of their NDES server (for example
`https://ndes01.corp.example.test/certsrv/mscep/mscep.dll`) with `-WatchAddress` gets, on the NDES host's own finding, either
"Confirmed through an address you listed (...)" or "An address you listed (...) did not confirm this host as the NDES server it names:
step (x) failed: (reason). The host stays probable." The evidence lists each step that held. A plain `http://` SCEP address has no
certificate for the watch-list to read; the watch-list row now says it is still used for NDES.

**How it works** (`src/Analyzers/Ndes.ps1`, `src/Probes/NdesProbe.ps1`):
- `ConvertTo-MspkiNdesListedAddress` takes only full `http://` or `https://` URLs whose path is the SCEP service address itself
  (`Test-MspkiNdesServiceUrl`, which compares with the request table: the admin page or any other path is refused with the reason; an IP
  address is refused because it cannot be matched with a DNS name and a computer object). An address with a user name or password is never
  kept (rule 7).
- A listed address never adds a host. It is used only for a host that the run's own NDES evidence already calls probable (CA database or
  RA template permissions). For any other host the run says "step (c) failed: ... is not a probable NDES host" and sends nothing to it for
  NDES; for a candidate whose name did not resolve it says "step (a) failed".
- `Invoke-MspkiNdesListedReferenceCheck` makes the reads, stopping at the first failed step: one DNS lookup; GetCACaps and GetCACert at
  exactly the listed scheme and port (the same two anonymous GETs as every NDES probe, never the admin page); and, only when both answered,
  one global catalog search for the host's computer object (`Get-MspkiHostComputerAccount`). A normal domain user can make every read.
- `Test-MspkiNdesListedReference` decides (pure): (a) DNS answered; (b) GetCACaps returned a SCEP capability list and GetCACert returned
  CA certificates, one of which is byte for byte (thumbprint) the certificate of an Enterprise CA this run read from AD Enrollment
  Services; (c) the listed host is the probable host by DNS name and AD holds a computer object for it.
- Only when all three hold is the host's origin "Referenced" for the probe that follows: the same rule every published reference
  already had, so "confirmed cause only" (D23) is unchanged. The pool cause `ndes-pool-stopped` is still stamped only when both SCEP
  requests are answered 503 by the HTTP driver on a referenced host.

**Tests** (`tests/Fix9.ListedNdes.Tests.ps1`, 18; every one failed on the old build): which addresses count; each of (a), (b) (no SCEP
answer, pool stopped, not a capability list, no CA certificate, a CA that this run did not find) and (c) (another host, no computer object,
directory not searchable) failing; success; the stage with the probable host named by template permissions only (a normal user) and also
by the CA database (an administrator); the pool fault keeping the host probable with no cause; a host that is not probable getting nothing
sent; `-SkipNetwork`; a host confirmed by the listed address whose later probe sees the driver's 503 getting the cause; the same finding
round-tripped through a results file offering nothing (state "SavedReport", D28) while the live finding is offered when the entry is
offerable; and the run handing the list to the NDES stage. Related suites: NDES 93/93; hygiene, diagnosis, coverage, watch-list and fix
catalog 1,080 passed, 1 skipped (the private-name history check, by design).

## 2. RP-15 live cycle (`ndes01`, the SCEP application pool)
Listed address in every run: the HTTPS SCEP service address of `ndes01`. Both accounts: the administrator, and the normal user through
the scheduled standard-user task (IsAdmin false confirmed in each results file).

| Stage | Server state | Old build (before L5-G3) | New build |
|---|---|---|---|
| Baseline | pool and site started, GetCACaps 200 | | Pass, ConfirmedEndpoint, "Confirmed through an address you listed" (both accounts) |
| Fault (pool stopped, confirmed on the server: GetCACaps 503) | pool Stopped | Fail `SERVICE_FAILING`, Inferred, no cause, not offered (both accounts; exit 4) | Fail `SERVICE_FAILING`, Inferred, no cause, not offered; the finding says "step (b) failed: GetCACaps at the listed address answered HTTP 503 from the HTTP driver of Windows (the IIS application pool behind the address is not running) ... The host stays probable." (both accounts; exit 4) |
| Fix (the catalog script, unchanged since LAB-5) | Started, GetCACaps 200 | | "Result: fixed"; backup folder for Administrators and SYSTEM only |
| Undo, refix | | | First attempt: the refix ran while the pool was still "Stopping" and failed (defect F9-2 below); repeated after the pool had stopped: "Result: fixed" |
| Second run | | | "Result: nothing to do - pool and site are running" |
| Restore check | pool and site started, GetCACaps 200; the four backup folders removed | | Final reading equal to the baseline for both accounts (only CRL lifetime percentages moved) |

**Result: not passed. RP-15 stays Under revision**, for two reasons:
1. **F9-1 (by design of D34).** Step (b) needs NDES to answer. The fault RP-15 repairs (the pool stopped) makes both SCEP requests
   answer HTTP 503 from the HTTP driver, so in exactly the state RP-15 repairs the listed address cannot confirm the host, the cause is
   not confirmed and nothing is offered. The engine behaved as the decision requires, for both accounts. Only a reference that does not
   depend on the service answering (a SCEP address published in AD, a certificate or policy) can let this cause be stamped on the lab's
   NDES. Owner decision needed (ROADMAP F9-1).
2. **F9-2 (script defect).** `Fix-NdesAppPool.ps1` treats a pool in a passing state ("Stopping") as stopped, calls Start-WebAppPool, IIS
   refuses (0x80070425) and the script ends with a raw error and exit code 1 instead of a "Result:" line. Nothing but a backup folder was
   written. The script text was outside this session's list of things it may change: recorded, not changed (ROADMAP F9-2; a revised
   script needs its own live cycle, D33).

The entry's state and its reason text in the catalog are unchanged (its reason is mirrored word for word in
`docs/REMEDIATION-PLAYBOOK.md`, which this session did not change); this page holds the FIX-9 reason.

**Entry states after FIX-9** (44 entries; unchanged from LAB-5):
| State | Count | Entries |
|---|---|---|
| Offerable | 24 | RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, 22, 24, 26, 28, 34, 35, 36, 42 |
| Under revision | 17 | RP-02, 05, 06, 14, 15, 23, 25, 29, 30, 31, 32, 38, 39, 40, 43, 44, 45 |
| Withdrawn | 3 | RP-33, 37, 41 |

## Final runs (both accounts, compared with LAB-5's final runs)
Same options as LAB-5's final runs (issued-certificate read on) plus the listed SCEP address. Both exited with code 3, as in LAB-5; the
administrator run had 216 findings and the normal user's 211 (LAB-5: 216 and 211). Compared finding by finding, no status, confidence,
confirmed cause or offered script changed. Every difference is explained:
- **Added:** the watch-list row for the listed address (Pass: the certificate `ndes01` presents, issued by the legacy sub CA).
- **Changed:** the NDES host's Pass finding now says "Confirmed through an address you listed" and lists steps (a) to (c); its
  classification before the probe is "ReferencedEndpoint" instead of "ProbableCandidate".
- **Gone:** one Information note that the OCSP responder of the legacy root answered from its response cache (254 minutes old at LAB-5's
  run); at this run the responder's answer was fresh. A time-dependent observation, not a lost check.
- **Time-moving values:** CRL lifetime percentages and hours left, and one new delta CRL number of the legacy root.

## Test suite
The shared desktop was 1366 x 768 (the owner's viewer window; outside this session's control) for most of the session, and the harness
refused the full suite with its one line (exit code 4) as designed. A partial run in the meantime (182 of 188 files, the six wide-screen GUI
files left out) had 10 failures, all GUI timing budgets and the History page on the small screen, none in the NDES engine; all passed in
the full suite below, which started when the desktop was 3840 x 1080 and stayed so (checked every minute).

| Run | Desktop | Tests | Passed | Failed | Skipped | Time | Leftover check |
|---|---|---|---|---|---|---|---|
| Partial (182 of 188 files) | 1366 x 768 | 3,743 | 3,731 | 10 | 2 | 38 min 37 s | clean |
| Full suite through the harness (final) | 3840 x 1080 | 3,827 | 3,825 | 0 | 2 | 21 min 55 s | clean |

## For the owner
- **F9-1:** decide how RP-15 can ever be confirmed on the lab NDES: publish a SCEP reference in the lab, or keep RP-15 Under revision.
  A listed address (D34) cannot do it while the pool is stopped.
- **F9-2:** the RP-15 script needs a revision for a pool in a passing state, then a live cycle (D33).
- **D34 and D35** are not yet in `CLAUDE.md`'s list of standing decisions (outside this session's files).
