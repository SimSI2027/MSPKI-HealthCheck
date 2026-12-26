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
