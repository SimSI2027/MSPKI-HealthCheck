# CHECK-5: independent check before test release 3 (2026-12-26)

Checked: main at `3e12085`. The checker built none of it and repaired nothing: product code, tests, catalog, window and the other documents are unchanged. Names are generic
(`docs/NAMING.md`). "Administrator" is the lab's administrator on `web01`, "standard account" is its standard account, not elevated.

Classes: **Release blocker**, **Fix before release**, **Later**. Findings are numbered C5-01, C5-02 and so on.

**Verdict: ready after the listed fixes. Main as it is now must not be released:** the runbook can rename a CA during a move (C5-01). 29 findings: 1 Release blocker, 16 Fix before release, 12 Later.

| Finding | Class | Kind, size | In one line |
| --- | --- | --- | --- |
| C5-01 | **Release blocker** | runbook, small | Step X-09 renames the CA when its name contains the server's name |
| C5-02 | Fix before release | engine, small | "The CRL of the root lasts 180 days" is a Pass for a CRL that has expired or is not valid yet |
| C5-03 | Fix before release | runbook, medium | In 18 of 86 steps "Copy the command" copies a sentence |
| C5-04 | Fix before release | fix scripts, small | The removal scripts prove that the server is gone, not that the CA is; a moved CA looks the same |
| C5-10 | Fix before release | documents, small | README names an old check and test round 2 |
| C5-12 | Fix before release | engine, small | "The CA certificate and its root are published" is a Pass when the root is nowhere in the directory |
| C5-14 | Fix before release | engine, small | One false *confirmed* cause ("the CRL file is missing"), with a script offered for it |
| C5-15 | Fix before release | engine, small | A delta CRL at the base CRL's address counts as published correctly |
| C5-16 | Fix before release | engine and causes, small | A CA that refuses this computer is reported as "a defect in this tool" |
| C5-17 | Fix before release | causes, small | A crashed CA service is called "stopped for maintenance"; its exit code is read and not used |
| C5-18 | Fix before release | causes, small | OCSP 403 and 404 are explained as "the responder service is stopped" |
| C5-19 | Fix before release | engine, small | A proven NDES server that stops answering is only "Information" |
| C5-22 | Fix before release | HOWTO and causes, small | "Repair it for good" ends with an error: the CRL is published before the CA answers |
| C5-24 | Fix before release | window, small | Right after a run, the first action does nothing when it is chosen, and says nothing |
| C5-25 | Fix before release | window, medium | At the smallest size, "What depends on it" shows no row and the runbook shows no step |
| C5-26 | Fix before release | window, small | The Findings list cuts the message before the words that decide |
| C5-27 | Fix before release | window, small | The two notices cover the actions; the tour's notice counts four stops, the tour has five |

Later: C5-05, C5-06, C5-07, C5-08, C5-09, C5-11, C5-13, C5-20, C5-21, C5-23, C5-28, C5-29.

## 1. State and the changes since `63077b4`

At the start: main at `3e12085`, equal to the published branch, nothing uncommitted, leftover check clean, seven lab servers answering, the lab equal to the picture the last
session left (924 lines, no difference). Since `63077b4`: 77 commits, 158 files, 11,362 lines added. `docs/GUI-10.md` does not exist: the session that should have written it has
not run, so the three people of item 7 come from the older test rounds.

**Method.** Two passes in throw-away copies. First, the product part of each commit was taken out while its tests stayed. Then each single change of the engine (68 of them) was
taken out of today's main and the tests of that file ran.

**Would the tests notice if a fault came back?**

| | Taken out | Tests went red | Nobody noticed |
|---|---|---|---|
| Whole commits with tests | 56 | 55 | 1 |
| Single changes of the engine | 68 | 61 | 7 |

- The one commit is `c5dc18e` (proof records and small wording). Two more commits have no test at all: `67fc32b` (one line of advice, and the CRL guide) and `c4a779d` (one sentence
  of the plan, and how the default CRL folder is recognised).
- Of the seven single changes, four are comments or help text and one is advice text. Two matter: `src/Analyzers/HierarchyHealth.ps1:1054` (the CA's present addresses are kept
  for the "over HTTP" check) and line 225 ("returned a *usable* CRL").
- Limits: a change taken out as a whole does not prove that every line in it is covered. Where later commits had changed the same lines, the commit was tested at its own place in the
  history, not on today's main. The window's changes were taken out by commit only.

**C5-05 (Later, tests, small).** No test notices the loss of the two engine lines above, or of the two commits without tests.

## 2. The blind round

### 2.1 The plan, written before the first fault was planted

Sixteen new faults, each from a kind of support case that AD CS administrators really have. None is in `docs/SCENARIOS.md`, `docs/LAB-8.md` or `docs/LAB-9.md`. The expected first
cause was written down here, and committed, before the first one was planted.

"Seen": a new finding a user cannot miss, about the thing that is broken. "First cause true": the cause named first on the leading finding is the planted one, in the sense of the third
column. "False statement": a sentence of the same run that is not true while the fault is there. A fault that only an administrator can see counts as "needs rights" for the
standard account when the run says so.

| Id | Planted fault | Where | Expected first cause |
|---|---|---|---|
| N-01 | The CA's database folder setting names a folder that does not exist (a lost drive letter), so Certificate Services fails when it starts | `sub-ca02` | The service failed at its start (its own error or events say why); not "somebody stopped it" |
| N-02 | Certificate Services is paused | `sub-ca02` | The service is paused; resume it |
| N-03 | The CA's interface flags refuse every request from another computer | `sub-ca02` | A setting of the CA refuses remote requests; not the network, not a stopped service, not a group |
| N-04 | The firewall of the CA host blocks TCP 135 only; everything else is open | `sub-ca03` | A firewall blocks TCP 135; the server is on |
| N-05 | The CA holds every request until a CA manager approves it (request handling of the policy module) | `sub-ca02` | The CA's own setting makes every request wait; administrator only |
| N-06 | The firewall of the CA host blocks the NDES host only; every other computer reaches the CA | `sub-ca03`, `ndes01` | NDES cannot reach its CA over the network, although the CA answers here |
| N-07 | The CRL on the web server was saved as Base64 text | test address | The file is text (Base64), not a binary CRL |
| N-08 | The delta CRL lies at the address of the base CRL (one name for both files) | test address | A delta CRL is served where the base CRL belongs |
| N-09 | The web server does not know the file type `.crl` | test address | The file type is not allowed or not known on the web server; the file is there |
| N-10 | The CRL file may not be read by the web server's account (file permissions) | test address | File permissions on the CRL; not "sign-in is switched on for the folder" |
| N-11 | The web site answers only for another host name (host header) | `root-ca01` | No web site is bound to this name; not a lost file |
| N-12 | The web server's name has two addresses and one of them has no computer behind it | test DNS record | One of the two addresses does not answer |
| N-13 | The OCSP folder requires HTTPS | `root-ca01` | The web server demands HTTPS for the OCSP address |
| N-14 | The responder's configuration for one CA fetches its CRL from an address that no longer exists | `root-ca01` | The responder has no valid CRL for this CA; not "service stopped" |
| N-15 | The enrolment host offers only TLS versions that are switched off on clients | `cepces01` | Client and server have no TLS version in common; not a missing certificate |
| N-16 | A published template in which nobody has the right to enroll | `sub-ca02`, test template | Nobody holds the Enroll right on this template |

Six old ones, drawn by the SHA-256 of `3e12085d7e9da76bb8336cce18bbabba68501baf:<scenario id>` over the 122 scenario ids (S, X, R) of `docs/SCENARIOS.md`, in ascending order: X-55 (`02a5`),
S-70 (`02a8`, the same as S-46: Web Enrollment without "Require SSL"), S-05 (`06a6`, the HTTPS binding names a certificate that is not there), X-14 (`0806`), X-03 (`0832`), and X-20 (`0aea`).
R-04 (`092c`) came before X-20 but needs a zone of its own on the name server, which this session may not make.

### 2.2 The score card

Every fault was planted alone, checked with one administrator run and one run of the standard account, restored, and proven restored (the state of the hosts it touched was read before and after:
no line differed). One restore failed at the first try because my own script named a wrong host; nothing had been left behind.

"In part" means that the cause named first lists several things and the planted one is among them.

| Id | Seen (administrator / standard) | First cause true | False statement in the run |
|---|---|---|---|
| N-01 database folder missing | yes / yes | **no**: "stopped for maintenance"; the exit code 3 ("path not found") stands in the evidence, unused | the offered script RP-01 (start the service) cannot help |
| N-02 service paused | **no / no** | - | - |
| N-03 CA refuses remote requests | yes / yes | **no** | "A defect in this tool" is named as the cause |
| N-04 firewall, TCP 135 | yes / yes | yes | - |
| N-05 every request waits | **no / no** | - | - |
| N-06 NDES cannot reach its CA | **no / no** (a "Pass" became an "Information" line; exit code and score stay the same) | - | - |
| N-07 CRL as Base64 text | yes / yes | **no**: "a proxy or a default page answers" | - |
| N-08 delta CRL at the base address | **no / no** | - | **"serves the same delta CRL number as the CA: it was published correctly"** (Pass) |
| N-09 file type `.crl` unknown | yes / yes | **no** | **"the CRL file is missing from that web folder", as a confirmed cause**, with RP-20 offered; the file is there |
| N-10 file permissions | yes / yes | in part | - |
| N-11 other host name only | yes / yes | in part (the three OCSP findings beside it: no) | - |
| N-12 two addresses, one dead | **no / no** | - | - |
| N-13 OCSP requires HTTPS | yes / yes | **no**: "the service is stopped", although the answer was HTTP 403 | - |
| N-14 responder without a CRL | yes / yes | administrator in part; standard **no** ("the service is stopped") | - |
| N-15 old TLS versions only | yes / yes | **no**: "no usable certificate" | "no client can connect" (old clients can) |
| N-16 nobody may enroll | **no / no** | - | - |
| X-55 weak keys allowed | yes / yes | yes | - |
| S-70 Web Enrollment over HTTP | yes / yes | yes | - |
| S-05 binding without its certificate | yes / yes | yes | the cause adds "every TLS handshake is closed"; here the server still answered |
| X-14 wrong CA certificate | yes / yes | yes | - |
| X-03 CRL cut off | yes / yes | yes | - |
| X-20 redirect loop | yes / yes | yes | - |

| | Administrator | Standard account |
|---|---|---|
| New faults seen | **10 of 16** | **10 of 16** |
| New faults, first cause true | **1 of 16**, and 3 in part | **1 of 16**, and 2 in part |
| Runs of new faults with a false statement | **5 of 16** (N-01, N-03, N-08, N-09, N-15) | **5 of 16**, the same |
| Old faults seen / first cause true | 6 of 6 / 6 of 6 | 6 of 6 / 6 of 6 |

What this says: the product finds and explains what it was built against. Of faults it has never met it finds about two in three, and then its first explanation is mostly wrong. That is a limit a
user must be told; the false statements must go.

### 2.3 Findings of the round

**Fix before release** (each says something that is not true)

- **C5-14 (engine, small), N-09.** A CRL that answers 404 while another file of the same folder is served becomes the *confirmed* cause "the CRL file is missing", and a script is offered. A web
  server also answers 404 for a file type it does not know or refuses. It is a likely cause, not a confirmed one.
- **C5-15 (engine, small), N-08.** A delta CRL at the address of the base CRL passes as "published correctly": only the number is compared, not whether the address should hold a base CRL.
- **C5-16 (engine and causes, small), N-03.** 0x80094011 from a CA is the CA's own answer. The run calls it an unexpected error and names "a defect in this tool". It should say: this CA refuses requests from
  this account or from other computers; look at its interface flags and its permissions.
- **C5-17 (causes, small), N-01.** The run reads the exit code of the stopped service and does not use it. An exit code other than 0 means that the service failed; "stopped for maintenance" must then not come first, and
  RP-01 must not be the offered answer.
- **C5-18 (causes, small), N-11, N-13.** An OCSP address that answers 403 or 404 gets "the responder service is stopped" as its first cause; the same text says that a stopped service gives 500 or an empty 200.
- **C5-19 (engine, small), N-06.** A proven NDES host that no longer answers SCEP is one "Information" line. No device can enrol, and score and exit code say nothing. It should be a warning at least.

**Later**

- **C5-20 (engine, medium), N-02, N-05, N-12, N-16.** Not seen: a paused CA, a CA that holds every request, a name with a dead second address, a published template in which nobody may enroll (the template table does
  say "nobody (no Allow entry grants it)", but no finding does).
- **C5-21 (causes, small), N-07, N-15.** The evidence knows that the CRL is not binary, the first cause does not use it. No cause of the CES finding names TLS versions, and "no client can connect" says too much.
## 3. Can a check still say Pass without having checked?

Yes, in three places that matter (the third is C5-15, found by the blind round). The engine writes Pass in 27 places, and works it out in a few more (chains, watch-list, addresses).
The conditions of all 27 were read. Tried: rights missing, data half read, dates in the past and in the future, a
certificate that only copies a name, unknown signature algorithms, and a results file that was edited, cut off or of the wrong shape.

**C5-02 (Fix before release, engine, small).** The check "the CRL of the root lasts N days" looks only at how long the CRL was *made* to last, not at what is left of it.
Run through the product's own path with a root that is an online Enterprise CA and a CRL made for 180 days:

| The root's CRL | What the check says |
|---|---|
| ran out two days ago | **Pass**: "the CAs under it can start and be checked for that long while the root is off" |
| runs out in six hours | **Pass**, the same sentence, "180 days" |
| starts tomorrow | **Pass**, the same sentence |

Its own evidence line says "expired" under the first Pass. Another finding does report the expired CRL, so a user sees the fault and, beside it, the opposite. The check for an offline
root is right for an expired CRL (Critical), and also says Pass for one that starts tomorrow. `src/Analyzers/HierarchyHealth.ps1`, `Test-MspkiOnlineRootCrl`.

**C5-12 (Fix before release, engine, small).** "The current CA certificate of <CA> **and its root are published** in the AD PKI containers" is Pass, Confirmed, also when the root was found nowhere in the
directory. That is a fault people really make: the offline root was set up and nobody published its certificate. Proven with the product's function and the data of its own test:

| The root's certificate | What the check says |
|---|---|
| in the container for trusted roots | Pass (right) |
| known, but not in that container | a warning (right) |
| **nowhere in the directory** | **Pass, Confirmed: "... and its root are published"**; the evidence below it says "Chain root: not found" |

The existing test covers this case, but looks only at the evidence line, not at the status. `src/Analyzers/AdContainerConsistency.ps1`, line 129.
A server that dies in the middle: Certificate Services of `sub-ca02` was stopped six seconds into an administrator run, after the CA had been read. The run ended normally and does not mention it. Every
sentence about that CA was true when it was read, so this is no false Pass.

**C5-06 (Later, engine, small).** "No CA checked signs with SHA-1 or MD5" is a Pass for every algorithm the product does not know, MD2 and MD4 included. It should say "not known".

**C5-07 (Later, engine, small).** A CA certificate at an AIA address whose *name* fits but whose key could not be verified is a Pass (confidence "Referenced"). The note is honest, the status is not. The same with an
OCSP answer whose signature this computer could not check: Pass, and even "Confirmed" (`EndpointHealth.ps1`, line 876).

What held, by reading the code and in the runs of section 2: missing rights are "needs rights", an unreadable container is "could not check", lookalikes are never counted as a CA's own, and a results file that was opened never offers a script.

## 4. The CRL advice

Read: the findings and causes, the Learn page, the user guide's section, and `docs/HOWTO/crl-when-a-ca-is-off.md`.

**Compared with Microsoft.** A base CRL of 6 to 12 months for a root that is off, no delta CRL, an overlap, and publishing by hand to the web and the directory: this is what Microsoft's own two-tier lab guide does
(26 weeks, `CRLDeltaPeriodUnits 0`) and what its PKI team advises. The warning against switching off the revocation check agrees too. Nothing in the advice contradicts Microsoft.

**My own test**, on the host of `sub-ca01`:

| What the advice says to type | What happened |
|---|---|
| `Restart-Service CertSvc`, then `certutil -crl` | failed **3 of 3** times with 0x800706ba (RPC server unavailable); it worked 3 to 7 seconds later |
| `certutil -urlcache * delete` for "a computer that remembers the failure" | the administrator's own memory went from 12 entries to 0; the memory of the services on that computer kept **all 32**; the command also ended with an error |

**C5-22 (Fix before release, HOWTO and two texts of the causes, small).** The block "Repair it for good" ends with an error for everybody who pastes it: the new long CRL is *not* published, and the reader believes it is. The migration
runbook was given a waiting loop for exactly this; the HOWTO (line 81), `pqc-pilot-hierarchy.md` (lines 124 and 207) and `Diagnosis.Topics.Pki.psd1` (lines 150 and 481) were not.

**C5-23 (Later, HOWTO and two texts of the causes, small).** The memory that matters for a CA or a web server belongs to the service, not to the administrator. The advice should say so, or say "wait or restart the
computer".
## 5. RP-41 and RP-37, read as an attacker and as a tired administrator

Read only; nothing was run. The way in is narrow and well guarded: the DNS servers of the host's own domain must all say "no such name", the directory must hold no computer account, the
search must first prove that it can see accounts, a host outside the forest is refused, a certificate that belongs to no CA object is refused, the last certificate on the list is refused, and
while the certificate is valid a second switch is needed. Both write a backup first and print a working way back.

**One way to harm a living CA is still open: a CA that has moved.** Both scripts prove that the *server* named in the CA's directory entry is gone. They then speak of "the retired CA". But a CA can
move to a new server and keep its name and key, and the plan's last phase tells the user to delete the old server's account. If the entry still names the old server (the installation on the new
server normally corrects it; after a second move "forward again" it must be done by hand, as the runbook itself says), both proofs hold for a CA that is alive. RP-41 would then take a living CA out of the
list for certificate sign-in; only the switch `-NoValidCertificateLeft` stands before it. RP-37 is held back as long as the CA has other directory objects, so it comes last.

**C5-04 (Fix before release, fix scripts, small).** The scripts never look for a sign of life, although one is at hand: a CRL signed with the CA's key after the server was gone. At least the text must
say "this proves that the server is gone, not that the CA is: a CA that was moved to another server is alive". (The other three removal scripts use the same proof.)

## 6. "Plan a migration", the Migration view and the runbook

Compared with Microsoft's current guide (updated 21 May 2026) and with the log of the real move.

**True?** Mostly. The faults the real move found in the runbook (17 when reading, 20 with the steps) are repaired: order of steps, the wait after a restart, the delta CRL, the web folder, the audit policy,
the way back. The plan says openly that keeping the role on the old server is not what Microsoft recommends, and why it does so.

**C5-01 (Release blocker, runbook, small).** Step X-09 changes the server's name in the exported settings with one replacement over the *whole* file. When the CA's name contains the server's name, the
**CA is renamed too**. That is no rare case: the name Windows proposes for a CA is `<domain>-<server>-CA`. Proven with the plan the product makes for `sub-ca03`, whose CA name holds the server's name, and a real
export of its settings: `Active`, `CommonName` and the settings key all carried the new server's name afterwards. Certificate Services on the new server would look for a CA that does not exist. Microsoft's
guide says to look at each place where the name stands, and names three values to change (CAServerName, CACertFileName, ConfigurationDirectory). There is no warning in the step, and no test covers the command.
The real move did not find it because the test CA's name did not contain its server's name.

**C5-03 (Fix before release, runbook, medium).** In 18 of the 86 steps the command block is a sentence, or holds one: P-22, P-24, S-05, S-09, X-16, X-21, X-22, X-30, X-31, X-32, X-33, X-34, V-21, R-04, R-07, R-08, R-21,
D-07. "Copy the command" copies the sentence. The real move had found this fault; seven steps were repaired then, these were not. In X-16 it can do harm: the first half fails as text, the second half runs.

**C5-08 (Later, runbook, small).** Microsoft says to save the new server's own settings before the import. The runbook has no such step.

**C5-09 (Later, planner, small).** A CA in a failover cluster needs steps of its own in Microsoft's guide. The plan neither has them nor says that it does not cover them.

**The Migration view** shows the same objects as the list in three states, with the cutover order and the evidence of each object. Now, During cutover and After were looked at in pictures; no fault was found.

**Usable?** Yes, for a CA whose name does not contain its server's name, and with care at the steps of C5-03.

## 7. The window

94 pictures were kept: 66 rendered from this session's two first runs (standard account at the smallest size, light; administrator at 1920 x 1080, dark) and 28 taken while three people worked in the real
window. Bar: 8. In the evidence column, S is the first set, L the second, P the pictures of the people. All of them stay private.

| Line | Score | Evidence | Why |
| --- | --- | --- | --- |
| A1 hierarchy | 8 | L `10-summary` | Score, headline and first action are read in that order |
| A2 alignment | 8 | L `63-migration-answer` | Cards and columns share their edges |
| A3 text, nothing important cut | **7** | L `20-findings` | The message is cut before the deciding words, with free room beside it (C5-26) |
| A4 contrast | 8 | S `37-learn` | Measured in 11 places: 5.9 to 8.0; high contrast is readable |
| A5 density | **7** | S `65-migration-runbook` | At the smallest size bars and steps take the page; the work has no room (C5-25) |
| A6 consistency | 8 | L `38-quantum` | The planning pages use the same cards, badges and words as the others |
| A7 icons | 8 | L `81-services-detail` | One meaning each, always with a word |
| A8 empty, loading, error | 8 | S `04-error` | Each says what happened and what to do |
| A9 readability | 8 | S `49e-sheet-thresholds` | Short sentences, a default beside each value |
| A10 polish, nothing clipped | **6** | S `64-migration-depends` | A table with a heading and no row; "Decommission" broken inside the word (C5-25) |
| B1 first run | **7** | P `n3-result` | Two notices lie over actions 2 and 3, the very thing a newcomer needs (C5-27) |
| B2 finding things | 8 | P `m4-palette` | "retire" in the palette offers the question for each CA |
| B3 speed | 8 | S `35-timeline-crls` | In the walks each page answered at once. The window itself came after 5 to 18 s in about ten starts |
| B4 recovery | 8 | S `60-no-ca` | No false score; the way on is offered |
| B5 feedback | **7** | P `r1-after-enter` | The first action is chosen and nothing happens (C5-24) |
| C1 engagement | 8 | P `n2-running` | Ring, stage and map fill while the check runs |
| C2 insight | 8 | L `38a-quantum-timeline` | Certificate lifetimes against 2030 and 2035 in one look |
| C3 motion | 8 | P `n2-running` | Judged from the walk; a picture proves little here |
| C4 would show it to a colleague | 8 | S `67a-migration-map-during` | The cutover on the map is the best page of the product |

**The three people,** as the standard account, with real keys only:

- **Newcomer:** started a run with 2 keys and waited 2 minutes. The first action was reached with 11 keys, but Enter did nothing (C5-24). Everything else was understood from the words on screen.
- **PKI administrator:** planned the move of `sub-ca03`: 58 keys from the end of the run to the answer, "Not enough evidence", with the seven unread things and the right that unlocks each. All 40 steps were
  read with the keyboard; the copied command was announced with the value still to fill in (its text on the clipboard was not compared).
- **Manager:** opened an earlier run, then Learn, History, the palette, Quantum Readiness and the explanation of the score. Everything worked.
- No control without a name was met (only parts of scroll bars), and the window closed cleanly in every walk but one. That one was ended by force: a mistake of the test script had opened a file dialog.

**C5-24 (Fix before release, window, small).** In the first seconds after a run, choosing an action does nothing and says nothing. Seen in two of two tries after a live run; the same action worked later, and
with an opened file. The code shows the likely cause: the actions are put on the page before the list of findings is built, and `Show-MspkiGuiFinding` returns silently when it does not know the finding yet
(`src/Gui/GuiApp.ps1:2111`). It is the first thing that people do after their first run. Remember the choice and open it when the list is ready.

**C5-25 (Fix before release, window, medium).** At 1080 x 600, the smallest size, "What depends on it" shows the table's heading and no row. On "The runbook" the title of the step is cut in half and nothing
of its text is visible. Both were taken with an opened file, whose two bars cost room. At 1360 x 860 the runbook is good, at 1920 x 1080 both are.

**C5-26 (Fix before release, window, small).** The Findings list ends its messages in "...", mostly before the deciding words ("publishes its CA certificate (AIA) only over LD..."). At 1920 wide there is
room for them.

**C5-27 (Fix before release, window, small).** "Run finished" and "New here?" lie over the actions at the size the window starts with, and "New here?" stays until it is closed. It speaks of four stops; the
tour has five.

**C5-28 (Later, window, small).** Timeline, Chain: the green heading says that the chain "can be built and checked from the addresses in the certificates". Below it stands that this run did not read the
addresses in this certificate and shows those of its CA. The heading should say the same.

## 8. Safety

- **Code:** no compiling, no download, no encoded command, no credentials set, no hidden window, no code built from text. Files are handed to the shell in two places only (the report, a folder).
- **Hostile names:** a real results file was rewritten with a CA name that holds HTML, a script, quotes, `$()` and a backtick (795 places). Report: 871 escaped copies, none raw. Plan as HTML: none raw. Plan as
  Markdown: raw only inside code blocks. CSV: a cell that begins like a formula is neutralised. Plan commands: the value stays text in five of six; the sixth is R-07, which is no command (C5-03).
- **Broken files:** empty, cut in half, a list, 3,000 levels deep, a wrong type at the top: each is refused with an error; nothing is written half.
- **Edited files:** eight edits, one at a time and together (HTML in a message, an unknown status, wrong types, a missing message, an invented confirmed cause). No script was offered, no HTML ran, and the
  report named what it left out or showed in part. Only the window has a gap: C5-29.
- **Paths:** a script or summary is saved only inside the output folder.

**C5-29 (Later, window, small).** When the list of findings holds a text where a finding should be, the window says "The results in this file could not be shown", and shows them. For the other edits it
says nothing; only the report names what could not be read.

## 9. Documents

README and the user guide were read sentence by sentence and compared with the product; `docs/TESTING.md` for its pages, keys and switches. Right: the number of scripts (44, of which 29 offered, 14 under
revision, 1 withdrawn), pages and keys, every switch and default, the ten report sections and their order, the files of a run, the exit codes (43 of 44 scripts), all links.

**C5-10 (Fix before release, documents, small).** README "Status" names the check of 12 December as the last independent one, and speaks of test round 2 throughout. For the next release it must name this check and its result.

**C5-11 (Later, documents, small).** The user guide says only of three removal scripts what they save and restore, and names `-NoValidCertificateLeft` only for AIA and CDP. RP-37 and RP-41 are offered now too.

**C5-13 (Later, documents, small).** `docs/TESTING.md`: the list of files in a run folder names 5 of the 11; step 2 of the keyboard check gives the page order from before "CAs and templates" was
added; the page still describes test round 2 (the version, the file names and the release address must be renewed with the release, see C5-10).

## 10. How the session ended

- **The lab** is back as it was: 0 of 924 values differ from the start, the directory's 147 lines are equal, no test record, rule, share, folder or certificate is left, and every CA runs.
- **Final runs,** both accounts, against the first runs of this session: exit 3 each, 284 findings (administrator, 283 before) and 277 (standard account, 276 before). No status, severity or confidence differs.
  New is one "Information" (an OCSP answer came from its response cache). Times moved on, and the CRL number of `sub-ca01` rose because this check published CRLs there.
- **Full suite** on `5965b0b` (the code is that of `3e12085`; only documents follow): 6094 run, 6090 passed, 0 failed, 4 skipped, 48 min 42 s. Leftover check clean.
- **For the owner:** two servers still hold a leftover of a test request in their REQUEST store (`sub-ca02`, `sub-ca03`), and `sub-ca02` an empty backup folder. All three are from LAB-9.
