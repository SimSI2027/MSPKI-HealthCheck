# CHECK-4B: are the CHECK-4 findings closed, and can both branches be merged? (2026-12-14)

This check tests the repairs of FIX-4 (the session of 2026-12-14) against the findings of `docs/CHECK-4.md` and the list "What CHECK-4B must confirm" in
`docs/PROGRESS.md`. The builder's records are treated as claims to test. Nothing is fixed here: no product code, test, catalog text, entry state or
window file was changed, and nothing in the lab. Names are generic (`docs/NAMING.md`); "the standard account" is the dev VM's standard account.

**Result.** Both merge blockers of CHECK-4 are repaired (C4-05, C4-08), and eleven of its thirteen findings are closed. Two are not closed completely: C4-04 and C4-08. Three small
repairs stand before a merge (C4B-04 on the quantum branch, C4B-05 and C4B-06 on the migration branch), so **neither branch was merged**. Section 6 lists every new finding, section 7 says what a
merge still needs.

## 1. State

| Check | Result |
|---|---|
| Local and origin agree | Yes, after a fetch: `main` `3d75e7f`, `feature/quantum-readiness-2` `ed656c7`, `feature/migration-planner` `1c65531`, all as named in the order |
| Both branches stand on main's last product commit | Yes: the merge base of each with `main` is `a1fde08`; only `docs/ROADMAP.md` and `docs/PROGRESS.md` changed on `main` after it |
| Working copy | On `main`, nothing uncommitted, no stash |
| Leftover check at the start | Clean; desktop 3840 x 1080, 100 %, no contrast theme |

## 2. Main (FIX-4 part 1)

| Item | Verdict | Why |
|---|---|---|
| C3C-09 Plain words in the fix scripts | **Closed** | A scan of this check's own read 42,392 strings of the product (scripts, window, knowledge, catalog) and the report files of the last lab run. No script, window text or report says "playbook" or names an internal paper. One display text does, in an entry that is not offered: C4B-01 |
| Text-only rule (D89, D98) | **Holds** | All 28 proof records were recomputed from the git history: the text at the named commit has the recorded hash, the present text has the recorded hash, and the two differ in comments and message texts only. That is the 27 Offerable entries and RP-37 |
| RP-20's live cycle (D99) | **Recorded** | 2026-12-14: fault, detection by both accounts, fix, verify, undo, one CRL publication. The present text equals the text that ran |
| F3B-8 RP-16 checks `/CertSrv` | **Closed** | The real script, cut off before its backup step, was run on a real web server without Web Enrollment: exit 1, "... has no /CertSrv folder: Web Enrollment is not installed here. Run the script on the server that the health check named. Nothing was changed." In a window that is not elevated the same sentence is wrong: C4B-02 |
| F3B-9 RP-34's exit codes | **Closed, with a gap** | Every ending is one plain sentence with 0, 1 or 2; the tests run the whole script against stand-ins. The gap is C4B-03 |
| R2D-1 Timeline icon size | **Closed** | The unused value is gone; every icon is drawn at 12 as before. The test fails on the old files |
| C4-01 The keyboard's place in every list | **Closed** | Section 2a. With the old window files 8 of the 40 tests of the two files fail: 7 for this item (six palettes and the command palette) and the one for R2D-1. With the present files all 40 pass |

**RP-34, said plainly.** Its health-check finding was **not seen** in the cycle of 2026-12-14: the enrolment web site has no HTTP binding, so there was
nothing to find, and adding one was outside the authorisation. `-RemoveHttpBinding` was **not run live** with the present text. What speaks for it: the
code that finds the fault is the same as when it was last seen live (2026-12-09; one note was reworded since), and the switch itself ran live on
2026-12-05 with the earlier text. Read line by line, the switch's path is right except for one thing: the undo line for an IPv6 binding (`[::]:80:`) comes
out as `-IPAddress '[' -Port  -HostHeader ']'` and would not work. Class: Later (C4B-03).

### 2a. The focus ring with real keys

In the standard account's own interactive session (one-off task without a password, removed afterwards) the Aquatic contrast theme was turned on, the window was
opened on the last lab run, keys went through Windows' own input queue, and screen pixels were compared with the keyboard on the row and after it left.
CHECK-4 had used Night sky, so two of the four contrast themes are now proven with real keys.

| Place | Chosen row: ring against the highlight | Other row: ring against the background |
|---|---|---|
| Page list | 7.89:1 | 16.29:1 |
| Hierarchy | 7.89:1 (no ring at all in CHECK-4) | - |
| Timeline | 7.89:1 | 16.29:1 |
| History | 7.89:1 | 16.29:1 (nothing at all in CHECK-4) |
| Objects | 7.89:1 (no ring at all in CHECK-4) | - |
| Findings table, the cell | 7.89:1 | - |

All four sides of every row were measured and the smallest counts, with one exception: at the Findings cell the left sample fell on the mark of the chosen row,
so that side is seen in the enlarged picture only. 7.89:1 is the value CHECK-4 had computed for Aquatic. (A dash: Tab lands on the chosen row there.)
The theme was on twice, together for less than three minutes (the first try opened no window), and is off again: a fresh process says so, the theme file is the same byte for byte, 100 %, 3840 x 1080. Windows keeps the
name of the contrast theme used last; that name is now another one.

## 3. `feature/quantum-readiness-2` (FIX-4 part 2)

Each new test was run twice: on the branch as it is, and on the source from just before its fix.

| Item | Verdict | Why | Test on the old source |
|---|---|---|---|
| C4-02 A cut-short read of issued certificates | **Closed** | Stage 4 says "could not check" with the CA, the number and the reason; the coverage says "partly read". A certificate seen in the part that was read still counts. Time-outs and refusals were already "not read" | 3 of 6 fail |
| C4-03 Curves under 256 bits | **Closed** | All nine small curves tried give the Warning, two of them with no name in the product's table: the size then comes from the key itself. Seven curves of 256 bits or more give none | 13 of 16 fail |
| F3B-3 Stages in order (D100) | **Closed** | The stage is the last one of the unbroken run from stage 1. What a later stage already shows stays as its own sentence, with the stage that holds the PKI back. Where that stage could not be checked, the next step asks for the check and not for work that may be done | 6 of 7 fail |
| F3B-4 Stage names explained (D101) | **Closed** | One line under each name, in full at every window size tried, in the report and for a screen reader | 3 of 4 fail |
| C4-04 Texts behind the code | **Not closed** | The four named texts, README, the user guide, the changelog and the PROGRESS placeholder are right now. Two more texts in the window still have the old list: C4B-04 | 8 of 8 fail |

**Real data.** C4-02 goes through the product's own reader, paging, summary and analysis; only the CA's database is a stand-in, with the columns the product asks
for. C4-03 makes real certificates on real curves in memory. D100 uses the real post-quantum sample certificates and passes the model through JSON, as a results
file does. The 64 tests of the page's model and the 43 in its real window pass as well.

**C4B-04, what remains of C4-04.** The page "Issued certificates" says itself what the option reads: in its main text and in the details pane, "The request id, template, requester, common
name, validity, serial number and status of every issued or revoked certificate" (`src/Gui/GuiPki.ps1:850` and `:1245`). The product also reads the key algorithm and
length. This is the page a user sees before turning the option on, and it now disagrees with the run options. The new test does not see it: it checks four named places,
and this page is not one of them. CHECK-4 had classed this same omission "Fix before merge", so it keeps that class. The repair is two sentences and two rows in the test.

**Verdict: the branch is sound, and one small text repair short of a merge.**

## 4. `feature/migration-planner` (FIX-4 part 3)

| Item | Verdict | Why | Test on the old source |
|---|---|---|---|
| C4-05 The order for retiring the old server | **Closed** | Section 4a | 6 of 7 fail |
| C4-06 The CA's template list | **Closed** | P-11 writes the list down before the CA stops, X-18 sets it on the target after the CA runs there. Both as on Microsoft's page. An offline root gets neither | 7 of 11 fail (one file for C4-06, C4-07, C4-12 and C4-13) |
| C4-07 The directory entry at a rollback | **Closed** | R-06 names the object, the attribute and the old server, and R-02 sends the reader there. Not proven live: section 4c | with C4-06 |
| C4-08 The offline-root import | **Closed for genuine files; not closed for one kind of edited file** | Section 4b, C4B-06. The limit of the import is not told to the user: C4B-05 | 6 of 10 fail |
| C4-09 Refusals in plain words, size limit | **Closed** | Every refusal is one plain sentence without the file's text; a 101 MB file is refused in 2 ms | 12 of 12 fail (one file for C4-09 to C4-11) |
| C4-10 A bad "before" file | **Closed** | A real run with both files cut short wrote the whole plan and said twice, in plain words, what it could not use | with C4-09; the later addition: 1 of 13 |
| C4-11 A date in the future | **Closed** | Stale, the host only "Inferred", no negative age | with C4-09 |
| C4-12 Steps that a plan does not have | **Closed** | From this check's own lab run, plans for every PKI server, every CA and both offline roots were built: 18 plans (13 of a CA; some servers under two names), 545 steps, no unknown step number, no mark left over | with C4-06 |
| C4-13 Internal papers in texts | **Closed** | The same 18 plans name none | with C4-06 |

### 4a. C4-05 against Microsoft's page

The page was opened by this check: [Migrate a Certification Authority](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority) (2026-12-14; last changed 2026-05-21).

| What the page says (in our words) | What the plan does | Agrees |
|---|---|---|
| Recommended: after the back-ups and before the installation on the new server, remove the CA role from the old one. That also takes the CA's configuration out of the directory, so it must not be done later | X-05 says so, says that the plan's own way is "not the recommended way", and how to take the recommended one and what is lost with it (the quick way back) | Yes |
| Possible, though not advised: leave the role on the old server for a quick return. Then Certificate Services must be disabled and the server shut down before the new installation | X-04 stops and disables the service, X-05 switches the server off, X-06 (X-07 for an offline root) installs, in this order in all 13 plans of a CA | Yes |
| In that case "Don't remove the CA role service" from the old server once the move is complete | D-02 retires the server with its role: never on the network again, disks wiped. No step after the installation removes a role from a server that had a CA | Yes |
| The directory entry is needed by the new CA | No step removes it. D-03 removes only the old server's group membership and computer account | Yes |
| CRL with a longer validity first; old period set back afterwards; template list; rights on the AIA and CDP objects when the name changes | X-01, P-11 and X-18, X-12 and X-15 | Yes |

Every step that installs, removes or retires a role names its Microsoft page (D105); all eight addresses cited in the runbook answer and are the pages they should be.

### 4b. C4-08: the import, with the real root certificates

Both offline roots stayed off. The branch's whole engine was run as if it stood on each root: a computer in no domain, no network, the root's real published
certificate in the machine store. Each file was then given to the branch's entry script in a real, read-only lab run as Domain Admin.

| File | Result |
|---|---|
| Genuine, `root-ca02` (RSA) and `pqc-root01` (ML-DSA) | **Accepted**, both. The plan names the right computer. Used for the other root's plan: "Not used", with the reason |
| Foreign: this computer's own run; a computer that only trusts the root; a root with the same name and another key | Refused, plain reason |
| Edited: one digit of the thumbprint, the store, the kind of file, the computer name emptied | Refused, plain reason |
| **Edited: the root's thumbprint written over another root's line** | **Accepted. FIX-4 says this is refused: C4B-06** |
| Cut at 25, 50 and 90 %, and by one character; empty; a certificate file; a folder; a missing file | Refused, plain reason |
| A genuine file padded to 101 MB | Refused by its size |
| Forged consistently (the root's line pasted into a workstation's file, or only the computer name changed) | Accepted, as FIX-4 says it must be. The plan then shows the wrong computer as "Confirmed" |

**C4B-06, why the edited file gets through.** The new check compares the name on the line with the name of the root's certificate, and looks that name up among the certificates that carry the
root's CA name (`src/Model/MigrationEvidence.ps1:116`). In real results an offline root's certificate carries **no** CA name, so nothing is found and the comparison is
skipped without a word. The test's fixture gives its root a CA name, a shape the product never writes, so the test passes. This is how C4-03 and C4-08 were hidden before (C4-15). The
planner itself already handles the missing name (`src/Model/MigrationPlan.ps1:237`).

**C4B-05, the limit is not told to the user.** "A consistently forged file cannot be detected" stands in `docs/MIG-3.md` only. Where an import is shown, the plan says "Evidence from root-ca02, 2026-12-14
(0 days old), read-only" and marks the computer "Confirmed". The plan (HTML, Markdown, JSON), the console, the run log, the help of `-MigrationOfflineRootEvidence`, README and the user guide
do not say that nobody can tell such a file from a genuine one. One plain sentence next to the label, and one in the help, closes it.

### 4c. F4B-3 is an item for MIG-LAB

Two things in the enterprise plan are read from documents and not proven live: installing the CA on the target while the directory still holds the CA's entry (X-06), and pointing that entry
back at a rollback (R-06). Both must be tried in MIG-LAB. One fact to take along: X-06 says the switch `-OverwriteExistingCAinDS` is not needed. If the installation should ask for it after
all, X-06's command cannot take it: on the [cmdlet's page](https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority) the switch belongs to the forms for a new key and for an existing key, not to the form with `-CertFile`. The plan then needs another
command (import the certificate first, then install with the existing key).

**Verdict: the two merge blockers of CHECK-4 are repaired. Two small repairs remain before a merge: C4B-05 and C4B-06.**

## 5. Decision paper: RP-41, a retired CA that is still trusted for sign-in

**What it is.** Windows keeps one list, NTAuth, of the CAs whose certificates may be used to sign in (smart cards, Windows Hello with certificates, some Wi-Fi and device
sign-ins). When a CA is retired, its certificate stays on that list until somebody takes it off. RP-41 takes off exactly one certificate: that of a CA whose server is
proven gone. It first saves every certificate of the list to files and prints the line that puts the removed one back.

**Why it matters.** Whoever has an old backup of the retired CA's key can make sign-in certificates that the forest still accepts.

**What a user notices today.** The health check shows the warning "The NTAuth store still trusts the CA certificate ..." with guided steps, but no script. RP-38, RP-39 and RP-40 (the CA's
other entries) are offered. RP-37 (its main entry) is not offered, and it would refuse as long as the certificate is in NTAuth. So the clean-up of a lost CA cannot be finished with scripts.

**What this check found when reading it** (the independent reading that CHECK-4 asked for)

- *The safety is sound.* It acts only when an Enterprise CA entry of this forest holds the certificate **and** the server named there is proven gone: its own domain's DNS servers say so and the
  directory has no computer account for it. "I cannot reach it" is never enough. It refuses while the CA certificate is valid, unless the user states that nothing it issued is still valid. It removes one value, checks
  the result, and the window asks the user to type the CA's name first.
- *The present text was never run live.* It was proven on 2026-12-05; the backup folder and the endings were changed after that. A live cycle is needed in any case (D98).
- *It covers one case only: a server that was lost or wiped without uninstalling the CA.* According to Microsoft, [a proper uninstall removes the CA's main entry and keeps the others](https://learn.microsoft.com/en-us/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/decommission-enterprise-certification-authority-and-remove-objects).
  Then RP-41 has no proof and refuses, rightly. But its text says "Uninstalling a CA does not remove its certificate from NTAuth" as the reason for the fault, which is the case it cannot repair (C4B-07).
- *Two rare cases end badly, though without harm* (read in the script and in the forest's schema, not tried). If the retired CA's certificate is the **only** one on the list, the directory will refuse to empty it, and
  the script would say "stopped partway" although nothing changed. If the retired CA had been **renewed**, its older certificates get the same warning, but its main entry normally holds
  only the current one, so the script refuses them (C4B-07).
- *The gap beside it is larger than the script.* After a proper uninstall the product gives **no** warning: on a copy of the lab's results with one CA's main entry taken away, the NTAuth check still
  says Pass ("Every CA certificate in NTAuth that has not expired (5) is also in AIA"). The two checks that could speak of it only look at CAs that still have a main entry (C4B-08).

**The options**

| | Option | For | Against |
|---|---|---|---|
| a | Leave it: guided steps only | No risk, no work | RP-37 stays useless for a CA that could issue sign-in certificates; F3B-10 and F3C-1 are closed as "will not do" |
| b | Repair C4B-07, then one live cycle together with RP-37, then offer both | The clean-up of a lost CA works from the first to the last entry, each step with an undo | It is the removal script with the widest effect: one wrong certificate ends sign-in for everything that CA issued |
| c | Withdraw it | One script less to keep | As (a), and the work already proven is lost |

**Recommendation: (b), after test release 2**, in this order:

1. A builder session repairs C4B-07 (the wrong reason in the text, the only certificate on the list, a renewed CA). No lab.
2. One directory session of its own, with the cycle below.
3. If it passes, RP-41 and RP-37 become Offerable by an owner decision. The typed name stays, and neither ever becomes a one-click fix (D25).

C4B-08 (say that an uninstalled CA is still trusted) is a health check of its own. It is worth more to most users than the script, and it does not have to wait for it.

**Lab: yes, but no server.** Only the forest's directory, Configuration partition, container `Public Key Services`, from the dev VM as Enterprise Admin:

- `CN=Enrollment Services`: one test entry of an invented CA on a server name that does not exist.
- `CN=NTAuthCertificates`: one test certificate of that invented CA. Its key is made for the test and thrown away at once, so nobody can sign in with it.

The cycle: save the container and its hash; plant both; the health check shows the warning from both accounts; **RP-37 refuses** (this is F3C-1); RP-41 refuses without the user's statement, then fixes; its undo line; RP-41 again; RP-37 now
finishes; its undo line; RP-37 again; a second run of each says "nothing to do"; the container's hash equals the one from before. About an hour. The owner must allow this directory change by name, because
every session's order forbids it otherwise.

**What it unblocks.** F3B-10 is this decision. F3C-1 is the third step of the same cycle, so it needs no session of its own. With both done, RP-37's state can be decided on a full proof (D76, D91).

## 6. New findings

| # | Class | Kind, size | Where | Finding | Repair |
|---|---|---|---|---|---|
| C4B-04 | **Fix before merge** | mechanical, small | quantum | The page "Issued certificates" and its details pane list what the option reads without the key algorithm and length (`src/Gui/GuiPki.ps1:850`, `:1245`). Section 3 | Two sentences, and two rows in the branch's own test |
| C4B-05 | **Fix before merge** | mechanical, small | migration | Nobody is told that a consistently forged offline-root file cannot be detected. Section 4b | One sentence beside the evidence label in every place that shows it, one in the help of the parameter (both entry scripts), a test for each |
| C4B-06 | **Fix before merge** | mechanical, small | migration | A file in which the root's thumbprint was written over another root's line is accepted, because an offline root's certificate carries no CA name in real results (`src/Model/MigrationEvidence.ps1:116`). Section 4b | Find the root's name by its thumbprint when the CA name is empty; refuse when no name is found, never skip; give the fixture's root the empty CA name that real results have |
| C4B-01 | Later | mechanical, small | main | RP-30's risk text names "LAB-BUILD section 9.2". Not shown today: the entry is not offered. The project's own scan misses paper names without a file ending | Plain words, and the scan learns those names |
| C4B-02 | Later | script, needs a live cycle, small | main | RP-16 in a window that is not elevated says Web Enrollment "is not installed here", although it could not read IIS. Nothing is changed | Ask for elevation first, with its own sentence |
| C4B-03 | Later | script, needs a live cycle, small | main | RP-34: the finding was not seen in the cycle of 2026-12-14, `-RemoveHttpBinding` was not run live with the present text, and its undo line is wrong for an IPv6 binding | Repair the undo line, then one live cycle. Lab: `cepces01`, IIS, a temporary HTTP binding on the enrolment web site |
| C4B-07 | Later | script and text, needs a live cycle, small | main | RP-41: names as the reason the one case it cannot repair; "stopped partway" when the certificate is the only one on the list; refuses the older certificates of a renewed CA. Section 5 | With the decision on RP-41 |
| C4B-08 | Later | engine, medium | main | A CA that was uninstalled properly stays trusted for sign-in in NTAuth, and the product says Pass. Section 5 | A review finding for an NTAuth certificate that belongs to no Enterprise CA of the forest; "may be there on purpose" said plainly |
| C4B-09 | Later | mechanical, small | migration | The facts table of the Markdown plan shows some values as raw JSON (offline-root evidence, certificate generations) | With C4-14 |

For MIG-LAB (F4B-3, section 4c): the installation while the old directory entry exists, the rollback of that entry, and the way out if the installation asks for the overwrite switch.

## 7. Merges

| Branch | Merged | Why |
|---|---|---|
| `feature/quantum-readiness-2` (`ed656c7`) | **No** | C4B-04 |
| `feature/migration-planner` (`1c65531`) | **No** | C4B-05, C4B-06 |

The order allows a merge only for a branch without a "Merge blocker" or "Fix before merge" finding. So there was no merge commit, no full suite after a merge, no final-run comparison and no
deleted branch. Both branches are unchanged, locally and on origin.

What is needed: one short builder session for the three repairs (texts, one look-up, one fixture; no lab, no design), then a check of those three only, then the merges. Computed without changing anything:

- Each branch alone conflicts with `main` only in `docs/PROGRESS.md` and `docs/ROADMAP.md`.
- The two branches also conflict with each other, so the second merge meets more: `docs/FIX-MODE.md`, `src/Knowledge/FixCoverage.psd1`, `tools/dev/demo-site/Boundary.psd1` and
  `tools/dev/demo-site/SimBoundary.ps1`. Keep both sides in each.

## 8. What was run, and what was changed

| | |
|---|---|
| Tests, as the code is | `main`: 40 of 40 (focus rings, Timeline). Quantum: 41 of 41, 64 of 64 and 43 of 43. Migration: 41 of 41 |
| Tests, new ones on the old source | Every repaired finding has tests that fail there: sections 2 to 4 |
| Full suite | **Not run by this check**: the order asks for one after each merge. The last ones are FIX-4's own claims, not checked here |
| Lab runs | Three, read-only, as administrator, with the migration branch: exit 3, 281 findings each, the number FIX-4 recorded |
| Changed on the desktop | The standard account's contrast theme, on twice for a short time, **off again and confirmed**. Left behind: Windows remembers "High Contrast Black" as the last contrast theme used |
| Changed in the lab, on a branch, in the product | Nothing |
