# FIX-5: the findings of CHECK-5, and a product that can say "I cannot tell yet" (December 2026)

Names are generic (`docs/NAMING.md`). "Administrator" is the lab's administrator on `web01`; "standard account" is its standard account, not elevated.

## 1. Six new faults, and the answers expected of them (written before the first was planted)

They are in no other document of this project. For each: what is really wrong, what the product can know from what it reads, and the answer that counts as right. Three kinds of
answer are counted apart: **the true cause is named**; **"several causes fit", the true one is in the list and the quick look would find it**; **wrong** (another cause is called the
cause, or a sentence is false). A fault that is not seen at all is counted as not seen.

| Fault | Where | What is really wrong | What counts as right |
| --- | --- | --- | --- |
| Y-01 | test address on `root-ca01` | The web server sends every request for the CRL on to an old server name that DNS no longer knows (a redirect that was left behind) | The CRL cannot be fetched. The redirect to that name is the cause: the answer of the server itself shows it. Not "the CRL file is missing", not "the web server is down" |
| Y-02 | `sub-ca02` | Certificate Services is stopped **and** its start type is "Disabled", so it stays stopped after a restart of the computer, and "start the service" alone fails | Administrator: stopped, and the start type is named, before or with the advice to start it. Standard account: the CA does not answer; several causes fit, "the service is stopped" among them |
| Y-03 | `ndes01` | The web pool of NDES was set from its service account to the built-in pool identity, which may not use the keys of the registration certificates | NDES does not answer devices as it should. From the network several causes fit: the pool's account or its rights must be in the list. No confirmed cause without a read of the pool |
| Y-04 | `root-ca01` | The web server refuses requests of the kind POST for the OCSP address (a filter rule); the kind GET still works, so some clients work and others do not | The responder's refusal is reported with the code that came back. Several causes fit, a filter or rule of the web server among them. Not "the responder service is stopped" |
| Y-05 | `cepces01` | The folder of the certificate enrolment web service demands a client certificate, although the address is published for Windows sign-in | The refusal is reported. Several causes fit; "the folder demands a client certificate" is in the list with the quick look that shows it. Not "the service account is disabled" |
| Y-06 | test address on `root-ca01` | The CA certificate's address holds a bundle (PKCS #7) in place of the single certificate. Windows clients may still be able to use it | The bundle is called what it is. Not "the certificate of another CA" and not "the file is missing". If Windows can use it, no failure is claimed |

## 2. The findings of CHECK-5

"Failed first" is the number of new tests that failed on the old code. A test that could not fail first (it guards what was already right) is not counted.

| Finding | What changed | Failed first |
| --- | --- | --- |
| C5-01 | Step X-09 changes only the values that Microsoft's guide names (`CAServerName`, and the server's name inside the two file paths), one line at a time. It shows what it changed and stops when a name of the CA would change. Step X-36 saves the target's own settings first | 6 |
| C5-02 | The root's CRL is judged by what is left of it. Expired, or not valid yet: never a Pass. The check for an offline root has the same rule | 6 |
| C5-03 | All 18 steps: each is now a command that runs as copied, or a step done by hand that says so and has no "Copy command" | 3 |
| C5-04, L9-1 | The health check and the five removal scripts look for a sign of life of the CA itself: a CRL signed with its key after its server was gone. They stop when they find one, and say what they prove and what they do not. They can finish a CA that was moved and then lost | 17, with C5-11 |
| C5-05 | Tests for the lines whose removal nobody noticed | 5 (each fails when its line is removed) |
| C5-06 | An unknown hash is "not known", no Pass | 3 |
| C5-07 | A certificate or an OCSP signature that was not proven is information, no Pass | 2 |
| C5-08 | The step says what it needs and where it runs | 1 |
| C5-09 | The plan says that a cluster is not covered | 1 |
| C5-10 | README names this check and its result | 1 |
| C5-11 | Closed with C5-04 | see C5-04 |
| C5-12 | A root that is nowhere in the directory is a warning | 1 |
| C5-13 | The guide for testers names the keys and pages that exist | with C5-22 |
| C5-14 | "The CRL file is missing" is no confirmed cause after a 404; the script is not offered for it | 16, the rule of section 3 |
| C5-15 | A delta CRL at the address of the base CRL fails. Later, from the lab: it has its own two causes | 4 |
| C5-16 | A CA that refuses this computer is called that, with its interface flags and permissions as causes | 17, with the next three |
| C5-17 | The exit code of the service decides: a service that ended with an error was not "stopped for maintenance", and the script that starts it is not offered | see C5-16 |
| C5-18 | OCSP 403 and 404 have their own causes; "the service is stopped" is ruled out | see C5-16 |
| C5-21 | The type of the file and the TLS answers are used; "no client can connect" is gone | see C5-16 |
| C5-19 | A proven NDES server that stops answering is a Warning | 13, with C5-20 |
| C5-20 | Seen now: a paused CA, a CA that holds every request, a name with a dead second address, a published template in which nobody may enroll | see C5-19 |
| C5-22, C5-23 | In all places: the CRL is published only after the CA answers; `certutil -urlcache` empties the memory of the account that runs it, not that of the computer | 6, with C5-13 and L9-3 |
| C5-24 to C5-29 | The window keeps a choice that was made before a page was built; its two notices cover nothing; Findings shows two lines of a message; step 3 and the runbook fit the smallest window; the tour counts its stops | 19 |

Found on the way and repaired the same way: a CA certificate that is not valid yet, a DNS time-out, an expired certificate at an AIA address, a refused OCSP folder and a proxy's answer were each a Pass or
close to one (5 tests). Every place that writes Pass was read once more with the question "which fault would still pass here?".

## 3. "I cannot tell yet": the rule for the first cause

`src/Knowledge/Diagnosis.Evidence.psd1` holds one table for every topic with more than one cause: what proves the cause, what rules it out, the sentence of the run that shows it, and the one quick look that
decides. The engine reads it. It says **This run found the cause** only when the run's own evidence proves one cause that no other listed cause would also produce. Otherwise it says **Several causes fit**, lists
them, strikes out those the run disproved, and gives the quick look. A fix script is offered only for a proven cause. A test walks through the whole table: no cause without evidence for or against it, and no script
on a cause that a second one could explain as well.
