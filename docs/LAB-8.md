# LAB-8: the grand lab test (2026-12-23 to 2026-12-24)

The second half of session LAB-7 (first half: `docs/LAB-7.md`). The product was run against a real PKI while that PKI was used, broken and repaired: 55 faults planted one at a time,
then together, both accounts each time, every fault restored and the state of the lab proven equal afterwards. Names are generic (`docs/NAMING.md`). "Administrator" is the lab's
administrator on `web01` (the dev VM), "standard account" is its standard account, not elevated.

## 1. Score card

**This is how the product stood when each fault was planted for the first time.** What was wrong was then repaired and the scenario seen again; that second result is in the matrix, never here.
"Seen" means a finding a user cannot miss. "First cause true" means that the cause named first is the fault that was planted. Percentages are rounded down.

| Area | Administrator: seen | Administrator: first cause true | Standard account: seen | Standard account: first cause true |
|---|---|---|---|---|
| CRL and CA certificate on the web | 17 of 17 (100 %) | 5 of 17 (29 %) | 17 of 17 (100 %) | 5 of 17 (29 %) |
| Slow or odd web servers | 5 of 5 (100 %) | 3 of 5 (60 %) | 4 of 5 (80 %) | 2 of 5 (40 %) |
| Name resolution | 3 of 3 (100 %) | 1 of 3 (33 %) | 3 of 3 (100 %) | 1 of 3 (33 %) |
| Enrolment web service: its web certificate | 4 of 4 (100 %) | 3 of 4 (75 %) | 4 of 4 (100 %) | 3 of 4 (75 %) |
| Services and application pools | 9 of 9 (100 %) | 7 of 9 (77 %) | 8 of 8 (100 %) | 6 of 8 (75 %) |
| Firewall and rights | 2 of 3 (66 %) | 1 of 3 (33 %) | 3 of 3 (100 %) | 1 of 3 (33 %) |
| Risky settings of a CA | 5 of 5 (100 %) | 4 of 5 (80 %) | needs rights | needs rights |
| Publication by the CA | 2 of 2 (100 %) | 2 of 2 (100 %) | 2 of 2 (100 %) | 2 of 2 (100 %) |
| Templates | 7 of 7 (100 %) | 6 of 7 (85 %) | 7 of 7 (100 %) | 6 of 7 (85 %) |
| **All** | **54 of 55 (98 %)** | **32 of 55 (58 %)** | **48 of 49 (97 %)** | **26 of 49 (53 %)** |

### Every miss of the first pass, by name

**Not seen at all (2).** X-41, a missing member in the CA's group "Certificate Service DCOM Access": the administrator's run did not see it, because the administrator is let in. X-21, a CRL that arrives
one byte at a time: the run of the standard account did not end and was stopped by hand.

**Seen, but the cause named first was not the planted one.**

| Group | Scenarios | What was wrong | Now |
|---|---|---|---|
| Wrong or damaged files at an address | X-01, X-02, X-03, X-05, X-06, X-08, X-14, X-57 | the product knew a status code, not what it had received; it now reads the file and says what it is (cut off, empty, of another CA, older than the copy in the directory, run out only there) | true |
| How the web server answers | X-10, X-11, X-12, X-19, X-20 | one general text for every refusal; now the sub-status, the target of the redirect and the "too busy" answer decide | true |
| The name and the way to the server | X-23, X-24, X-40 | "server too slow" for a wrong name, an empty address and a blocked port | true; X-40 as the standard account: both possible causes are named, because it may not ask the server |
| Services and web settings | X-28, X-34 (standard account), X-35, X-38 | a stopped service, a missing certificate on port 443 and an NDES setting got a more common cause first | true |
| Templates | X-55 | the short key was reported with the general text for templates | true |
| Not solved | X-16, X-41, X-45 | from outside, two different causes look the same; the repair is right in X-16 and X-45 | open, `docs/ROADMAP.md` |

**False statements elsewhere in the same run (8 scenarios).** X-05 and X-14: "no HTTP address returned a CRL", and the run called itself incomplete. X-25 to X-28: "no policy service answered", although that
host could not be asked at all. X-38: a fix script for a different fault was offered. X-21: the run that did not end. All are repaired and were seen again.

**Severity.** Not fair in 8 scenarios: X-01, X-02, X-05, X-14, X-25, X-26, X-27 (repaired) and X-41 (open).

**Restores.** Every fault was taken back and the state of its server, or of the whole lab (958 lines: services, web servers, CA settings, directory, test name), was compared with the picture before. All are
equal. Once (X-48) this needed a second step, because the CA itself had written a value after its failed publication (`CRLAttemptRepublish`) that was not there before.

## 2. The matrix

"yes / yes" means: seen, and the cause named first is the true one. Exit codes: administrator / standard account.

| Scenario | Fault | Administrator: seen / first cause true | Standard account: seen / first cause true | Fair severity | Script offered | Exit (adm/std) | Repaired in the product | Seen again after the repair |
|---|---|---|---|---|---|---|---|---|
| X-01 | the CRL copy on the web server is a few hours older than the one in the directory | yes / **no** | yes / **no** | **no** | none, right | 3/3 | `a4f8abb` | yes / yes |
| X-02 | the CRL copy on the web server is an older one, still valid | yes / **no** | yes / **no** | **no** | none, right | 3/3 | `a4f8abb` | yes / yes |
| X-03 | the CRL file on the web server is cut off in the middle | yes / **no** | yes / **no** | yes | none, right | 4/4 | `8771a84` | yes / yes |
| X-04 | a web page is served instead of the CRL (status 200) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-05 | the CRL of another CA lies at the address | yes / **no** | yes / **no** | **no** | none, right | 5/5 | `8771a84`, `a4f8abb` | yes / yes |
| X-06 | the CRL file on the web server is empty (0 bytes) | yes / **no** | yes / **no** | yes | none, right | 4/4 | `8771a84` | yes / yes |
| X-07 | the CRL is served with the content type text/html (harmless) | yes / yes | yes / yes | yes | RP-21, right | 3/3 |  | not needed |
| X-08 | the CRL file is missing on the web server (404) | yes / **no** | yes / **no** | yes | RP-20 |  | `8771a84` | yes / yes |
| X-09 | the CRL folder asks for a sign-in (401) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-10 | the CRL folder requires HTTPS (403.4) | yes / **no** | yes / **no** | yes | none, right | 4/4 | `8771a84` | yes / yes |
| X-11 | a broken web.config in the CRL folder (500) | yes / **no** | yes / **no** | yes | none, right | 4/4 | `8771a84` | yes / yes |
| X-12 | the web server redirects the CRL address to HTTPS (302) | yes / **no** | yes / **no** | yes | none, right | 4/4 | `8771a84` | yes / yes |
| X-13 | the web server refuses the plus sign of the delta CRL name (404.11) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-14 | the CA certificate address holds the certificate of another CA | yes / **no** | yes / **no** | **no** | none, right | 5/5 | `8771a84`, `a4f8abb` | yes / yes |
| X-15 | the CA certificate file is missing on the web server (404) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-16 | the delta CRL file is missing on the web server (404) | yes / **no** | yes / **no** | yes | none, right | 4/4 | open: from outside, a missing delta CRL looks the same whatever its cause | open |
| X-17 | the web server answers each request only after 12 seconds | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-18 | the web server takes the connection and never answers | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-19 | the web server says it is too busy (503) | yes / **no** | yes / **no** | yes | none, right | 4/4 | `0646f7f` | yes / yes |
| X-20 | the address redirects to itself for ever | yes / **no** | yes / **no** | yes | none, right | 4/4 | `0646f7f` | yes / yes |
| X-21 | the CRL arrives one byte at a time | yes / yes | **missed** | yes | none, right | 4/4 | `0646f7f` | yes / yes |
| X-22 | the name of the web server is missing in DNS | yes / yes | yes / yes | yes | RP-03, right | 4/4 |  | not needed |
| X-23 | the name points to the wrong web server | yes / **no** | yes / **no** | yes | none, right | 4/4 | `3a0d5ef` | yes / yes |
| X-24 | the name points to an address where no computer is | yes / **no** | yes / **no** | yes | none, right | 4/4 | `3a0d5ef` | yes / yes |
| X-25 | the web certificate of the enrolment service has expired | yes / yes | yes / yes | **no** | none, right | 3/3 | `9e812eb`, `fe163d3` | yes / yes |
| X-26 | the web certificate of the enrolment service has another name | yes / yes | yes / yes | **no** | none, right | 3/3 | `9e812eb`, `fe163d3` | yes / yes |
| X-27 | the web certificate of the enrolment service is self-signed | yes / yes | yes / yes | **no** | none, right | 3/3 | `9e812eb`, `fe163d3` | yes / yes |
| X-28 | no certificate is bound to port 443 | yes / **no** | yes / **no** | yes | none, right | 4/4 | `b116268`, `fe163d3` | yes / yes |
| X-29 | the OCSP responder service is stopped | yes / yes | yes / yes | yes | RP-18 (administrator), right | 4/4 |  | yes / yes |
| X-30 | the web pool of the OCSP responder is stopped | yes / yes | yes / yes | yes | RP-19, right | 4/4 |  | yes / yes |
| X-31 | the web pool of the certificate enrolment web service is stopped | yes / yes | yes / yes | yes | RP-28, right | 4/4 |  | not needed |
| X-32 | the web server service of the enrolment host is stopped | yes / yes | yes / yes | yes | none, right | 4/4 |  | yes / yes |
| X-33 | the web pool of NDES is stopped | yes / yes | yes / yes | yes | none (RP-15 is under revision) | 4/4 |  | yes / yes |
| X-34 | Certificate Services of the modern sub CA is stopped | yes / yes | yes / **no** | yes | RP-01, right | 4/4 | `041a906` | yes / yes |
| X-35 | Certificate Services of the child domain sub CA is stopped | yes / **no** | yes / **no** | yes | RP-01, right | 4/4 | `041a906` | yes / yes |
| X-36 | the enrolment web pool runs as an account that does not exist | yes / yes | yes / yes | yes | RP-28 | 4/4 |  | not needed |
| X-38 | NDES names a certificate template that does not exist | yes / **no** | needs rights | yes | RP-17, wrong | 4/3 | `9b07444` | yes / yes |
| X-39 | the firewall rules of the modern sub CA are off | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-40 | the firewall blocks port 443 of the enrolment host | yes / **no** | yes / **no** | yes | none, right | 4/4 | `32148fe`, `2c66fa7`, `519fbb1` | administrator yes / yes; standard account yes / both causes named |
| X-41 | Authenticated Users is missing in the group Certificate Service DCOM Access | **missed** | yes / **no** | **no** | none, right | 3/6 | open: the administrator's account may do it, so nothing looks wrong from there | open |
| X-42 | the CA takes extra names from the request (ESC6) | yes / yes | needs rights | yes | RP-07, right | 4/3 |  | yes / yes |
| X-43 | the CA takes requests that are not encrypted (ESC11) | yes / yes | needs rights | yes | RP-08, right | 3/3 |  | not needed |
| X-44 | the CA leaves out the account identifier in every certificate (ESC16) | yes / yes | needs rights | yes | RP-26, right | 3/3 |  | not needed |
| X-45 | the CA audits nothing | yes / **no** | needs rights | yes | none (RP-06 is under revision) | 3/3 | open: never turned on and "turned off" cannot be told apart; the repair is the same | yes / **no** |
| X-46 | a group of ordinary users may manage the CA (ESC7) | yes / yes | needs rights | yes | none, right | 3/3 |  | not needed |
| X-48 | the CA cannot write to its publication share | yes / yes | yes / yes | yes | none, right | 3/3 |  | not needed |
| X-49 | the CA writes no web address for its CRL into new certificates | yes / yes | yes / yes | yes | none, right | 3/3 |  | not needed |
| X-50 | any user may enrol and choose the name (ESC1) | yes / yes | yes / yes | yes | none, right | 4/4 |  | yes / yes |
| X-51 | any user may enrol for any purpose (ESC2) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-52 | any user may become an enrolment agent (ESC3) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-53 | any user may change the template (ESC4) | yes / yes | yes / yes | yes | none, right | 4/4 |  | not needed |
| X-54 | the template leaves out the account identifier (ESC9) | yes / yes | yes / yes | yes | none, right | 3/3 |  | not needed |
| X-55 | the template allows 1024-bit RSA keys | yes / **no** | yes / **no** | yes | none, right | 3/3 | `5d89989` | yes / yes |
| X-56 | the CA offers a template that no longer exists | yes / yes | yes / yes | yes | RP-12, right | 3/3 |  | not needed |
| X-57 | the CRL copy on the web server has expired | yes / **no** | yes / **no** | yes | none, right | 4/4 | `45b058b` | yes / yes |

### Repairs with the product's own scripts

Planted again, checked, repaired with the script exactly as the product offered it, then checked a second time. "Equal" means that the state of the server was the same as before the fault, before anything
else was restored.

| Fault | Script | Result |
|---|---|---|
| X-34, X-35 Certificate Services stopped (both domains) | RP-01 | fixed, equal, the second run shows nothing of it |
| X-42 extra names from the request (ESC6) | RP-07 | fixed, equal, gone |
| X-43 requests that are not encrypted (ESC11) | RP-08 | fixed, equal, gone |
| X-44 no account identifier in certificates (ESC16) | RP-26 | fixed, equal, gone |
| X-29 OCSP responder service stopped | RP-18 | fixed, equal, gone |
| X-30 web pool of the responder stopped | RP-19 | fixed, equal, gone |
| X-31 web pool of the enrolment web service stopped | RP-28 | fixed, equal, gone |
| X-36 that pool runs as an account that does not exist | RP-28 | not repairable by a script. It said so (exit code 2), named the pool, its identity and the events to look at, and where the copy of the settings is |
| X-56 the CA offers a template that no longer exists | RP-12 | fixed, equal, gone |
| X-07 the CRL is served with a wrong content type | RP-21 | not fixed: a `web.config` inside the folder wins over the setting. It said exactly that (exit code 2) and printed the lines that undo it |
| X-08 the CRL file is missing on the web server | RP-20 | refused before any change (exit code 1): this CA publishes to no share, so a new publication would not reach the web folder. It said what to do instead |
| X-22 the test name is missing in DNS | RP-03 | not run: it would run on the domain controller, which this session may not change |

## 3. What was repaired

Every repair was red first and then green; the tests are `tests/Lab8.*.Tests.ps1`.

| Commit | What was wrong, seen live | Now |
|---|---|---|
| `fc760bd` | Dates of a CA database were shifted by the computer's time zone; "expired" also counted revoked certificates | UTC, and the counts equal `certutil` on all five CAs |
| `8771a84` | A cut-off, empty or foreign file, 403, 500 and a redirect to HTTPS named a false first cause; a confirmed cause did not come first | each names its own cause; a confirmed cause leads |
| `a4f8abb`, `45b058b` | An old or expired copy on a web server was blamed on the CA's publishing; the run said that no address returned a CRL and called itself incomplete | the copy is named; the severity is fair; the more severe of two equal actions comes first |
| `0646f7f` | A server that sends its answer drop by drop held a run for 15 minutes per file; 503 and a redirect loop had a wrong first cause | one time limit for the whole answer; own causes |
| `3a0d5ef` | A name that leads to the wrong web server, or to no computer, was read as missing files | all addresses of one host are read together |
| `9e812eb`, `fe163d3`, `b116268` | An expired, foreign or missing web certificate of the enrolment service was a warning without a severity; the policy service was called absent although nobody asked it | a failure in plain words with the date or the name; "could not be asked" |
| `32148fe`, `2c66fa7` | Behind the Windows firewall a stopped web service is silent, like a blocked port: always "the server is stopped" | the server's own state is read when the account may; the other web port is tried; else both causes are said |
| `041a906` | A stopped CA was blamed on a failed revocation check at its start, without a sign of it | the ordinary stop comes first unless the run saw a sign |
| `9b07444` | NDES that names a missing template got a script that would have published another one | own causes, no script |
| `5d89989` | "Publishes only over LDAP" was said from one old certificate; a weak key in a template was explained by a CA certificate | said from what was read; a template cause first |
| `680c1f6` | An OCSP responder that started while its CA was off answers HTTP 500 for ever; the reason was not named | the reason, and the one restart that repairs it |
| `7e5f6ae` | Stage 4 of Quantum Readiness depended on the computer the product ran on | the certificates of the PKI's own servers count as pilot work everywhere |
| `288229a` | With Turkish settings a run had 174 findings instead of 184, and one failure became a warning | the same result under every language setting |
| `6d86071` | An output folder that is read-only, full, missing or very deep gave a raw error; `-SkipNetwork` made a run "incomplete" | a plain sentence; a chosen skip is not an incomplete run |
| `76e123d`, `8040e18` | A plan did not name the services on other servers that work with the CA; plans for servers without a CA had empty names; a managed service account was asked for a password | named (MR-21); own texts; own steps |
| `e25d53a` | Typing in the filter of Findings took 1.0 s with 3,864 findings | 0.30 s |
| `ef4121a` | Texts for users spoke of "the lab" | plain words |
| `82d83d6` | On the Run log page a screen reader read every line as raw data | it reads the line that is shown |
| `8e67688` | "Cancel" needed up to 17 s on a busy computer; the score ring and the area bars kept the old colours when the theme changed during a run | stops at the next CRL; the colours follow at once |
| `9feca4a` | Nothing was said about a root whose CRL lasts only days while other CAs need it, until those CAs did not start any more | a check of its own (section 7) |
| `8c9ba5c` | A run waited the whole time limit again for every address on a port that had let no connection in: 80 of 140 s | waited for once per run: 80 s instead of 121 s, the same 289 findings |
| `e1df6df` | Only the base CRL of a root was looked at, but an expired delta CRL alone stops the CA below; a CRL two minutes past its end was still "expiring" | both CRLs count, in both root checks; the exact time decides |
| `404b8e5` | With time limits of 30 s that rule did not work, because Windows gives up on a silent port after 21 s | silent is silent: 245 s instead of 413 s, the same 276 findings |
| `519fbb1` | The state of a web server could not be read when its PKI address is a second DNS record of a computer with another name, so a blocked port was called a stopped server | the computer is asked by its own name, after the directory has confirmed that name |
| `afcc851` | A watched address behind a slow name server was reported as "no answer on port 443", although the port was never asked | "the name server did not answer in time" |
| `94aa4d1` | From the other domain of the forest, the short name in a web certificate was called an alias without a DNS record | a short name is covered by the full name beside it, when that one resolves |

## 4. Certificates like in a real company

140 certificates were issued for test on seven servers and `web01` in both domains, from both modern sub CAs and the pilot sub CA: RSA 2048, 3072 and 4096, ECDSA P-256 and P-384,
ML-DSA-65; validity from 2 days; autoenrolment through a test group; 12 renewed; 29 revoked with six different reasons, and the CRLs published after that. One pilot request
was denied and one left waiting on purpose.

| CA | Issued | Revoked | Expired | Expire within 30 / 60 / 90 days | Against `certutil -view` on the CA |
|---|---|---|---|---|---|
| `Example-Sub-CA2` | 69 | 22 | 4 | 15 / 27 / 37 | equal, also per algorithm and per requester |
| `Example-Sub-CA3` | 62 | 14 | 4 | 15 / 28 / 38 | equal |
| `Example-Sub-CA` | 23 | 4 | 5 | 1 / 5 / 9 | equal |
| `Example-Root-CA` | 3 | 8 | 0 | 0 / 0 / 0 | equal |
| Pilot sub CA | 6 | 1 | 0 | 0 / 0 / 0 | equal |

The first comparison was **not** equal: dates were shifted by the time zone, and revoked certificates also counted as expired. Both were repaired (`fc760bd`); the table is the result after it.

OCSP and CRL answers were right for good and for revoked serial numbers, with one natural finding: for two certificates the responder still said "good" after their revocation, from
its response cache. The product saw it, named the cause, and its advice repaired it (recycle the pool of the responder).

Stage 4 of Quantum Readiness changed with the computer the product ran on; repaired (`7e5f6ae`).

## 5. Rough weather

| What happened during the run | What the product did |
|---|---|
| The run was killed and started again at once | the first folder holds only its log, no half results; the second run was complete (126 s, 294 findings) |
| Two runs at the same time | two folders, both complete, 276 findings and the same exit code each |
| `-SkipNetwork` | 23 s; 40 checks say that they were skipped and why, none of them passes |
| Time limits of 2 seconds | 72 s, the same findings as with the normal limits |
| Time limits of 30 seconds | true, but it took 413 s: Windows gives up on a silent port after 21 s, and every address on that port was waited for again. Repaired (`8c9ba5c`, `404b8e5`): 245 s, the same 276 findings |
| An address that takes the connection and then says nothing | named as that, for that address only; the run ended in time |
| Certificate Services of a CA stopped at second 4 of a run | a run talks to a CA for 0.2 s at second 3 and reads its settings through the server at second 11. It kept what it had read; nothing contradicts anything |
| The NDES server restarted at second 10 | it was back before the run asked it (second 43); the run was complete, the state of the server equal afterwards |
| A name server that answers only after 7 seconds | the run ended in time (84 s) and nothing else suffered. One untrue sentence, "no answer on port 443", although the port was never asked; repaired: "the name server did not answer in time" |
| The window: cancelled and started again at once | section 8 |

## 6. Other places, other people

| What | Result |
|---|---|
| de-DE, fr-FR, tr-TR, ja-JP: the engine | Turkish lost 10 findings and made a failure a warning (the letter i); repaired (`288229a`). Now byte for byte the same in all five |
| The same languages: the window | 6,574 texts of all pages compared: identical |
| Folder names with spaces and non-English letters, a very deep folder | work after `6d86071` |
| Output folder read-only, a file in its place, a missing drive, a full disk | one plain sentence and the right exit code after `6d86071`. The full disk was simulated with the real error of Windows; no disk was filled |
| Results file of 4, 20 and 80 MB | opened in 5 s, 33 to 58 s and 136 s; 1.0 to 1.45 GB of memory for the last two; the window answered within 0.34 s all the time |
| An estate of 60 CAs, 400 templates and 20,000 certificates (simulated) | opened in 8 s; typing in the filter 1.0 s, after `e25d53a` 0.30 s |

**The planner for every PKI server of the lab.** Ten plans were compared with the servers they are about. The facts were true. What was missing was added (`76e123d`, `8040e18`): the services on
other servers that depend on the CA, own texts for servers without a CA, steps for a managed service account, an older Windows as the target.

**The same package on other computers.** One package, unpacked and started as an administrator on four servers, against `web01` at the same time:

| Computer | Findings | Why it differs from `web01` (294) |
|---|---|---|
| `sub-ca02`, the modern sub CA | 305 | its own certificates and event log; the reader for CA databases is part of Windows on a CA, so five "not supported here" become real answers |
| `cepces01`, the enrolment web services | 321 | as above, and it holds the most certificates of its own |
| `ndes01` | 310 | as above, and the Intune connector is looked at only where it is installed |
| `sub-ca03`, in the other domain, as that domain's administrator | 302 | that administrator has no rights on the CAs of the first domain; each time the exact right and the server are named. One sentence was not true there (a short name); repaired (`94aa4d1`) and seen again |

**A plain user on the servers could not be tried.** Test accounts without any rights were made in both domains, but Windows refuses such an account the sign-in that a scheduled task on a server needs. After
three tries the accounts were removed again. The view of a normal user is therefore the standard account on `web01`: it differs only where
an administrator's right is needed (the settings of the CAs, the NDES configuration, the key providers); there a finding names the missing right and the server. Its own certificates also differ.

## 7. "The root CA is off when the sub CA starts, and nothing works"

The owner asked for this one. It had happened for real in the lab: the legacy root was off from 17 to 23 December; when the legacy sub CA was started on the 23rd, its Certificate Services did not
start, nothing could be issued, the OCSP responder answered HTTP 500, and clients called good certificates bad. The experiment below planted it step by step.

**Why it happens.** Every time Certificate Services starts, the CA checks whether its own certificate was revoked. It needs a CRL of the CA above it that is still valid. It does not need that CA
itself. When the CRL has run out, Windows says "revocation server offline" (0x80092013, events 48 and 100) and the service stays stopped. No recovery setting of the service helps, and it does not
start by itself when the root is back.

| Step (24 December) | What the CA below did at its next start |
|---|---|
| The root is off, its CRLs are valid | starts in 9 seconds. **A root that is off is not the fault** |
| The delta CRL of the root has run out, the base CRL is still valid for an hour | **does not start** (0x80092013) |
| Both have run out | **does not start** (0x80092013) |
| The same, with the emergency switch `CRLF_REVCHECK_IGNORE_OFFLINE` on the CA below | starts; without the switch it refuses again at the next start |
| The root is switched on | the root publishes new CRLs by itself within half a minute; the CA below **stays stopped** until someone starts it, and then starts normally |
| The root signs a base CRL for 7 months and no delta CRL, then goes off | **starts normally** |

**Why it is a misconfiguration.** Windows gives every new CA the settings of a CA that issues every day: a base CRL each week and a delta CRL each day. The base CRL names the delta CRL, and Windows
needs both. So with the default settings the CAs under a root can do without it for about a day and a half, not for a week. A root is meant to be off for months.

**How to repair it.**

1. Now: switch the root on, run `certutil -crl` on it, check that the new CRL is at every address in the certificate of the CA below, start Certificate Services on the CA below, and restart the
   Online Responder service if it still answers HTTP 500 (needed after the six days in December, not after the two hours of this test).
2. For good, on the root: a base CRL of 6 to 12 months with some weeks of overlap, **no delta CRL** (`CRLDeltaPeriodUnits` 0), one new publication, and the date of the next one in a calendar.
   Proven here: with it the CA below started although the root was off. The price: computers that have fetched the CRL keep it until it runs out, so a CA certificate that the root revokes in between
   is still trusted there for a while. After such a revocation, publish at once and clear the cache of important servers (`certutil -urlcache crl delete`).
3. Publish the root's CRL on a web address too, not only in the directory, so that the CA below does not need a domain controller that is already up.
4. In an emergency only, for minutes: `CRLF_REVCHECK_IGNORE_OFFLINE` on the CA below. It worked at once, but the CA then runs without knowing whether its own certificate was revoked. Take it back the same day.

**What the product says about it.** Before the outage it had said nothing: that was the real gap. Now there is a check of its own (`9feca4a`, `e1df6df`): "The root CA ... signs CRLs that last only
36 hours. ... If the root is off, or cannot publish, for longer than that, the CAs under it do not start again after a restart", with the reason and these steps, for a normal user too. An offline
root that signs a delta CRL is warned about in the same way. During the outage the product named the true first cause for the stopped CA (the check at its start). One more fault was found on the
way: a CRL two minutes past its end was called "expiring, 102.6 % used"; it is expired now.

## 8. The window under real hands

As the standard account on its own desktop, with real key presses and the accessibility tree of Windows, in-box means only.

| What | Result |
|---|---|
| A walk through all eleven pages, the command list (Ctrl+K), a finding, and the dialogs for the score, the rights, the thresholds, Export, Explain and Open results | everything can be reached and closed with the keyboard; Esc returns the keyboard to the button; the order of the Tab stops makes sense |
| Names and roles for a screen reader (up to 3,400 elements per window) | one fault: the lines of the Run log were read as raw data; repaired (`82d83d6`). Only parts of Windows' own scroll bars have no name |
| The theme changed four times during a run | the next page answers after 0.13 to 0.32 s; the score ring and the area bars kept the old colours, repaired (`8e67688`) |
| Cancel, then start again at once | the window was ready after 25 s, 17 of them silent; repaired (`8e67688`). The run after it was complete |
| 25 runs in one window (51 minutes) | the same speed at the end: 113 to 123 s per run without a trend, pages after about 80 ms (first run 0.2 to 0.4 s). Memory 600 to 740 MB without a trend. Handles grew from 1,340 to about 2,300, 40 per run, without an effect (`docs/ROADMAP.md`) |
| The smallest size (1,080 x 600) and the largest (3,840 x 1,032), all pages | everything can be used. Remarks for the next design session: the "New here?" card covers part of the page at the smallest size; at the largest size counts stand far away from their text |
| Afterwards | the window was closed each time with exit code 0, and the desktop was as before. One slip of the test: it pressed "Executive summary", which opened that page in the browser of the standard account; exactly that one tab was closed |

## 9. What is still open

| What | Where |
|---|---|
| X-41: a missing member in the group "Certificate Service DCOM Access" of a CA. An administrator's run does not see it; a standard account is refused and gets another first cause | `docs/ROADMAP.md`, L8-27 |
| X-16 and X-45: two causes that look the same from outside. The repair named is right | L8-49 |
| Results of 20 to 80 MB: the filter of Objects and the first look at History take seconds | L8-28 |
| The planner knows the policy web service only when its web server could be read | L8-29 |
| While a CA is stopped, the addresses it writes into new certificates are tested only when a certificate at hand names them | L8-30 |
| About 40 handles more per run in one window, without an effect in 25 runs | L8-48 |
| A retired or unreachable CA still gives about eight findings | L8-50 |
| The "New here?" card at the smallest size, pages that wait during a run, very wide windows, the theme button and the Tab key | L8-51, next design session |
| A plain user on a server (section 6) | not tried; needs a sign-in on the server's own screen |
| The guide text for the Migration Planner | comes with the planner's page |

**The lab afterwards.** All 140 test certificates are gone from the machines and revoked, the waiting request is denied, and the test templates, the test group, the test name and the test share are deleted.
The directory container of the PKI is equal to the export from the beginning (147 objects). The state of all servers is equal to the picture from the beginning except for one value that two CAs write
themselves (`CRLAttemptRepublish`, 2 before, 0 now). The final runs of both accounts equal the first ones, apart from CRL numbers and one new warning: the check of section 7, about the legacy root,
which is true and stays as a teaching fault.

**Full suite.** On the last commit with code (`94aa4d1`, with the documents after it): 5,906 run, 5,902 passed, 0 failed, 4 skipped, 43 minutes 32 seconds; leftover check clean. The try before it had 17
failures and 23 skipped tests, because it was started without `git` on the path; all 17 were the tests of the release zip, which need it.

**Mistakes of this session.** `7e5f6ae` was pushed while a hygiene test was red (corrected in `382c38e`), and `9e812eb` without the tests of the demo generator (corrected in `fe163d3`). The walk of section 8
opened one browser tab, which was closed again.

**Approvals.** The owner approved, during the session, switching CA servers off and on and removing and adding roles, on the condition that everything works again afterwards. Switching a service or a
server off was needed; removing a role was not. The two offline roots, the one of the pilot included, are off, as they should be.
