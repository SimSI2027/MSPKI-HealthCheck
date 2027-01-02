# MSPKI Health Check: user guide

This guide is for the people who run the tool and read what it says: PKI administrators, system administrators and the people they
report to. It describes the test release v0.1.0-test2. For a step-by-step test script see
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

**The health check never needs Domain Admin or Enterprise Admin.** It is built for a **normal domain user** first. Most checks need
nothing more: reading AD, asking each CA for its properties, and downloading certificates and CRLs anonymously. Some checks need local
Administrators on one PKI server, or a permission or role on one CA, and the report names exactly which. (Running a repair script is a
different thing: you do that yourself, and some scripts need Enterprise Admins or another administrator role; section 6.)

A few checks need more, and say so instead of guessing:

| Check | What it needs | What a normal user sees |
|---|---|---|
| CA-side settings (auditing; the flags and permissions behind ESC6, ESC7, ESC11, ESC16) | Local Administrators on that CA host (the tool reads over remote management) | **Needs rights**: the settings were not read and not judged |
| The settings of a standalone root CA, when you run the tool on that root itself | Local Administrators on that computer, in a window started as administrator | `Could not check`: the settings were not read |
| Whether Certificate Services is running on a CA that does not answer | Permission to query that service on the CA host (in the lab a normal user had it) | If refused: "Cause not known", with the likely causes ranked |
| The certificates a CA issued (the issued-certificate inventory, an option) | The CA administration view component on this computer, and the Read permission on that CA | "Component not present" or "needs rights" for that CA |
| Whether a web site or application pool on a web server is stopped | Local Administrators on that web server | The finding says "Could not check" |
| Which templates an NDES server is configured to use | Local Administrators on that NDES server | **Needs rights** |
| Whether the account of a key-based-renewal CES may read its CA | The same right as the CA-side settings (the CA security is read with them) | A note in the CES finding: "not checked" |
| A CA host's Windows version and the CA's key provider (Quantum Readiness) | Local Administrators on that CA host | "Could not check: needs rights" |

**What "needs rights" means.** The check could not be done with the account that ran the tool. It is **not** a pass and **not** a fault:
nothing was judged. The report section **Which right unlocks which check** lists, for each such check, the right it needs and what
happened in this run. A check that only an administrator can complete does not make a normal user's run "incomplete" (exit code 5 or 6);
those codes are kept for checks a normal user is expected to complete and could not.

### Reading a "Could not check" message

"Could not check" (like "needs rights" and "Partly checked") means the tool did not see enough to judge. Read it in three steps:

1. **What was not read.** The message names it, for example the CA-side settings of one CA.
2. **Why.** A missing right, a host that did not answer, a component that is not on this computer, or a run option such as *Skip network*.
3. **What unlocks it.** When it is a right, the message names the exact right and where, in one of these forms:
   - **local Administrators on `<server>`**: membership of that one server's local Administrators group;
   - **the Read permission on the CA `<CA>`**: set on the CA itself (Certification Authority console, the CA's Security tab);
   - **CA Administrator on `<CA>`**: the CA role.

A few lines in the window are still worded more loosely than this; the report has the exact wording.

**Partly checked** means one part was read and passed, and another part was not read. Example: "Partly checked: CA auditing" means the
CA's audit filter is complete, but the Windows audit policy "Audit Certification Services" on the CA host was not read. Check that
policy there yourself.

To see everything, run the tool once as an account with those rights (for example a PKI administrator on a management computer). Compare
the two runs on the **History** page.

## 3. Starting

- **The window** (most people): open Windows PowerShell (the blue one, not PowerShell 7, not as administrator), go to the tool's folder,
  run `.\Start-MspkiHealthCheckGui.ps1`, then **Run health check** (F5). **Run options** hold the probe timeout, *Skip network*, *Use the
  system proxy*, *Also probe the NDES admin page* and *Also read what each CA has issued*; all are off by default. **Thresholds** (also there) apply to this window only.
- **The command line**: `.\Invoke-MspkiHealthCheck.ps1`, with the same options as parameters (README "Usage").

Each run writes a new folder under `out\` (section 8). **Ctrl+O** opens an earlier run's `results.json` without scanning anything.

## 4. The window, page by page

The window has twelve pages; the navigation pane lists them in this order. Ctrl+1 to Ctrl+9 open the first nine, and F1 opens Learn. The
two planning pages have a letter, because Ctrl+0 fits the map: Ctrl+Shift+Q opens Quantum Readiness (the tenth page) and Ctrl+Shift+M
opens Plan a migration. Each key is also in the page's tooltip and in the command palette (Ctrl+K). **Shift+F1** shows every key of the
window in one list (also the button *All keys* on the Learn page).

- **Overview (Ctrl+1).** One headline sentence; the health score (0 to 100) with what holds it down, or "Partial score" when some checks
  could not run; under the headline two lines that are always in the same place, **How sure** (for how many of the findings that need
  attention this run found the cause) and **Not checked** (what the run could not read); one bar per area (CA hierarchy, Revocation, Publication, Enrollment security, Enrollment services, Directory) that opens
  its findings; **What to do next**, the most urgent actions with their probable cause; cards for the CAs in hierarchy order; the
  discovery map with **Replay discovery**; **Executive summary**.
- **Findings (Ctrl+2).** Every result with its status, severity, category, target, confidence and sources. Search, status chips (also
  "Fix script"), filters, grouping, sorting, copy and CSV export of what is shown. Select a finding to see its evidence and, when it
  is not passing, the walkthrough (section 5) and any fix script (section 6).
- **CAs and templates (Ctrl+3).** Section 7.
- **Discovery map (Ctrl+4).** The forest, the CAs, their certificates, the addresses they publish and the hosts that serve them, as the
  run found them. Zoom, search, "Only problems", replay, PNG export; the same objects as a tree for screen readers. **M** on a selected
  object shows it on the map. The **Migration** view draws the plan of a move (section 11).
- **Timeline (Ctrl+5).** What runs out when, counted from the time of the run: CA certificates per generation, CRLs with the copy served at
  each address, and the chain of a certificate with the result of each AIA and CDP address. Under the CRL of a root CA one line says by
  which date it must sign the next one.
- **Objects (Ctrl+6).** Everything the run found, by type: what it is, where it exists, where it is expected but missing, and what it is
  related to. "Only objects that need attention" narrows the list.
- **PKI services (Ctrl+7).** Web Enrollment, CES, CEP, NDES/SCEP, OCSP and the Intune connector. "Not found", "cannot be checked from here"
  and "not checked in this run" are kept apart. A CES or CEP that answers "sign-in required" is shown as **found and answering**: that is
  the expected answer of a working Kerberos or certificate endpoint, and the tool does not sign in to test further.
- **History (Ctrl+8).** The runs saved in the output folder, the score over time, and **What changed** between two runs (**Compare**).
- **Run log (Ctrl+9).** The run step by step, with a filter.
- **Quantum Readiness (Ctrl+Shift+Q; also its line on the Overview).** Planning for post-quantum cryptography. Section 10.
- **Plan a migration (Ctrl+Shift+M).** A plan for replacing one PKI server. It plans and never acts. Section 11.
- **Learn (F1).** The PKI words of the window in plain language. **Explain** underlines the terms on any page; **Ctrl+K** finds any
  page, command, CA, template, finding or fix script by name. If PKI is new to you, begin with the **Learning path** at the top of the
  list (also on the welcome card): seven stops of about two minutes each (What a CA is; How trust flows; Where a certificate points; Why a CRL
  can stop a company; Who may enrol; What quantum changes; How a CA moves). A stop shows the
  real thing from your own PKI when a run is on show, and from a fictional example company when none is. It says why it matters, names
  its public sources and ends with one thing to try in the window. The window remembers the stops you finished. The learning path never
  changes the score or the exit code.

A page that has nothing to show yet says why: before the first run it says what to do; while a run is going on it says that the run is
in progress and that the Overview shows it live; after **Cancel** the Overview says that the run is stopping and that what was found is
being saved.

**Away from the office.** When no domain controller answers, the window says that only this computer was checked and shows what it
holds on its own (its certificates from the company PKI with their chains checked locally, the roots copied from AD earlier, enrolment
history and errors).

## 5. Reading a finding

Every finding says where its information came from and how sure the tool is: **Confirmed** (seen directly), **Referenced** (named by an
authoritative source), **Inferred** (concluded from several facts) or **Unknown**. An inferred result is never shown as confirmed.

A finding that is not passing opens a walkthrough: what it means; the causes that can lead to it; for each cause a read-only check you can
copy and tick off (ticks are kept with the run); how to fix it and who fixes it; and the sources.

The walkthrough begins with one card that says how far the run got with the cause. You can tell its two answers apart without colour:
**Cause found** has a closed frame, a bar on the left and a check mark; **Not decided yet** and **Not proven yet** have a dashed frame
and a question mark. A card that is not decided says, in this order: which causes fit; which ones this run ruled out, and because of
what; the one quick look, with a **Copy** button (it only copies text); what each result of that look means; and what to do then. The
report says the same in the same order.

**The cause is named only when this run can tell it from the others.** Then the heading says **This run found the cause**, with
the evidence. **One cause is left, not proven** and **The usual cause, not proven** are weaker, and say so. Very often several causes look the same from where the tool stands. Then it says **Several causes fit**, lists
them, rules out those that the run disproved, and gives **one quick look** that decides between them. That look comes first: the order of
the list says only how common each cause is, not which one you have.

**What a test with unknown faults says.** In December 2026 an independent check planted 16 faults that the tool had never met. It saw 10 of 16, and
its first cause was fully right for 1 of 16; for 5 it said something that was not true. All 16 are repaired now, and **Several causes fit** comes
from that lesson. But a fault that nobody has thought of yet can still be missed or explained badly. Two rules help: **no finding does not mean that
nothing is wrong**, so when users report a problem and the report is clean, trust the users; and do the quick look before you change anything.

Findings about **leftovers** (for example an AIA or NTAuth entry of a retired CA) are deliberately careful: a CA that is down, or that only
your computer cannot resolve, is not called retired. A CA can also move to another server with its name and key: while its newest CRL is
not overdue, the tool says "moved, or lost a short time ago" and offers no removal. Where the run cannot prove it, it says what it saw. Confirm with the PKI owner before any
clean-up.

A **lookalike leftover** is a certificate in Active Directory that carries a CA's name (or sits in the CA's directory object) but has
none of the CA's keys. The tool identifies a CA's certificates by their keys, not by their name, so a lookalike is never counted as one
of that CA's certificate generations. It is reported as its own warning.

## 6. "Copy fix script", and how to use a script responsibly

A fix script is offered only when **this run confirmed the exact cause** that the script repairs. A finding that merely looks similar
gets the guided steps instead. The finding's details then show a **Fix script** card ("Fix script" chip on the Findings page, the same
card in `report.html`). **Open fix script** shows one screen: which cause it repairs and what confirmed it; why it happens; why the fix
works; the risk, any restart and how to undo; the rights needed and where to run it; the values; the script; how to verify; the lab
proof (inject, detect, fix, verify, undo, with dates). When more than one script fits, you choose; the tool never picks for you.

The catalog holds 44 scripts: **29 are offered, 14 are under revision and 1 is withdrawn**. A finding that a script under revision is
about says so; use the guided steps.

**Opened a saved results file?** It is a **read-only report**: no fix scripts anywhere, even if this tool saved the file. A bar at the
top says so and offers **Run the check now**. "Open report" then builds a new report without scripts.

**Removal scripts** (they delete a directory entry or a certificate from NTAuth) appear only in the window, and only after you **type the
CA's name** to confirm what is retired. They are never written into `report.html`. There are five for a retired CA, to be used in this
order: its certificate in NTAuth (RP-41), its CRL objects (RP-39), its AIA object (RP-38), its key recovery object (RP-40), and last its entry
as an Enterprise CA (RP-37), because the others read the name of its server there. Each one proves again, by itself, that the server is gone,
looks for a sign of life of the CA, and stops at one. Each saves what it removes first and prints one line that puts it back. RP-37 to
RP-40 also save the permissions, and name what no undo can restore (values Active Directory sets itself, such as the object's internal ID
and time stamps). RP-41 saves every certificate of the list as a file.

What they do **not** see: a CRL that the CA publishes only on a web server. The health check reads those addresses, so use a removal script
only on a finding of a fresh run.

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

| Code | Meaning |
|---|---|
| 0 | Fixed, or nothing to do |
| 1 | Not fixed, nothing was changed |
| 2 | Stopped partway: use the backup the script printed |

43 of the 44 entries use these codes. The other one is **RP-33**, which is withdrawn and not offered.

Some scripts ask you to confirm a fact the tool cannot know (for example `-NoValidCertificateLeft` when removing a retired CA's
AIA object, CRL objects or NTAuth certificate: only you can say that no certificate it issued is still in use; or `-LastCrlConfirmed`: only you can
say that the CA was not moved). Give such a switch only when you know it is true. `-ServerGoneSince` takes the day on which the server was
lost: anything the CA signed after that day stops the script.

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
  serial number, status, and the key algorithm and length (counted per algorithm for Quantum Readiness; the counts are in the finding of that CA and in `QuantumInventory.json`), never a certificate
  itself. It needs the CA administration view component (part of the AD CS management tools) on the computer that runs the tool and Read permission on the CA; otherwise each CA says which is missing. A CA database can be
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
| Quantum Readiness | Post-quantum planning (section 10) |
| Findings and evidence | Every finding with filters, evidence, the walkthrough and any fix script (never a removal script) |
| Run details | Parameters, thresholds, timings, the tool version, the run limits |

The run folder also holds `results.json` (everything, for the window and for tools), `findings.csv`, `template-matrix.csv`,
`endpoints.csv`, `local-certificates.csv`, `decommission-readiness.csv`, `QuantumInventory.csv` and `QuantumInventory.json`,
`issued-certificates.csv` (with the option), the CA certificates
the run read as public `.cer` files, `executive-summary.html` (when made in the window), a migration plan (when asked for, section 11)
and `run.log`. All of them except the `.cer`
files name the full version of the tool that made the run, for example 0.1.0-test2; in a CSV file it is the last column, `ToolVersion`.

**Exit codes** (command line): 0 passed, 2 informational, 3 warnings, 4 failures, 5 incomplete, 6 incomplete because of permissions;
when several apply the order is 4, 6, 5, 3, 2, 0. Watch-list results, Quantum Readiness, a migration plan and the note that an OCSP
responder answered from its cache never change the exit code or the score.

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

## 10. Quantum Readiness

### Why it is there

Certificates today are signed with RSA, ECDSA, EdDSA or DSA. A large enough quantum computer could break these. NIST plans to
**deprecate them after 2030** and **disallow them after 2035** (NIST IR 8547). The replacements are called **post-quantum** algorithms;
in AD CS the signature algorithm is **ML-DSA**. A CA certificate issued today may still be valid in 2035, so planning starts early.

Quantum Readiness is **planning information**. It never changes the health score or the exit code, and it has no fix scripts. It
changes nothing.

### Where to find it

In the window: the **Quantum Readiness page**, the tenth page in the navigation pane (Ctrl+Shift+Q). The Overview has one line that links to it. The page
shows the stage with its conditions and the next step, the timeline, the hierarchies, the inventory (with search, filters and CSV and JSON
export), what to plan, and what the run read.

In `report.html`: one line in the summary (for example "Quantum readiness: Stage 3, Pilot ...") and the **Quantum Readiness** section.
The run folder also has `QuantumInventory.csv` and `QuantumInventory.json`, one row for each certificate, CRL or OCSP answer.

### The four stages

| Stage | Name | Reached when |
|---|---|---|
| 1 | Know | The tool can name the key and signature algorithm of every CA certificate it found |
| 2 | Prepare | At least one CA server can issue ML-DSA, at least one template can issue post-quantum certificates, and a capable CA publishes its certificate and CRL over HTTP |
| 3 | Pilot | A post-quantum hierarchy has a complete, verified chain from a post-quantum root, its CRLs were fetched over HTTP in this run, and a post-quantum template is published on its issuing CA |
| 4 | Transition | Post-quantum (or combined) certificates are in use outside the pilot: a PKI service or an address on your watch-list presents one, or (with the issued-certificate option) a CA issued a valid one to somebody other than this computer, your account and the servers of this PKI |

The page has one line under each name that says what it means. A stage counts only when **every stage before it** is met. When a later
stage already shows something, the page says it as a sentence of its own, for example "1 post-quantum certificate is already in use.",
and names the stage that holds the PKI back: not met yet, or not checked in full.

Each condition is shown as **met**, **not met** or **could not check**, with the evidence, and the section says what to do next.
**Not met** means that the run looked and has the evidence. What it could not read is **could not check**, with the reason: the exact right
and the server it applies to, a server that did not answer, a run without network requests, or an algorithm this Windows cannot verify. The
stage is then marked **partial**. A stage is never raised by something that was not read.

### What else the section shows

- **Timeline:** every CA certificate against 2030 and 2035.
- **Hierarchies:** each one is *Post-quantum*, *Mixed* (with its weakest link), *Classical* or *Not classified*.
- **What to plan:** findings PQ-01 to PQ-12, each with what was found, why it matters, what to plan, and sources.
- **CA platforms:** which CA servers can issue ML-DSA. Production needs Windows Server 2025 with the May 2026 update (KB5087539,
  build 26100.32860) or later; a Windows Server 2028 preview build also can, and is labelled preview.
- **Templates** able to issue post-quantum certificates, the **inventory**, and **what was read**.

### The classes

| Class | Meaning |
|---|---|
| Post-quantum | ML-DSA, SLH-DSA or ML-KEM |
| Composite | A classical and a post-quantum algorithm together |
| Quantum-vulnerable | RSA, ECDSA or EdDSA at a size that is acceptable today |
| Weak today | A problem now: SHA-1 or MD5 signatures, RSA under 2048 bits, curves under 256 bits, and DSA at any size |
| Unknown | An algorithm the tool cannot name; shown as it is, never guessed |

If neither the tool nor this Windows can verify a signature, it says "Not checked: this Windows can't verify ..." and that does not
make the run incomplete.

### Rights and limits

A normal domain user gets the section. A CA host's Windows version and the CA's key provider need local Administrators on that host.
The tool looks only at the PKI servers it found and at this computer; it never lists the other computers of your domain, so check
whether they can use post-quantum certificates with your own management tools. Certificates that a CA issued are counted by algorithm only
with the option *Also read what each CA has issued*. When that read was cut short (the row limit, or a cancelled run), the newest
certificates are missing, so the page says "Partly read" and stage 4 says "could not check", never "not met".

### Weak today: a health check of its own

Some cryptography is a problem now, not in 2030, so it is a **Warning** among the normal findings and counts in the score, unlike Quantum
Readiness. The check looks at every CA certificate, at what each CA signs today, and at every published template, for:

- SHA-1 or MD5 signatures;
- RSA keys under 2048 bits;
- elliptic curves under 256 bits (also curves with an unusual name: the size then comes from the key itself);
- DSA keys, at any size.

It needs no more than a normal domain user. What was not read is said as "not fully checked", never as a Pass.

The full guide, with every finding and the export columns, is `docs/HOWTO/quantum-readiness.md` in the project repository.

## 11. Plan a migration

Sooner or later a CA has to move: the server is old, its Windows version runs out of support, or the hardware goes. The **Plan a
migration** page (Ctrl+Shift+M) makes a plan for replacing one PKI server from what a run read. It **plans and never acts**: it runs no
command, contacts nothing, changes nothing, and never changes the health score or the exit code. Every step is something you read, copy
and run yourself, with the rights the step names.

The page has five steps, in a rail across its top. You can go to any step at any time; steps 2 to 5 have something to show once a plan
is made.

### Step 1: choose a server

Every PKI server the run found is one card: a CA server, an offline root CA, or a server that holds other PKI roles (an Online Responder,
NDES, web enrolment). A card shows the CA, the roles and the Windows version when the run read them, and **a reason to move it** only
when the run knows one (for example an older Windows release, or several jobs on one server). Choose a card with the mouse, or with the arrow keys and
the space bar.

The **new server** is optional: its name and its Windows version make the commands and the checks more exact. Leave them empty and the plan
keeps a marked placeholder. **Make the plan** builds the plan; nothing is contacted.

**An offline root.** The run cannot reach an offline root, so it knows little about it. Run the product once on the root itself, as a local
administrator, and carry the `results.json` of that run to this computer. On the card "Evidence from the offline root itself", choose that file. The
page checks that the file is complete, was written by this product and fits this run, and then says **File accepted**, with the computer
and the date of the file, or **File refused**, with the reason and the next step. A file older than 30 days is used as a hint only.
Be aware of the limit, which the page states wherever a file is brought in: a file forged with care cannot be told from a genuine one, so
use a file you made yourself or one from a person you trust.

### Step 2: the answer

- **The verdict**, in words, with its counts: prerequisites (things to do first), risks, and what is not known. "Blocked" is said only
  when the move cannot start and no known remedy exists.
- **Complexity**, with the things that make it so.
- **Before you start, you'll need**: every right the steps need, where, the least-privilege alternative and its source, and every machine.
- **What this run did not read**: each value with the exact right and server that unlock it. This is not a fault. The answer is marked
  **partial**, and the plan keeps a marked placeholder where the value belongs. Run the check with those rights to fill it in.
- **The findings of the plan**, by result, each with what was found and what to do.

### Step 3: what depends on it

Every object the move touches (the CA, its key and database, the addresses in certificates already issued, templates, services on other
servers, the clients) with what it is **now**, **during the cutover** and **after**, and how sure the run is of it (confirmed, inferred,
not known, needs rights). **Show it on the map** opens the Migration view.

### The Migration view of the Discovery map

On the Discovery map, **Migration** (beside Map and Tree) draws the plan: the same objects at the same places in three states, **Now,
During cutover and After**. Moving between the states shows what stops, what moves and what must keep answering. A number in a circle is
the order in the cutover; an octagon and the word "Blocker" mark what stops the move; a double outline marks what must keep answering
while both servers exist; a dashed outline marks what is stopped, planned or being set up. Each mark is also a word, so nothing depends
on colour. With Windows animations off, nothing moves. Select an object to see its three states, its evidence and the steps that touch
it; select a step in the list beside the map to light the objects it touches. Ctrl+0 fits the plan, Ctrl+plus and Ctrl+minus zoom.

### Step 4: the runbook

Seven phases, shown as numbered stages: Prepare, Pre-stage the target, Coexistence, Cutover, Validate, Rollback (what to do at each point
if the move must be undone) and Decommission. Each step shows:

| Field | What it tells you |
|---|---|
| Where | The machine you do it on |
| As | The account |
| Rights | The least rights the step needs, and a lower-privilege alternative where one exists |
| Why | What the step is for |
| Command | The text to run, when the step has one. Values you must fill in are bold, underlined and listed under the command |
| Expected result | What you should see |
| How to check | A read-only way to confirm it |
| Way back | How to undo this step, or the point you can return to |

**Copy command** and **Copy step** copy **one step at a time**; there is no "copy all" and no button that runs anything. Read the step,
then run it yourself where the step says. **I have done this step** is your own mark: it is kept with the run (in `gui-state.json` in the
run folder) and comes back when you open the plan again. It changes nothing else.

### Step 5: prove it

After the move, run the health check again. Then choose the run you made **before** the move (the page lists the earlier runs in the output
folder, or choose a file) and **Compare**: the page lists what is as expected, what is not as expected, and what is not known. **Only what
changed** hides the rest. **Export the plan** writes `migration-plan.md`, `migration-plan.html` and `migration-plan.json` (and the
comparison, when one is on show) into a new folder inside the run's folder.

### A results file opened from disk

A plan made from a results file opened from disk is for reading: **Copy** and **Export** are off, and one line says why. Run the check in
this window to work with the plan.

### From the command line

`.\Invoke-MspkiHealthCheck.ps1 -MigrationPlan <server or CA name>` writes the same plan as `migration-plan.md`, `migration-plan.html` and
`migration-plan.json` in the run folder. `-MigrationTarget` and `-MigrationTargetOS` name the planned new server, `-MigrationBefore`
compares with a `results.json` saved before the move, and `-MigrationOfflineRootEvidence` brings in the file made on an offline root. The
migration plan never changes the score or the exit code.

### Rights and limits

The plan needs no more than a normal domain user to be made, and it says what it could not read. It tests addresses only from the computer
it runs on: whether clients in other networks reach the new server is a checklist item (run the product on a client of each network). It
never asks for Domain Admins or Enterprise Admins as such: each step names the least right that is enough.

## 12. When something looks wrong

- A finding you believe is wrong: open its evidence. It says exactly what was asked, where, and what came back. If the tool is wrong,
  report it (TESTING.md "What to report") without real names.
- "Could not be tested" is not "not found": the first means the tool could not ask (for example HTTPS on that host is broken); the
  second means nothing answered where an authoritative source said to look.
- A run that stops early keeps what it found and marks it partial.

### A CA does not start any more while its root CA is off

This is a common trap, and it looks like a much bigger fault: the root CA was switched off, some days later the CA below it is restarted, and nothing can be issued.

- **Why.** Each time its service starts, a CA checks whether its own certificate was revoked. For that it needs a CRL of the CA above it that is still valid. It does not need
  that CA to be on. When the CRL has run out, Windows reports "the revocation server was offline" (0x80092013) and the service stays stopped, also after the root is back.
- **The delta CRL counts too.** When the base CRL names a delta CRL, Windows needs both. With the settings that Windows gives a new CA, the delta CRL lasts about a day and a half, so that is
  how long the CAs below can do without the root, not a week.
- **Repair it now.** Switch the root on and run `certutil -crl` on it. Check that the new CRL is at the addresses in the certificate of the CA below. Then start Certificate Services on the
  CA below. If you use an Online Responder, restart its service too.
- **Repair it for good.** A root that is off most of the time needs a base CRL of 6 to 12 months, some weeks of overlap, no delta CRL, and a date in a calendar for the next one.

The health check warns about this before it happens: look for "signs CRLs that last only" and "Sign the next CRL by" in the findings, and for the line under each root's CRL on the
Timeline. What was measured case by case, with a repair for each, is in `docs/HOWTO/crl-when-a-ca-is-off.md` in the project repository.
