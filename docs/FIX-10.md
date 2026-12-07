# FIX-10 (2026-12-07): decisions recorded, the RP-15 pending-state fix (F9-2) and a race scan of the catalog

No lab change. Generic names only (`docs/NAMING.md`). Every item waits for verification by a session that did not write it.

## Owner decision given for this session
- **D36. RP-15** stays Under revision this release. No SCEP reference is planted in the lab. After the release: confirm the NDES role from
  the host itself (administrator read of the NDES configuration plus its IIS application). This settles FIX-9's F9-1.

`CLAUDE.md` now lists D34, D35 (FIX-9) and D36. D27 to D33 were already there. `docs/LAB-5.md` records no numbered decision of its own.

## 1. RP-15 script (F9-2)
- Before anything is changed (the backup folder included), the pool and then the site get up to 60 s, read every 2 s, to be Started or
  Stopped. If one is not, the script prints one "Result: not fixed" sentence and ends. A state that cannot be read counts as not settled.
- A start that IIS refuses is caught. The script then waits up to 60 s for Started and reports what it sees. No IIS error text or code is
  shown, and "no answer" replaces the former "HTTP -1".
- The web site is treated like the pool: the script starts both.
- The new "not fixed" outcomes print their sentence and return, so the exit code is 0 there (the "no such pool or site" and backup
  refusals still throw, as before). Something that judges the run must read the "Result:" line.
- The mirrored script block in `docs/REMEDIATION-PLAYBOOK.md` was updated with it (`tests/Fix3.FixScripts.Tests.ps1` requires the two to
  be the same text). Nothing else in the playbook changed.
- Tests: `tests/Fix10.Rp15States.Tests.ps1` (11; red 11 of 11 on the old script, then green), run against fakes of the IIS commands.
- **State: unchanged, Under revision.** The revised script has had no live cycle (D33).

## 2. Race scan (report only; no script changed)
All 44 catalog scripts were searched for commands that stop, start or restart a service, application pool or web site, and the code
around each hit was read. "Line" is the line number inside the script text. The failures are from reading the code; only the pool refusal
(0x80070425) has been seen in the lab (FIX-9).

| Entry | State | Line | How it would fail |
|---|---|---|---|
| RP-01 | Offerable | 46 `Start-Service -Name CertSvc` | The precheck asks only "Running?". With CertSvc StopPending, a backup is written, then the start is refused: a raw PowerShell error and no "Result:" line. |
| RP-19 | Offerable | 58 `Start-Website`; 59 `Start-WebAppPool` | The site's state is never waited for. The pool is waited for (120 s), but if it is still Stopping then, the script starts it anyway: IIS refuses (0x80070425), a raw error and no "Result:" line. |
| RP-24 | Offerable | 57 `Start-Service W3SVC`; 58 `Start-WebAppPool`; 59 `Start-Website` | No pending state is handled. A W3SVC that is StopPending, or a pool or site still Stopping, makes the start fail with a raw error and no "Result:" line, possibly after an earlier start of the three has succeeded. |
| RP-28 | Offerable | 120 `Start-Website` (also 126, 127 for the pools) | The site's state is not handled: a site still Stopping gives a raw error and no "Result:" line. The pools are waited for (60 s); one still pending then ends with a "Result:" line that carries the raw IIS text. |

**Count: 4 listed, 4 Offerable, 0 Under revision, 0 Withdrawn.**

Not listed, because a pending state is handled before the first stop or start:
- RP-05, 06, 07, 08, 09, 26, 36 (`Restart-Service CertSvc`): they refuse, changing nothing, unless the service is Running.
- RP-18 (`Start-Service OCSPSvc`): waits 30 s, then refuses.
- RP-25 (`Restart-WebAppPool`): refuses unless the pool is Started.
- RP-15: section 1.

Changing any of the four needs an owner decision on its state and a live cycle (D33).

## Test suite
Full suite through the harness (3840 x 1080): 3,838 tests, 3,836 passed, 0 failed, 2 skipped, 21 min 55 s; leftover check clean.
