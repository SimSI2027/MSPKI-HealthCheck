# MSPKI Health Check

A read-only health check for Microsoft Active Directory Certificate Services (AD CS).

> **The health check never needs Domain Admin or Enterprise Admin.** Most checks run as a normal domain user; some need local
> Administrators on one PKI server or a CA role, and the report names exactly which.
> (Repair scripts are separate: the tool never runs them. If you choose to run one yourself, it says which rights it needs, and some,
> such as a clean-up of forest-wide objects in Active Directory, need Enterprise Admins.)

Run it on any domain-joined Windows computer with Windows PowerShell 5.1 in Full Language mode (on a computer where AppLocker or Windows Defender Application Control forces Constrained Language Mode, it says so and stops; your administrator may need to allow or sign the scripts). It needs no configuration file,
no installation and no external modules. It discovers the PKI by itself from Active Directory, the CAs,
certificates, CRLs and local policy, then checks:

- Certification Authorities, CA certificates (every generation) and the hierarchy (two or more hierarchies are shown each under its root)
- CRLs (base and delta) and the AIA / CDP / OCSP locations they publish, with a few anonymous OCSP requests per responder address (one for each CA behind it, plus follow-ups about cached answers and revoked certificates)
- Certificate templates (defensive configuration review, including ESC1 to ESC4, ESC9, ESC13, ESC15) and which CA publishes which template
- With the rights to read them, the CA-side settings: auditing and the flags and permissions behind ESC6, ESC7, ESC11 and ESC16
- Certificate Enrollment Policy / Enrollment Web Services (CEP/CES) with their service account, SPN and delegation, NDES/SCEP, Web Enrollment, and relay risk (ESC8: Windows sign-in offered over plain HTTP)
- The certificates this computer holds from the company PKI, and the Intune Certificate Connector (local computer only)
- Leftovers of retired CAs, certificates that only copy a CA's name (lookalikes), and what still depends on each CA before it can be retired (decommission readiness)
- Cryptography that is weak today, in a CA certificate, a CA's signatures or a published template: SHA-1 or MD5 signatures, RSA keys under 2048 bits, elliptic curves under 256 bits, DSA keys
- How ready the PKI is for post-quantum cryptography ([Quantum Readiness](#quantum-readiness))
- Optionally, the certificates each CA issued (read-only, see `-IncludeIssuedCertificates`)

## Requirements

- A Windows computer joined to the domain (Windows 10/11 or Windows Server), with the Windows PowerShell 5.1 that comes with Windows.
- A **normal domain user account** is enough. Local Administrators on a PKI server (for example the CA-side settings) or the Read
  permission on a CA (its database) unlock more; they are never required, and what they would add is reported as **needs rights** with
  the exact right and server or CA, never as a pass.
- Nothing to install, no internet access, no external modules. The optional issued-certificate inventory needs the CA administration
  view component (part of the AD CS management tools) on the computer that runs it; without it the tool says so.

Every result states where it came from and how sure the tool is: **Confirmed**, **Referenced**,
**Inferred** or **Unknown**. An inferred result is never shown as confirmed.

![The window building its discovery map: the CAs, the addresses they publish and the hosts that serve them appear as the run finds them](site/assets/media/discovery.gif)

*The window replaying discovery of a **simulated** estate (the fictional Alcyone Orbital Systems, `docs/DEMO-WORLD.md`): the results were
produced by the tool's real analysers against a simulated directory, CAs and network; nothing touched a real network. An MP4 version is
in `site/assets/media/discovery.mp4`.*

**Try it in a browser:** the [live demo](https://simsi2027.github.io/MSPKI-HealthCheck/) shows ten scenarios of the same fictional company
(a healthy PKI, an expired CRL, a forged AIA certificate, a laptop away from the office and more), with the findings, the walkthrough
for each problem and the discovery map. **All of its data is simulated**: it was produced by the real analysers against a simulated
world, and the site never contacts anything but itself.

## Quantum Readiness

Today's certificates are signed with algorithms such as RSA and ECDSA. A large enough quantum computer could break them, so the US
standards body NIST plans to **deprecate them after 2030** and **disallow them after 2035**. New "post-quantum" algorithms (for example
ML-DSA) replace them. A CA certificate lasts for many years, so this is worth planning now.

Quantum Readiness shows where your PKI stands: which CA certificates are still valid after 2030 and 2035, whether your CA servers and
certificate templates can issue post-quantum certificates, and what to plan next. It places the PKI at one of four stages:

| Stage | Name | In plain words |
|---|---|---|
| 1 | Know | You know which algorithms every CA certificate uses |
| 2 | Prepare | A CA server and a template are able to issue post-quantum certificates, and that CA publishes over HTTP |
| 3 | Pilot | A separate post-quantum test hierarchy works from end to end |
| 4 | Transition | Post-quantum certificates are in real use outside the pilot |

It is **planning information only**: it never changes the health score or the exit code, and it has no fix scripts. You find it on the
**Quantum Readiness page** of the window (the tenth page in the navigation pane, Ctrl+Shift+Q), in the **Quantum Readiness** section of `report.html`, and
as a full list in `QuantumInventory.csv` and `QuantumInventory.json`. What the run could not read is never shown as "not met": the line says
"could not check" and names the exact right and server that unlock it, and the stage is marked partial. More:
[How to read Quantum Readiness](docs/HOWTO/quantum-readiness.md).

## Plan a migration

Moving a certification authority to a new server is the job most PKI owners put off. The **Plan a migration** page of the window
(Ctrl+Shift+M) turns what a run read into a plan for replacing one PKI server. It **plans and never acts**: it runs no command, changes
nothing, and never changes the health score or the exit code.

1. **Choose a server.** Every PKI server the run found is one choice, with the roles it holds and, only when the run knows one, a reason to
   move it. The new server's name and Windows version are optional. An offline root is planned by its CA name.
2. **The answer.** A verdict in words with its counts (prerequisites, risks, what is not known), how complex the move is and what makes it
   so, **"Before you start, you'll need"** (every right and every machine), and what the run did not read, each with the exact right and
   server that unlock it. Evidence that is partial is said as partial; it is never shown as a fault.
3. **What depends on it.** Every object the move touches, in three states: now, during the cutover and after.
4. **The runbook.** Seven phases; each step names the machine, the account, the rights, why, the command, the expected result, how to
   check and the way back. You copy **one step at a time** and run it yourself; values you must fill in stand out. A tick per step is your
   own mark and is kept with the run.
5. **Prove it.** After the move, choose the run you made before it: the page says what stayed the same and what changed. **Export** writes
   the plan as `migration-plan.md`, `migration-plan.html` and `migration-plan.json` into the run's folder.

The same plan is a **Migration view** of the Discovery map: the same objects at the same places in three states, **Now, During cutover
and After**, with the cutover order as numbers, blockers and what must keep answering marked by shape and word as well as colour, and the
steps beside it.

For an **offline root**, run the product once on the root itself (as a local administrator) and bring its `results.json` to the page: the
plan labels what it takes from that file with the computer and the date, and treats a file older than 30 days as a hint only. The import
checks that the file is complete, was written by this product and fits this run; it cannot tell a carefully forged file from a genuine
one, and the page says so wherever a file is brought in.

A results file opened from disk gives a plan for reading: nothing is copied or exported from it. Run the check in the window to work with
the plan. More: [the user guide, section 11](docs/USER-GUIDE.md).

![Plan a migration: the answer](docs/img/mig-gui/answer.png)

## Usage

```powershell
.\Invoke-MspkiHealthCheck.ps1
.\Invoke-MspkiHealthCheck.ps1 -OutputPath D:\Reports -TimeoutSeconds 10
.\Invoke-MspkiHealthCheck.ps1 -SkipNetwork            # read AD only, contact no other host
.\Invoke-MspkiHealthCheck.ps1 -NoOpen                 # do not open report.html at the end (it opens by default in an interactive session, never in a scheduled task)
.\Invoke-MspkiHealthCheck.ps1 -IncludeIssuedCertificates   # also read what each CA issued (needs rights to read the CA; off by default)
.\Invoke-MspkiHealthCheck.ps1 -DecommissionCA Example-Old-CA   # decommission readiness for this CA only (default: every CA)
.\Invoke-MspkiHealthCheck.ps1 -WatchAddress router01.corp.example.test   # also read the certificate of an address you list
.\Invoke-MspkiHealthCheck.ps1 -MigrationPlan ca01.corp.example.test -MigrationTarget ca03.corp.example.test   # also write a plan for replacing this PKI server
```

`-MigrationPlan` takes a server name, or the name of a CA on it (an offline root by its CA name), and writes `migration-plan.md`,
`migration-plan.html` and `migration-plan.json` into the run folder. `-MigrationTarget` and `-MigrationTargetOS` name the planned new
server (never checked), `-MigrationBefore` compares with a `results.json` saved before the move, and `-MigrationOfflineRootEvidence`
brings in the `results.json` made on an offline root. The plan is text for a person: the tool never runs a step of it.

Two opt-in switches are off by default: `-UseSystemProxy` (the web checks use the system proxy settings, without
credentials; by default they connect directly, so no proxy and no automatic proxy detection is involved) and
`-IncludeNdesAdminProbe` (also send the one anonymous request to the NDES admin page, see Safety).

Thresholds are parameters with defaults: `-RootCaWarningDays 730`, `-RootCaCriticalDays 365`,
`-IssuingCaWarningDays 180`, `-IssuingCaCriticalDays 90`, and CRL lifetime percentages
`-RootCrlWarningPercent` / `-IssuingCrlWarningPercent` (75) and `-RootCrlCriticalPercent` /
`-IssuingCrlCriticalPercent` (95). `-CrlPublicationGraceMinutes` (60) separates a CDP location that is only
behind (STALE_DATA) from one where publication failed (PUBLICATION_FAIL).

Output goes to `out\<yyyyMMdd-HHmmss>\`: `results.json`, `findings.csv` (opens in Excel), a single offline
`report.html` (summary, Discovery Map, every CA under its root, the template matrix, filterable findings with source, confidence,
evidence and fix scripts (never removal scripts), the addresses of the run, this computer's certificates, decommission readiness, which right unlocks which
check, Quantum Readiness, run details) and `run.log`; also `template-matrix.csv`, `endpoints.csv`, `local-certificates.csv`,
`decommission-readiness.csv`, `QuantumInventory.csv` and `.json`, `issued-certificates.csv` (with the option) and the CA certificates the
run read as public `.cer` files.
`docs/USER-GUIDE.md` explains every page and report section.

To see what the report looks like without a domain, run the demo (it uses sanitised `example.test` data only):

```powershell
.\demo\Invoke-MspkiDemo.ps1 -Open       # writes out\demo\report.html and findings.csv
```

Exit codes: `0` passed · `2` informational · `3` warnings · `4` failures · `5` incomplete (a check could not be
completed: unsupported here, an error, a CA or service that could not be asked) · `6` incomplete (permissions). When several apply,
the order is 4, 6, 5, 3, 2, 0. A check that is not applicable or skipped by design does not make a run incomplete, and neither does a
check that only an administrator can complete (it says **needs rights** instead; `docs/REQUIREMENTS.md` §2). Watch-list results, the
OCSP response-cache note, Quantum Readiness and a migration plan never change the exit code or the score.

## Using the window

Most people use the window. Start it from a normal Windows PowerShell 5.1 prompt (the blue one, not PowerShell 7):

```powershell
.\Start-MspkiHealthCheckGui.ps1
```

If it says it needs a single-threaded session, start it as `powershell.exe -STA -File .\Start-MspkiHealthCheckGui.ps1`.
A step-by-step guide for testers is in [the guide for test round 2](docs/TESTING.md).

**Run health check** (F5) starts the same read-only check as the command line and writes the same files to a new folder under `out\`.
While it runs, the Overview draws the discovery map as the run finds CAs, addresses and servers, and the window stays usable. **Esc**
stops the run; what was found so far is kept and marked as partial. **Ctrl+O** opens an earlier `results.json` without scanning
anything. **Run options**: the timeout for each probe, *Skip network* (read Active Directory only), *Use the system proxy* and *Also probe
the NDES admin page*, all off by default, as on the command line.

The window has twelve pages. Ctrl+1 to Ctrl+9 open the first nine, from the top of the navigation pane; Learn is F1. The two planning
pages have a letter instead of a number, because Ctrl+0 fits the map: Ctrl+Shift+Q opens Quantum Readiness and Ctrl+Shift+M opens Plan a
migration. Every key is also in the page's tooltip and in the command palette (Ctrl+K), and **Shift+F1** shows all keys of the window in
one list.

| Page | Key | What it shows |
|---|---|---|
| Overview | Ctrl+1 | A one-line headline; the health score (0 to 100) with its band and what holds it down, or "Partial score" when some checks could not run; two lines under the headline, **How sure** (for how many findings the run found the cause) and **Not checked** (what the run could not read); one bar per area (CA hierarchy, Revocation, Publication, Enrollment security, Enrollment services, Directory) that opens its findings; **What to do next**, the most urgent actions with their probable cause; the discovery map with **Replay discovery**; **Executive summary** |
| Findings | Ctrl+2 | Every finding, with search, status chips, severity, category and confidence filters, grouping, sorting, copy and CSV export of the filtered view |
| CAs and templates | Ctrl+3 | Views of the estate. **Hierarchy**: every CA under the CA that signed it, one block per root, with its type, validity and time left, CRL state, templates served and certificates issued when known; an offline root is shown as expected to be off, never as a fault. **Templates**: which CA publishes which certificate template, and whether Active Directory and the CA agree, with search, filters, a details pane per template and CSV export. **Issued certificates** (only when the run option was on): what each CA issued, what expires within 30, 60 and 90 days, top requesters, and a searchable table. Also **Addresses**, **This computer** (its certificates), your **Watch-list**, and, from a CA's pane, **Can I retire this CA?** |
| Discovery map | Ctrl+4 | The whole map: zoom (Ctrl+plus, Ctrl+minus, Ctrl+0 fits), search, "Only problems", replay, PNG export, and the same objects as a tree for screen readers. The **Migration** view draws the plan of a move in three states (Now, During cutover and After) |
| Timeline | Ctrl+5 | What runs out when, counted from the time of the run: CA certificates per generation, CRLs with the copy served at every address, and the chain of a certificate with the result of each AIA and CDP address |
| Objects | Ctrl+6 | Everything the run found, by type, with search and "Only objects that need attention"; each object shows what it is, where it exists, where it is expected but missing, and its related objects |
| PKI services | Ctrl+7 | Web Enrollment, CES, CEP, NDES/SCEP, OCSP and the Intune connector; "not found", "cannot be checked from here" and "not checked in this run" are kept apart |
| History | Ctrl+8 | The runs saved in the output folder (only read), the score over time, and **What changed** between the run on show and the run before it or any run you choose (**Compare**) |
| Run log | Ctrl+9 | The run step by step, with a filter |
| Quantum Readiness | Ctrl+Shift+Q | Planning for post-quantum cryptography: the stage (1 Know to 4 Transition) with its conditions and the next step, the CA certificates against 2030 and 2035, each hierarchy, the inventory of algorithms with CSV and JSON export, and what to plan. Never changes the score or the exit code; no fix scripts |
| Plan a migration | Ctrl+Shift+M | A plan for replacing one PKI server: whether it can be moved, what you need before you start, what depends on it, and a runbook you copy one step at a time. It plans and never acts, and never changes the score or the exit code |
| Learn | F1 | The PKI words of the window in plain language, with search; a **learning path** of seven short stops for someone new to PKI; **All keys**, the list of every key of the window |

- **What to do about it.** Every finding that is not passing opens a guided walkthrough. It begins with one card that says how far the run
  got with the cause. **Cause found** (a closed frame and a check mark) names the cause and its evidence. **Not decided yet** (a dashed
  frame and a question mark) says which causes fit, which ones the run ruled out and why, the one quick look that decides, what each result
  of that look means, and what to do then. Below the card: what the finding means, the likely causes in order (a cause
  the run saw evidence for is marked **Observed in this run**), each read-only check with a copy button and a box to tick (kept with the
  run in `gui-state.json`), how to fix it and who fixes it, and the sources. Buttons there only copy text: the window never runs a check.
  The advice is data in `src/Knowledge`, listed with its dates in `docs/KNOWLEDGE-SOURCES.md`; a cause is probable, never proven.
- **Executive summary.** One printable page for a manager: the headline, the score, the areas, the first three actions and what was not
  checked. It is written as `executive-summary.html` in the run folder and opens in the browser.
- **Explain mode and the tour.** The **Explain** button underlines the PKI terms on the page and says what each one means when you point
  at it. After the first run a five-stop tour of the window is offered once (Ctrl+K, "tour", to take it again), together with the
  learning path.
- **Learning path.** On the Learn page (also on the welcome card, and Ctrl+K, "learning path"): seven stops of about two minutes, from
  what a CA is to moving one to a new server. Each stop shows the real thing from your own PKI when a run is on show, and from a
  fictional example company when none is; it says why it matters, names its public sources and ends with one thing to try in the window.
  It never changes the score or the exit code.
- **A page that waits says why.** Before the first run every page says what to do; while a run is going on it says that, and points to
  the Overview, which shows the run live.
- **Command palette and keyboard.** **Ctrl+K** finds any page, command, object or finding by name (Up and Down move, Enter opens, Esc
  closes and puts you back where you were). F6 and Shift+F6 move between the navigation, the command bar, the page and its details;
  Alt+Left goes back in the details; Ctrl+F searches the page. Notices appear briefly at the bottom right instead of message boxes.
- **Themes.** The window follows Windows (light or dark) by default; the theme button in the title bar (or Ctrl+K, "theme") cycles
  follow Windows, light and dark. With Windows high contrast on, the window uses the high-contrast colours whatever the choice; with
  Windows animations off, nothing moves.
- **Away from the office.** When no domain controller answers (a laptop at home without VPN), the window says that only this computer
  was checked and asks you to connect and run again. It still shows what this computer holds on its own: its certificates from the
  company PKI, each with its chain checked from this computer's own stores (nothing is downloaded), the roots copied from AD earlier, the
  enrollment history and the autoenrollment errors.

- **Copy fix script.** When the run confirmed a cause that a lab-proven repair script covers, the finding's details show a **Fix script**
  card. The script screen says which cause it repairs, why the fix works, the risk, the rights needed and where to run it, the values
  filled from the finding (anything uncertain stays `<REPLACE-ME:...>`), how to verify and how to undo, and how it was proven in the lab.
  The window **never runs it**: you copy or save it, read it and run it yourself (`docs/USER-GUIDE.md`, "Copy fix script"). The catalog
  holds 44 scripts: 29 are offered, 14 are under revision and 1 is withdrawn.

### Rules worth knowing

- **A results file opened from disk is a read-only report.** It offers no fix scripts, even if this tool saved it. Run the check again.
- **A removal script** (one that deletes something) appears only after you type the CA's name to confirm. It is never in a report.
- **Your watch-list**, Quantum Readiness and the note that an OCSP responder answered from its cache never change the score or the exit code.
- **"Confirmed through an address you listed"** means: a SCEP address you typed resolved, answered as NDES with a certificate of one of
  your Enterprise CAs, and matched a server the run already suspected. A listed address never adds a server.

The window only shows and filters what the engine found; it checks nothing itself, and it changes nothing on any server.

### Known limitations

- **It does not find every fault, and it does not always know the cause.** An independent check (26 December 2026) planted 16 faults that the
  tool had never met. It saw 10 of 16, its first cause was fully right for 1 of 16, and for 5 it said something that was not true. The faults it
  was built against were all found and explained. Since then it calls a cause **the** cause only when the run proves it; otherwise it says
  **Several causes fit** and names the one quick look that decides. Those 16 are repaired: all are seen now (two of them only by an
  administrator), and none gets a wrong cause. But of six more new faults, tried for the first time after that, it saw five, and its first
  answer to three of them was wrong or misleading (since repaired). So **no finding does not mean that nothing is wrong**, and the first line
  of a list of causes is a place to start, not a verdict.
- OCSP is asked with the GET form only. A responder or a filter that refuses the POST form, which some clients use, looks healthy here.
- Read-only and anonymous web checks: a page that needs a sign-in shows as "answers" (for example HTTP 403), never as working.
- The Intune Certificate Connector is only checked on the computer that runs the tool; its state in Intune (Microsoft Graph) is not read.
- Without the CA database reader (`CertificateAuthority.View`, not in-box on clients) NDES is found from template permissions and
  service accounts instead of from the issued certificates.
- A CA that does not answer over DCOM is not read. The tool then asks that CA host, read-only, whether Certificate Services is running
  (the CA host decides whether your account may ask): "service not running" (Confirmed), "this account was refused"
  (Inferred, only when the service is known to run), or "cause not known" with ranked causes. It never guesses a refusal from timing.
- Some fix scripts are under revision and are not offered; their findings keep the guided steps.
- A service that could not be asked at all (for example CES and CEP on a CA host whose HTTPS is broken) is "could not be tested",
  kept apart from "not found".
- Web Enrollment, CES or OCSP on a server that nothing in AD or the certificates names cannot be found: the tool never scans.
- Results written before the object graph (results.json format 1) open without the Objects page and service instances.

## Safety

- Read-only. It never enrolls, requests, revokes, publishes, restarts or changes anything. It writes only
  to its output folder. Fix scripts are shown and copied, never run by the tool.
- It never sends credentials to an enrollment endpoint: CES, CEP and Web Enrollment are asked anonymously, and an answer of "sign-in
  required" is reported as found and answering.
- It probes only hosts and URLs it found in authoritative sources. No network or port scans.
- When the read of a CA fails, one read-only query of the state of the one service `CertSvc` is made on that CA host (a host named
  by Active Directory), with the in-box `Get-Service`. Nothing is started, stopped or changed. For hosts without a reverse DNS record
  the DNS server is asked whether the reverse zone exists (DNS queries only).
- IIS state (administrator only): when an address on a web server that is not a CA fails in a way a stopped site or application pool
  would explain, the tool reads the web service, site and pool state on that host over WinRM (the IIS management provider). Read-only.
- Watch-list: one TLS handshake with each address you list yourself, and nothing else (no web request, no sign-in).
- Before it calls a CA host gone, or a published DNS alias missing, it asks the forest's own DNS servers directly; for a CA host it also
  searches the global catalog for the computer account.
- No `Invoke-Expression`, no `Add-Type` that compiles code (it only loads assemblies that come with Windows: the WPF assemblies for
  the window and `System.Web.Extensions` to read large results files), no encoded commands, no downloaded code.
- It never reads or exports private keys, passwords or challenge passwords.
- NDES: by default it sends exactly two anonymous GET requests to a NDES host (SCEP GetCACaps and GetCACert). A third,
  anonymous request to the admin page is sent only with `-IncludeNdesAdminProbe`, because an admin page that is wrongly
  open to anonymous users creates a one-time challenge password when it is requested (a write on a remote server). The
  response body is never read. It never enrolls and never follows a redirect. The same two requests (never the admin page) go
  to the standard SCEP path on each Enterprise CA host, a host proven to be PKI by Active Directory (ruling G1-6 of AUDIT-6B).
  A computer that may enroll for NDES RA certificates only through a group is asked only when its computer object carries an
  HTTP service name, and at most five such computers per run; the others are named in the results and the run limits (G1-2).
- LDAP locations named in certificates are contacted only when they are the selected domain controller, a domain controller
  of the forest, or a host in this forest's own DNS domains named by AD, the CA or a verified download: a directory bind sends the Windows credentials of the user running the tool, so it is never
  sent to a host named by a (possibly downloaded) certificate. With `-SkipNetwork` only the selected domain controller is used.
- Links inside a certificate that was downloaded from an AIA location are followed only when that certificate is proven to
  be the expected issuer (the signature of the certificate that references it verifies with its key).
- Links inside a downloaded CRL (Freshest CRL, delta CRL locations) are followed only when the CRL's signature verified with a
  discovered CA certificate.
- Web checks are anonymous and direct (no proxy). A redirect to a host that no authoritative source or verified object named is
  recorded and not followed, and a redirect is followed only to the same port or to the standard web ports 80 and 443. The TLS versions offered are set explicitly (1.2, 1.1 and 1.0, and 1.3 where
  the .NET Framework has it) for the run only and restored afterwards.
- The Intune Certificate Connector is detected on the local computer only.
- Quantum Readiness reads the operating system recorded in Active Directory for the PKI servers the run found and for this computer,
  and no others: the tool never lists your domain's computers.
- Remote registry reads (administrator only, AUDIT-6B A6B-51): an administrator's run opens one remote management session
  (WS-Management, WinRM, TCP 5985, Kerberos as the running account) to each Enterprise CA host that AD names, and reads, with the
  read methods of the in-box WMI registry provider `StdRegProv` only, the CA's settings under
  `HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\<CA>` (auditing, policy and interface flags, and the CA's own
  security). On a host that answered as NDES in the same run, it reads the three template names under
  `HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP` (ruling B4-15). When Certificate Services was read as not running, the same session
  type reads why it stopped: one `Win32_Service` query of `CertSvc` (exit codes and start mode; A6B-41). Nothing is written and no command, process or service is created on
  those hosts; a normal user is refused and the report says "needs rights". For Quantum Readiness the same session also reads the CA
  host's Windows version and update level and which key provider the CA uses (never the key). Security software sees a WinRM logon of the running
  account and WMI method calls on `root/default:StdRegProv` (event logs such as Microsoft-Windows-WinRM/Operational and
  Microsoft-Windows-WMI-Activity/Operational on the CA or NDES host).
- Warn your security team before a run. The tool reads every template with its security descriptor, the CA properties,
  the CA database view and SCEP capabilities, and, for an administrator, the remote registry and IIS reads above; directory and CA monitoring
  may see that as reconnaissance.

## Testing on a real domain

[docs/TESTING.md](docs/TESTING.md), the guide for **test round 2**, walks a tester through the window step by step in plain language (a first run, every page, the
executive summary, keyboard only, themes, away from the office, a run as an administrator), says what each step should show and which
files to send back (they contain real names and must never be committed or posted publicly).

## Status

This is **v0.1.0-test2**, the release of test round 2. What changed since the release before it (**v0.1.0-test1**, 2026-11-29; its plan is
[docs/TEST-ROUND-1.md](docs/TEST-ROUND-1.md)) is listed under "0.1.0-test2" in [docs/CHANGELOG.md](docs/CHANGELOG.md).

- **Last independent check.** `docs/CHECK-5.md` in the project repository, 2026-12-26, of the code after this release: ready after the listed
  fixes; 29 findings, one of them a release blocker. What was done about each is in `docs/FIX-5.md` (same place), with tests that failed before
  each fix. Those fixes have not been checked independently, and no release holds them yet.
- **Last full audit.** The test1 build passed the fourth audit **with conditions** ([docs/AUDIT-4.md](docs/AUDIT-4.md), checked in
  [docs/AUDIT-4-VERIFY.md](docs/AUDIT-4-VERIFY.md)), and the conditions are now met. That audit does not cover what came after.
- **Not tried by a person yet:** a real Windows contrast theme, a screen reader, and real 125 % and 150 % screens. Testers are asked to.

What is planned next is in [docs/ROADMAP.md](docs/ROADMAP.md); history in [docs/PROGRESS.md](docs/PROGRESS.md), requirements in
[docs/REQUIREMENTS.md](docs/REQUIREMENTS.md).
## Development

Tests use Pester 5 or later on the development machine only. Run them through the harness, which cleans up after itself
([docs/TESTING.md](docs/TESTING.md)): `powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1`.

Author: ED

## Licence

MIT, see [LICENSE](LICENSE). Copyright (c) 2026 ED. The release zip includes the same file.
