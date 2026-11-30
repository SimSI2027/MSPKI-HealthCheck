# Fix mode (remediation): design

Status: **design; the owner's decisions OD-1 to OD-11 are answered (2026-11-29, section 9)**. Written by session DESIGN-1; lessons of
Lab Batch 1A in section 10. No product code exists yet. Requirements: `docs/REQUIREMENTS.md` §10
(ids `FX-..`). Scenarios and lab proof: `docs/SCENARIOS.md`. Proven fixes: `docs/REMEDIATION-PLAYBOOK.md`. Names are the generic ones of
`docs/NAMING.md`.

## 1. What Fix mode is, and what it is not

The scan engine finds and explains. Fix mode lets the same window repair a small, proven set of faults, one at a time, after the user
has seen exactly what will change and confirmed it.

- The scan engine stays read-only (hard rule 1). Fix mode is a separate module that the scan engine never loads.
- Off by default. Experimental until an independent audit has passed.
- A normal user can still use everything else. Admin rights unlock fixes; they are never required (D5).
- Base rules do not bend (D4): Windows PowerShell 5.1, in-box components, AV/EDR-safe, nothing obfuscated, no secrets, no keys.
- **Honest by construction.** A button exists only when the cause is Confirmed, the change is deterministic and reversible, the rights
  were tested, and the fix was proven in the lab. Everything else is guided steps. "Fixed" is said only after the checks were run again.

What Fix mode never does: create, export or delete keys; request, issue or revoke certificates; delete objects; run code on another
computer; change something it cannot put back; fix several things at once; act on an earlier run's data.

## 2. Architecture

```
Start-MspkiHealthCheckGui.ps1
  |
  +-- src\MspkiHealthCheck.psm1   scan engine: Model, Probes, Discovery, Analyzers, Reporters, Knowledge   (READ-ONLY)
  |        ^ read and verify calls only
  |        |
  +-- src\Remediation\MspkiRemediation.psm1   imported only while Fix mode is on
  |        Catalog\*.psd1            data: one entry per fix (section 3)
  |        Eligibility.ps1           finding + catalog + live rights -> Button | NeedsRights | Guided | NoFix (pure)
  |        Plan.ps1                  builds the plan object (before, after, mechanism, hash) (pure)
  |        Lifecycle.ps1             precheck -> preview -> backup -> apply -> verify -> rollback (state machine)
  |        Journal.ps1               append-only change journal with a hash chain; change record
  |        Mechanisms\*.ps1          the ONLY files that can change anything: one wrapper per mechanism (section 4)
  |        Fixes\<FixId>.ps1         per fix: Test-, Get-...Plan, Backup-, Invoke-, Restore- functions (named in the allow-list)
  |
  +-- src\Gui\GuiFix*.ps1           view models and dialogs; talks to the Remediation module through four commands only
```

### How the separation is enforced (FX-01 to FX-06)

| Layer | Rule | Enforced by |
|---|---|---|
| Files | State-changing calls exist only in `src\Remediation\Mechanisms\`. | Static test over every other folder and both entry scripts (a fixed list of write APIs). The hygiene test covers the new folder with the same AV/EDR patterns. |
| Module | The engine manifest does not list the Remediation module. Neither `src\MspkiHealthCheck.psm1` nor any engine folder names it. | Static test (text), and a dynamic test: a full engine run in a fresh process leaves no Remediation command in the session. |
| Direction | Remediation calls the engine (to read state and to re-run checks). The engine never calls Remediation. | Static test: no engine file contains a Remediation function name. |
| Entry | `Invoke-MspkiHealthCheck.ps1` has no Fix mode parameter. The window imports the module only when the switch is turned on. | Parameter test; window test (command count before, on, after). |
| Data | The catalog is literals only and can name only functions on the allow-list. | The Diagnosis-style data test. |
| Output | Fix files go under `out\fix\` through the existing output guard. A run's result files are never edited. | Hash test of the run folder. |
| Tests | With the test guard set, a mechanism wrapper throws unless a fake is installed. | Guard test (FX-71). |

The GUI uses four commands only: `Get-MspkiFixState` (per finding: the eligibility result), `New-MspkiFixPlan` (the preview),
`Invoke-MspkiFix` (takes the plan the user saw), `Undo-MspkiFix` (takes a journal entry). Final names follow the approved-verb rule.

### One fix, step by step

```
finding selected
   |
   v
Eligibility ---- no catalog entry -----------------------------> "No fix" or guided steps from the knowledge base
   | entry found
   |-- Mode = Guided ------------------------------------------> guided steps (never a button)
   |-- lab proof missing --------------------------------------> guided steps + "not proven yet"
   |-- precheck cannot confirm the cause ----------------------> guided steps + what could not be read
   |-- rights probe fails -------------------------------------> button disabled: reason + exact rights needed
   v
[Review fix]  -> Plan (before, after, mechanism, manual steps, risk, reversibility, restart, window advice)
   v
[Confirm]     (two steps; typed target name when High risk)
   v
precheck again (state unchanged?) -> backup (write, read back) -> apply (one write) -> verify (engine checks re-run)
   |                                    |                           |                    |
   stop: nothing changed                stop: nothing changed       failed: offer undo   not verified: "Changed, not verified" + undo
   v
"Fixed and verified"  -> journal + change record -> [Undo] stays available while the backup matches the current state
```

## 3. Catalog entry format

One `.psd1` entry per fix. Data only. Field names are final; the example is illustrative, not a proven fix.

| Field | Meaning |
|---|---|
| `Id` | Stable id, `FIX-<AREA>-<NAME>`. Never reused. |
| `Version` | Entry version; written to the journal with every use. |
| `Title` | What the button does, in plain words ("Start Certificate Services on the CA host"). |
| `Mode` | `Button`, `Guided` or `NoFix`. `Button` is refused by the catalog test unless every lab-proof date is set (FX-20e). |
| `Addresses` | The finding families this fix addresses: status codes and knowledge topics, plus the cause id it repairs. |
| `Scope` | `Local` (the computer the window runs on), `Directory` (an AD object through the selected DC) or `RemoteHost` (open decision OD-2). |
| `Rights` | `Needs`: the exact rights in words ("Member of local Administrators on the CA host", "Write on CN=NTAuthCertificates"). `Probe`: the name of the function that tests them live without changing anything (for example: open the service with start access; read the effective-rights attribute of the object). `Shown`: the sentence for the disabled button. |
| `Precheck` | Function that reads the faulty state directly and returns evidence. It must return `Confirmed` for a button (FX-20a) and is run twice: before the preview and immediately before apply (FX-20g). |
| `Preview` | Function that builds the plan: target, before, after, mechanism, `ManualSteps` (what a person would type to do the same). |
| `Backup` | Function that saves the before-state under `out\fix\<fix run id>\` and reads it back. `Holds`: what the backup contains. |
| `Apply` | Function that performs exactly the plan through one mechanism wrapper. One write. |
| `Verify` | The engine checks to re-run (function names) and what counts as fixed. |
| `Rollback` | Function that restores the backup; `RestoreCheck`: what must be true afterwards (the original finding is back). |
| `Risk` | `Low`, `Medium` or `High`, with one sentence why. `High` needs typed confirmation. |
| `Reversibility` | `Full` or `Partial` (with what is not put back). `None` cannot be a button. |
| `RestartImpact` | `None`, or the service that restarts, about how long, and who notices. A reboot cannot be a button. |
| `ChangeWindow` | Advice in one sentence ("Safe during working hours" / "Do this in a change window: enrollment stops for about a minute"). |
| `LabProof` | `Injected`, `Detected`, `Fixed`, `Verified`, `RolledBack`: a date each, the scenario id of `docs/SCENARIOS.md`, and the product commit. Empty until run. |
| `Sources` | Knowledge source ids (`docs/KNOWLEDGE-SOURCES.md`). |
| `GuidedSteps` | For `Guided`, and as the fallback of a `Button`: the steps, each marked read-only check or change, with the owner. |
| `WhyNotButton` | For `Guided` and `NoFix`: the reason, shown to the user. |

```powershell
# Illustrative only. Not proven. LabProof is empty, so the catalog test would refuse Mode = 'Button'.
@{
    Id = 'FIX-SVC-CERTSVC-START'; Version = 1
    Title = 'Start Certificate Services on the CA host'
    Mode = 'Guided'
    Addresses = @{ StatusCodes = @('RPC_FAIL', 'PERMISSION_DENIED'); Topics = @('RPC_NO_ANSWER', 'RPC_ACCESS_DENIED'); Cause = 'certsvc-stopped' }
    Scope = 'RemoteHost'
    Rights = @{ Needs = 'Start rights on the service CertSvc of the CA host (local Administrators have them)'
                Probe = 'Test-MspkiFixServiceStartRight'; Shown = 'Needs an administrator of the CA host' }
    Precheck = 'Test-MspkiFixCertSvcStopped'      # reads the service state; Confirmed only when it reads "Stopped"
    Preview = 'Get-MspkiFixCertSvcStartPlan'      # before: Stopped (exit code shown); after: Running
    Backup = 'Backup-MspkiFixServiceState'        # state, start type, exit codes
    Apply = 'Invoke-MspkiFixServiceStart'
    Verify = @{ Checks = @('Get-MspkiCAProperties'); FixedWhen = 'The CA answers the read that failed' }
    Rollback = 'Restore-MspkiFixServiceState'; RestoreCheck = 'The service is stopped and the CA read fails as before'
    Risk = 'Low'; RiskWhy = 'Starts a service that is set to start automatically. No setting is changed.'
    Reversibility = 'Full'; RestartImpact = 'None (the service is not running)'
    ChangeWindow = 'Safe during working hours. If the service stops again, read the CA host''s Application log first.'
    LabProof = @{ Scenario = 'S-01'; Injected = ''; Detected = ''; Fixed = ''; Verified = ''; RolledBack = ''; Commit = '' }
    Sources = @('S01')
}
```

## 4. Mechanisms

A fix may use only the mechanisms below. Each sits behind one wrapper in `src\Remediation\Mechanisms\`, which tests replace with a fake.
All are in-box on Windows with Windows PowerShell 5.1 and .NET Framework 4.x. None starts another program, downloads anything or decodes
code. "How it looks" is what a security product or a log reviewer sees.

| Area | Mechanism (in-box) | Typical fixes | How it looks to AV/EDR and in logs | Proposed for version 1 |
|---|---|---|---|---|
| AD objects | `System.DirectoryServices` (`DirectoryEntry`, one attribute value added or removed, `CommitChanges`), signed and sealed, to the selected domain controller. The same library the scan uses to read. | Add or remove one certificate value in NTAuth or AIA; remove a template name from a CA's template list; write a CRL into its AD location. | An LDAP modify by the signed-in admin from powershell.exe. On the DC: directory-change event 5136 when auditing is on. No process is created. An EDR sees a write in the Configuration partition by an admin tool; it is the same call the in-box consoles make. | **Yes** |
| Services | `System.ServiceProcess.ServiceController` (in-box .NET): query, start. Never create, delete or reconfigure a service. | Start Certificate Services when it is stopped. | Local: an ordinary service start (event 7036). Remote: a Service Control Manager connection over RPC and a start request for an existing service. Security products watch remote service **creation**; starting an existing Microsoft service is routine admin work, but it is a remote action (OD-2). | **Yes**, for the fixed list of PKI services (`CertSvc`), start only |
| CA configuration | (a) `CertificateAuthority.Admin` COM (`ICertAdmin2`: publish CRLs, read and set one configuration entry). In-box wherever the CA role or the Microsoft CA management tools are installed; **not** registered on a plain client. (b) The registry provider on the CA host itself for the CA's configuration key. | Publish a new CRL now; clear one risky CA flag (later). | (a) A DCOM call to the CA, as the Certification Authority console makes; CA audit events 4871 to 4873 and 4885 to 4890 when CA auditing is on. (b) A local registry write under the CA's key. A registry write on a CA host **from another computer** (remote registry) looks like tampering and is not proposed. | (a) **Yes** when the class is registered on the computer the window runs on; otherwise the button is disabled with that reason. (b) **Only locally** on the CA host, and only after OD-2 |
| Local groups | ADSI `WinNT:` provider (in-box): add one member to one named local group. | Add Authenticated Users to "Certificate Service DCOM Access". | A local group change (event 4732). Remote use goes through the account database over RPC: watched by security products. | **Local only**, later |
| IIS | No in-box mechanism that fits today's rules. The IIS management library and the IIS PowerShell module exist only where IIS is installed and would need a new exception to the `Add-Type` rule; `appcmd.exe` is another program. | Bindings, "require SSL", application pools. | A change to the web server configuration file; any of the three is normal admin work on the host. | **No: guided only** (OD-5) |
| DNS | No mechanism proposed. The DNS server's management interface is reachable only as a remote management call, and DNS usually has another owner. | Reverse zone, PTR, alias records. | A DNS zone change (DNS server audit events). | **No: guided only** (OD-6) |
| Files outside `out\` | None. | Copying a CRL or certificate to a web server. | A file written to another computer: looks like lateral movement. | **No: guided only** |
| Certificates and keys | None, ever (FX-60). | TLS certificates, RA certificates, CA renewal. | n/a | **Never** |

Not used, in any version: PowerShell remoting or any remote command execution; scheduled tasks; service creation; WMI process creation;
encoded or downloaded content; `Add-Type` that compiles code; private reflection; credential prompts or stored credentials.

### The `certutil` question (owner decision OD-1: not decided here)

Today product code may not call `certutil` (hard rule 6 keeps it to the opt-in uses listed in REQUIREMENTS). Many of Microsoft's own
repair instructions are `certutil` lines (`-crl`, `-dspublish`, `-setreg`, `-setcatemplates`). Should the ban also hold inside the
Remediation module?

| Option | For | Against |
|---|---|---|
| **A. Keep the ban.** Fixes use only the mechanisms above. | One consistent profile: no child process, no command line for a security product to score. Typed results instead of text to parse (no language problem). Easy to fake in tests. The preview can show exact before and after values. | The button does not do literally what the Microsoft article says, so our code carries the risk of being subtly different. Some fixes are impossible without the CA admin COM class (not on plain clients). More of our own code touches Tier 0 objects. |
| **B. Allow a fixed list** of `certutil` verbs inside the Remediation module only. | Microsoft's documented and supported path; the manual steps and the button are the same command; less of our own logic. | `certutil.exe` is a well-known "living off the land" program: security products score a `certutil` child of `powershell.exe`, and some customers block it. Output is localised text; exit codes are coarse; a command line can be logged and misread. A second AV/EDR profile to defend and test. |
| **C. Keep the ban in code; show `certutil` lines only as text** in guided steps (the knowledge data already does this). | Nothing changes in the safety profile; the owner still gets Microsoft's command where no button exists. | Fixes that only `certutil` can do stay guided for ever. |

Recommendation (one line, in section 9): C for version 1; revisit B for single verbs only when a lab-proven fix has no in-box API path.

## 5. UX design

The bar is `docs/GUI-DESIGN.md` (rubric §6, icons §8, terms §9) and the honesty rules. Words first: every state is readable without
colour. No XAML in this session; the wireframes show content and order, not final layout.

### 5.1 New terms (to add to GUI-DESIGN §9 when built)

| Say | Not | Meaning |
|---|---|---|
| fix | remediation, repair, patch | one change this window can make for one finding |
| Fix mode | admin mode, write mode | the switch that reveals fixes |
| review | preview, dry run | the dialog that shows the exact change before anything happens |
| undo | rollback, revert | put back what one fix changed |
| guided steps | manual fix, workaround | steps for a person, when there is no button |
| needs more rights | access denied, forbidden | a fix exists, this account may not make it |
| change | action, operation | one fix that was applied; listed in Change history |
| fixed and verified / changed, not verified | success, done | the two results after a change; the first only after the checks ran again and passed |

New glyph for the icon table: wrench (repair) for "fix"; the lock (already "could not check") is reused for "needs more rights"; the
list glyph for "guided steps". One glyph, one meaning.

### 5.2 The switch

In the header, right of the account badge. Off at every start (FX-10). It is disabled, with the reason in its tooltip and beside it,
when the run on show is an earlier run, a cancelled run, older than 30 minutes or demo data (FX-13).

```
+--------------------------------------------------------------------------------------------------+
| MSPKI Health Check        corp.example.test · dc01 · CORP\pki-admin  [Administrator]   Fix mode ( o) Off |
+--------------------------------------------------------------------------------------------------+
```

Turning it on opens one sheet first. Nothing is changed by turning it on (FX-14).

```
+----------------------------- Turn on Fix mode? ------------------------------+
|  Fix mode is EXPERIMENTAL.                                                    |
|                                                                               |
|  With Fix mode on, this window can change your PKI: one fix at a time,        |
|  only after you have reviewed the exact change and confirmed it.              |
|                                                                               |
|   - You act as CORP\pki-admin. Every change is written to the change journal. |
|   - Each fix saves the state before it and can be undone.                     |
|   - Fixes come from this run only (finished 4 minutes ago).                   |
|   - Turning Fix mode on changes nothing by itself.                            |
|                                                                               |
|  What Fix mode never does: keys, certificates, deletions, several fixes at    |
|  once.                                             [ What can be fixed? ]     |
|                                                                               |
|                                    [ Turn on Fix mode ]   [[ Cancel ]]        |
+-------------------------------------------------------------------------------+
        Cancel is the default button. Esc cancels. Focus returns to the switch.
```

### 5.3 The banner

Full width, under the header, on every page, while Fix mode is on. It cannot be closed; it goes when the mode is turned off (FX-11).
Warning tone with the warning triangle and words.

```
| /!\ Fix mode is on · Experimental · This window can change your environment as CORP\pki-admin        |
|     3 fixes available · 2 need more rights · 7 guided          [ Change history ]  [ Turn off ]      |
```

The counts are links that open Findings filtered. With Fix mode off there is no banner and no fix column; the guided steps of the
walkthrough are shown as today.

### 5.4 Fix states on a finding

In the Findings table: one new column "Fix" (only while Fix mode is on), glyph plus words. In the details pane: a "Fix" section at the
top of the walkthrough's "How to fix".

**Available**

```
Fix   [wrench] Start Certificate Services on sub-ca01
      Cause confirmed just now: the service CertSvc is stopped (exit 0x80092013, since 27 Nov 23:26 UTC).
      Risk Low · Fully reversible · No restart · Safe during working hours
      [ Review fix... ]                                  Proven in the lab on <date> · How this fix works
```

**Disabled with the reason** (never hidden, FX-21)

```
Fix   [lock] Start Certificate Services on sub-ca01            Needs more rights
      A fix exists, but CORP\std-user may not start services on sub-ca01.
      Needed: membership of the local Administrators group on sub-ca01 (or the right to start the service CertSvc).
      Tested: just now, by asking the host for start access to the service. Answer: access denied.
      [ Review fix... ] (disabled)      [ Copy what to ask for ]      Guided steps below
```

**Guided only**

```
Fix   [list] Guided steps · no button
      Why there is no button: this needs a new TLS certificate, and this tool never creates keys or requests certificates.
      1. (check, read-only)  On root-ca01: list the HTTPS binding and the certificates in the computer store.   [ Copy ]
      2. (change, PKI owner) Enroll a web server certificate for root-ca01, or remove the HTTPS binding.          [ Copy ]
      3. (check, read-only)  Run the health check again.
```

Other no-button reasons, each said in words: "The cause is not confirmed (most likely, not proven): confirm it with the checks below",
"This fix is not proven in the lab yet", "This would not be reversible", "This is outside this forest", "The CA management component
is not installed on this computer: run the window on the CA host", "Nothing to fix: accept and document".

### 5.5 Review (step 1 of 2)

```
+------------------------------- Review fix (step 1 of 2) -------------------------------+
|  Start Certificate Services on sub-ca01                                    Experimental |
|                                                                                         |
|  What will change                                                                       |
|    Target      Service "Active Directory Certificate Services" (CertSvc) on sub-ca01    |
|    Before      Stopped (last exit: 0x80092013, the revocation server was offline)       |
|    After       Running                                                                  |
|    How         Windows service control, start request (no setting is changed)           |
|    By hand     On sub-ca01, as an administrator: Start-Service CertSvc          [ Copy ]|
|                                                                                         |
|  Risk          Low: starts a service that is set to start automatically                 |
|  Undo          Full: Undo stops the service again                                       |
|  Restart       None: the service is not running now                                     |
|  When          Safe during working hours                                                |
|  Saved first   Service state and exit codes -> out\fix\20261130-101500\backup.json      |
|  Checked after The CA read that failed is run again; the CRL checks are run again       |
|                                                                                         |
|  Why this fix  Cause confirmed just now: CertSvc is stopped.            [ Evidence ]    |
|  You act as    CORP\pki-admin (rights tested just now: start allowed)                   |
|                                                                                         |
|                                         [ Continue to confirm ]   [[ Cancel ]]          |
+-----------------------------------------------------------------------------------------+
```

### 5.6 Confirm (step 2 of 2)

```
+------------------------------ Confirm fix (step 2 of 2) -------------------------------+
|  You are about to change sub-ca01 as CORP\pki-admin.                                    |
|    Start the service CertSvc (Stopped -> Running)                                       |
|                                                                                         |
|  [ ] I have read the change above.                                                      |
|                                                                                         |
|                                              [ Start the service ]   [[ Cancel ]]       |
+-----------------------------------------------------------------------------------------+
   The confirm button names the action (never "OK" or "Yes"). It is enabled after the box is ticked.
   Cancel is the default. Enter never confirms (FX-40).
```

High risk adds typed confirmation (FX-41):

```
|  This is a HIGH-RISK change: it removes a CA certificate from NTAuth for the whole forest.   |
|  Type the name of the target to confirm:  NTAuthCertificates                                 |
|  [ ______________________ ]                                                                  |
```

### 5.7 Progress

The dialog stays open and shows the stages as they happen; the status bar repeats the current stage. No decorative motion; with reduced
motion on, nothing animates.

```
  [check] Checked again: the service is still stopped                         0.2 s
  [check] Saved the state before the change                                   0.1 s
  [sync ] Starting the service ...                                (cannot be cancelled)
  [ -   ] Checking the result
```

### 5.8 The result

Three outcomes, each with its glyph and words. "Fixed" is never shown without the re-run checks (FX-34).

```
[check] Fixed and verified                                              10:15:42
        The service is running. The CA answered the read that failed before.
        Still open for this CA: the delta CRL is overdue (the CA publishes it within a few minutes; run the check again).
        [ Run the health check again ]   [ Change record ]   [ Undo ]

[/!\ ] Changed, not verified
        The service was started, but the CA still does not answer (0x800706BA after 12 ms).
        Nothing else was changed. The service stopped again 6 s after the start (exit 0x80092013).
        [ Undo ]   [ Guided steps ]   [ Change record ]

[ i  ] Nothing was changed
        The state is no longer what the review showed: the service is already running (started by someone else at 10:15:07).
        [ Run the health check again ]
```

After a fix, the run on show is marked "changed since this run" in the header, and the Overview says so: scores and findings are from
before the change until the user runs again. The window never edits the run's findings (FX-05).

### 5.9 Undo

From the result card and from Change history. It is a fix in reverse with the same two steps: review (what will be put back, from which
backup), confirm, progress, result ("Undone and verified: the original finding is back" / "Put back, not verified"). Offered only while
the backup exists and the current state still equals what the fix left (FX-35); otherwise:

```
[ i ] Undo is not available: the service state changed after this fix (stopped and started at 11:02 by another account).
      Guided steps to restore by hand   [ Open ]
```

### 5.10 Change history

A page "Changes" (shown when the journal has entries or Fix mode is on). Read-only table, newest first, with search and export.

```
Changes                                                         Journal intact [check]   [ Export ]
| When (UTC)        | Who            | Fix                                   | Target     | Result               | Undo      |
| 30 Nov 10:15      | CORP\pki-admin | Start Certificate Services            | sub-ca01   | Fixed and verified   | [ Undo ]  |
| 30 Nov 10:02      | CORP\pki-admin | Remove a leftover name from a CA list | Example-Sub-CA | Undone and verified | -      |
| 30 Nov 09:58      | CORP\std-user  | Start Certificate Services            | sub-ca01   | Refused: needs more rights | -   |
Details pane: before, after, mechanism, evidence, backup file, verify result, the run it came from, product version, the change record.
```

Refused, cancelled and failed attempts are listed too. If the hash chain is broken the header says "Journal changed outside this tool"
with the warning glyph, and Undo is disabled for entries after the break.

### 5.11 Rules the design must keep

- Keyboard only: every state reachable; the switch, banner actions and dialogs have access keys; focus returns to the finding.
- Screen reader: every button and state has a name that includes the target ("Review fix: start Certificate Services on sub-ca01").
- Standard user: turning Fix mode on works; every fix shows "needs more rights" with the reason; nothing else changes (FX-65).
- The command palette lists "Turn Fix mode on/off" and "Change history"; it never lists a fix itself (a fix starts from its finding).
- Explain mode explains the new terms. The executive summary and report.html never offer fixes; they may list changes made (later).
- Theme, high contrast and minimum size (1080 x 700): the dialogs fit without scrolling the buttons out of view.

## 6. Test strategy

1. **Red, then green, with fakes (FX-70).** For each fix, the tests are written first and fail: eligibility (each FX-20 condition false
   alone), the plan (deterministic, exact before and after), the stage order, the stop at each stage, the backup read-back, verify
   pass and fail, undo and its restore check, the journal lines. The fake of a mechanism holds a small state (a service, an AD
   attribute) so that inject, fix, verify and undo all run against it.
2. **Separation tests** (section 2) run in the same suite and in CI.
3. **Catalog tests.** Literals only; allow-list; every Button entry complete, with lab-proof dates and a playbook entry; every
   non-passing finding family classed (FX-23).
4. **Simulated world.** The demo world's fixtures get a writable state for the fakes, so one test per scenario runs the real engine:
   scan (finding present), fix through the fake, scan (finding gone), undo, scan (finding back). No real system is touched (FX-71).
5. **Window tests and frames.** View models for every state of 5.4 to 5.10; `-Snapshot` frames in both themes at minimum size and
   1920 x 1080; a keyboard replay of switch, review, confirm, result, undo.
6. **Lab proof (FX-72).** Only inside a batch the owner approved (`docs/SCENARIOS.md`): inject, detect, fix with the product, verify,
   roll back, restore check. Evidence stays in the private folder; the date and commit go into the catalog and the playbook.
7. **Standard-user verification** by the owner from a non-elevated window (D5): Fix mode on, every button "needs more rights".
8. **Independent audit** of the module before the Experimental label is removed: a session that did not write it, with the AV/EDR,
   read-only-engine and honesty checks of the earlier audits plus a review of every mechanism wrapper.

## 7. Fix candidates: every non-passing finding family

Classes: **Button** (a candidate: it becomes a real button only after lab proof), **Guided** (steps, never a button), **No fix**
(nothing to repair, or not this product's to repair). "Confirmed how" says what the precheck must read.

### 7.1 CA reachability and directory

| Family (status code / topic) | Class | Reason |
|---|---|---|
| CA does not answer, service stopped (`RPC_FAIL`, `PERMISSION_DENIED`; cause `certsvc-stopped`) | **Button** | The service state can be read live (needs admin on the host); start is deterministic, reversible and changes no setting. |
| CA refuses the account: DCOM access group lacks Authenticated Users (`RPC_ACCESS_DENIED`) | **Button** (later, local on the CA host) | Membership can be read; adding the Microsoft default member is one reversible change. Remote use is OD-2. |
| CA refuses the account: machine-wide COM limits, user-rights policy, Users group, CA security | Guided | Machine-wide security settings of a Tier 0 host or a policy decision; a wrong write locks out management. |
| Dynamic RPC ports blocked (`RPC_NO_ANSWER`) | Guided | Firewall change, owned by the network or server team. |
| `DIRECTORY_UNAVAILABLE`, `DIRECTORY_ERROR`, `DC_NOT_FOUND`, `NETWORK_PATH_FAIL` | No fix | Directory or network outage; the cause is outside the PKI and cannot be confirmed from here. Guided diagnosis only. |
| `PERMISSION_DENIED` (other reads), `CA_DB_NOT_READ`, `TEMPLATE_ACL_UNREADABLE` | No fix | Granting rights is the owner's decision; the product says what to ask for. |
| `CA_COM_CLASS_MISSING`, `UNSUPPORTED`, `NOT_APPLICABLE`, `INTERNAL_ERROR` | No fix | A limit of this computer or of the tool. |
| `CLOCK_SKEW` | Guided | Time service configuration; the cause (which clock is wrong) needs a person. |
| `CA_NAME_NOT_ON_HOST`, `STALE_CA_OBJECT`, `STALE_DC_OBJECT`, `STALE_REFERENCE`, `STALE_URL_REFERENCE` | Guided | The repair is deleting AD objects; the product never deletes and never recommends deletion (REQUIREMENTS §5.4, §5.9). |

### 7.2 CRLs, AIA, CDP, OCSP

| Family | Class | Reason |
|---|---|---|
| AD copy of a CRL is older than the CA's own current CRL (`PUBLICATION_FAIL`, `STALE_DATA`, `CRL_NUMBER_MISMATCH`; LDAP location) | **Button** | Both CRLs are read and signature-checked in the run; writing the CA's own CRL into its AD location is one reversible attribute write. |
| Online CA's CRL expired, expiring or overdue while the CA runs (`OBJECT_EXPIRED`, `OBJECT_EXPIRING`, `CRL_EXPIRED`, `CRL_EXPIRING`, the overdue rule of A5-WP1) | **Button** (OD-3) | "Publish a new CRL now" is the standard first aid and the CA does the signing. Only partly reversible (the CRL number moves on), so the owner decides. |
| CRL at an HTTP location is old, missing or wrong (`HTTP_404`, `CONTENT_MISMATCH`, `CONTENT_WRONG_TYPE`, `SIZE_LIMIT`, `AIA_WRONG_CERT`) | Guided | The repair is a file on a web server: no file is ever copied to another computer (FX-63). |
| Offline root CRL (`OFFLINE_ROOT_CRL_*`) | Guided | Needs the offline root and a manual ceremony. Publishing a CRL file the user supplies to AD is a later Button candidate. |
| AIA or CDP over LDAP only (`CDP_LDAP_ONLY`, `CONFIG_RISK`) | Guided | A design change: a web location, the CA's extension list, a CA restart, and only new certificates carry it. |
| URL order or none working (`RETRIEVAL_ORDER`), `RETRIEVAL_FAIL`, `HTTP_REDIRECT`, `HTTP_400`, `HTTP_401_403`, `HTTP_500`, `HTTP_OTHER` on AIA/CDP/OCSP addresses | Guided | Web server or CA extension configuration; several valid repairs. |
| OCSP responder nothing names (`OCSP_UNUSED`), `OCSP_ENDPOINT_FAIL` | Guided | Two opposite repairs (configure it, or remove the role): a decision, and the role change is not reversible by this tool. |
| `SIGNATURE_INVALID`, `CHAIN_INVALID`, `CHAIN_PARTIAL`, `CHAIN_UNTRUSTED_ROOT` | Guided | The cause is a wrong or missing certificate somewhere; the product shows which, a person decides. |

### 7.3 CA certificates and AD containers

| Family | Class | Reason |
|---|---|---|
| Authentication CA missing from NTAuth (`NTAUTH_MISSING`) | **Button** | The certificate is read from the CA itself and matches Enrollment Services; adding one value is reversible. Medium risk: it extends sign-in trust (to a CA the forest already runs). |
| CA certificate generation missing from AIA or Certification Authorities, object exists (`AD_CA_CERT_NOT_PUBLISHED`) | **Button** | One value added to an existing object, from the CA's own certificate list. Missing object: Guided (creating objects is not in version 1). |
| Leftover generation in NTAuth that the CA does not list (`NTAUTH_AIA_MISMATCH`) | **Button** (High risk, typed) | Deterministic only when the CA was read in this run and does not list the certificate; removing one value is reversible. Whether certificates of the old key are still in use cannot be known: High risk. |
| Enrollment Services object lacks a CA certificate (`ENROLLMENT_OBJECT_CERT_MISMATCH`) | Guided (Button later) | Same mechanism as AIA; rarer; build after the first eight. |
| Published template name with no template object (`TEMPLATE_OBJECT_MISSING`, `TEMPLATE_LIST_MISMATCH`) | **Button** | The name points at nothing; removing it from the CA's template list is one reversible attribute value. Low risk. |
| `TEMPLATE_UNPUBLISHED`, `CA_GENERATION_UNKNOWN`, `NO_ENTERPRISE_CA`, `NOT_CONFIGURED`, `NOT_DISCOVERED`, `EXPECTED_OFFLINE` | No fix | Information; nothing is wrong, or nothing exists to repair. |
| CA certificate expired, expiring or weak (`CA_CERT_EXPIRED`, `CA_CERT_EXPIRING`, `CA_CERT_WEAK`) | Guided | CA renewal is a key ceremony: never a button (FX-60). |
| KRA (`KRA_EMPTY`, `KRA_EXPIRED`, `KRA_PARTIAL`), `OID_LINK_BROKEN` | Guided | Key archival and policy links: rare, sensitive, decisions needed. |

### 7.4 Templates and CA security (ESC patterns)

| Family | Class | Reason |
|---|---|---|
| ESC1, ESC2, ESC3, ESC9, ESC13, ESC15 (template settings) | Guided | A template finding is at most `Referenced` (effective access is not computed), so FX-20a is not met; and each has several valid repairs (remove the flag, require approval, narrow enrollment). A containment button ("unpublish this template") is OD-7. |
| ESC4 (template permissions), ESC5, ESC7 (CA permissions) | Guided | Security descriptor changes: never a wholesale write (FX-62), and whom to remove is a decision. |
| ESC6, ESC11 (CA flags), ESC16 | Guided now; **Button** later | Not read by the engine today ("beyond this tool"). Once read on the CA host, clearing one flag is deterministic and reversible, but it needs a CA service restart. |
| ESC8 (Web Enrollment or CES signs in over HTTP / without Extended Protection) | Guided | IIS configuration (OD-5); can break clients that still use HTTP. |
| ESC10, ESC12, ESC14 | No fix | Not checked by this tool. |

### 7.5 Services and web

| Family | Class | Reason |
|---|---|---|
| NDES answers a server error (`SERVICE_FAILING`, `NDES_SERVER_ERROR`) | Guided | Several causes, on another host. When the cause is "its CA is not running", the finding links to the CA's fix. |
| `NDES_RA_EXPIRED`, `NDES_RA_TEMPLATE_MISSING`, `NDES_RA_TEMPLATE_UNPUBLISHED`, `NDES_ADMIN_OPEN` | Guided | Certificates and keys, template publication decisions, IIS authentication. |
| `NDES_NOT_DISCOVERED`, `NDES_CANDIDATE_UNCONFIRMED`, `INTUNE_*`, `CEP_NOT_CONFIGURED`, `CES_NOT_PUBLISHED`, `CES_CEP_CANDIDATES_SILENT`, `CES_CEP_NOT_A_SERVICE`, `WEB_ENROLLMENT_NOT_FOUND` | No fix | Nothing found is not a fault. |
| `CES_CEP_ENDPOINT_FAIL`, `WEB_ENROLLMENT_UNUSABLE` | Guided | IIS, application pools, certificates, or removing a role. |
| TLS (`TLS_HANDSHAKE_FAIL`, `TLS_UNTRUSTED_ROOT`, `TLS_PARTIAL_CHAIN`, `TLS_NAME_MISMATCH`, `TLS_NAME_ALIAS`) | Guided | The repair is a new or other certificate: never a button. |

### 7.6 DNS, network, this computer

| Family | Class | Reason |
|---|---|---|
| `DNS_FAIL`, `SAN_NO_DNS`, `CNAME_DANGLING`, `PTR_MISSING`, `PTR_SHORT_NAME`, `PTR_OTHER_HOST` | Guided | DNS usually has another owner, and which name should exist is a decision (OD-6). |
| `TCP_FAIL`, `TIMEOUT`, `HTTP_404` on a host | No fix / Guided | A host or firewall outside this product's reach. |
| `LOCAL_STORE_MISSING`, `LOCAL_CERT_CHAIN` | Guided | Changing a trust store is High risk; the normal repair is a policy refresh. |
| `LOCAL_CERT_EXPIRING`, `OBJECT_EXPIRED` / `OBJECT_EXPIRING` (end-entity), `ENROLLMENT_FAIL` | Guided | Enrollment creates keys: never a button. |

### 7.7 The first eight to build

Ranked by value (how often it is the real outage, how much it unblocks) and safety (risk, reversibility, no restart).

| # | Fix | Addresses | Mechanism | Risk | Undo | Restart | Why this rank |
|---|---|---|---|---|---|---|---|
| 1 | Start Certificate Services when it is stopped | CA does not answer; overdue CRL; NDES failing behind it | Service control (start) | Low | Full | None | The real outage in the lab; one action cleared three findings' cause; no setting changes. |
| 2 | Remove a published template name that has no template object | `TEMPLATE_OBJECT_MISSING` | AD, one value | Low | Full | None | Safest AD write there is: the name points at nothing. Proves the AD mechanism. |
| 3 | Write the CA's own current CRL into its AD location | `PUBLICATION_FAIL` / stale AD copy | AD, one attribute | Low | Full | None | Clients fail when the AD copy runs out; both CRLs are verified in the run. |
| 4 | Add a missing CA certificate generation to the CA's AIA object | `AD_CA_CERT_NOT_PUBLISHED` | AD, one value | Low | Full | None | Chain building fails without it; additive. |
| 5 | Add an authentication CA's certificate to NTAuth | `NTAUTH_MISSING` | AD, one value | Medium | Full | None | Smart card and certificate sign-in fail without it; additive, forest-wide. |
| 6 | Add Authenticated Users to "Certificate Service DCOM Access" (window on the CA host) | `RPC_ACCESS_DENIED`, cause confirmed by reading the group | Local group | Medium | Full | Possibly a CA service restart (to be measured in the lab) | The best-known enrollment outage after a rebuild; Microsoft default. |
| 7 | Ask a running CA to publish a new CRL now | CRL expired or overdue, CA running | CA admin COM | Medium | Partial | None | Classic first aid; needs OD-3 and the CA management component. |
| 8 | Remove a leftover CA certificate from NTAuth | `NTAUTH_AIA_MISMATCH`, CA read and does not list it | AD, one value | High (typed) | Full | None | Closes a real trust leftover; last because a wrong removal breaks sign-in. |

## 8. What the investigation of the real lab faults means for this design

(Details: `docs/SCENARIOS.md` §2.)

- One stopped service explained three findings. A fix must say which other findings it is expected to clear, and verify must re-run
  those checks too.
- The product called that stopped service "this account was refused". **A button must never be offered from a ranked cause**: FX-20a
  and the precheck exist for exactly this.
- Five of the nine real faults need IIS, DNS or a new certificate: guided only. Guided steps therefore need the same care as buttons.
- Admin rights made one more CA readable and nothing else. Fix prechecks will read state the scan cannot (service state, group
  members). That state belongs in the fix evidence, not in the scan result.

## 9. Owner decisions (answered 2026-11-29)

**Owner's answer, 2026-11-29: the recommendation of every decision OD-1 to OD-11 below is accepted for version 1.** One addition: the
fix types that are guided-only in version 1 (IIS, OD-5; DNS, OD-6) may be promoted to buttons later, **one at a time, each only after
it has been proven in the lab**. A promotion is a new owner decision per fix type and still obeys D4 (in-box only; anything that is not
in-box is listed as a new open decision, not adopted). Until then the tables in sections 4 and 7 stand as written.

| Id | Decision | Recommendation (one line): **accepted for version 1** |
|---|---|---|
| OD-1 | Does the `certutil` ban also hold inside the Remediation module? | Keep the ban in code for version 1 (option C: `certutil` only as text in guided steps); revisit single verbs when a proven fix has no in-box API. |
| OD-2 | May a fix act on another host (service start through the Service Control Manager, CA admin COM), or only on the computer the window runs on plus AD? | AD plus the local computer, with one remote exception: starting an existing PKI service; everything else "run the window on that host". |
| OD-3 | Is "publish a new CRL now" an acceptable button although the CRL number cannot be put back? | Yes, as Medium risk with "Undo: partial" said in the review; it is additive and the standard first aid. |
| OD-4 | Should Fix mode also write an event to the Windows event log (for a SIEM)? | Not in version 1: registering an event source is an install-like change; the journal and change record are enough to start. |
| OD-5 | IIS fixes: allow the IIS management library (a new `Add-Type -AssemblyName` exception, on IIS hosts only) or stay guided? | Stay guided in version 1; decide after the first eight are proven. |
| OD-6 | DNS fixes: allow remote management calls to the DNS server, or stay guided? | Stay guided: DNS has another owner in most enterprises. |
| OD-7 | A containment button for template risks ("unpublish this template from the CA") although template findings are only `Referenced`? | Not in the first eight; reconsider once effective access is computed or as an explicit "containment" class with its own wording. |
| OD-8 | A queue for several Low-risk fixes (each still reviewed and confirmed)? | No: one at a time in version 1. |
| OD-9 | Where does the change journal live when the window runs from a read-only share or on several admin workstations? | Keep `out\fix\` beside the run output for version 1; a central location is a later option, never a requirement. |
| OD-10 | Who performs the independent audit that removes the Experimental label, and against which checklist? | A fresh session that did not write the module, using the AUDIT-5 method plus a review of every mechanism wrapper. |
| OD-11 | The rule "the scan result is never changed by Fix mode" means admin-only evidence (service state, group members) is shown only in the fix. Should the scan engine itself read service state when it has the rights? | Yes, as a separate engine work item (read-only, bounded to CA hosts), because it also repairs the wrong "refused" diagnosis. |

## 10. What Lab Batch 1A taught the fix candidates (2026-11-29)

Five repairs were made **by hand** with ordinary admin tools in an approved batch (`docs/SCENARIOS.md` §3.0; steps and evidence in
`docs/REMEDIATION-PLAYBOOK.md`, RP-01 to RP-05). No product code ran a fix, and no rollback was run, so no candidate has its lab proof
yet. What the hand repairs showed:

| Candidate | Exercised how | What was learned |
|---|---|---|
| Fix 1: start Certificate Services | `Start-Service` on the CA host | A plain start was enough and changed no setting. The precheck evidence exists and is exact: state Stopped, service exit code `0x80092013`. After the start the CA answered at once, published its overdue delta CRL within 16 seconds, and NDES recovered with no action on its host. So "expected to clear" for this fix is: the CA read (for every account), the dependent NDES failure, the overdue delta CRL. Verify should wait about 20 seconds and then re-run the CA read **and** the NDES probe. The base CRL was not republished (not due): that is fix 7, not a side effect of fix 1. The service's recovery actions do not cover a failed start, so the fix is needed again after every cold start until the cause is removed: the review should say so and point to the hardening (delayed start, HTTP CDP). |
| Fix 7: publish a new CRL now | `certutil -CRL` on the CA host | Base and delta appeared in AD within seconds; the CRL number moved on by one (the "Undo: partial" of OD-3). The product path (CA admin COM) was **not** exercised. |
| Fix 8: remove a leftover CA certificate from NTAuth | `System.DirectoryServices`: one value removed, `CommitChanges` (the proposed mechanism itself) | The mechanism works as designed with Enterprise Admins rights, and a fresh bind shows the result at once. The backup that matters is the certificate itself (one file); the undo is "add that value again". Two lessons for the code: (1) select the value by comparing **whole values by thumbprint and counting values explicitly**; a PowerShell pipeline unwraps a single byte array, and a guard that counted "matches" counted bytes and stopped (safely) before the change; the fake must hold several binary values to catch this. (2) The precheck condition "the CA was read in this run and does not list the certificate" was only true **after** fix 1; the eligibility text for this fix must say "first make the CA readable". The engine's own lifecycle label is not usable as the precheck (it said "Unknown" at that moment, PD-10). |
| Neighbour of fix 6: machine-wide DCOM limits (class Guided) | `certutil -setreg SetupStatus -SETUP_DCOM_SECURITY_UPDATED_FLAG`, then a CA service restart, on the CA host | Microsoft's flag method repaired both limits; the dialog method was not needed. Measured restart impact: the CA service only, no host restart; a normal user could read the CA on the next run a minute later. The cause has two halves that the precheck of any future fix must read together: the group's entry is missing from the limits **and** the setup flag is set. The group was correct the whole time, so fix 6 (add the member) would have been offered for the wrong cause if it relied on the ranked cause: FX-20a holds. It stays Guided in version 1: a Tier 0 host, a service restart, and the documented step is a `certutil` line (OD-1, option C: text only). A later button would be "local on the CA host" (mechanism: CA configuration, b). |
| DNS (guided, OD-6): reverse zone, PTR records, alias | DNS server cmdlets on the DNS server | Additive, immediate, undone by one command each; one zone cleared five findings, one alias cleared two. Good first candidates for the owner's "promote later, one at a time" addition, but no in-box mechanism without remote management is known yet: that stays an open point of the promotion decision. |

Also learned for the design:
- **Order matters.** Fix 1 changed what three other findings looked like (one new wrong warning, two new correct ones). After a fix
  the window must ask for a new run before it offers the next fix (FX-13 already ties fixes to the run on show).
- **Guided steps need the "confirm" that separates neighbours.** For the refused root CA the separating check was "compare the two
  limit values with a healthy CA host and read the setup flag", not the events the knowledge base names (PD-12).
- **The standard-user check has a trap.** On a computer where the standard account is a local administrator, a scheduled task with a
  stored password ran with the full administrator token (`IsAdmin` true) although "highest privileges" was off; only the account's own
  interactive, non-elevated session gave `IsAdmin` false. The owner's verification (test strategy, item 7) must read `IsAdmin` from the run.
