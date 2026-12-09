# FIX-13: the legacy OCSP fault (PQ1-8), no more IIS-store backups (F12-1), older IIS backups (F12-2) (2026-12-09)

Session prompt: the owner's decisions D56 to D58 (recorded in `CLAUDE.md`) and three parts, in order. Every lab change was written down with its
exact restore commands before it was made. The record with real names stays private. Generic lab names are used here (`docs/NAMING.md`).

## 1. PQ1-8: the legacy OCSP responder answered HTTP 500 (D58)

**Evidence (read-only first).** The responder runs on `root-ca01`, which serves OCSP for three CAs: the legacy sub CA, the modern sub CA and the
sub CA in the second tree.
- Platform: Windows Server 2028 Datacenter preview, now build 29716.1001. It moved from 29706 by a flight upgrade on 2026-12-08 (installed about
  21:13 server time, during PQC-1). Its Windows Update settings put it in the Canary preview channel with automatic download, so it will take
  more preview builds. These settings were recorded only, not changed.
- Since the start of LAB-6 it received only that upgrade, Defender intelligence and two Store app updates.
- The Online Responder service, IIS, the `/ocsp` application and its pool were all running and configured as setup leaves them. The
  responder wrote no error event.
- Every OCSP request got HTTP 500. On the server itself the ISAPI extension answered 500 with an empty body. The IIS log recorded the same
  requests as 200, because the extension writes its own status line. The product's own evidence line already warns about this.
- The cause: each of the three revocation configurations named a signing certificate that the responder keeps in its own service certificate
  store. The private keys of all three certificates no longer existed on the server. The machine store held no OCSP signing certificate at
  all. Without a key the responder cannot sign, so it answers 500. The certificates themselves were valid until 14 to 16 December.
- What the evidence does not show: why the upgrade lost the keys. Setup's log shows that the Online Responder's migration components ran,
  but it does not log the key migration. The certificate and key state is proven; the mechanism is not.

**What did not fix it, and why.**
- A restart of the service: the responder kept the old certificates, because they were not expired, only unusable.
- Assigning new certificates through the in-box `CertAdm.OCSPAdmin` interface, with the service running or stopped: on start the service
  wrote back the certificates from its own store.

**The fix, within D58.**
1. Backed up the responder's configuration and service stores (registry exports, copied privately and checked by hash).
2. With the service stopped, removed the three stale certificate entries, the ones without keys, from the responder's own service stores.
3. Started the service. The responder then enrolled a new signing certificate for each configuration from the existing OCSP response
   signing template and loaded it (Online Responder events 36 and 24, three times each). No template, CA or other role was touched.

Three certificates enrolled by hand earlier in the session, as machine-context requests from the same template, were then no longer used. They
were removed from the host. Their issued records stay in the CA databases, because no CA is changed.

**Proof.**
- Real OCSP requests for all three CAs: HTTP 200, `application/ocsp-response`, response status successful.
- The product, both accounts (exit 3): three OCSP findings Pass, Confirmed. Each answer is signed by the new certificate and current.
- `certutil -verify -urlfetch` for one certificate of each CA: `Verified "OCSP"` from the responder and "Leaf certificate revocation
  check passed". The legacy sub CA's certificate was read from its own database.
- `certutil -url` opens the graphical URL Retrieval Tool. It was not opened on the shared desktop (leave nothing running), so
  `-verify -urlfetch` made the same fetches on the console.

The preview build was not the cause in itself. The fix worked on it, so nothing about the build had to be recorded as a stop.

## 2. F12-1: the five IIS entries back up only to their D32 folder (D56)

**What changed in each script.** RP-16 (Web Enrollment over HTTPS with Extended Protection), RP-19 (Online Responder pool), RP-28
(enrolment web service pools), RP-32 (TLS binding of the enrolment web services) and RP-34 (Extended Protection on the enrolment web
services) each ran `appcmd add backup` into IIS's own backup store as well as writing their D32 folder. Every run left a backup behind
there, which is where VERIFY-2 V2-07 and FIX-12 F12-2 found them. Now each script:
- copies `applicationHost.config` into its D32 folder (`%ProgramData%\MSPKI-HealthCheck\Backups\<RP-id>-<time>`, or `-BackupPath`;
  Administrators and SYSTEM only), next to the record it took before (state, settings, web.config copies or old thumbprint);
- checks that the copy is there before changing anything, and stops with "the backup could not be written; nothing was changed" if not;
- says where the backup is ("Backup written to ...") and, in its help, that nothing is written to IIS's own backup store;
- no longer mentions an IIS backup in its undo text or the catalog's undo field. Restoring the whole of `applicationHost.config` from the
  folder is named only as a last resort, where it applies.

The playbook blocks carry the same text: the catalog is a copy of them.

**A second defect, found in the live cycle (RP-32, older than this session).** RP-32 builds its "Undo:" line in a double-quoted string, so
`$_` expanded to nothing. The printed line read `Where-Object { .bindingInformation -eq '*:443:' }`. Run as printed, it would remove the
HTTPS binding and then fail to add the old one back. The FIX-12 text had the same line. It was not run on the host. RP-32 is one of the
five scripts this session may change, so `$_` is now escaped. The corrected line was then run as printed in a repeated cycle and put the
old binding back. A catalog scan found no other entry with an unintended expansion. RP-44's `" $_ "` is inside a pipeline, where it is meant.

**Tests (red, then green).** `tests/Fix13.IisBackups.Tests.ps1`:
- 21 tests for D56. Red: 16 failed on the old text (the 5 `-BackupPath` tests already passed). Green: 21 of 21.
- 2 more for the undo line. Red: "no double-quoted string expands `$_`" failed for RP-32 at the undo line. Green: 27 of 27 with the pin
  that the printed line keeps `$_.bindingInformation`.
- The session pins in `Fix3.FixScripts`, `Fix6.Catalog` and `Finish1.FixStates` name FIX-13 now. The 91 fix-script test files: 1,661
  passed, 0 failed, 3 skipped.

**Live proof, one cycle each on the host its earlier proof used.** Each cycle followed the same steps:
- inject the fault and confirm it on the server;
- detect it with this build (administrator and normal user) and with the FIX-12 build (administrator);
- save the offer as the product saves it (old text: `add backup`; new text: the D32 copy);
- fix, run a second time ("nothing to do"), undo with the printed line or HowToUndo, and fix again;
- verify both accounts, restore, and check the restore.

After every script run the host's IIS backup list held no new backup. The only IIS-store entries that changed were IIS's own configuration
history (`CFGHISTORY_*`), which IIS rotates on every configuration change.

| Entry | Host | Fault injected | Detected (both accounts; FIX-12 build the same) | Fix / second run / undo / fix again | Verify (exit) |
|---|---|---|---|---|---|
| RP-19 | `root-ca01` | Online Responder pool stopped (about 72 s to stop) | 3 Fails `SERVICE_FAILING`, cause confirmed | 0 / 0 nothing to do / Stop-WebAppPool, 503 again / 0 | 3, 3 |
| RP-16 | `root-ca01` | `/CertSrv` Require SSL and Extended Protection off | Warning `CONFIG_RISK` (ESC8), cause confirmed | 0 / 0 / printed line, 401 over HTTP again / 0 | 3, 3 |
| RP-28 | `cepces01` | CES pool stopped | 3 Fails `HTTP_500` (503 from HTTP.sys), cause confirmed | 0 / 0 / Stop-WebAppPool, 503 again / 0 | 3, 3 |
| RP-34 | `cepces01` | HTTP binding added, CES Windows sign-in app without Require SSL and Extended Protection | Warning `CONFIG_RISK` (ESC8), cause confirmed | 0 / 0 / printed line, the injected state exactly / 0 | 3, 3 |
| RP-32 | `cepces01` | HTTPS bound to a certificate naming only the server (no Server Authentication) | 3 Warnings `CHAIN_INVALID`, no cause confirmed: not offered (D23) | refusal for a name no certificate covers (exit 1, nothing changed) / 0 / 0 / printed line (corrected), fault back / 0 | 3, 3 |

The verify runs matched the run before them, apart from two things that move with time. The second tree's sub CA (`Example-Sub-CA3`)
renewed its CRL on schedule, and the OCSP response-cache note appeared (information only, D42). Each host ended equal to the baseline taken before the
cycles: the same `applicationHost.config` hash, pools, bindings, SSL binding and settings; no D32 folder left (copied privately by hash,
then removed).

**The RP-28 cycle was interrupted, then run again.** The first run of the RP-28 cycle stopped after its detect runs: the session lost its
connection, and the owner found `cepces01` powered off. Read from that host's event logs after the owner started it:
- Event 6008: the previous shutdown was unexpected. The last time the system recorded was about 2 h 11 min after the session's last
  remote contact with the host.
- Event 41: bugcheck code 0, no power-button press, no crash dump. No event 1074 and no guest shutdown request came before it.
- The Hyper-V guest logs show nothing at that time, and no update was installing.
- No other lab server went down.

This was a hard power-off from outside the guest. Its cause on the Hyper-V side cannot be read from inside the guest. The fix script never
ran: no remote session reached the host after the inject. Stopping an application pool cannot power off a computer. **The power-off is not
counted as a script failure.** The pool had started again at boot, so the fault was already gone. The restore check passed (equal to the
baseline), and the cycle was run again from the start. It passed, as the table shows.

## 3. F12-2: the older IIS backups on `web01` (D57)

These are the 13 that FIX-12 listed (ROADMAP F12-2):
- eight `pki-mime-*` and `pki-escaping-*` backups from RP-21 and RP-22 runs of 2026-11-30;
- five older named ones from BUILD-2, FIX-4 and NIGHT-1.

Each was copied privately, and every file was checked by SHA-256 (three files each, all equal). Each was then removed with
`appcmd delete backup` by its exact name. IIS's own configuration history (`CFGHISTORY_*`) was not touched, and the running configuration
did not change (same `applicationHost.config` hash). Restoring one means copying its folder back into IIS's backup folder. Nothing else in
IIS was changed.

## 4. Final runs compared with PQC-1's

Both accounts, after all three parts. Exit code 3 for both (PQC-1's final runs: 4). Administrator: 269 findings, now 268. Normal user: 264,
now 263. Every difference:
1. **PQ1-8 (section 1).** The three OCSP Fails (HTTP 500) are now three Passes, and the stale-reference note for the responder address is gone.
   This is the change from exit code 4 to 3.
2. **Time.** The second tree's sub CA (`Example-Sub-CA3`) renewed its base CRL on its own schedule (CRL number 02 to 08). Its three
   "CRL expiring" Warnings (the CA's own copy, HTTP and LDAP) are now Passes.
3. **Time.** One OCSP response-cache note: the responder answered from its cache. Information only, D42.
4. **An engine defect older than this session (ROADMAP F13-1).** The LDAP location's "serves the same CRL number as the CA: published
   correctly" Pass is no longer shown. The correlation step folds findings about one LDAP object when their category and status match.
   While the CRL health finding was a Warning, both findings stayed. Now both are Pass, so the publication Pass is folded into the health
   finding and leaves only a misleading "also read through" line naming the same address. The FIX-12 build does the same. Nothing false is
   shown; a Pass is hidden. Engine code is outside this session's scope, so it was recorded, not changed.

Quantum Readiness is unchanged: ten Information findings for each account, as in PQC-1, and no effect on the score or exit code (D53).

## 5. Catalog entry states

| Entry | Before FIX-13 | During | After FIX-13 | Why |
|---|---|---|---|---|
| RP-16 | Offerable | Under revision | **Offerable** | Script changed (D56); passed live cycle of this build (D33) |
| RP-19 | Offerable | Under revision | **Offerable** | Same |
| RP-28 | Offerable | Under revision | **Offerable** | Same (cycle run twice: the first was cut off by the host's power-off, section 2) |
| RP-34 | Offerable | Under revision | **Offerable** | Same |
| RP-32 | Under revision | Under revision | **Under revision** | Script changed (D56, and its undo line); re-proven in the lab, but its cause is not confirmable by a run (D23), so it is never offered |

Counts: **27 Offerable, 16 Under revision, 1 Withdrawn** (44 entries), the same as after FIX-12. No other entry changed.

## 6. Finish

- **Full suite**, through the harness on a 3840 x 1080 desktop: 4,268 run, 4,263 passed, **1 failed**, 4 skipped, 26 min 5 s;
  leftover check clean.
- **The failure** was the window timing test A6A-34 (`Finish1.StageTimes`: "no step of Findings held the window's thread for more than
  50 ms"), at 61.6 ms. Run alone it failed once more (56.3 ms), then passed twice on this session's HEAD and twice on the PQC-1 commit.
  FIX-13 changed no window or engine code, and the test generates its own example estate. It is another 50 ms test that fails now and
  then with nothing wrong (ROADMAP G7-10, F13-3). The rule and its budget were not changed.
- **Lab state left**: the legacy responder's three new signing certificates (section 1). Nothing else from this session is on any host: no
  D32 folder, no copied script, no task, no test certificate. The older `C:\LabBackup` folders of earlier sessions were left as they were.
- **Follow-ups**: ROADMAP F13-1 (correlation folds two checks of one LDAP address), F13-2 (RP-28's account check from a remote session)
  and F13-3 (timing test).
