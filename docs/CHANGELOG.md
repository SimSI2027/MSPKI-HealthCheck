# Changelog

## Unreleased

Everything that changed since the published pre-release **v0.1.0-test1** (2026-11-29). This is a draft: nothing here is released, and the
version number has not changed (no release without the owner). Much of it still waits for an independent check; the session records
are in `docs/PROGRESS.md`, the reviews in `docs/AUDIT-*.md` and `docs/VERIFY-*.md`, the lab results in `docs/SCENARIOS.md`.

### Added

**Fix scripts**
- **"Copy fix script".** When this run confirmed a cause that a lab-proven repair script covers, the finding shows it, in the window and
  (except removal scripts) in `report.html`. The tool never runs a script: you copy or save it, read it and run it yourself.
- The catalog holds 44 entries: **27 Offerable, 16 Under revision, 1 Withdrawn**. Only Offerable entries are ever offered. A finding
  that an under-revision entry is about says that a script is being revised; use the guided steps.

**Checks**
- CA-side settings, read-only, for accounts that may read them: auditing, the flags behind ESC6, ESC11 and ESC16, and who holds "Manage
  CA" / "Manage certificates" (ESC7). Others get "needs rights". Also ESC15 (as an Inferred condition).
- Real anonymous OCSP requests: a stopped responder, an answer from its cache, and a responder that still says "good" for a revoked
  certificate. Every CA behind a shared responder address is asked about.
- Enrollment web services (CES and CEP): authentication type, CA, service account, SPN, delegation, relay risk, key-based renewal.
- NDES: the CA it issues from, its template names (administrator), and a warning when its CA does not answer. A SCEP address you list
  can confirm a server the run already suspects ("Confirmed through an address you listed").
- IIS site and application-pool state on a web server that this run saw serving a PKI address, when the account is an administrator
  there.
- This computer's certificates from the company PKI; leftovers of retired CAs; Cert Publishers membership; decommission readiness; two
  or more hierarchies shown each under its root.
- **Watch-list** (`-WatchAddress`, and in the window): one TLS read of each address you list.

**The window**
- "CAs and templates" page (Ctrl+3): hierarchy, template matrix, issued certificates (run option), addresses, this computer's
  certificates, watch-list, and "Can I retire this CA?".
- A read-only bar over a results file opened from disk, a CA certificate view, run thresholds, and "Which right unlocks which check".

**Output and options**
- `results.json` gains the hierarchy, template matrix, address table, this computer's certificates, watch-list, decommission readiness
  and, with the option, the issued-certificate inventory. Older results files still open.
- New files: `template-matrix.csv`, `endpoints.csv`, `local-certificates.csv`, `issued-certificates.csv` (with the option),
  `decommission-readiness.csv`, and the CA certificates the run read as `.cer` files.
- New options: `-IncludeIssuedCertificates`, `-IssuedCertificateMaxRows`, `-DecommissionCA`, `-WatchAddress`.

### Changed

- A script is offered only for a cause the run confirmed, never by status code or topic alone. When several fit, you choose.
- An administrator-only check that could not be made says "needs rights" and no longer makes a run "incomplete" (exit code 5 or 6). A
  score computed without those checks is shown as partial and names what was not read. Exit-code order: 4, 6, 5, 3, 2, 0.
- Watch-list results and the OCSP response-cache note keep their own status and never change the score or the exit code.
- A CA whose host this computer cannot resolve or reach is no longer called "retired". Retirement needs positive proof.
- "Open report" for a results file opened from disk builds a new read-only report; it never opens a report found beside the file.
- Scripts that take a backup write it under `%ProgramData%\MSPKI-HealthCheck\Backups` (Administrators and SYSTEM only).
- Fix-script exit codes 0, 1, 2 in RP-01, 03, 15, 19, 24 and 28 (see `docs/USER-GUIDE.md`); the other entries still end differently.
- RP-01, 15, 19, 24 and 28 wait for a service, pool or site that is starting or stopping before they change anything.

### Fixed

- Many first causes corrected after lab scenarios (a stopped web site or pool, a wrong TLS certificate on an alias, a stopped CA behind
  a CES, an Online Responder serving cached answers, double escaping, a wrong Content-Type).
- NDES answering HTTP 500 is a failing service; CRLs published in AD are checked even when the CA cannot be read; a CES that ends every
  TLS handshake is a failure.
- Runs from a computer of a second domain: accounts of the other domain are read; times from the directory are UTC.
- The forest-trust line names every namespace of the partner forest and its encryption setting.
- Window: map labels, high contrast, layout at the minimum size and at 125 % and 150 % scaling, keyboard order and screen-reader names,
  responsiveness on large estates. Some GUI items are still open (`docs/ROADMAP.md`).

### Safety

- Fix scripts are offered only for a check run live in the window on this computer. A results file opened from disk offers none.
- Removal scripts appear only behind a typed confirmation of the CA's name, and are never written into any report.
- Several scripts were repaired or withdrawn from offer after the audits found that they could act on a healthy or running system.
- Unchanged: the scan engine is read-only; Windows PowerShell 5.1 and in-box components only; no installation and no configuration;
  only hosts and addresses from authoritative sources (and addresses you list yourself) are contacted; web requests are anonymous; a
  normal domain user is enough.
