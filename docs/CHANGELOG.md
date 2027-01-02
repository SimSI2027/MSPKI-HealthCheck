# Changelog

## Unreleased

### Added
- A **learning path** on the Learn page, for someone who has never seen a CA: seven stops of about two minutes (What a CA is, How trust
  flows, Where a certificate points, Why a CRL can stop a company, Who may enrol, What quantum changes, How a CA moves). Each stop shows
  the real thing from your own PKI when a run is on show and from a fictional example company when none is, says why it matters, names
  its public sources and ends with one thing to try. The welcome card and the "New here?" note offer it. It never changes the score or
  the exit code.
- **How sure** and **Not checked**, two lines under the headline of the Overview, always in the same place: for how many findings this
  run found the cause, and what it could not read.
- One card at the top of "What to do about it" that says how far the run got with the cause. **Not decided yet** lists the causes that
  fit, the ones this run ruled out and why, the one quick look that decides (with a Copy button), what each result of the look means and
  what to do then. **Cause found** has its own frame, sign and word, so the two are told apart without colour. The report says the same.
- **All keys** of the window in one list: Shift+F1, the button on the Learn page, or Ctrl+K, "keys".
- The **Plan a migration** page (Ctrl+Shift+M), the eleventh page of the window: a plan for replacing one PKI server, made from what the
  run read. Choose a server (an offline root can bring the results file made on the root itself); read the answer in words, with what you
  need before you start and what the run did not read; see what depends on the server; follow the runbook, which you copy one step at a
  time; after the move, compare with the run made before it, and export the plan. The page plans and never acts: it runs no command and
  never changes the score or the exit code. A plan from a results file opened from disk is for reading only.
- The **Migration view** of the Discovery map: the plan of a move in three states (Now, During cutover and After), with the cutover order
  as numbers and blockers and coexistence marked by shape and word as well as colour. With Windows animations off, nothing moves.
- Keys for the two planning pages: Ctrl+Shift+Q opens Quantum Readiness and Ctrl+Shift+M opens Plan a migration. Ctrl+0 still fits the map.
- **Weak today**, a health check that counts in the score: a Warning for a CA certificate, a CA's signatures or a published template with
  SHA-1 or MD5 signatures, RSA keys under 2048 bits, elliptic curves under 256 bits (whatever the curve is called) or DSA keys.
- Quantum Readiness counts the certificates each CA issued per algorithm and level, when the run reads them (the option *Also read what
  each CA has issued*, which now also reads the key algorithm and length). Stage 4 uses these counts; they are in the finding of that CA and
  in `QuantumInventory.json`.
- One plain line under each of the four stage names on the Quantum Readiness page and in the report.
- **What happens when the root CA is off**: for an online root with other CAs under it, a check says how long those CAs can do without the root (as
  long as its CRLs last; a delta CRL counts too, because Windows needs both), warns when that is less than 30 days, and explains why a CA then does not start any more, what helps at once and what
  settings stop it from coming back.
- **When to sign the next CRL**: for a root CA the finding and the Timeline name the date by which it must sign its next CRL, and the date after which the CAs under it no
  longer start.
- Migration plan: the services on other servers that work with the CA, steps for a managed service account, and own texts for a server without a CA.

### Changed
- A page that has nothing to show yet says why, in the same words on every page: before a run what to do, during a run that the run is
  in progress (no page tells you to start the check that is already running), and after Cancel that the run is stopping and that what
  was found is being saved.
- The welcome card says what a run gives you, how long it usually takes and that Cancel keeps what was found.
- One wording on every page for a list that a search or a filter emptied ("No finding matches the search and the filters.") and for a
  run that has none of what a page shows ("This run found no ...").
- On a very wide window (above 1,920 pixels) the Overview, Quantum Readiness and Plan a migration keep a largest reading width instead
  of running across the whole screen.
- The theme button in the title bar can be reached with Tab.
- **The tool says when it cannot tell.** It names a cause only when the run proves it. Otherwise it says *Several causes fit*, lists them, strikes out those the run disproved, and names the one quick look that
  decides. A fix script is offered only for a proven cause.
- The removal scripts look for a sign of life of the CA itself and stop when they find one. A server that is gone does not prove that its CA is gone: it may have been moved.
### Fixed
- **The runbook can no longer rename a CA** whose name holds the name of its old server. Every step is now a command that runs as copied, or a step done by hand that says so.
- The runbook says that the CA's key stays on the old server when only the role is removed, and how to delete it.
- No more Pass for: a root CA's CRL that has run out, a root that is nowhere in the directory, a delta CRL at the address of the base CRL, a certificate that is not valid yet, an unknown hash, an unproven signature.
- Now seen: a paused CA, a CA that holds every request, a CA that refuses this computer, a server name with one dead address, a template in which nobody may enroll, a redirect to a server that is gone, a CA service that
  is disabled, an NDES server that stopped answering, and a responder that needs a restart.
- A certificate bundle (PKCS #7) at the address of a CA certificate is recognised instead of called a wrong certificate.
- The window keeps a choice made before a page was built, its notices cover nothing, the Findings list shows two lines of a message, and the planner's pages fit the smallest window.
- **The runbook of a CA move was followed step by step in a real move**, there, back and there again, and corrected: the web folder and its files are made on the new
  server before the alias moves (they were missing, and every CRL address would have failed); the long CRL is really long (no delta CRL); steps wait until the CA
  answers; the audit policy moves too; the right to write comes before the first CRL; every command can be copied and run; the way back also brings back the
  certificates issued in between.
- The plan says when it cannot know whether the policy web service (CEP) runs on the server, instead of saying that there is none.
- When the server of a CA no longer exists, what that CA left behind follows from the one finding about it, so the Overview leads with it.
- History opens at once for a results file that was just opened: a large file is no longer read twice.
- The warning before the CRL of an offline root runs out also comes for a CRL that lasts only a day or two. The lead time was rounded to whole days, so there was none.
- A read of issued certificates that was cut short (the row limit, or a cancelled run) is "partly read", with the CA, the number and the
  reason, and stage 4 says "could not check".
- A CA that was uninstalled properly no longer leaves the NTAuth check at Pass while its certificate is still trusted for sign-in: a
  warning names the certificate and shows that no Enterprise CA of the forest has it (it may be there on purpose, which the finding says).
  When the Enterprise CAs could not all be read, the check says "could not check" and names the right and the domain controller.
- With an earlier results file open, the blue read-only bar keeps its height while the run options are open, at every window size.
- Windows contrast themes: the focus ring on a selected row (the page list, the Timeline) stands out clearly from the row.
- "CAs and templates": the Hierarchy list shows four CAs at the smallest window size (it showed three), and the rounded corners of the
  card are whole in the Watch-list view too.
- An object's details say "Quantum-vulnerable" instead of an internal word, and the date column of the Quantum inventory holds its dates.
- A certificate that has only a CA's common name is called a lookalike, with its own advice, no longer that CA's current certificate.
- Quantum Readiness says "could not check", and why, in three uncommon cases where it said "Not met".
- Every list, table, tree and drop-down of the window shows where the keyboard is, with a ring that stands out from the row in the light
  and the dark theme and in every Windows contrast theme. (History showed nothing; others showed only which row was chosen.)
- The fix scripts and their guide no longer name documents that are not part of the product.
- When one server is off, the Overview's first action is that server, and the findings that follow from it say so. Before, one server that was
  off looked like several separate problems.
- NTAuth: a certificate that only looks like one of your CAs no longer passes, and the warning about a CA that is not in the forest states what
  was seen and names the reasons why it may be there on purpose (a cloud CA, a third-party CA, another forest, your own root).
- Offline-root import: when the root's certificate is not in the directory, the message says what to do next.
- Migration plan: every fact in plain words, no raw data; the HTML page is complete; a CA name with quotes or a dollar sign is one safe value in
  a command; on a server without a CA the names move only after its roles run on the new server.
- RP-34 removes and restores every HTTP binding by its exact name. An IPv6 binding could not be removed, and its undo line was wrong.
- RP-16 and RP-34 say first when the window is not elevated. Before, RP-16 said that Web Enrollment is not installed.
- RP-41 says which CAs it is for (the server was lost or wiped without uninstalling), handles earlier certificates of a renewed CA, and says what to do
  when it is the only certificate on the list.
- "CAs and templates": filters, sorting and the CA choice are about twice as quick in a window that has been in use for a while.
- A repair tried in a real PKI (55 faults planted one by one, both kinds of account): many findings now name the true cause first. A cut-off, empty,
  foreign or old file on a web server; a name that leads to the wrong server; a blocked port against a stopped web server (the state of the server is
  read when your account may); an expired, foreign or missing web certificate of the enrolment service; an NDES that names a missing template; a CA
  that was simply stopped; an OCSP responder that started while its CA was off.
- A web server that sends its answer drop by drop no longer holds a run for many minutes: one time limit covers the whole answer.
- Issued certificates: dates are in UTC, and "expired" no longer counts revoked certificates; the numbers equal those of `certutil` on the CA.
- The same result under every Windows language setting (with Turkish settings some findings were missing).
- An output folder that is read-only, full, missing or very deep: one plain sentence, not a raw error. `-SkipNetwork` no longer makes a run "incomplete".
- "Cancel" stops a run within seconds, also while the CRLs are judged. The score ring and the bars follow a theme change during a run.
- A short server name in a certificate is no longer called an alias without a DNS record when the full name beside it resolves. A watched address behind
  a slow name server is reported as that, not as a silent port.
- An administrator's run also reads the state of a web server whose PKI address is a second DNS record of a computer with another name (it asks the
  computer by its own name), so a blocked port, a stopped site and a stopped pool are told apart there too.
- A run is about a third shorter where servers of the PKI answer on no web port (121 s became 80 s in the test lab, with the same findings): a port
  that let no connection in is waited for once, not once for every address on it.
- Typing in the filter of Findings is three times as quick with thousands of findings. The Run log reads well with a screen reader.

### Changed
- A Quantum Readiness stage counts only when every stage before it is met. One certificate no longer lifts a PKI to stage 4; that it is
  already in use stays on the page as its own sentence.
- RP-16 (Web Enrollment sign-in) checks that `/CertSrv` exists on this server and stops, with nothing changed, where it does not.
- RP-16 and RP-34 end with the exit codes 0, 1 and 2 like the other scripts (43 of the 44; RP-33 is withdrawn).
- **RP-37 and RP-41** (the directory entry and the NTAuth certificate of a retired CA) are now offered: 29 Offerable, 14 Under revision, 1 Withdrawn. They need the
  proof that the server no longer exists and the typed name of the CA, and they are never one-click fixes.

## 0.1.0-test2 - 2026-12-13

A test release. It lists everything that changed since **v0.1.0-test1** (2026-11-29).

### Added

**Fix scripts**
- **"Copy fix script".** When your run confirmed a cause that a repair script covers, the finding shows that script, in the window and
  (except removal scripts) in `report.html`. Only scripts that were proven in a test lab are offered. The tool never runs a script: you
  copy or save it, read it and run it yourself.
- The catalog holds 44 scripts: **27 Offerable, 16 Under revision, 1 Withdrawn**. Only Offerable scripts are ever offered. A finding
  that a script under revision is about says so; use the guided steps.

**Checks**
- CA-side settings, read-only, for accounts that may read them: auditing, the flags behind ESC6, ESC11 and ESC16, and who holds "Manage
  CA" / "Manage certificates" (ESC7). Others get "needs rights". Also ESC15 (shown as inferred, not confirmed).
- Real anonymous OCSP requests: a stopped responder, an answer from its cache, and a responder that still says "good" for a revoked
  certificate. Every CA behind a shared responder address is asked about.
- Enrollment web services (CES and CEP): sign-in type, CA, service account, SPN, delegation, relay risk, key-based renewal.
- NDES: the CA it issues from, its template names (administrator), and a warning when its CA does not answer. A SCEP address you list
  can confirm a server the run already suspects ("Confirmed through an address you listed").
- IIS site and application-pool state on a web server that this run saw serving a PKI address, when the account is an administrator
  there.
- This computer's certificates from the company PKI; leftovers of retired CAs; Cert Publishers membership; decommission readiness; two
  or more hierarchies shown each under its root.
- **Watch-list** (`-WatchAddress`, and in the window): one TLS read of each address you list.
- A **lookalike leftover** warning: a certificate that copies a CA's name, or sits in its directory object, without any of its keys.

**Quantum Readiness** (planning information for the move to post-quantum cryptography)
- A new section in `report.html` and one line in its summary: a stage (1 Know, 2 Prepare, 3 Pilot, 4 Transition) with the next step, CA
  certificates against the 2030 and 2035 dates, one verdict per hierarchy, findings PQ-01 to PQ-12, CA platforms, templates and an
  inventory of algorithms. New files: `QuantumInventory.csv` and `QuantumInventory.json`.
- It never changes the score or the exit code, and has no fix scripts. A guide: `docs/HOWTO/quantum-readiness.md`.
- The **Quantum Readiness page**, the tenth page in the navigation pane (no Ctrl+number key; Ctrl+K and "quantum" opens it): the stage with
  its conditions and the next step, the 2026 to 2040 timeline, a card per hierarchy, the inventory with filters and CSV and JSON export,
  what to plan, and what was read. The Overview has one line that links to it.
- Each condition of a stage is met, not met or "could not check". What the run could not read is never "not met": the line names the exact
  right and server, or says that a server did not answer, that the run made no network requests or that this Windows cannot verify the
  algorithm, and the stage is marked partial.

**The window**
- "CAs and templates" page (Ctrl+3): hierarchy, template matrix, issued certificates (run option), addresses, this computer's
  certificates, watch-list, and "Can I retire this CA?".
- A read-only bar over a results file opened from disk, a CA certificate view, run thresholds, and "Which right unlocks which check".

**Output and options**
- `results.json` gains the hierarchy, template matrix, address table, this computer's certificates, watch-list, decommission readiness
  and, with the option, the issued-certificate list. Older results files still open.
- New files: `template-matrix.csv`, `endpoints.csv`, `local-certificates.csv`, `issued-certificates.csv` (with the option),
  `decommission-readiness.csv`, and the CA certificates the run read as `.cer` files.
- New options: `-IncludeIssuedCertificates`, `-IssuedCertificateMaxRows`, `-DecommissionCA`, `-WatchAddress`.

### Changed

- A script is offered only for a cause the run confirmed, never by status code or topic alone. When several fit, you choose.
- An administrator-only check that could not be made says "needs rights" and no longer makes a run "incomplete" (exit code 5 or 6). A
  score computed without those checks is shown as partial and names what was not read. Exit-code order: 4, 6, 5, 3, 2, 0.
- Watch-list results and the note that an OCSP responder answered from its cache keep their own status and never change the score or
  the exit code.
- A CA whose server this computer cannot resolve or reach is no longer called "retired". Retirement needs positive proof.
- "Open report" for a results file opened from disk builds a new read-only report; it never opens a report found beside the file.
- Scripts that take a backup write it under `%ProgramData%\MSPKI-HealthCheck\Backups` (Administrators and SYSTEM only).
- Fix-script exit codes 0, 1 and 2 (see `docs/USER-GUIDE.md`) in 41 of the 44 scripts; RP-16 and RP-34 (offered) and RP-33 (withdrawn) still
  end differently. A script that restarts Certificate Services waits until the CA answers again.
- Some scripts wait for a service, application pool or site that is starting or stopping before they change anything.
- A CA's certificates are identified by their **keys**, not by their name or the name of the directory object that holds them.
- "Needs rights" names the exact right and the server or CA, for example "local Administrators on <server>" or "the Read permission on
  the CA <CA>".
- The window, the report, the exports and the copied fix scripts use plain words. The header of a copied script says the day it was proven
  in a lab, and a script that is not offered yet says why in one plain sentence.
- RP-16 (Web Enrollment sign-in) says before it starts, and in "Where to run it", to run it only on the server the health check named: it does
  not yet check that `/CertSrv` exists there.
- "CA auditing" is no longer a Pass when only the CA's audit filter was read: it says **Partly checked** and names the Windows audit
  policy that was not read.
- DSA is classed as weak today (not approved for new signatures, FIPS 186-5), in the finding, its title and the key of the Quantum
  Readiness page.
- A SCEP server is confirmed if any one of the addresses you listed for it passes the checks.
- The scripts that back up web server (IIS) settings keep the copy only in their own backup folder, not also in IIS's backup store.
- The report, `results.json`, every CSV and JSON file and the run log name the full version of the build, as the title bar does (for example
  0.1.0-test2, not 0.1.0). Each CSV file has a new last column for it, `ToolVersion`.
- The testers' guide (`docs/TESTING.md`) is the guide of test round 2; the plan of round 1 is marked as the earlier round.

### Fixed

- Many first causes corrected (a stopped web site or pool, a wrong TLS certificate on an alias, a stopped CA behind a CES, an Online
  Responder serving cached answers, double escaping, a wrong Content-Type).
- NDES answering HTTP 500 is a failing service; CRLs published in AD are checked even when the CA cannot be read; a CES that ends every
  TLS handshake is a failure.
- Runs from a computer of a second domain: accounts of the other domain are read; times from the directory are UTC.
- The forest-trust line names every namespace of the partner forest and its encryption setting.
- Post-quantum (ML-DSA) certificates and CRLs are verified with Windows' own verifier instead of making the run "incomplete"; if Windows
  cannot verify an algorithm either, the result says "Not checked". A CA certificate is no longer reported as fine when its signature was
  not checked, and post-quantum keys show their level instead of a size of 0.
- A newer certificate that only copied a CA's name could make the OCSP check report a false failure. The check now uses only the CA's
  current, trusted certificate.
- A results file that is edited or partly unreadable still gets a read-only report, with one line saying what could not be read.
- A Pass about an LDAP CRL location could disappear when it was merged with another check of the same address.
- The Discovery Map's address labels, and the Cert Publishers finding for a CA whose templates publish in another domain.
- An administrator's read of a CA, NDES or web server setting of an unexpected type no longer turns the whole read into an error.
- Quantum Readiness said "not met" for conditions the run could not judge: CA servers it could not read, templates it could not read, or a
  post-quantum chain that this Windows cannot verify.
- The first result shown in a window held it for almost two seconds.
- The footer of the Timeline counts a lookalike certificate apart, not as one more generation and CA. A card on the PKI services page
  shows one line for the same "could not check" on several CAs.
- The Overview's CA cards hid the CA's name behind a long badge when a right was missing. The badge now says the state only, and the missing
  right has a line of its own.
- On "CAs and templates", the rows of "This computer" and of the watch-list kept their old width after the window was made smaller, so the
  status was cut.
- Quantum Readiness blamed missing rights for CA platforms and key providers it had not read, whatever the cause. It now gives the real
  reason.
- Advice texts pointed to a document that is not in the release. They now say what to do in plain words, and name a fix script only where it
  is offered.
- The release zip holds the animation that README.md shows.
- RP-37's record of its lab proof names the run that proved its present text.
- RP-03 fills the DNS alias from the finding and says "fixed" only after the name really resolves.
- Window: map labels, high contrast, layout at the minimum size and at 125 % and 150 % scaling, keyboard order and screen-reader names,
  responsiveness on large estates.

### Safety

- Fix scripts are offered only for a check run live in the window on this computer. A results file opened from disk offers none.
- Removal scripts appear only behind a typed confirmation of the CA's name, and are never written into any report.
- Several scripts were repaired or withdrawn from offer because they could have acted on a healthy or running system.
- A removal script is offered only on a finding about the very object it removes.
- The scripts that remove a retired CA's AIA, CDP or KRA objects (RP-38 to RP-40) save every value first, name what an undo cannot
  restore, and handle CA names with special characters. RP-39 removes all of that CA's CDP objects.
- The health check never needs Domain Admin or Enterprise Admin. (Some repair scripts, which you run yourself, do, and say so.)
- Quantum Readiness never lists the computers of your domain: it looks only at the PKI servers the run found and at this computer.
- Unchanged: the scan engine is read-only; Windows PowerShell 5.1 and in-box components only; no installation and no configuration; only
  servers and addresses from authoritative sources (and addresses you list yourself) are contacted; web requests are anonymous; a normal
  domain user is enough.
