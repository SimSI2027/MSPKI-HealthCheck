# MSPKI Health Check: user guide

This guide is for the people who run the tool and read what it says: PKI administrators, system administrators and the people they
report to. It describes the current build (version 0.1.x, not yet released). For a step-by-step test script see
[TESTING.md](TESTING.md); for what changed since the pre-release see [CHANGELOG.md](CHANGELOG.md).

> **Privacy.** Everything a run writes (results, report, CSV files, the log, screenshots of a real run) holds your company's real server,
> CA, template and account names. With the issued-certificate option, `results.json` and `issued-certificates.csv` also list who
> requested each certificate (account names). Keep it inside your company. Never attach it to a public issue.

## 1. What the tool does, and what it never does

It looks at Microsoft certificate services (AD CS) from an ordinary domain-joined computer and says, in plain language, what is healthy,
what is broken, why, and what to do. It discovers everything itself: from Active Directory, from the CAs, and from the certificates and
CRLs it finds. It contacts only hosts and addresses those sources name; it never scans a network.

It **never** changes anything: no enrolment, no request, no revocation, no restart, no write to AD, the registry, a CA or any server. It
writes only its own output folder. Web requests are anonymous; it never sends your credentials to an enrolment service. Repair
scripts are **shown and copied**, never run by the tool (section 6).

**Tell your security team before a run.** The tool asks Active Directory and the CAs many questions quickly. A run by an
administrator also opens a remote management session (WinRM) to each CA host and reads the Certificate Services registry settings with
their security, and may do the same on an NDES server or read IIS state on a web server. README "Safety" lists each read.

## 2. Running as a normal user, and running with rights

The tool is built for a **normal domain user** first. Most checks need nothing more: reading AD, asking each CA for its properties, and
downloading certificates and CRLs anonymously.

A few checks need more, and say so instead of guessing:

| Check | What it needs | What a normal user sees |
|---|---|---|
| CA-side settings (auditing; the flags and permissions behind ESC6, ESC7, ESC11, ESC16) | Remote management rights on the CA host (its local administrators; Domain Admins are by default) | **Needs rights**: the settings were not read and not judged |
| Whether Certificate Services is running on a CA that does not answer | Permission to query that service on the CA host (in the lab a normal user had it) | If refused: "Cause not known", with the likely causes ranked |
| The certificates a CA issued (the issued-certificate inventory, an option) | The CA administration view component on this computer, and Read on the CA | "Component not present" or "needs rights" for that CA |
| Whether a web site or application pool on a web server is stopped | Administrator on that web server | The finding says "Could not check" |
| Whether the account of a key-based-renewal CES may read its CA | The same rights as the CA-side settings (the CA security is read with them) | A note in the CES finding: "not checked" |

**What "needs rights" means.** The check could not be done with the account that ran the tool. It is **not** a pass and **not** a fault:
nothing was judged. The report section **Which right unlocks which check** lists, for each such check, the right it needs and what
happened in this run. A check that only an administrator can complete does not make a normal user's run "incomplete" (exit code 5 or 6);
those codes are kept for checks a normal user is expected to complete and could not.

To see everything, run the tool once as an account with those rights (for example a PKI administrator on a management computer). Compare
the two runs on the **History** page.

## 3. Starting

- **The window** (most people): open Windows PowerShell (the blue one, not PowerShell 7, not as administrator), go to the tool's folder,
  run `.\Start-MspkiHealthCheckGui.ps1`, then **Run health check** (F5). **Run options** hold the probe timeout, *Skip network*, *Use the
  system proxy*, *Also probe the NDES admin page* and *Also read what each CA has issued*; all are off by default. **Thresholds** (also there) apply to this window only.
- **The command line**: `.\Invoke-MspkiHealthCheck.ps1`, with the same options as parameters (README "Usage").

Each run writes a new folder under `out\` (section 8). **Ctrl+O** opens an earlier run's `results.json` without scanning anything.

## 4. The window, page by page

Every page is one key away; the navigation pane lists them in this order.

- **Overview (Ctrl+1).** One headline sentence; the health score (0 to 100) with what holds it down, or "Partial score" when some checks
  could not run; one bar per area (CA hierarchy, Revocation, Publication, Enrollment security, Enrollment services, Directory) that opens
  its findings; **What to do next**, the most urgent actions with their probable cause; cards for the CAs in hierarchy order; the
  discovery map with **Replay discovery**; **Executive summary**.
- **Findings (Ctrl+2).** Every result with its status, severity, category, target, confidence and sources. Search, status chips (also
  "Fix script"), filters, grouping, sorting, copy and CSV export of what is shown. Select a finding to see its evidence and, when it
  is not passing, the walkthrough (section 5) and any fix script (section 6).
- **CAs and templates (Ctrl+3).** Section 7.
- **Discovery map (Ctrl+4).** The forest, the CAs, their certificates, the addresses they publish and the hosts that serve them, as the
  run found them. Zoom, search, "Only problems", replay, PNG export; the same objects as a tree for screen readers. **M** on a selected
  object shows it on the map.
- **Timeline (Ctrl+5).** What runs out when, counted from the time of the run: CA certificates per generation, CRLs with the copy served at
  each address, and the chain of a certificate with the result of each AIA and CDP address.
- **Objects (Ctrl+6).** Everything the run found, by type: what it is, where it exists, where it is expected but missing, and what it is
  related to. "Only objects that need attention" narrows the list.
- **PKI services (Ctrl+7).** Web Enrollment, CES, CEP, NDES/SCEP, OCSP and the Intune connector. "Not found", "cannot be checked from here"
  and "not checked in this run" are kept apart. A CES or CEP that answers "sign-in required" is shown as **found and answering**: that is
  the expected answer of a working Kerberos or certificate endpoint, and the tool does not sign in to test further.
- **History (Ctrl+8).** The runs saved in the output folder, the score over time, and **What changed** between two runs (**Compare**).
- **Run log (Ctrl+9).** The run step by step, with a filter.
- **Learn (F1).** The PKI words of the window in plain language. **Explain** underlines the terms on any page; **Ctrl+K** finds any
  page, command, CA, template, finding or fix script by name.

**Away from the office.** When no domain controller answers, the window says that only this computer was checked and shows what it
holds on its own (its certificates from the company PKI with their chains checked locally, the roots copied from AD earlier, enrolment
history and errors).

## 5. Reading a finding

Every finding says where its information came from and how sure the tool is: **Confirmed** (seen directly), **Referenced** (named by an
authoritative source), **Inferred** (concluded from several facts) or **Unknown**. An inferred result is never shown as confirmed.

A finding that is not passing opens a walkthrough: what it means; the likely causes in order (a cause the run saw evidence for is
marked **Observed in this run**); for each cause a read-only check you can copy and tick off (ticks are kept with the run); how to fix it
and who fixes it; and the sources. A cause is probable, never proven: the checks are how you prove it.

Findings about **leftovers** (for example an AIA or NTAuth entry of a retired CA) are deliberately careful: a CA that is down, or that only
your computer cannot resolve, is not called retired. Where the run cannot prove it, it says what it saw. Confirm with the PKI owner before any
clean-up.

## 6. "Copy fix script", and how to use a script responsibly

A fix script is offered only when **this run confirmed the exact cause** that the script repairs. A finding that merely looks similar
gets the guided steps instead. The finding's details then show a **Fix script** card ("Fix script" chip on the Findings page, the same
card in `report.html`). **Open fix script** shows one screen: which cause it repairs and what confirmed it; why it happens; why the fix
works; the risk, any restart and how to undo; the rights needed and where to run it; the values; the script; how to verify; the lab
proof (inject, detect, fix, verify, undo, with dates). When more than one script fits, you choose; the tool never picks for you.

The catalog holds 44 scripts: **27 are offered, 16 are under revision and 1 is withdrawn**. A finding that a script under revision is
about says so; use the guided steps.

**Opened a saved results file?** It is a **read-only report**: no fix scripts anywhere, even if this tool saved the file. A bar at the
top says so and offers **Run the check now**. "Open report" then builds a new report without scripts.

**Removal scripts** (they delete a directory entry or a certificate from NTAuth) appear only in the window, and only after you **type the
CA's name** to confirm what is retired. They are never written into `report.html`.

**Values.** Only values the tool is certain of are filled in, each from the field of the finding the catalog names. Anything else stays
`<REPLACE-ME:Name>`, and the screen counts them: replace each one in your own editor before running.

**The tool never runs a script.** You **copy** or **save** it (saved under the run folder) and run it yourself. Before you do:

1. Read the whole script. It is plain Windows PowerShell 5.1 in four numbered steps: precheck (read-only), backup, change, verify.
2. Run it where the screen says (for example on the CA host, elevated) with the rights it names, and in a change window if it restarts
   anything ("Restart" on the screen says what and for how long).
3. Each script checks first and is written to stop on a system that is healthy or not in the state it fixes; read its **Safety** text to
   see what it refuses. A script cannot know everything about your environment, so the decision to run it is yours. It backs up what it
   changes and reports a plain result such as **Result: fixed**, **Result: nothing to do** or **Result: not fixed** with the reason.
4. Keep the backup folder it names (under `%ProgramData%\MSPKI-HealthCheck\Backups` unless you give `-BackupPath`) until you have
   verified the result; **How to undo** says how to go back.
5. Run the health check again: the finding should be gone or changed as **How to verify** says.

**Exit codes of a fix script.** These matter if you run a script from another script or a scheduled job.

| Code | Meaning | Entries |
|---|---|---|
| 0 | Fixed, or nothing to do | RP-01, 03, 15, 19, 24, 28 |
| 1 | Not fixed, nothing was changed | the same |
| 2 | Stopped partway: use the backup the script printed | the same |

(RP-15 is under revision and is not offered.) **The other entries do not use these codes yet**: some stop with a PowerShell error and
some just print their result. For them, read the **Result:** line and any error, not the exit code.

Some scripts ask you to confirm a fact the tool cannot know (for example `-NoValidCertificateLeft` when removing a retired CA's AIA or
CDP object: only you can say that no certificate it issued is still in use). Give such a switch only when you know it is true.

## 7. The "CAs and templates" page

The views of the estate:

- **Hierarchy.** Every CA under the CA that signed it, one block per root, with its type, validity and time left, CRL state, the number of
  templates it serves and, when known, of certificates it issued. An offline root is "expected to be off", never a fault.
- **Templates.** Which CA publishes which certificate template, and whether Active Directory (the CA's list in AD) and the CA itself agree:
  *published* (the CA confirms it), *AD says so* (the CA could not be asked), *disagree*, *not published*. Search, filters, a details pane
  per template, CSV export (`template-matrix.csv`). The *Renewal* value also says "key-based renewal allowed" when a valid certificate of
  the template may approve its own re-enrolment (needed for key-based renewal through a CES).
- **Issued certificates** (only when the run option *Also read what each CA has issued* was on). For each CA: totals by status, what
  expires within 30, 60 and 90 days, the templates and requesters with the most certificates, certificates from templates the CA no longer
  publishes, and a searchable table (also `issued-certificates.csv`). It reads request id, template, requester, common name, validity,
  serial number and status, never a certificate itself. It needs the CA administration view component (part of the AD CS management
  tools) on the computer that runs the tool and Read permission on the CA; otherwise each CA says which is missing. A CA database can be
  large: the read is paged, capped at 50,000 rows per CA (`-IssuedCertificateMaxRows`), time-limited and can be cancelled.
- **Addresses.** Every address the run found, with what each layer (DNS, TCP, HTTP, TLS, content) saw.
- **This computer.** The certificates this computer holds from your company PKI, soonest to expire first.
- **Watch-list.** Addresses you add yourself (a router, a web site). For each, the tool reads the certificate it presents and says when it
  expires and whether this computer trusts it. Results here **never change the score or the exit code**. See
  [HOWTO/watch-list.md](HOWTO/watch-list.md).
- **Can I retire this CA?** (from a CA's details): the decommission readiness of section 9.

**"Confirmed through an address you listed".** Sometimes the run only suspects that a server runs NDES. If you add its full SCEP address to
the watch-list, the next run can confirm it: the name resolves, the answers are those of NDES with a certificate of one of your Enterprise
CAs, and it is the same computer as in AD. The finding then says so. If a step fails, the finding names the step. An address you list never
adds a server the run did not already suspect.

## 8. The report and the run folder

`report.html` is one offline file (it opens in any browser and contacts nothing). Its sections, in order:

| Section | What it shows |
|---|---|
| Summary | The verdict, the counts, the exit code and what it means, what was not checked |
| Discovery Map | The same tree as the window's map, with "Only branches with warnings or worse" |
| CAs and templates | Every CA under its root, then the template matrix |
| Addresses the run found | Every AIA, CDP, OCSP and service address with the result of each layer (DNS, TCP, HTTP, TLS, content) |
| This computer's certificates | The certificates this computer holds from the company PKI, with their chain and expiry |
| Decommission readiness | For each CA, what still depends on it before it can be retired, and a verdict (section 9) |
| Which right unlocks which check | Each check that needs a right, the right, and what happened in this run |
| Findings and evidence | Every finding with filters, evidence, the walkthrough and any fix script (never a removal script) |
| Run details | Parameters, thresholds, timings, the tool version, the run limits |

The run folder also holds `results.json` (everything, for the window and for tools), `findings.csv`, `template-matrix.csv`,
`endpoints.csv`, `local-certificates.csv`, `decommission-readiness.csv`, `issued-certificates.csv` (with the option), the CA certificates
the run read as public `.cer` files, `executive-summary.html` (when made in the window) and `run.log`.

**Exit codes** (command line): 0 passed, 2 informational, 3 warnings, 4 failures, 5 incomplete, 6 incomplete because of permissions;
when several apply the order is 4, 6, 5, 3, 2, 0. Watch-list results and the note that an OCSP responder answered from its cache never
change the exit code or the score.

## 9. Decommission readiness

Before a CA is retired, everything that still depends on it must move or end. For each CA of the run (or only those named with
`-DecommissionCA`) the report lists, from what the run already read:

- **Blocks retirement:** valid certificates it issued, by template with the last expiry date (from the issued-certificate inventory);
  CA certificates it issued (subordinate CAs); templates that only it publishes; certificates on this computer from it; services that
  depend on it or run on its host (CES addresses, an Online Responder for it or on its host serving other CAs, Web Enrollment, and an
  NDES whose registration-authority certificates it issued, so NDES enrols through it).
- **Clean-up after retirement:** its directory entries (Enrollment Services, AIA, CDP, KRA, NTAuth, Certification Authorities). AIA and
  CDP must stay until the last certificate it issued has expired, so that clients can still build chains and check revocation.
- **What could not be checked**, with how to close each gap.

The verdict is **Not ready** (something blocks), **Ready except for the listed items** (only clean-up, or a part could not be checked)
or **Nothing found**. Without the issued-certificate inventory it is never "Nothing found". The tool changes nothing; certificates on
other computers and Group Policy settings that name a template are outside what it reads, and it says so.

## 10. When something looks wrong

- A finding you believe is wrong: open its evidence. It says exactly what was asked, where, and what came back. If the tool is wrong,
  report it (TESTING.md "What to report") without real names.
- "Could not be tested" is not "not found": the first means the tool could not ask (for example HTTPS on that host is broken); the
  second means nothing answered where an authoritative source said to look.
- A run that stops early keeps what it found and marks it partial.
