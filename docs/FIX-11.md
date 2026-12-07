# FIX-11 (2026-12-07): settle wait in RP-01, 19, 24 and 28; the catalog's exit codes; live cycles

Generic names only (`docs/NAMING.md`). Every item waits for verification by a session that did not write it.

## 1. Owner decisions given for this session
- **D37 (F10-2).** RP-01, RP-19, RP-24 and RP-28 get RP-15's settle-wait pattern: before any change, wait up to 60 s (a read every 2 s)
  for a settled state; still pending = one plain sentence and an exit having changed nothing; after a start, wait up to 60 s for the final
  state and report it. Each goes Under revision and returns to Offerable only after a passed live cycle of this build in this session.
- **D38 (exit codes).** Find the catalog's exit-code convention and follow it; if there is none: 0 = fixed or nothing to do, 1 = not fixed,
  nothing changed, 2 = stopped partway (use the printed backup). Apply it now only to RP-15 and the four above.

Both are in `CLAUDE.md`'s decisions list.

## 2. The exit-code convention
**Found: none.** No catalog script called `exit`. A "not fixed" outcome was a `throw` (exit code 1 only when the file is run with
`powershell -File`; run as `.\Fix-....ps1` it sets no exit code), success simply ended (0 under `-File`), and since FIX-10 RP-15 printed
its new "not fixed" outcomes and returned (0). No document described exit codes for fix scripts. So the owner's default applies.

How the five scripts now end:
- Every outcome goes through one small function, `Exit-Result`, which prints the one `Result:` line and ends the script with its code.
- **0**: `Result: fixed - ...` or `Result: nothing to do - ...`.
- **1**: `Result: not fixed - ... nothing was changed` (no such service, pool or site; disabled service; a state that did not settle in
  60 s; a backup that could not be written; nothing was started and the check still fails).
- **2**: `Result: stopped partway - ... The state before the change is in <backup folder>` (something was started, restarted or
  stored, and the final state or the check after it was not reached).
- An unexpected error is caught by a `trap`: before the first change it ends as 1 ("an unexpected error ... Nothing was changed."),
  after it as 2 (with the backup folder).
- "Changed" means a start, restart, stored password or ticket purge was issued. The backup folder alone is not a change (as FIX-9 and
  FIX-10 counted it).
- Services are started with the service object's `Start()`, which returns at once, so the 60 s wait after it is bounded
  (`Start-Service` waits without a time limit while a service stays "start pending").

Measured on Windows PowerShell 5.1 (dev machine): `exit` inside a function or a `trap` ends only the script; `& .\x.ps1` and
`powershell -File x.ps1` both carry 0, 1 and 2; `powershell -Command ".\x.ps1"` turns 2 into 1 unless the command ends with
`; exit $LASTEXITCODE`. The scripts are meant to be saved and run as files, as the copied header says ("Save this text as ...");
pasted into an open console, `exit` would close that console.

## 3. Per entry
Tests: `tests/Fix11.SettleWait.Tests.ps1` (79; run against fakes of the service, IIS, `certutil` and `appcmd` commands, of `Start-Sleep`,
`Get-Date` and of the script's own web request; the script text runs as a file in TestDrive, so its `exit` ends only that script; no
service, site, configuration or network is touched). Red on the old text: 69 of 77 failed (6 passed, 2 skipped by design); then green.
`tests/Fix10.Rp15States.Tests.ps1` now runs RP-15 as a file and checks the exit codes too. Each catalog change is mirrored in the
script block of `docs/REMEDIATION-PLAYBOOK.md` (rebuilt from the catalog).

Live cycles, each on the host its earlier proof used, both accounts (administrator, and the normal user through the scheduled task),
with the old build (commit `357544a`) and then this build: inject, detect, fix, undo, refix, a second run ("nothing to do"), restore
check, final administrator reading compared with this session's healthy baseline (213 findings, exit code 3). Every run of the script
was the product's own copy text for the finding, saved under the name its header gives and run as a file on the host.

| Entry | Change | Fault, and what both builds said | Fix / refix / second run | Pending-state proof (live) | Final reading |
|---|---|---|---|---|---|
| RP-01 `sub-ca01` | Settle wait for CertSvc before any change; bounded start; up to 60 s for Running; then the CA is asked every 2 s for up to 60 s (F11-1, below). | CertSvc stopped: Fail `SERVICE_STOPPED`, Confirmed, cause stamped, both accounts and builds. The old build offers RP-01, this build offers nothing while the entry is Under revision. | Exit 0 / 0 / 0 (second cycle, revised text). | Stop issued in the same process just before the script: its first read was "stop pending", one 2 s wait, then Stopped; it started the service, the CA answered the second ping: fixed, exit 0. | Equal to the baseline. |
| RP-19 `root-ca01` | Settle wait for pool and site (was 120 s for the pool only, then a start whatever the state); start refusals caught; up to 60 s for Started; no raw error. | Pool stopped: 3 Fails `SERVICE_FAILING` (HTTP 503 from HTTP.sys), Confirmed, cause stamped, both accounts and builds; offers as for RP-01. | Exit 0 / 0 / 0 (the undo took 72 s to stop the pool). | Reliable here: this pool stays "Stopping" about 72 s. Run at once: after 60 s (30 reads) one "not fixed ... nothing was changed" sentence, exit 1, no backup folder, no IIS backup. Run again once Stopped: fixed, exit 0. | Equal to the baseline except one Information: the responder's "answered from its response cache" note is gone, because restarting the pool empties that cache (as in FIX-8). Not a fault. |
| RP-24 `web01` | Settle wait for the web service, the site and its pool; with the web service stopped, site and pool are read once and waited for after it runs (IIS reports the site state as empty then, measured); bounded start; up to 60 s for each. | Site stopped: 8 Fails `TCP_FAIL`, Confirmed with the cause from the IIS read (administrator); the normal user gets the Fails without the cause (the IIS read is administrator-only, D31), both builds; offers as above. | Exit 0 / 0 / 0. | Web service stopped without waiting, script at once: traced first read "stop pending", one 2 s wait, then Stopped; started the service, the site came up: fixed, exit 0. | Equal to the baseline. |
| RP-28 `cepces01` | Settle wait for the site and every pool before any change (the old wait was inside the change step, 1 s reads, then a raw error); starts and restarts caught; up to 60 s for Started; exit 1 when nothing was started and an address still fails. | CES pool stopped: 3 Fails `HTTP_500` (HTTP 503 from HTTP.sys), Confirmed, cause stamped, both accounts and builds; offers as above. | Exit 0 / 0 / 0. | Pool stop issued in the same process just before the script: first read "Stopping", one 2 s wait, then Stopped; started: fixed, exit 0 (the FIX-9 refusal 0x80070425 did not occur). | Equal to the baseline. |
| RP-15 | Exit codes only (its settle wait is from FIX-10): the post-change "not fixed" outcomes are now "stopped partway" (2). | No live cycle: its cause cannot be confirmed in the lab (D36, F10-1). | Unit tests only. | Unit tests only (FIX-10 and FIX-11 tests). | n/a |

**Defect found and fixed (F11-1).** The first pending-state attempt on RP-01 missed the "stop pending" window (CertSvc stopped before the
script's first read) but showed that the old single `certutil -ping`, made the instant the service reports Running, can fail ("RPC server
unavailable") although the CA answers about 1.4 s later (its "started" event). The old script had the same single ping (it would have said
"not fixed"). Red then green (two tests), then RP-01's whole live cycle was run again with the revised text; the live pending run then
showed the retry at work (first ping failed, second answered).

The pending-state proofs were run with `Set-PSDebug -Trace 1` around the unchanged script, so the trace shows which reads and waits ran.
Every backup folder was protected and held Administrators and SYSTEM only; all folders and this session's IIS configuration backups were
removed after each restore check, and the script copies were removed from the hosts. IIS backups from FIX-8 were left as found.

## 4. Entries that differ from the convention (not changed; ROADMAP F11-2, "align exit codes", after the release)
All 39 other entries differ in the same two ways: they set no exit code of their own (a "not fixed" is a `throw`, which gives 1 only
under `powershell -File`, and success leaves `$LASTEXITCODE` unchanged when the file is run as `.\Fix-....ps1`), and an outcome after the
change began ends as 1 (or a raw error), never 2.

| Entries | State |
|---|---|
| RP-03, 04, 07, 08, 09, 10, 11, 12, 13, 16, 17, 18, 20, 21, 22, 26, 34, 35, 36, 42 | Offerable |
| RP-02, 05, 06, 14, 23, 25, 29, 30, 31, 32, 38, 39, 40, 43, 44, 45 | Under revision |
| RP-33, 37, 41 | Withdrawn |

## 5. Entry states after this session
| Entry | Before | After | Why |
|---|---|---|---|
| RP-01 | Offerable | **Offerable** | Under revision on the script change (D37), back after the passed live cycle of this build (D33). |
| RP-19 | Offerable | **Offerable** | As RP-01. |
| RP-24 | Offerable | **Offerable** | As RP-01. |
| RP-28 | Offerable | **Offerable** | As RP-01. |
| RP-15 | Under revision | **Under revision** | D36 (cause not confirmable in the lab); exit codes added, unit-tested only. |

**Counts: 24 Offerable, 17 Under revision, 3 Withdrawn** (unchanged from before the session).

## 6. Final runs and test suite
**Final runs** (this build, healthy lab, the NDES SCEP address in the watch list, both accounts) compared with FIX-9's final runs:
administrator 212 findings (FIX-9: 216), normal user 207 (FIX-9: 211), exit code 3 for both, as in FIX-9. Every difference:
- Four fewer findings for each account: FIX-9's final runs were started with `-IncludeIssuedCertificates`, which adds one Skipped
  `UNSUPPORTED` per CA ("the CA database reader ... is not installed on this computer"; four CAs; D14: no AD CS management tools on the dev
  machine). This session's runs do not use that switch. Not a product change.
- The rest are CRL ageing only (the share of each CRL's lifetime used and the hours left), as time passed between the runs.
- Against this session's own healthy baseline, every final reading after a live cycle was equal, except RP-19's lost OCSP cache note
  (section 3).

**Full suite** (the harness, own process, time limit), with the desktop size read every 30 s: 3,917 tests, 3,913 passed, 0 failed,
4 skipped, 22 min 24 s, desktop 3840 x 1080 for all 47 reads; leftover check clean. Four earlier full runs in this session ended with
1 to 3 failed window tests (the 1920 x 1080 layout checks, or a keyboard-focus journey) because the shared desktop switched to
1366 x 768 during the run (logged at 14:20:58 in the fourth; FIX-8 section 7). Each failing file passed on its own on a large desktop,
the layout file failed the same three tests on its own at 1366 x 768, and this session changed no window code. Environment, recorded.
