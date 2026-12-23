# LAB-7: the repairs of CHECK-4C, the legacy PKI awake, the last directory scripts (2026-12-23)

The first half of a two-part session. The grand lab test, its second half, has its own record: `docs/LAB-8.md`. Names are generic (`docs/NAMING.md`); "the standard
account" is the dev VM's standard account. Every product change was made red first, then green.

**Result in short: every item is closed or, for one (F4B-1), partly closed with its rest in ROADMAP. The legacy PKI works again. RP-41 and RP-37 are Offerable.**

## 1. The outage as a test

`root-ca01` was off from about 2026-12-17 to 2026-12-23. Its CRLs ran out and Certificate Services on `sub-ca01` stopped. In the runs made at that time the Overview named
three separate problems. Now one server that does not answer is the first action, and each finding that follows from it says so. The fixture holds the shape of both real
runs (`e673de6`).

## 2. The legacy PKI

| Step | Result |
|---|---|
| Base and delta CRL published on `root-ca01` | valid again |
| Certificate Services started on `sub-ca01`, CRLs published | running, valid |
| OCSP for `sub-ca01` answered HTTP 500 | the responder had started while that CA was off and could not get its signing certificate; one service restart, then it answered |
| Baseline of this session | administrator 282 findings, standard account 275, both exit 3: FIX-4C's 281 and 274, plus the two weak-today findings, less the note on the OCSP address that failed until the restart |

## 3. The findings of the last checks

| Item | Commit | What changed |
|---|---|---|
| C4C-01 to C4C-04 | `80bcfc8` | NTAuth: no Pass beside a lookalike; the warning states what was seen, and names a cloud CA, a third-party CA, another forest's CA and the forest's own root as legitimate reasons |
| C4C-05, C4C-06 | `dd6a118` | Offline-root import: the next step when the root is not in the directory; exact refusals |
| C4C-07 | `4ac083c` | The window knows and reads the directory kind of right |
| C4C-08 | `c22fcdd` | The history test leaves out branches of the dependency robot |
| C4C-09 | `bfb91c1` | One table of plain words for the written plan, the comparison and the map |
| C4B-01 | `3b57bad` | No internal paper is named in a risk text |
| C4B-02, C4B-03, C4B-07 | `65b446e`, `13077a0` | RP-16, RP-34, RP-41 and RP-37: section 5 |
| C4B-09, C4-14 | `97c7903`, `7d9a6bc` | The plan in words, no raw data; complete HTML; escaped Markdown; a CA name is one safe value in a command |
| F4B-2 | `92d1803` | On a server without a CA the names move after its roles run on the target |
| F4B-1 | `66c5a82` | The template matrix in a used window: filter 115 to 39 ms, clear 40, CA choice 63, sort 64, chip 66 (each was 113 to 118). **Partly:** the goal of 50 ms is not reached for the last three. The pictures are identical to before |

Tests: `tests/Lab7.*.Tests.ps1`.

## 4. DIR-1: the directory cycle of RP-41 and RP-37 (D106)

One test entry of an invented CA in `CN=Enrollment Services` and one test certificate in `CN=NTAuthCertificates`, with the final texts (`65b446e`).

| Step | Result |
|---|---|
| Export of both containers, every value hashed | done |
| Plant; one run per account | both accounts: the CA server no longer exists, Confirmed |
| RP-37 while the certificate is in NTAuth | refused, exit 1, nothing changed |
| RP-41 without the statement that no valid certificate is left | refused, exit 1, nothing changed |
| RP-41 with it; again; undo; again | fixed (0); nothing to do (0); the certificate back; fixed (0) |
| RP-37; again; undo; again | fixed (0); nothing to do (0); the entry back with every value, owner and access list; fixed (0) |
| Both containers against the export | equal |
| One run per account | the baseline, plus one note on the response cache of the OCSP responder |

So both are **Offerable** (D107). The typed name stays, and neither becomes a one-click fix. **Limit:** the earlier certificate of a renewed CA, a list with one certificate, and a
write that the directory refuses are proven by tests only; the authorisation covered one entry and one certificate.

## 5. RP-34 and RP-16 (D108)

| | RP-34 on `cepces01` | RP-16 on `root-ca01` |
|---|---|---|
| Fault | HTTP bindings `*:80:` and an IPv6 one with a host name, the web firewall rule on, Require SSL and Extended Protection off | Require SSL and Extended Protection off on `/CertSrv` |
| Seen by | both accounts, Warning, Confirmed with the cause | both accounts, Warning, Confirmed with the cause |
| Fix; again; undo; again | 0 (with `-RemoveHttpBinding`); 0, nothing to do; the fault back, hash-equal; 0 | 0; 0, nothing to do; the fault back, hash-equal; 0 |
| Not elevated | refused, exit 1, nothing changed | refused, exit 1, nothing changed |
| At the end | the IIS configuration hash-equal to the backup | the same |

**The first try of RP-34 stopped partway (exit 2), and that is why live cycles are worth it:** the IIS command it used reads square brackets as a pattern, so it cannot find an IPv6
binding. Its printed undo line gave the old state back. The script now names each binding exactly; the whole cycle was run again with that text.
**Limit:** the not-elevated window was the standard account on the dev VM (which has IIS), not a window on the two servers.

States: **29 Offerable, 14 Under revision, 1 Withdrawn.**

## 6. A mistake of this session

The dev VM's IIS must not be changed. While RP-34's new test was made, a red run executed the old undo line without a stand-in, and that added one HTTP binding (an invented address that
the computer does not have) to its web site. Found within a minute, removed, and the IIS configuration is hash-equal to its last history copy. `Assert-TestStandIn` in
`tests/TestHelpers.ps1` now reads every script text before a test runs it, and refuses one that names a command, a program or a directory object without a stand-in.

## 7. The full suite

After `5d15c76`: 5724 run, 5713 passed, 6 failed, 5 skipped, 35 minutes (tests without windows in three parts side by side, window and timing tests alone, all through
`tests/Invoke-MspkiTestSuite.ps1`), leftover check clean. One failure was a test that still expected RP-37's old state (corrected). Five were timing values of one file (the first
Overview of a new window, 294 ms instead of 150); repeated once, alone, all nine passed.

## 8. Doubts and open points

- The file name that Windows gives a CA's backup when its name has special characters is not checked; the plan says to look at the folder.
- One CA that is gone gives about eight findings, each true. Whether they should be one group is a design question.
- An OCSP responder that started while its CA was off says only "HTTP 500". The cause could be named better (LAB-8).
