# CHECK-4C: are the last repairs in, and can both branches be merged? (2026-12-23)

This check tests the repairs of session FIX-4C against the findings of `docs/CHECK-4B.md` and the list "For CHECK-4C" in `docs/ROADMAP.md`. The builder's records are
treated as claims to test. Nothing is fixed here: no product code, test, catalog text, entry state or window file was changed, and nothing in the lab. Names are generic
(`docs/NAMING.md`); "the standard account" is the dev VM's standard account.

**Result in short: the four repairs are in, both branches are merged into `main`, and `main` is pushed.**

| Item | Verdict |
|---|---|
| C4B-04 (quantum branch), and with it C4-04 | **Closed** (section 3) |
| C4B-05, C4B-06 (migration branch), and with them C4-08 | **Closed** (section 4) |
| C4B-08 (`main`) | **Closed for the reported case, a CA that was uninstalled.** The check itself is not finished: C4C-01 and C4C-02 (section 5) |
| The import simulation | 27 of 27 files as wanted (section 4a) |
| FIX-4C's two doubts | Both real, both for later (section 6) |
| The merges | Both done, a clean full suite after each, final runs as expected, both branches deleted (section 7) |
| New findings | 9: no merge blocker; 2 to fix before the next release (both on `main` already); 7 for later |

## 1. State

| Check | Result |
|---|---|
| Local and origin agree | Yes, after a fetch: `main` `eb08704`, `feature/quantum-readiness-2` `decf40d`, `feature/migration-planner` `fdd6f27`, all as named in the order |
| Both branches stand on `main` | Yes: each contains all of `main`, and neither conflicts with it |
| The branches against each other | Conflicts in six files: `docs/FIX-MODE.md`, `docs/PROGRESS.md`, `docs/ROADMAP.md`, `src/Knowledge/FixCoverage.psd1`, `tools/dev/demo-site/Boundary.psd1`, `tools/dev/demo-site/SimBoundary.ps1` |
| Working copy | On `main`, nothing uncommitted, no stash |
| An earlier run of this check | None |
| Leftover check at the start | Clean; desktop 3840 x 1080, 100 %, no contrast theme |
| Also on origin | One new branch of the dependency robot (a workflow action, one version up). Not part of this check, left alone |

## 2. Fresh baseline

Two read-only runs of `main` for each account (one per account at the same time). The first pair started 14 minutes after the dev VM itself had booted, while a lab server was
still warming up, so **the second pair is the baseline**.

| Run | Standard account | Administrator |
|---|---|---|
| FIX-4C, 2026-12-14 | exit 3, 274 findings | exit 3, 281 findings |
| First pair, 11:55 | exit 4, 255 | exit 4, 261 |
| **Baseline: second pair, 12:00** | **exit 4, 256** (2 Critical, 4 Fail, 10 Warning) | **exit 4, 262** (2 Critical, 4 Fail, 11 Warning) |

**What changed in the lab by itself: one server is off, and three things follow from it.** The product says all of this itself, with the evidence.

| What | Seen in the runs | Findings |
|---|---|---|
| The legacy root CA host (`root-ca01`) does not answer on any port | It published its last delta CRL on 2026-12-17, so it went off soon after | Its reads are missing (CA properties, its own CRLs, settings, template list, Web Enrollment, CEP/CES addresses); 2 Fail (RPC, port 80) |
| Its CRLs in the directory ran out | Delta CRL 2026-12-18, base CRL 2026-12-19 | 2 Critical (expired), 1 Fail (no usable CRL address) |
| Certificate Services on the legacy sub CA (`sub-ca01`) is stopped | It cannot check its own certificate without the root's CRL, so it does not start | 1 Fail (service stopped), its reads are missing, 2 Warnings (its delta CRL is overdue; the present one is valid until 2026-12-27) |
| The OCSP responder on `root-ca01` is silent | Same host | 3 Pass and the response-cache note are gone, 1 Information (no answer) |

Between the first and the second pair only NDES changed: it did not answer SCEP at 11:55 and answered at 12:00.

Every difference between FIX-4C's runs and the baseline (administrator: 43 findings gone, 24 new; standard account: 42 gone, 24 new) belongs to a row of the table above, except four
pairs in each that only carry the next CRL number of a CA that works normally. **Unchanged:** the seven CA certificates, the five Enterprise CAs, the 52 templates, the 11 PKI certificates of the dev VM,
and the Windows builds of the servers that answered. Nothing was renewed and no Windows update shows.

Exit code 4 instead of 3 is right: there are Fail and Critical findings now. Switching `root-ca01` on is up to the owner; this check may not touch the lab.

## 3. `feature/quantum-readiness-2`: C4B-04

**Closed, and with it C4-04.**

| Check | Result |
|---|---|
| The page "Issued certificates", its main text and its details pane | Both name the key algorithm and length (`src/Gui/GuiPki.ps1:850`, `:1245`). They now list exactly what the reader asks the CA's database for: its ten columns |
| The pane's other states (reader missing, needs rights, not read) | Use the same sentence |
| The test | Builds the page and the pane with the product's own view functions and takes the columns from the reader's own list. 10 of 10 pass; with the old `GuiPki.ps1` the 2 new ones fail |
| The report and the exports never carried the text | Confirmed twice: no reporter holds such a sentence, before or after the change, and none of the real report, results, CSV, log and plan files of the last sessions contains it |

No new finding. **Verdict: the branch may be merged.**
## 4. `feature/migration-planner`: C4B-05 and C4B-06

### 4a. C4B-06: the import, repeated with the real root certificates

**Closed, and with C4B-05 also C4-08.** Both offline roots stayed off. Their files were written by the branch's own engine standing on each root's real published certificate (one RSA root, one
ML-DSA root). They have the shape of real exported results: the same ten top-level parts, the same fields, and an empty CA name on the root's certificate, as real results have. The branch's own test
files have that shape too.

| File | Result |
|---|---|
| Genuine file of the RSA root, of the ML-DSA root | **Accepted**, both |
| Foreign: this computer's own run; a computer that only trusts the root; a root of the same name with another key | Refused, 3 of 3 |
| **Edited: one root's thumbprint written over the other root's line**, both ways, and everywhere in the file | **Refused**, 3 of 3: "shows the thumbprint of (root) on a line that names another certificate (...), so the file has been changed" |
| Edited: the thumbprint over a line of a workstation's file, one digit, the store, the schema, the computer name emptied | Refused, 5 of 5 |
| Edited, own choice: the name on the line emptied; one letter added to it; the certificate list removed | Refused, 3 of 3 |
| Cut at 25, 50 and 90 %, and by one character; empty; a certificate file; a folder; missing | Refused, 8 of 8 |
| Oversized (the genuine file padded to 101 MB) | Refused in 3 ms, before it is read |
| Forged with care, the same in every place (2 files) | Accepted, as the product now says itself (4c) |

27 files, 27 as wanted, each refusal with a plain reason. The same 27 were tried against three real runs (2026-12-14, and today's run of each account): no difference. The new tests
pass on the branch (58 of 58 in the four files) and fail on the code before the change (5 for C4B-06, 10 for C4B-05). Two real runs with an import, one genuine and one edited file, showed the same on the console,
in the log and in the plan.

### 4b. Can a genuine file be refused because the run cannot name the root?

**Not by the new refusal.** A run knows an offline root only from its certificate in the directory, and that certificate always carries its name. The new refusal was reached only by blanking the name by hand.
A run with few rights is no problem either: the standard account names both roots.

**But a genuine file is refused in one normal environment, for an older reason, and the user is not told what to do (C4C-05).** When the root's certificate is not published in the directory (many forests hand it out by Group Policy
only), the run lists that root as "issuer not found", not as an offline root:

| Case | What the user reads |
|---|---|
| No root is published | "This run found no offline root, so the results file from (computer) cannot be evidence for one: it was not used." |
| Another root is published | "The results file from (computer) does not show any certificate of the offline root (the other root) ...: it was not made on that root and was not used." |
| A plan for that root | Cannot be made: "No PKI server of this run matches ..." |

The reasons are true, and refusing is safe. The missing sentence is the next step: publish the root's certificate in the directory (or say that the planner needs this) and run again.

### 4c. C4B-05: the sentence about forged files

**Closed.** Seen in a real run with a genuine file: on the console, in the run log, in `migration-plan.html`, `.md` and `.json` beside the evidence label, in `results.json`, in both facts taken from the file, and in the help of the parameter
in both entry scripts. `report.html` shows no import, so nothing is missing there. A refused file shows its reason instead.

**Verdict: both repairs are closed; the two new findings (C4C-05, C4C-06) are Later. The branch may be merged.**
## 5. `main`: C4B-08

**The reported case is closed; the check itself is not finished: two new findings, C4C-01 and C4C-02.** The test passes (8 of 8) and fails on the code before (7 of 8).
With the forest's own seven real certificates: all five Enterprise CAs present gives Pass; with the entry of any one of them taken away, the Pass is gone and a Warning names that CA's certificate (5 of 5).

### 5a. Is a Pass still possible? Yes, in one case (C4C-01)

| Certificate in NTAuth that no Enterprise CA has | Before | Now |
|---|---|---|
| Of a CA that was uninstalled | Pass | Warning, no Pass |
| **A lookalike** (an Enterprise CA's name, another key: typically the certificate of an earlier installation of a CA that was rebuilt under the same name), also in AIA | Pass | **Pass**, and the sentence is now false: "... is also in AIA, **and each belongs to an Enterprise CA of this forest**" |

The lookalike has its own Warning in the same report, so the reader is not left without a sign. But the two lines contradict each other, and the Pass is marked Confirmed.

### 5b. "Could not check"

**Closed for the case it is meant for.** When the account may not read the Enterprise CAs, the finding names the right, the object and the domain controller. Two small points (C4C-03): when an entry could not be decoded, it still says
"It needs the Read permission", which is not the cause; and with no known domain controller it would read "the domain controller the domain controller this run used".

### 5c. False alarms (C4C-02)

| Question | Answer |
|---|---|
| Does it tell the user to remove the certificate without checking? | **No.** First ask the owner, then make sure that nobody signs in with it, then export, then remove only this one. No fix script |
| Does it name the legitimate reasons? | A CA of another forest and a third-party smart-card CA: yes. A cloud CA: no. The forest's own offline root: no |
| Does it state only what was observed? | **No.** The fact is "no Enterprise CA of this forest has this certificate". The text adds "its CA seems to be gone (uninstalled or removed)", the title says "a CA that this forest **no longer has**", and the first cause is always "uninstalled", also for a partner's root that has left no other trace in the directory. All of it is marked Confirmed |

**The clearest false alarm: the forest's own offline root in NTAuth.** The product then says that its CA "seems to be gone (uninstalled or removed)", while the same run shows a working CA under that root. Before FIX-4C this was a Pass.
The lab has no such entry; it was tried with test certificates.

**Verdict: both are repairs to make before the next release. Neither is a merge blocker: they are on `main` already, and merging the branches changes nothing about them.**
## 6. FIX-4C's two doubts

| Doubt | Judgement | Class |
|---|---|---|
| The window's own copy of the rights text lacks the new directory kind | **Real, and harmless today (C4C-07).** Nothing in the window asks for that kind, and the finding shows its full text there. Only the window's reader of rights does not recognise it, so the summary of missing rights says "its finding says what it needs" instead of naming the right. The test that ties both copies together checks only the three old kinds, so it did not notice | Later |
| README and the user guide do not describe the Migration Planner | **Real, known as C4-16.** The changelog does not name it either. After the merge `main` holds a command-line option that only its own help explains. Users work in the window, and the planner has no page yet, so the guide is best written with the page | Later: with the page, before the release that ships the planner |

## 7. The merges

Neither branch had a merge blocker or a finding to fix before the merge, so both were merged, as real merge commits.

| Step | Result |
|---|---|
| `feature/quantum-readiness-2` into `main` | `3abf68a`, no conflict, 45 files |
| Full suite on `3abf68a`, first | 5355 run, 5350 passed, **1 failed**, 4 skipped, 43 min 12 s, no timing failure, ended clean. The cause was not the merge (below) |
| Full suite on `3abf68a`, second | **5355 run, 5351 passed, 0 failed**, 4 skipped, 42 min 3 s, ended clean |
| `feature/migration-planner` into `main` | `c249c18`; conflicts in the six files of section 1, both sides kept. The counts in `docs/FIX-MODE.md` are the sum of both: 178 topics (26 with a fix script, 100 guided, 11 nothing yet, 41 nothing to repair) |
| Full suite on `c249c18` | **5600 run, 5596 passed, 0 failed**, 4 skipped, 49 min 6 s, no timing failure, ended clean |
| `main` pushed | Origin and local agree on `c249c18` |
| Branches | Every commit of both is in `main` (0 missing, checked against the local branches and against origin). Then deleted, locally and on origin |

**The one failure.** The test that no real name is in the history (`tests/Hygiene.Tests.ps1`) reads every branch this repository knows. This check's own fetch had brought in the dependency robot's new branch (section 1), and
the test counts the robot as a foreign identity. Shown in two throw-away copies: `main` **before** the merge fails in the same way when it knows that branch; `main` **after** the merge passes when it does not. The local pointer
to the robot's branch was removed for the second suite; the branch on origin was left alone. The next `git fetch` brings the failure back (C4C-08). The order allows a second suite for a timing failure only; here it was run
because the cause was proven to lie outside the merge.

**A slip of this session.** While preparing those two copies, one command meant for a copy ran in the real repository and moved the local `main` back to the commit before the first merge. Nothing was lost and nothing had been pushed:
the merge commit was still there, and `main` was moved forward to it again. The second suite ran on exactly the merged files.

### Final runs of both accounts, against the baseline of section 2

| Account | Baseline | `main` after both merges | Difference |
|---|---|---|---|
| Standard account | exit 4, 256 findings | exit 4, 258 findings | Two new, none gone |
| Administrator | exit 4, 262 findings | exit 4, 264 findings | The same two, none gone |

The two are the weak-today findings of the quantum branch, as expected, and both are true in the lab: the published template for OCSP signing asks for SHA-1 request signatures (Warning), and no CA signs with SHA-1 or MD5 (Pass).

## 8. The fact sheet for session MIG-GUI

Written (private, 199 lines, facts only, on the merged code). It names the start branch, `main`, and one real sample plan for each account, both for the CA on `sub-ca02`:

| Account | Verdict of the sample plan | Facts and steps |
|---|---|---|
| Administrator | Ready with prerequisites: 3 prerequisites, 1 risk; complexity High | 17 facts, all Confirmed; 38 steps |
| Standard account | Not enough evidence: 1 prerequisite, 1 risk, 5 not known; complexity High, partial | 10 facts Confirmed, 7 that need a right (each names it); 35 steps |

The plan in `results.json` is the same as the exported one, in full. From the final runs a plan can also be built afterwards for each of the ten PKI servers and offline roots, for either account (0.2 to 0.9 s each).

## New findings

Both branches are in `main` now, so every finding is on `main`; "Where" names the part it came from.

| ID | Class | Kind, size | Where | What | What closes it |
|---|---|---|---|---|---|
| C4C-01 | **Fix before merge** (on `main`; does not block these merges) | engine, small | main | NTAuth says Pass, "each belongs to an Enterprise CA of this forest", while a lookalike is in it. Section 5a | No Pass while a lookalike that has not expired is in NTAuth; a test with one in NTAuth and AIA |
| C4C-02 | **Fix before merge** (on `main`; does not block these merges) | text and engine, small | main | The new Warning says that the CA seems to be gone, also for the forest's own offline root and for a CA that was never here. Section 5c | State the fact; say "gone" only with a trace of an uninstall (a CDP or AIA entry of that name); recognise a root above a working CA; name the cloud CA; a neutral title |
| C4C-03 | Later | text, small | main | "Could not check" names a right when the cause is a damaged entry; a doubled phrase with no known domain controller; an Enterprise CA whose entry holds no certificate counts as "gone" | Three cases in the same function and its test |
| C4C-04 | Later (older than FIX-4C) | engine, small | main | A lookalike in NTAuth only is also called "a generation of" the CA, with the advice to publish it to AIA, beside the finding that says it is none | The same rule as for the lookalike by common name |
| C4C-05 | Later: before the release that ships the planner | text, small | migration | A genuine root file is refused without a next step when the root's certificate is not in the directory. Section 4b | One sentence in both refusals and in "No PKI server of this run matches" |
| C4C-06 | Later | text, small | migration | Two refusals are less exact than they could be: with two offline roots, a file whose store was changed is said to show both roots' certificates; a line whose name was emptied is called "not made on that root" | Name only the root that was seen; say that the name is missing |
| C4C-07 | Later | mechanical, small | main, window | The window does not recognise the new kind of right. Section 6 | The fourth kind in the copy, in the reader's pattern and in the test |
| C4C-08 | Later | test, small | main, tests | The test of the history fails on any computer that has fetched while a branch of the dependency robot is open on origin, although no real name is there. Section 7 | Read the project's own branches and tags only, or accept the robot's public identity by name |
| C4C-09 | Later: before the release that ships the planner | text, small | migration | The written plan (Markdown, HTML) shows code words of its own data: how an address depends on the server ("DirectoryHostPath", "AliasElsewhere", each followed by a plain sentence), the result of a rule ("NotKnown", "NotApplicable"), and in the Markdown step list the phase and node names ("PreStage", "mig:target"). The map's data has the first kind too ("Answers (DirectoryHostPath)") | Plain words for each, from one table that the exports and the page share |

C4C-09 was seen only after the merge, while the facts for the next session were collected. It would not have held the merge: it is the same kind of fault as C4B-09 (raw data in the plan's tables), which is also for later. An earlier
check did class internal words in the planner's texts as "before a merge" (C4-13), so the owner may see it more strictly.

**To know before the next release:** `main` now holds the planner as a command-line option, so any release built from `main` ships it, with or without its page. C4C-05, C4C-09 and C4-16 (no document for users names the planner) belong
before that release, or the owner decides that the planner stays unannounced in it.