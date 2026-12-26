# CHECK-5: independent check before test release 3 (2026-12-26)

Checked: main at `3e12085`. The checker built none of it and repaired nothing: product code, tests, catalog, window and the other documents are unchanged. Names are generic
(`docs/NAMING.md`). "Administrator" is the lab's administrator on `web01`, "standard account" is its standard account, not elevated.

Classes: **Release blocker**, **Fix before release**, **Later**. Findings are numbered C5-01, C5-02 and so on.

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

## 3. Can a check still say Pass without having checked?

Yes, in two places that matter. The engine writes Pass in 27 places, and works it out in a few more (chains, watch-list, addresses).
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
**C5-06 (Later, engine, small).** "No CA checked signs with SHA-1 or MD5" is a Pass for every algorithm the product does not know, MD2 and MD4 included. It should say "not known".

**C5-07 (Later, engine, small).** A CA certificate at an AIA address whose *name* fits but whose key could not be verified is a Pass (confidence "Referenced"). The note is honest, the status is not. The same with an
OCSP answer whose signature this computer could not check: Pass, and even "Confirmed" (`EndpointHealth.ps1`, line 876).

What held, by reading the code and in the runs of section 2: missing rights are "needs rights", an unreadable container is "could not check", lookalikes are never counted as a CA's own, and a results file that was opened never offers a script.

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

**Usable?** Yes, for a CA whose name does not contain its server's name, and with care at the steps of C5-03.

## 8. Safety

- **Code:** no compiling, no download, no encoded command, no credentials set, no hidden window, no code built from text. Files are handed to the shell in two places only (the report, a folder).
- **Hostile names:** a real results file was rewritten with a CA name that holds HTML, a script, quotes, `$()` and a backtick (795 places). Report: 871 escaped copies, none raw. Plan as HTML: none raw. Plan as
  Markdown: raw only inside code blocks. CSV: a cell that begins like a formula is neutralised. Plan commands: the value stays text in five of six; the sixth is R-07, which is no command (C5-03).
- **Broken files:** empty, cut in half, a list, 3,000 levels deep, wrong types: each is refused with an error; nothing is written half.
- **Paths:** a script or summary is saved only inside the output folder.
- No finding of its own.

## 9. Documents

README and the user guide were read sentence by sentence and compared with the product; `docs/TESTING.md` for its pages, keys and switches. Right: the number of scripts (44, of which 29 offered, 14 under
revision, 1 withdrawn), pages and keys, every switch and default, the ten report sections and their order, the files of a run, the exit codes (43 of 44 scripts), all links.

**C5-10 (Fix before release, documents, small).** README "Status" names the check of 12 December as the last independent one, and speaks of test round 2 throughout. For the next release it must name this check and its result.

**C5-11 (Later, documents, small).** The user guide says only of three removal scripts what they save and restore, and names `-NoValidCertificateLeft` only for AIA and CDP. RP-37 and RP-41 are offered now too.

**C5-13 (Later, documents, small).** `docs/TESTING.md`: the list of files in a run folder names 5 of the 11; step 2 of the keyboard check gives the page order from before "CAs and templates" was
added; the page still describes test round 2 (the version, the file names and the release address must be renewed with the release, see C5-10).
