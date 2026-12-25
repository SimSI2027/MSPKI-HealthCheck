# LAB-9: a real CA move by the runbook, and CRLs while a CA is off (2026-12-25)

Two proofs in the lab, then the repairs they called for. A throw-away CA was made for it (owner decision D112); no existing CA was moved, renewed or
changed, and no machine was renamed (D113). Names are generic (`docs/NAMING.md`). `cepces01` was the old server, `ndes01` the new one.

## 1. The move

"XmasTest Issuing CA", an enterprise subordinate CA under the legacy root, with a directory address, a web address on a test name, one test template,
issued and revoked certificates and auditing. The product made the plan; the plan was frozen; then every step was followed as written.

**Result: the CA moved, went back, and moved again.** Certificates issued before the move still verified, the revoked ones were still revoked, the old
addresses answered, a new certificate and a new CRL came from the new server, and the comparison of the page said the same. But the runbook as it was
could not have been followed by a reader without help. "Before" is what happened; "now" is what the runbook says since `ec8cb09`.

| Step | Before | Now |
|---|---|---|
| P-01, P-03, P-04, P-06, P-11 | right | unchanged |
| P-02 | right, but the Windows audit policy was not written down | also saved to `audit-before.txt` |
| P-20, X-05, D-02, D-03 | a role may stay on the old server, yet later steps shut it down and wipe it | own text when the server stays in use |
| S-06 | failed: it reads the backup folder on the target, which is there only later | checks the disk without it |
| S-07, X-10, R-03 | prose in a code block; expects an alias record where an address record exists | DNS commands for the record that is there |
| X-01 | failed: the CA does not answer yet right after a restart. Only the base CRL was longer; the delta CRL still ran out after a day | waits for the CA; longer base CRL and no delta CRL |
| X-03, X-04 | the usual periods were set back while the CA ran: it published a short CRL at once and the long one was lost | set back after the stop, before the export |
| X-05 | prose inside the command, no command for the copy | real commands |
| X-06 | right; Windows asks "Are you sure?" | says so |
| X-09 | the export names folders that do not exist on the target; no command for the edit | makes the folders, edits the file, imports it |
| X-19 | missing: CA auditing was silently lost | new: sets the audit policy as it was |
| X-27 | **missing: after the alias moved, CRL, delta CRL and CA certificate were all "404"** | new: web folder, site and files on the target before the alias moves |
| X-11, X-15 | wrong order: the CA publishes to the old directory place before it may write there | rights first |
| X-12, X-13, X-18, V-01, V-02, V-20 | prose in commands; wrong certificate store; normal lines read as errors | right commands and expectations |
| R-01 | right, checked too early | waits for the CA |
| R-02 | the new CA would start again; certificates it issued are unknown to the old CA | disables it, and brings those certificates back (`certutil -importcert`) |
| R-06 | prose; without it the old CA cannot publish templates | commands for the entry and its rights |
| D-01 to D-04 | no way back named | each says what the way back is, or that there is none |

Measured on the way, and good to know:

- **Never remove the CA role from the old server after the move.** Removing it there deletes the directory entry of the living CA; enrolment stops at once
  (0x80094800) and a restart does not help. Repair: make the entry again and give the new server's computer account its rights. The plan was right (D-02).
- One CRL address the CA cannot write to stops the delta CRL at **every** address (0x80004004).
- A server that held a CA keeps the CA's last CRL in its own store. Certificate checks on that server pass although every address is down.
- The way back is always more than "start the old CA": the directory entry, its rights, the template list and the certificates issued in between.

**Retired CA.** While it lived the page said "Not ready". After a proper uninstall four things stay in the directory and one finding names them. With the entry
of a lost server the product confirmed six causes, and RP-37, RP-38, RP-39, RP-40 and RP-41 were run live: repaired, nothing to do the second time, undone, repaired again.
A CA that was moved and then lost cannot be finished by the scripts (RS-1 in the ROADMAP).

## 2. CRLs while a CA is off

The tables for users are in `docs/HOWTO/crl-when-a-ca-is-off.md`. "Off" was a stopped service, with a firewall block for a set time where needed.

| Case | Measured |
|---|---|
| A CA starts, no domain controller answers, the CRL is in its cache | starts after 60 s |
| The same without a copy | does not start (0x80092013), also not by itself within 91 s after the domain controller was back; by hand at once |
| Client, web server down | with a copy accepted; without one refused in 0.2 s; other addresses still work |
| Client, no domain controller | with a copy accepted; without one refused after 15 s |
| The OCSP service stopped | its web part still answers from memory |
| The web part stopped too | accepted with a copy, refused without |
| The CRL ran out, the CA is off | directory, web and OCSP refused at once; a copy does not help |
| The OCSP signing certificate ran out, the CA is off, the CRL still valid | accepted to the last second, then refused at once |
| The CA is back | the responder failed for the 65 s watched; a restart of its service repaired it at once |

Not tried: sign-in with a smart card (it needs a change on a domain controller).

What the product gained: the date by which a root must sign its next CRL (finding and Timeline), advice for a root that is often off, and the note that a responder
whose service stopped can still answer for a while.

## 3. Repairs

Each red first, then green.

| Repair | Commit | Tests |
|---|---|---|
| The runbook of a CA move, as in section 1; a plan no longer calls two equal Windows versions older and newer, or an RSA key post-quantum | `ec8cb09` | `tests/Lab9.Runbook.Tests.ps1` |
| "Sign the next CRL by" in the finding and on the Timeline; an uninstalled CA is no longer counted under its root | `e285e96` | `tests/Lab9.NextCrl.Tests.ps1` |
| Enrolment services behind an alias of the server; the moved directory folder in the comparison | `944bdf2` | `tests/Lab9.Planner.Tests.ps1` |
| Whether the policy web service runs on a server is "not known" when its web server was not read; the quick check first for a CA host that refuses an account | `43ddaf8` | `tests/Lab9.Planner.Tests.ps1` |
| What a CA with a lost server left behind follows from the one finding about it | `1a869a7` | `tests/Lab9.GoneCa.Tests.ps1` |
| History does not read a file again that was just opened | `c1c39d2` | `tests/Lab9.HistoryOpen.Tests.ps1` |
| Spoken steps of the plan are clean sentences | `a05951c` | `tests/MigGui.View.Tests.ps1` |
| The line of the run no longer goes through the words of a note on the Timeline (seen on a picture of a real run) | `f9880de` | `tests/Lab9.NextCrl.Tests.ps1` |
| The day to sign the next CRL, and the warning before a short CRL of an offline root runs out, were rounded to whole days: a CRL of 36 hours got no lead time at all, and no warning. The second fault is older than this session. Found because a new test failed only at some hours of the day | `c208f13` | `tests/Lab9.NextCrl.Tests.ps1` |

**Large results.** With 16,000 objects (14 MB) one filter of Objects takes about 0.3 s. Another way to filter was tried and was much slower, so the filter stays.
History took 6.3 s on that file, of which 4.4 s was reading it and 0.7 s adding it up; both now happen once, in the background, when the file is opened.
Files of 80 MB were not measured again.

## 4. What is open

`docs/ROADMAP.md`, "LAB-9 follow-ups".

## 5. The lab afterwards

Nothing of the test CA is left. Its roles, features, folders, DNS name, templates, directory objects and key backup are gone; its certificate is revoked on the
legacy root; every test certificate was removed, and those it issued were revoked. The directory export is equal to the one made before (147 objects), and the IIS configuration files
of `ndes01` are equal by hash. One difference is not from this session: Windows renewed a device certificate of its own on `ndes01` at the restart. CES, CEP and NDES answer.
