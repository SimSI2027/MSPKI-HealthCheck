# Fix mode (remediation): design

Status: **design; the owner's decisions OD-1 to OD-11 are answered (2026-11-29, section 9)**. Written by session DESIGN-1; lessons of
Lab Batch 1A in section 10. No product code exists yet. **Section 12 (FINISH-1, 2026-12-05) is the rule for "Copy fix script" today:
a script is offered only for a cause the run confirmed (owner decisions D22 to D27). Where section 11 or an earlier section says
"offerable" for a topic, section 12 decides whether anything is offered.** Requirements: `docs/REQUIREMENTS.md` §10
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
| `CA_NAME_NOT_ON_HOST`, `STALE_DC_OBJECT`, `STALE_REFERENCE`, `STALE_URL_REFERENCE`, `CA_LEFTOVER_ROOT` (BUILD-3 F4: `STALE_CA_OBJECT` and `CA_LEFTOVER_AIA/CDP/KRA/NTAUTH` of a CA whose host is gone now have owner-run clean-up scripts that refuse a CA that answers; the product itself still never deletes) | Guided | The repair is deleting AD objects; the product never deletes and never recommends deletion (REQUIREMENTS §5.4, §5.9). |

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

## 11. Coverage of the fix catalog (FIX-4, 2026-12-01)

Every diagnosis topic the product can attach to a finding (`src/Knowledge/Diagnosis.Topics.*.psd1`), against what a user gets for it.
**Offerable fix script**: a catalog entry that is offered ("Copy fix script", REQUIREMENTS FS-06), mapped to this topic by a finding the
product really emitted in the lab (`tests/fixtures/fix-findings.json`). **Guided steps only**: the topic's "Probable causes and next
steps" in the knowledge base (every topic has them), with why a script would be too risky. **Nothing yet**: a safe script is possible
but not built and proven. **Nothing to repair**: not a fault, a limit of the computer or of the tool, or a right of the running account.
`tests/Fix4.Coverage.Tests.ps1` keeps this table equal to the knowledge base and the catalog.

Before FIX-4 (session start): 16 of the 23 catalog entries had a mapping rule, none was proven against a recorded finding, and the matcher offered every mapped entry; there was no "offerable" definition. After Part B (all 24 tested scripts re-proven, RP-25 written): offerable fix script 29, guided steps only 70, nothing yet 11, nothing to repair 33. Part C2 added RP-26 (ESC16) and proved RP-03 for a missing publication alias (DNS_NO_ANSWER); RP-27 was tested and disproven.

Counts: 190 topics; offerable fix script 28; guided steps only 110; nothing yet 11; nothing to repair 41. (LAB-7, 2026-12-24: one guided topic, `ROOT_CRL_DEPENDENCE`, for a root whose CRL lasts only days while CAs are under it.) (LAB-7, 2026-12-23, owner decision D107: RP-37 and RP-41 Offerable after one directory cycle together, so `STALE_CA_OBJECT` and `CA_LEFTOVER_NTAUTH` moved from guided to offerable; two guided topics, `PKI_HOST_SILENT` for a CA server that answers on no port and `NO_ADDRESS_WORKS` for an address list in which nothing worked.) (FIX-4C, 2026-12-14: two topics for the new owner check of NTAuth, CHECK-4B C4B-08: `NTAUTH_CA_GONE` guided, `NTAUTH_OWNER_NOT_CHECKED` nothing to repair.) (NIGHT-5, 2026-12-13: two topics of the weak-today check, `WEAK_TODAY_CRYPTO` (D81) and `CA_SIGNING_HASH_NOT_READ` (D83).) (NIGHT-5, 2026-12-13: one topic for a new result, `LOCAL_ROOT_SETTINGS_NOT_READ` (D84).) (NIGHT-2, 2026-12-09: RP-39 was under revision for F15-3 (it removed only the CDP object of key index 0); it now removes every CDP object of the CA in the host container and is Offerable again after a ghost-CA cycle with several CDP objects, so `CA_LEFTOVER_CDP` is offerable again.) (FIX-15, 2026-12-09: two guided topics for new results, `CA_CERT_LOOKALIKE` (D59) and `CA_AUDIT_PARTLY_CHECKED` (D62).) (FIX-12, 2026-12-08, owner decision D44: RP-38, RP-39 and RP-40 Offerable after one ghost-CA cycle each, so `CA_LEFTOVER_AIA`, `CA_LEFTOVER_CDP` and `CA_LEFTOVER_KRA` moved from guided to offerable; RP-03, RP-21 and RP-22 were under revision during the session and are Offerable again after their live cycles.) (LAB-5, 2026-12-06: four guided topics for the watch-list, `WATCHED_*`; RP-17 Offerable after a passed live cycle on the NDES's own CA, so `NDES_TEMPLATE_UNPUBLISHED` moved from nothing yet to offerable.) (FIX-8, 2026-12-06, owner decision D33: entries whose script text changed returned to Offerable only after a passed live cycle; RP-16, RP-18, RP-26, RP-35 and RP-36 did, so `ESC16`, `OCSP_ERROR_STATUS`, `LOCAL_CERT_TEMPLATE_UNPUBLISHED` and `CA_KBR_FLAG_MISSING` are offerable rows and `ESC8` names RP-16; RP-02, RP-14, RP-15 and RP-17 had no passed live cycle and are under revision, so `REVERSE_ZONE_MISSING`, the seven template patterns of RP-14, `NDES_SERVER_ERROR`, `NDES_UNREACHABLE` and `NDES_RA_TEMPLATE_UNPUBLISHED` are guided.) (FIX-7, 2026-12-06, owner decision D29 after VERIFY-1: RP-07, RP-08, RP-09, RP-11, RP-22 and RP-34 became Offerable, so `ESC6`, `ESC7`, `ESC11`, `ESC8` and `AD_CA_CERT_NOT_PUBLISHED` are offerable rows again; `HTTP_NOT_FOUND` names RP-22 too.) (FIX-7, V1-10: these count topics, the rows of this table; section 12.8 counts catalog entries. A row is "offerable" when at least one of its entries is in the state Offerable; whether the window offers it on a finding depends on whether the run confirmed the cause, section 12.8.) (FIX-6, 2026-12-06: six topics added for new checks and for checks that could not be made. FINISH-1, 2026-12-05, owner decisions D23 and D26: a row is "offerable" only when at least one of its entries is in the state Offerable; 21 rows whose scripts are under revision or withdrawn became guided, and a mixed row names only its offerable entry. An offerable entry is offered on a finding only when the run confirmed the cause it repairs (section 12); seven causes cannot be confirmed yet (section 12.8, `docs/ROADMAP.md`), so their rows are offerable in the catalog and guided on screen until the engine records the evidence.)

Before FINISH-1: 160 topics; offerable fix script 45; guided steps only 70; nothing yet 11; nothing to repair 34. (BUILD-4 E4: RP-43 made `NETWORK_TIMEOUT` offerable for a local firewall block; the new topic `CA_NOT_CERT_PUBLISHER` is offerable with RP-42; the new topic `CES_ACCOUNT_NO_CA_READ` (C3-18) has nothing yet; the new topic `NDES_CA_NO_ANSWER` (B4-13) is guided.)

BUILD-3 (2026-12-01 to 2026-12-02): 144 -> 157 topics and 32 -> 43 offerable: RP-28 to RP-36 for the enrolment web services (Part D) and RP-37 to RP-41 for the leftovers of a retired CA (Part F4), each proven in the lab; `CA_LEFTOVER_ROOT` stays guided (removing a trusted root is the last, attended step).

| Topic | Coverage | Fix scripts, or why |
|---|---|---|
| `AD_CA_CERT_NOT_PUBLISHED` | Offerable fix script | RP-11 |
| `CA_AUDIT_OFF` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-06 under revision, A6B-11, A6B-12) |
| `CA_SERVICE_STOPPED` | Offerable fix script | RP-01 |
| `CRL_STALE` | Offerable fix script | RP-13 (For a stale copy in Active Directory, when the run read both CRLs; other causes are guided.) |
| `DNS_NO_ANSWER` | Offerable fix script | RP-03 (For a missing alias of a CRL or CA certificate address; a host that is really gone is guided.) |
| `ESC1` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `ESC11` | Offerable fix script | RP-08 |
| `ESC13` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `ESC15` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `ESC16` | Offerable fix script | RP-26 |
| `ESC2` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `ESC3` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `ESC4` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `ESC6` | Offerable fix script | RP-07 |
| `ESC7` | Offerable fix script | RP-09 |
| `ESC8` | Offerable fix script | RP-16, RP-34 (For the enrollment web services (CES and CEP) and Web Enrollment (/certsrv) reachable over HTTP or without Extended Protection.) |
| `ESC9` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-14 under revision, FIX-8: docs/FIX-8.md) |
| `HTTP_CONTENT_LABEL` | Offerable fix script | RP-21 |
| `HTTP_NOT_FOUND` | Offerable fix script | RP-20, RP-22 (For a CRL file missing from the web folder, or a delta CRL that IIS refuses because double escaping is off; a missing CA certificate file is guided.) |
| `NDES_RA_TEMPLATE_UNPUBLISHED` | Guided steps only | A proven script fits, but this finding cannot confirm the cause it repairs: it does not read which NDES server still needs these templates or which CA it uses; use the guided steps. On the NDES server's own finding (a template it uses that its CA does not publish) the script is offered. (RP-17 is offered on `NDES_TEMPLATE_UNPUBLISHED`, LAB-5) |
| `NDES_TEMPLATE_UNPUBLISHED` | Offerable fix script | RP-17 |
| `NDES_TEMPLATE_MISSING` | Guided steps only | Which template the devices need is a choice that only a person can make; the guided steps say how to set it. |
| `NDES_SERVER_ERROR` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-15 under revision, FIX-8: docs/FIX-8.md) |
| `NDES_UNREACHABLE` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-15 under revision, FIX-8: docs/FIX-8.md) |
| `NTAUTH_AIA_MISMATCH` | Offerable fix script | RP-04 (For a leftover of an earlier installation that the CA itself does not list; a current certificate missing from AIA is guided.) |
| `NTAUTH_MISSING` | Offerable fix script | RP-10 |
| `OCSP_ERROR_STATUS` | Offerable fix script | RP-18 |
| `OCSP_REVOKED_ANSWERED_GOOD` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-25 under revision, A6B-12) |
| `OCSP_UNAVAILABLE` | Offerable fix script | RP-19 |
| `REVERSE_ZONE_MISSING` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-02 under revision, FIX-8: docs/FIX-8.md) |
| `RPC_ACCESS_DENIED` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-05 under revision, A6B-11) |
| `SAN_NO_DNS` | Offerable fix script | RP-03 |
| `TCP_UNREACHABLE` | Offerable fix script | RP-24 (For a stopped web site on the publication server; a firewall or a switched-off host is guided. FIX-7, V1-22, stopped confirming it from a refused port; since FIX-8 (owner decision D31) the engine reads the site state on that host, administrator only, and confirms the cause only when that read saw the site stopped, section 12.8.) |
| `TEMPLATE_OBJECT_MISSING` | Offerable fix script | RP-12 |
| `CA_KBR_FLAG_MISSING` | Offerable fix script | RP-36 |
| `CA_NOT_CERT_PUBLISHER` | Offerable fix script | RP-42 |
| `STALE_CA_OBJECT` | Offerable fix script | RP-37 (Only with positive proof that the CA host no longer exists (its own domain's DNS servers and the directory, never this computer's view), and only after you confirm in words that the CA is retired; never one-click; it goes last. LAB-7: offerable after a directory cycle, owner decision D107.) |
| `CA_HOST_NOT_RESOLVED_HERE` | Guided steps only | The cause is on this computer or in DNS and is not known from here: check name resolution first. Nothing is removed because a name did not resolve. |
| `CA_LEFTOVER_AIA` | Offerable fix script | RP-38 (Only with positive proof that the CA host no longer exists (its own domain's DNS servers and the directory, never this computer's view), and only after you confirm in words that the CA is retired; never one-click. FIX-12: offerable after a ghost-CA cycle, owner decision D44.) |
| `CA_LEFTOVER_CDP` | Offerable fix script | RP-39 (Only with positive proof that the CA host no longer exists (its own domain's DNS servers and the directory, never this computer's view), and only after you confirm in words that the CA is retired; never one-click. It removes every CDP object of the CA in that host container, the earlier keys' too. NIGHT-2: offerable again after a ghost-CA cycle with several CDP objects, ROADMAP F15-3.) |
| `CA_LEFTOVER_KRA` | Offerable fix script | RP-40 (Only with positive proof that the CA host no longer exists (its own domain's DNS servers and the directory, never this computer's view), and only after you confirm in words that the CA is retired; never one-click. FIX-12: offerable after a ghost-CA cycle, owner decision D44.) |
| `CA_LEFTOVER_NTAUTH` | Offerable fix script | RP-41 (Only with positive proof that the CA host no longer exists (its own domain's DNS servers and the directory, never this computer's view), and only after you confirm in words that the CA is retired; never one-click. LAB-7: offerable after a directory cycle, owner decision D107.) |
| `NTAUTH_CA_GONE` | Guided steps only | Removing a CA certificate from NTAuth ends the sign-in trust of everything that CA issued, and it may be there on purpose: the PKI owner decides and does it. (FIX-4C, CHECK-4B C4B-08; no script before the directory session of RP-41) |
| `NTAUTH_OWNER_NOT_CHECKED` | Nothing to repair | A check that could not be made: the Enterprise CAs were not all read. |
| `CES_ACCOUNT_DISABLED` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-31 under revision, A6B-15) |
| `CES_DELEGATION_MISSING` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-30 under revision, A6B-15) |
| `CES_ACCOUNT_NO_CA_READ` | Nothing yet | A script that changes the CA security is possible (read, add one Read entry, write back, recycle the CES pool) but is not built and proven. |
| `CES_SPN_DUPLICATE` | Nothing yet | RP-29 handles a duplicate (-RemoveFrom) but could not be proven: the directory refuses a second owner of an SPN (SPN uniqueness), so the fault could not be injected in the lab. |
| `CES_REFUSES_SIGN_IN` | Guided steps only | The setting of the web folder, or the rule in front of it, may be there on purpose: a person must look which of them refuses. |
| `CES_SPN_MISSING` | Guided steps only | A proven script for this problem is being revised; use the guided steps until it is offered again. (RP-29 under revision, A6B-16) |
| `CRL_EXPIRED` | Nothing yet | For an online CA that runs, "publish a CRL now" (the core of RP-20) is the first aid; not proven for this finding yet. |
| `CRL_EXPIRING` | Nothing yet | As for CRL_EXPIRED: "publish a CRL now" on a running online CA; not proven for this finding yet. |
| `CRL_KIND_SWAPPED` | Guided steps only | The repair is a publication address of the CA or a file on a web server: a person must look first which of the two it is. |
| `CRL_NUMBER_MISMATCH` | Nothing yet | RP-13 writes the CA's own CRL into AD; not proven for this finding yet. |
| `CRL_PUBLICATION_FAIL` | Nothing yet | RP-13 (AD) or RP-23 (share) are the likely repairs; not proven for this finding yet. |
| `CRL_PUBLICATION_OVERDUE` | Nothing yet | Usually the CA service is stopped (RP-01 starts it and the CA publishes); not proven for this finding yet (it needs the CA to stay down past a publication time). |
| `ENROLLMENT_OBJECT_CERT_MISMATCH` | Nothing yet | The same mechanism as RP-11 on the Enrollment Services object; not built yet. |
| `LOCAL_CERT_TEMPLATE_UNPUBLISHED` | Offerable fix script | RP-35 |
| `LOCAL_STORE_MISSING` | Nothing yet | Tested in FIX-4 and not proven: certutil -pulse did not bring back a certificate removed from this computer's store while the AD object was unchanged (Windows downloads only changes); a safe, proven repair is still to find. |
| `PTR_MISSING` | Nothing yet | Adding a PTR record in an existing zone is safe and additive; not built yet (RP-02 creates a missing zone only). |
| `PTR_OTHER_HOST` | Nothing yet | Correcting a PTR record from the host's own A record is deterministic; not built yet. |
| `AIA_WRONG_CERT` | Guided steps only | Which certificate belongs there is a decision; files are never copied between servers. |
| `CES_DELEGATION_UNCONSTRAINED` | Guided steps only | Changing the kind of delegation needs a test enrolment and a decision about which services stay. |
| `CA_CERT_EXPIRED` | Guided steps only | CA renewal is a key ceremony: never a script. |
| `CA_CERT_EXPIRING` | Guided steps only | CA renewal is a key ceremony: never a script. |
| `CA_CERT_WEAK` | Guided steps only | A new key is a ceremony and a hierarchy decision. |
| `CA_CERT_LOOKALIKE` | Guided steps only | A certificate that only copies a CA's subject: the leftover's own NTAuth or AIA finding carries any removal script; this topic explains that it is not the CA's. |
| `CA_NAME_NOT_ON_HOST` | Guided steps only | The repair is changing or deleting AD objects; the product never deletes and never recommends deletion. |
| `CA_SERVICE_PAUSED` | Guided steps only | One command on the CA host puts it back; who paused it, and why, must be asked first. |
| `CA_REQUEST_HANDLING` | Guided steps only | Some CAs hold or refuse requests on purpose: whether this one should is a decision. |
| `TEMPLATE_NOBODY_ENROLLS` | Guided steps only | Who may enroll, or whether the template is still needed, is a decision. |
| `NAME_DEAD_ADDRESS` | Guided steps only | Which address is out of use is known only to the owner of the servers; the product never deletes a DNS record. |
| `CA_REFUSES_REQUESTS` | Guided steps only | A setting or a permission of the CA that somebody may have chosen: who may enroll here is a decision. |
| `CA_NO_ANSWER` | Guided steps only | The cause is not known from here (service, firewall or host); a person must look on the CA host first. |
| `CA_NO_HOSTNAME` | Guided steps only | An AD object without its host name: which host is meant is a decision. |
| `CA_NO_TEMPLATES` | Guided steps only | Which templates a CA should publish is a decision. |
| `CDP_LDAP_ONLY` | Guided steps only | A design change (a web location, the CA's extension list, a CA restart) that applies only to new certificates. |
| `CES_CEP_ENDPOINT_FAIL` | Offerable fix script | RP-28 (For a stopped CES/CEP application pool or web site (HTTP 503, or no connection on TCP 443); other causes are guided.) |
| `CHAIN_INVALID` | Guided steps only | A wrong or missing certificate somewhere: the product shows which, a person decides. |
| `CHAIN_PARTIAL` | Guided steps only | A missing CA certificate: the product shows which, a person decides. |
| `CHAIN_UNTRUSTED_ROOT` | Guided steps only | Trusting a root is High risk: a decision. |
| `CLOCK_SKEW` | Guided steps only | Which clock is wrong, and the time hierarchy, need a person. |
| `CNAME_DANGLING` | Guided steps only | An alias whose target is gone: retarget or delete is a decision. |
| `CONFIG_MISMATCH` | Guided steps only | The generic mismatch note; the specific topics carry the repairs. |
| `CONFIG_RISK` | Guided steps only | The generic risk note; the specific topics carry the repairs. |
| `CONTENT_MISMATCH` | Guided steps only | Which file is the right one is a decision; a script must never copy files between servers (FX-63). |
| `CONTENT_WRONG_TYPE` | Guided steps only | The file at the address is not what it should be (for example an HTML page): a person must put the right file there. |
| `DC_NOT_FOUND` | Guided steps only | A directory or network outage outside the PKI. |
| `DIRECTORY_ERROR` | Guided steps only | A directory error outside the PKI. |
| `DIRECTORY_UNAVAILABLE` | Guided steps only | A directory outage outside the PKI. |
| `ENROLLMENT_FAIL` | Guided steps only | Enrollment creates keys: never a script. |
| `ESC10` | Guided steps only | Certificate mapping settings on the domain controllers: outside the PKI and not read by this tool. |
| `ESC12` | Guided steps only | A hardware key store on the CA host: outside this tool. |
| `ESC14` | Guided steps only | Explicit certificate mappings on accounts: an identity decision. |
| `ESC5` | Guided steps only | Permissions on PKI containers in AD: whom to remove is a decision; never a wholesale write. |
| `HTTP_AUTH_REFUSED` | Guided steps only | IIS authentication settings: removing sign-in from an address can expose it; a decision. |
| `HTTP_BAD_REQUEST` | Guided steps only | Several IIS causes; needs a person. |
| `HTTP_OTHER` | Guided steps only | An unexpected answer; needs a person. |
| `HTTP_REDIRECT` | Guided steps only | A redirect is a web server design decision. |
| `HTTP_SERVER_ERROR` | Guided steps only | Several causes on another host (often a service behind IIS). |
| `KRA_EMPTY` | Guided steps only | Key archival is a sensitive decision. |
| `KRA_EXPIRED` | Guided steps only | KRA certificates hold keys: renewal is never a script. |
| `KRA_PARTIAL` | Guided steps only | Key archival is a sensitive decision. |
| `LOCAL_CERT_CHAIN` | Guided steps only | A trust or chain problem on this computer: a policy refresh or a person. |
| `LOCAL_CERT_EXPIRING` | Guided steps only | Renewal creates keys: never a script. |
| `NDES_NO_SCEP_ANSWER` | Guided steps only | The cause lies between the NDES server and its CA, or in the NDES application: a person must look on the NDES server first. |
| `NDES_CA_NO_ANSWER` | Guided steps only | The fix is the CA's (its own finding offers the script); NDES needs no change. |
| `NDES_ADMIN_OPEN` | Guided steps only | IIS authentication of the NDES admin page: a security setting a person must choose. |
| `NDES_RA_EXPIRED` | Guided steps only | RA certificates hold keys: renewal is never a script. |
| `NDES_RA_TEMPLATE_MISSING` | Guided steps only | Creating templates is a design decision. |
| `NETWORK_PATH_FAIL` | Guided steps only | A network path outside the PKI. |
| `NETWORK_TIMEOUT` | Guided steps only | The cause is not known from here (a firewall on the host, a firewall on the network or a switched-off host); a person must look first. (RP-43 under revision, A6B-09) |
| `OBJECT_EXPIRED` | Guided steps only | Renewal creates keys: never a script. |
| `OBJECT_EXPIRING` | Guided steps only | Renewal creates keys: never a script. |
| `OCSP_ANSWER_REJECTED` | Guided steps only | The signing certificate is renewed or the revocation configuration repaired in Online Responder Management on the responder host: steps, no script yet. |
| `OCSP_ENDPOINT_FAIL` | Guided steps only | Several causes on the responder host. |
| `OCSP_UNUSED` | Guided steps only | Two opposite repairs (configure it, or remove the role): a decision. |
| `OFFLINE_ROOT_CRL_EXPIRED` | Guided steps only | Needs the offline root and a manual ceremony. |
| `OFFLINE_ROOT_CRL_EXPIRING` | Guided steps only | Needs the offline root and a manual ceremony. |
| `OFFLINE_ROOT_CRL_SHORT` | Guided steps only | A CRL period decision on the offline root. |
| `OFFLINE_ROOT_CRL_UNKNOWN` | Guided steps only | The offline root's CRL must be found and published by a person. |
| `ROOT_CRL_DEPENDENCE` | Guided steps only | The CRL period of a root CA is a decision of the PKI owner, made on the root. |
| `OID_LINK_BROKEN` | Guided steps only | Issuance-policy links to groups are an identity decision. |
| `PTR_SHORT_NAME` | Guided steps only | A short-name PTR usually comes from another DNS source (WINS, a static record): a person checks which. |
| `PUBLICATION_FAIL` | Guided steps only | The generic publication note; the specific topics carry the repairs. |
| `RETRIEVAL_FAIL` | Guided steps only | No address works: the repair depends on which address should work. |
| `NO_ADDRESS_WORKS` | Guided steps only | The finding of each failing address carries its own repair; this one goes away with it. |
| `PKI_HOST_SILENT` | Guided steps only | A server that does not answer must be looked at where it stands; nothing can be repaired from here. |
| `RETRIEVAL_ORDER` | Guided steps only | The order is in the CA's extension list and applies only to new certificates: a design change. |
| `RPC_NO_ANSWER` | Guided steps only | Dynamic RPC ports or a firewall between the hosts: owned by the network or server team. |
| `SIGNATURE_INVALID` | Guided steps only | A wrong file or a wrong key: a person must find which. |
| `SIZE_LIMIT` | Guided steps only | A large CRL is a revocation or partitioning decision. |
| `CA_LEFTOVER_ROOT` | Guided steps only | Removing a trusted root changes the trust of every computer of the forest; it is the last, attended step of retiring a hierarchy. |
| `STALE_DC_OBJECT` | Guided steps only | Server objects of the Configuration partition belong to the directory team; deletion is never automated. |
| `STALE_REFERENCE` | Guided steps only | Removing a reference changes CA, policy or template settings: which reference is still needed is a decision. |
| `STALE_URL_REFERENCE` | Guided steps only | A URL in a CA extension changes only for new certificates; editing the list is a design decision. |
| `TEMPLATE_LIST_MISMATCH` | Guided steps only | Which list is right (AD or the CA) is a decision. |
| `TLS_CLOSED_BY_SERVER` | Guided steps only | The repair is a certificate or binding: never a script (keys are involved). |
| `TLS_HANDSHAKE` | Guided steps only | The repair is a certificate or binding: never a script (keys are involved). |
| `TLS_NAME` | Guided steps only | The repair is a new certificate: never a script. |
| `TLS_NAME_ALIAS` | Guided steps only | The repair is a new certificate or an alias decision. |
| `TLS_PARTIAL` | Guided steps only | The repair is publishing a CA certificate or fixing a chain: a person checks which. |
| `TLS_UNTRUSTED` | Guided steps only | Changing trust is High risk; the normal repair is a policy refresh or the right root. |
| `WATCHED_CERT_EXPIRY` | Guided steps only | The repair is a new certificate on a device you listed (keys are involved): never a script. |
| `WATCHED_CERT_UNTRUSTED` | Guided steps only | The repair is another certificate on the device or a trust decision: never a script. |
| `WATCHED_CERT_NAME` | Guided steps only | The repair is a new certificate with the right names, or a DNS decision. |
| `WATCHED_ADDRESS_UNREADABLE` | Guided steps only | The cause is the address or the network path; a person checks which first. |
| `WEB_ENROLLMENT_UNUSABLE` | Guided steps only | Usually the HTTPS certificate or binding: never a script. |
| `CA_AUDIT_NOT_READ` | Nothing to repair | A value that could not be read; the check was not made. |
| `CA_AUDIT_PARTLY_CHECKED` | Guided steps only | The half not read is the Windows audit policy, a Group Policy setting of the CA host: the guided steps say how to read it and turn it on; never a script. |
| `CA_COM_CLASS_MISSING` | Nothing to repair | A component missing on the computer that runs the check. |
| `CERT_PUBLISHERS_NOT_CHECKED` | Nothing to repair | A check that could not be made: the CA's computer account was not found. |
| `NDES_TEMPLATES_NOT_READ` | Nothing to repair | A read of the NDES server that could not be made. |
| `SAN_NAME_OUTSIDE_FOREST` | Nothing to repair | A name of another forest or partner that resolves only there; not a fault in this forest (FIX-6, A6A-17). |
| `CA_DB_NOT_READ` | Nothing to repair | An optional read that was not made. |
| `CA_GENERATION_UNKNOWN` | Nothing to repair | A note that the generation could not be told apart; nothing is broken. |
| `CA_SETTINGS_NEEDS_RIGHTS` | Nothing to repair | The running account lacks the rights; run the check as an administrator of the CA host. |
| `WEAK_TODAY_CRYPTO` | Guided steps only | The change is a design choice: renewing a CA with a new key, its signing hash, or the key size a template asks for. Each needs a plan and a test with the devices that use the certificates. |
| `CA_SIGNING_HASH_NOT_READ` | Nothing to repair | The CA or its CRL was not read; the reason has its own finding. |
| `LOCAL_ROOT_SETTINGS_NOT_READ` | Nothing to repair | The account is not a local Administrator of this computer; run the check there as one. |
| `CA_SETTINGS_NOT_READ` | Nothing to repair | An optional read that failed; the reason is in the finding. |
| `CA_URLS_NOT_JUDGED` | Nothing to repair | A consequence of another finding (the CA was not read); fix that one. |
| `CEP_NOT_CONFIGURED` | Nothing to repair | Nothing configured is not a fault. |
| `CES_CEP_CANDIDATES_SILENT` | Nothing to repair | Nothing found is not a fault. |
| `CES_CEP_NOT_A_SERVICE` | Nothing to repair | Nothing found is not a fault. |
| `CES_CEP_SIGNIN_EXPECTED` | Nothing to repair | The normal answer of a working Kerberos or client-certificate endpoint. |
| `CES_CEP_SIGNIN_REQUIRED` | Nothing to repair | Found and answering; not tested further by design. |
| `CES_NOT_PUBLISHED` | Nothing to repair | A note; publishing CES is a design decision. |
| `EXPECTED_OFFLINE` | Nothing to repair | An offline root is meant to be off. |
| `INTERNAL_ERROR` | Nothing to repair | A fault of the tool, not of the PKI. |
| `INTUNE_NOT_FOUND` | Nothing to repair | Nothing found is not a fault. |
| `INTUNE_REMOTE_NOT_CHECKED` | Nothing to repair | Skipped by design. |
| `INTUNE_WEAK_MATCH` | Nothing to repair | A note about weak evidence. |
| `ISSUED_READ_DENIED` | Nothing to repair | A right of the running account (optional inventory). |
| `ISSUED_TRUNCATED` | Nothing to repair | A limit of the optional inventory. |
| `ISSUED_VIEW_MISSING` | Nothing to repair | A component missing on the computer that runs the check. |
| `NDES_CANDIDATE_UNCONFIRMED` | Nothing to repair | A note about weak evidence. |
| `NDES_NOT_DISCOVERED` | Nothing to repair | Nothing found is not a fault. |
| `NO_ENTERPRISE_CA` | Nothing to repair | Nothing to repair: there is no Enterprise CA. |
| `NOT_APPLICABLE` | Nothing to repair | Nothing to check. |
| `NOT_CONFIGURED` | Nothing to repair | The generic "not configured" note; specific topics carry the repairs. |
| `NOT_DISCOVERED` | Nothing to repair | The generic "not found" note; specific topics carry the repairs. |
| `OCSP_CACHED_ANSWER` | Nothing to repair | A note that the responder answered from its response cache; a "good" answer for a revoked certificate is its own finding (`OCSP_REVOKED_ANSWERED_GOOD`, FIX-5). |
| `OK` | Nothing to repair | Healthy. |
| `PERMISSION_DENIED` | Nothing to repair | A right of the running account; the finding says what to ask for. |
| `SERVICE_NOT_TESTED` | Nothing to repair | Could not be tested; the finding names what blocked it. |
| `TEMPLATE_ACL_UNREADABLE` | Nothing to repair | A right of the running account. |
| `TEMPLATE_UNPUBLISHED` | Nothing to repair | A note: a template that no CA publishes issues nothing. |
| `UNSUPPORTED` | Nothing to repair | A limit of this computer or of the tool. |
| `WEB_ENROLLMENT_NOT_FOUND` | Nothing to repair | Nothing found is not a fault. |

## 12. Fix-script safety by design (FINISH-1, 2026-12-05)

Why: `docs/AUDIT-6B.md` proved live that the product offered a script that removes a running CA's directory object when only the
computer that ran the check could not resolve the CA's name (A6B-01, Blocker), and a script for a fault it cannot repair (A6B-10). The
cause was the rule itself (A6B-05): a script was attached by status code, category, topic and message text. This section replaces that
rule. Status of everything here: **Fixed, awaiting final verification.**

### 12.1 Owner and chief-of-staff decisions (2026-12-05; CLAUDE.md D22 to D27)

| Id | Decision |
|---|---|
| D-A (D22) | The rulings in `docs/AUDIT-6B.md` Part G are accepted as written, including its rulings on the AUDIT-6A decisions. |
| D-B (D23) | A fix script is offered on a finding only when the run's own evidence confirms the specific cause that the script repairs. Matching by status code or topic alone is never enough. |
| D-C (D24) | When more than one script fits a finding, the user chooses from a list that names the cause each one repairs. The product never picks for them. |
| D-D (D25) | Removal scripts (anything that deletes or removes directory objects, NTAuth entries, published addresses or the like) are offered only when the product has positive proof that the CA or service is retired. "This computer could not resolve or reach it" is never such proof. On screen the user must also confirm in words that the CA is retired before Copy or Save work. Removal scripts will never be eligible for a one-click Fix. |
| D-E (D26) | RP-37, RP-41 and RP-33 are withdrawn: not offerable until rebuilt and proven again. The entries the audit marked "offer after changes" are under revision: not offered until a later session fixes and re-proves each. Only the entries the audit judged safe as they are stay offerable, and only where D-B holds. |
| D-F (D27) | No administrator-only check changes the exit code. A score computed without those checks is shown as partial and names what was not read, so the same PKI never looks healthier to the account that saw less. |

### 12.2 The design in five lines

1. **A cause has a name.** `src/Knowledge/FixCauses.psd1` lists every cause a script may repair: an id, one sentence that states it,
   the evidence a run must hold to call it confirmed, and its class (`Repair` or `Retirement`).
2. **A catalog entry repairs exactly one cause.** Each entry names it (`Repairs`), its `State` (`Offerable`, `UnderRevision` or
   `Withdrawn`, with `StateWhy`) and its `Class` (`Repair` or `Removal`).
3. **A finding carries the causes its run confirmed.** `ConfirmedCauses` (cause id and the evidence sentence) is written only by
   `Add-MspkiConfirmedCause`, at the place in the engine that holds the fact. Nothing derives it from a status code, a topic, a
   message or a diagnosis rank.
4. **An entry is offered only when four things hold:** its state is `Offerable`; it passes the shape test of FS-06; the finding is
   not a pass; and the finding's `ConfirmedCauses` holds the entry's `Repairs`. A `Removal` entry also needs its cause to be of class
   `Retirement`, which only a proof function can stamp (12.6).
5. **Nothing else can offer.** The screen, the report, the clipboard, the saved file, the counts and results.json all take their
   entries from that one function (`Get-MspkiFixScriptMatch`). A results file written before this rule has no `ConfirmedCauses`, so
   it offers nothing.

### 12.3 How a catalog entry declares its cause

New fields per entry (data only), beside the fields of FS-06:

| Field | Meaning |
|---|---|
| `Repairs` | The id of the one cause the script repairs, from `FixCauses.psd1`. An entry without it, or with an id the registry does not hold, is never offered. |
| `State` | `Offerable`, `UnderRevision` or `Withdrawn`. Replaces the earlier true/false mark. |
| `StateWhy` | Required unless the state is `Offerable`: what must change before the entry may be offered again (the audit finding ids). |
| `Class` | `Repair` (starts, adds, sets, writes back) or `Removal` (deletes an object or removes a value that a CA or a service that may still be alive depends on). |
| `Optional` | True when the change is preventive or optional (the finding it fits is a note, nothing is failing). The screen says so first. |

`AppliesTo` (status code, category, topic, message) stays in the entries, with a smaller job: it says which findings an entry is
**about**. It can never offer a script. It is used for two honest lines only: "a proven script for this problem is being revised" and
"a script exists for one cause of this problem, but this run did not confirm that cause".

The cause registry, per cause: `Statement` (shown first on the screen and in the report: "Repairs: ..."), `Evidence` (in words, what
the engine must have observed), `Class`. A cause is added to the registry in the same change that makes the engine stamp it.

### 12.4 How a finding carries its confirmed causes

- `Add-MspkiConfirmedCause -Finding <f> -Cause <id> -Evidence <sentence>` adds `{ Cause; Evidence }` to the finding's
  `ConfirmedCauses`. It refuses an id that is not in the registry, an empty evidence sentence, and a finding that passes or is not
  applicable. It is called where the fact is read: the service state that was read as stopped, the directory value that was read as
  missing, the two CRL numbers that were compared.
- The evidence sentence is shown to the user ("Confirmed by this run: ..."), so a stamp without an observation is visible to every
  reader, and a test fails on a stamp whose finding is `Inferred` or `Unknown` unless the cause's registry entry allows it.
- A symptom is not a cause. An HTTP status, a refused connection or a timeout says that something is wrong at an address; it does
  not say which service, pool, rule or record is the reason. Causes of that kind are stamped only when the run holds a second fact
  (12.8 lists what is missing today).
- `ConfirmedCauses` is written to results.json (DATA-MODEL). The window and the reports read it from there; they never work it out.

### 12.5 Entry states, and who may change one

| State | Shown to the user | When |
|---|---|---|
| `Offerable` | Offered, but only on a finding whose run confirmed the entry's cause | The audit judged the entry safe as it is (AUDIT-6B Part B2, verdict A) |
| `UnderRevision` | Never offered. A finding the entry is about says: "A proven script for this problem is being revised. Use the guided steps." | The audit's verdict B: correct in the lab's case, to be fixed and proven again |
| `Withdrawn` | Never offered and never mentioned | The audit's verdict C (RP-33, RP-37, RP-41): not offerable until rebuilt and proven again |

**Who may change a state.** A state is data in the catalog and is pinned by a test that lists the ids of each state
(`tests/Finish1.FixStates.Tests.ps1`). Moving an entry to `Offerable` needs all of: an owner decision recorded in this section; a
session that re-proved the entry (the five lab steps again, plus one recorded refusal of a wrong target and of a healthy system,
A6B-18); a session other than the one that changed the script to verify it; and the change of the pin in the same commit. A session
may move an entry **away** from `Offerable` on its own when it finds a danger, and must report it.

### 12.6 The removal class and its proof of retirement

- **What is in the class.** An entry whose change deletes a directory object, or removes a value that a CA or service that may still
  be alive depends on: an Enrollment Services, AIA, CDP or KRA object, an NTAuth value, a published service address. Today: RP-04,
  RP-33, RP-37, RP-38, RP-39, RP-40, RP-41. (RP-12 removes a template name that points at no object and RP-14 removes access entries
  of broad groups: nothing retired is involved, so they are `Repair`; decision of FINISH-1.)
- **Proof of retirement is positive and is made in one place.** `Get-MspkiCaRetirementProof` returns `Proven` only when independent
  facts agree, and none of them is "this computer could not resolve or reach it":
  - *a CA whose host is gone* (`ca-host-retired`): the DNS servers of the CA host's own domain were asked directly and each one that
    answered said the name does not exist; **and** the directory was searched (global catalog) and holds no computer account with
    that DNS host name. One sign alone, a failed lookup on this computer, a timeout, a refused connection, or a search that could
    not be made, is "not proven".
  - *an earlier installation of a CA that is still running under the same name* (`ca-installation-retired`): the CA of that name
    answered in this run, its own list of CA certificates does not hold the certificate, and no AIA object carries it.
- **Only the proof can stamp a retirement cause.** `Add-MspkiConfirmedCause` refuses a cause of class `Retirement` without a proof
  object whose `Proven` is true. A `Removal` entry whose `Repairs` is not a `Retirement` cause fails the catalog test and is never
  offered.
- **Without the proof the product does not say "retired" or "leftover".** It says what it knows: "this computer cannot resolve the
  CA host", and what was and was not established (A6B-22; condition B4-16). As built: section 12.11.
- **On screen the user confirms in words.** The fix-script screen of a removal script shows the retirement proof and a box: "Type
  the name of the CA to confirm that <what> is retired". **What is retired comes from the cause** (`Retired` and `RemovalRisk` in
  `FixCauses.psd1`): the CA itself (`ca-host-retired`), or only "the earlier installation of" a CA that runs today
  (`ca-installation-retired`). The screen never asks anyone to confirm that a running CA is retired (found by driving the real
  window in FINISH-1 Part D: the first wording did). Copy and Save do nothing, and say why, until the typed name equals the name
  on show. The copied header records what the user confirmed. report.html, which cannot take a typed word, shows the cause, the
  proof and the risk of a removal script and sends the reader to the window; it never prints the script.
- **Never a button.** `Test-MspkiFixScriptButtonEligible` returns false for every `Removal` entry, whatever else holds. Fix mode
  (section 3, FX-20) must call it.

### 12.7 Several scripts, and what the screen says first

- **Several (D-C).** When more than one offered entry fits a finding, the card lists them, each with "Repairs: <the cause>" and
  "Confirmed by this run: <the evidence>", and one Open per row. Nothing is preselected, the palette and the report do not open or
  print "the first", and a keyboard user reaches each row.
- **The cause first.** The card, the screen, the report block and the copied header state the cause the script repairs and the
  evidence that confirmed it before anything else about the script. The heading is "Fix script for a confirmed cause"; "proven in a
  lab" describes the script and stands with the lab dates.
- **Optional changes.** On a finding that is a note (Information), an offered entry is marked "Optional: nothing is failing".
  A note without an offer gets no repair card at all (A6A-07).
- **Counts.** "n findings have a fix script" on the Overview, in the Findings chip, in the executive summary and in report.html
  counts findings with at least one offered entry, and nothing else.

### 12.8 What is offered today, and the engine gaps

**Current state (LAB-7, 2026-12-23, owner decision D107):** 29 `Offerable`, 14 `UnderRevision` (RP-02, 05, 06, 14, 15, 23, 25, 29, 30, 31,
32, 43, 44, 45), 1 `Withdrawn` (RP-33); pinned in `tests/Finish1.FixStates.Tests.ps1`. RP-37 and RP-41 passed one directory cycle together
and are offered, after the name of the CA is typed. The engine can confirm the cause of every Offerable entry; a cause still needs this run's own evidence, and some need
administrator rights. The paragraphs and tables below are the history of how the numbers got there.

FIX-8 (2026-12-06, owner decisions D31 to D33): 23 `Offerable`, 18 `UnderRevision`, 3 `Withdrawn`. Every script that takes a backup
writes it under `%ProgramData%\MSPKI-HealthCheck\Backups` for Administrators and SYSTEM only (D32), so every changed entry went under
revision and came back only after a passed live cycle of this build (D33): RP-01, 03, 04, 07 to 13, 16, 18 to 20, 24, 26, 28, 34 to 36
and 42. RP-02, RP-14, RP-15 and RP-17 had no passed live cycle and stay under revision; the rebuilds RP-29, RP-33 and RP-37 keep their
states. RP-24 is reachable again: the engine reads the IIS site state on a host that this run saw serving a PKI address (D31). The
reasons per entry: `docs/FIX-8.md`.

FIX-7 (2026-12-06, owner decision D29 after VERIFY-1): 22 `Offerable`, 19 `UnderRevision`, 3 `Withdrawn`. RP-07, RP-08, RP-09, RP-11,
RP-22 and RP-34 became `Offerable`; the engine already confirms their causes (the CA-side settings and the CA security, administrator;
the AIA object; the IIS substatus 404.11; the enrollment web services' bindings). RP-16, RP-18 and RP-35 wait for script changes
(V1-08, V1-09); RP-26 and RP-36 for a live cycle of this build. RP-24 stays `Offerable`, but its cause is no longer stamped (V1-22).
The reasons per entry: `docs/FIX-7.md`.

Catalog after D-E: 16 `Offerable`, 25 `UnderRevision` (the audit's 24 and RP-45, which has no check that finds its fault), 3
`Withdrawn`. Of the 16, the engine confirms the cause of these today:

| Entry | Cause (`Repairs`) | The run's evidence |
|---|---|---|
| RP-01 | `ca-service-stopped` | The state of Certificate Services was read on the CA host and is "Stopped" |
| RP-02 | `reverse-zone-missing` | The DNS servers answered that no reverse zone holds the address (SOA query) |
| RP-04 (Removal) | `ca-installation-retired` | 12.6 |
| RP-10 | `ntauth-missing-ca-certificate` | The NTAuth object and the Enterprise CA object were read; the CA's current certificate is not among the NTAuth values |
| RP-12 | `template-name-without-object` | The CA's template list and the template container were read; the name has no object |
| RP-13 | `ad-crl-older-than-ca` | Both CRLs were read and verified; the CRL number in AD is lower than the CA's current one |
| RP-14 | `template-broad-rights` | The template's settings and access list were read: a broad group holds the right the finding names |
| RP-21 | `http-content-type-wrong` | The address answered with the file and a content type other than the RFC's |
| RP-42 | `ca-not-in-cert-publishers` | The group's direct members and the CA's computer account were read |

Not confirmable today (the entry stays `Offerable`, nothing is offered, the finding shows its guided steps); the same list is in
`docs/ROADMAP.md` for the engine session:

| Entry | Cause | Evidence the engine would need |
|---|---|---|
| RP-03 | The DNS alias of a published address is missing from the domain's zone | The domain's DNS servers asked directly say the name does not exist, and the name lies in a zone of this forest (the direct query of 12.6, applied to published addresses) |
| RP-15, RP-19, RP-28 | The application pool (NDES, Online Responder, CES/CEP) is stopped | The answer came from the HTTP driver and not from the application (HTTP 503 with the `Microsoft-HTTPAPI` server header), or the pool state read on the host with rights |
| RP-17 | A service's templates are not published on its CA | Read since FIX-6 (B4-15: the NDES registry, administrator, remote; Fail, Confirmed). The stamp is held until a recorded lab finding proves RP-17 on it: the lab NDES issues from a CA of another domain tree, outside the host of its earlier proof (FIX-8) |
| RP-20 | A CRL file is missing from the web folder | The same folder serves another file of the CA to this run, and the file name needs no double escaping |
| RP-24 | The web site that serves the publication folder is stopped | The site state read on the host with rights. (FIX-6 stamped it when the host refused TCP 80 while another port of the same address answered; FIX-7, V1-22, stopped that: no web server, a moved binding and a moved role look the same. The observation stays in the evidence. FIX-8, D31: the site state is read on the host with rights again, and the cause is stamped only when that read saw the site stopped.) |

### 12.9 Tests

`tests/Finish1.FixCause.Tests.ps1` (the gate: each of the four conditions false alone; a finding without `ConfirmedCauses`; an older
results file; a `Removal` entry without a retirement proof; the chooser picks nothing), `tests/Finish1.FixStates.Tests.ps1` (the pin
of 12.5; an under-revision or withdrawn entry reaches no screen model, report, copied text or saved file; the counts),
`tests/Finish1.Retirement.Tests.ps1` (the audit's live case as a fixture: a running CA whose name only this computer cannot resolve
is never a leftover and gets no removal script), `tests/Fix3.FixScripts.Tests.ps1` (nothing runs a script, on the new paths too),
`tests/Finish1.FixShown.Tests.ps1` (how an offer is shown: 12.10) and `tests/Gui2.FixWindow.Tests.ps1` (the real window, by keyboard
and UI Automation: the cause first, the chooser, the removal lock).

### 12.10 As built (FINISH-1 A2 to A6): the decisions taken while building

Each was decided for the customer's production PKI first. Status of all of it: **fixed, awaiting final verification**.

- **Only a Confirmed finding carries a cause (A6A-17).** `Add-MspkiConfirmedCause` stamps nothing on a finding whose own Confidence
  is not "Confirmed", and the reader ignores a cause on such a finding (a results file edited by hand included). Effect: the Cert
  Publishers finding about another domain (Inferred) shows guided steps; the one about the CA's own domain is offered RP-42.
- **Narrower than the registry text, on purpose.** `ad-crl-older-than-ca` only for an `ldap:///` location that is not review-only;
  `template-broad-rights` not when a Deny entry exists, not for ESC15 (its own lower confidence) and not for ESC9 (review only);
  `ntauth-missing-ca-certificate` only when the NTAuth object answered with another certificate; `ca-service-stopped` only for the
  state "Stopped" read on the host; `ca-installation-retired` needs the CA's current certificate confirmed by the CA's own list and
  an AIA container that was read.
- **A locked removal sheet holds no script.** Until the name of the CA is typed, the screen model has an empty script, copy
  text and command line; Copy script, Copy command line and Save are off and refuse when called; the script and command boxes are
  not shown. One more character locks it again. A confirmation is never carried over to the next time the screen opens. The typed
  name is in the header of the copied text. Verify and undo steps stay readable.
- **report.html never prints a removal script.** It cannot take the typed confirmation: it shows the cause, the proof and the risk
  and sends the reader to the window.
- **The risk pill (A6B-15).** No pill is green: a Low rating is neutral. A removal script is shown as "Removal: High risk" whatever
  the catalog rates it, with the lab rating in the sentence beside it. Re-rating the entries themselves is catalog work for the
  session that revises them.
- **Security software (A6B-17).** One general note on the screen, in the report and in the copied header. A sentence per entry is
  catalog work (same session).
- **Undo before the script (A6A-16).** "How to undo" stands with risk and restart, before the values and the script, on the screen
  and in the report.
- **Values (A6A-01, A6A-23).** A filled value is one literal whatever quote characters it holds (the in-box
  `CodeGeneration.EscapeSingleQuotedStringContent`; U+0027 and U+2018 to U+201B). A switch without a default reads "Off unless you
  add -Name", another optional value "Not set unless you add -Name"; neither is shown as an empty string.
- **Notes (A6A-07).** A note (Information) without an offer gets no fix card. A note with an offer says "Optional" first.
- **A6B-50a** concerns RP-38 and RP-39, which are under revision and so not offered; their `StateWhy` carries the point.
- **The coverage table (A6B-19).** A topic is classed offerable only when it has an entry in state `Offerable`; the four topics the
  audit named are guided. The table's "When" text is no condition any more: the gate is.

### 12.11 As built (FINISH-1 A4): a running CA is never a leftover (A6B-01, A6B-02, A6B-03, A6B-22; ruling B4-16)

Status: **fixed, awaiting final verification**. Tests: `tests/Finish1.Retirement.Tests.ps1` (the fixture is the audit's live case).

- **The fault, at its source.** `Test-MspkiStaleReference` took "the CA probe failed with DNS_FAIL" as "the host is gone". That is a
  fact about the computer that ran the check. On a running CA whose name only that computer could not resolve it produced a warning
  "its host does not answer", a "leftover" finding for the AIA, CDP and KRA objects and the NTAuth value, and removal scripts.
- **The rule now.** The host is gone only when `Get-MspkiCaRetirementProof -Kind HostRetired` is `Proven`. The two facts are read by
  the caller (`Invoke-MspkiStaleReferenceAnalysis`, through `Get-MspkiCaHostFact`) and handed to the analyzer, which contacts nothing:
  - `Get-MspkiDomainDnsAnswer` (`src/Probes/DomainDns.ps1`): at most three domain controllers of this forest (the host's own domain
    first) are asked directly with the in-box resolver cmdlet, DNS only: the SOA record of the host's zone, then the name. A server
    counts only when it answers with a zone that lies inside a DNS domain of this forest; "no such name" needs that answer for A and
    AAAA. One server that resolves the name beside one that does not is "mixed": not proof. A DNS query sends no credentials.
  - `Get-MspkiHostComputerAccount` (`src/Discovery/HostAccount.ps1`): one global catalog search on the selected domain controller for
    a computer with that `dNSHostName` or `HOST/` service name. "No account" is claimed only when the same search finds the domain
    controller's own account: an account that cannot see computer accounts proves nothing by finding none.
  - With `-SkipNetwork` neither is asked, so nothing is proven.
- **Without proof** the finding is a note (Information), counted as unreachable: "this computer cannot resolve the name of its host
  ...: That is a fact about this computer, not about the CA, so the CA is not judged a leftover", with the two facts and the line
  "Not proof of retirement: ..." in the evidence. No leftover finding, no confirmed cause, no script. Its topic is the new
  `CA_HOST_NOT_RESOLVED_HERE` (causes: this computer's DNS; a missing host record; a retirement this run could not prove).
- **With proof** the CA object finding and each leftover finding are Confirmed, say "the host ... no longer exists", carry the two
  facts, and are stamped `ca-host-retired` through the proof. No script is offered for them today (D26: RP-37 and RP-41 withdrawn,
  RP-38 to RP-40 under revision).
- **Expired certificates, no proof** (the older second way in): unchanged in substance. The findings stay candidates (Inferred) and
  now say only what is known: the host does not answer from this computer and every CA certificate has expired. The words "looks
  retired or gone" are gone.
- **Limits, kept on the safe side.** A host two or more labels below the forest zone whose own sub-zone does not exist, a host in a
  DNS zone outside the forest's domains, a forest whose domain controllers do not run DNS, and a computer that cannot resolve the
  domain controllers' own names all end as "not proven": guided steps, never a removal.

### 12.12 As built (FINISH-1 Part D): what the keyboard run of the real window showed
- **The jobs work as designed.** Driven by keyboard from outside (tester harness, the estate sample and an administrator lab run):
  every offered script is found by name in the palette; the screen is read cause first; the clipboard and the saved file equal the
  header plus the catalog's script text, character for character; a removal script holds no text and Copy and Save are off until
  the CA's name is typed. 23 and 21 checks pass (GUI-DESIGN section 7, FINISH-1).
- **What is retired is said by the cause (a fault found there and fixed).** The removal script for a leftover certificate of an
  earlier installation asked the user to confirm that "the CA is retired", while the run's own proof is that this CA runs. A
  Retirement cause now carries `Retired` (what is retired; `{0}` is the CA's name) and `RemovalRisk` (what removing its data
  does); the screen, the box's accessible name, the confirmation line, the copied header and the report use them
  (`Get-MspkiFixRetiredPhrase`; `tests/Finish1.FixShown.Tests.ps1`).
- **Not seen on real data:** the list of several scripts for one finding (no two offerable entries repair one cause today); it is
  covered by the window tests with cloned entries only.
- **Open:** 19 Tab presses from the confirmation box to "Copy script" (ROADMAP, "FINISH-1 follow-ups").
