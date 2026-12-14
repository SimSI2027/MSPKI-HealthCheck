# MIG-3: offline-root evidence for the Migration Planner

Session NIGHT-4, Part B item 5, 2026-12-10. Branch `feature/migration-planner`; **not merged** (the prompt forbids merging Part B branches).
Owner decision D82 (CLAUDE.md). Generic names only.

## First: the new main merged into the branch

`main` after the NIGHT-4 merge (hardened catalog, RP-20, release-zip fix D80) was merged into `feature/migration-planner`. Four files
conflicted, each only because both sides had added lines at the same place, so both were kept: `CLAUDE.md` (D71 to D73 from the branch,
then D74 to D82 from `main`), `docs/PROGRESS.md` and `docs/ROADMAP.md` (both sides' entries; the branch's newer N2-3 state line kept), and
`tests/Release.Tests.ps1` (the branch's runbook-data planted cases and `main`'s developer-folder case). `tools/dev/New-MspkiRelease.ps1`
merged by itself: it now holds both the branch's runbook-data exception (D73) and `main`'s linked documents (D80). The release tests pass
on the merged branch (15 of 15), and so do the catalog, hygiene and documents tests.

## What D82 asks

The Migration Planner may import a results file produced by running the product on the offline root itself, as additional evidence for
that root only: labelled with its source computer and date, read-only, never offering scripts; older than 30 days shown as stale.

## What was built

- **Parameter** `-MigrationOfflineRootEvidence <results.json>` on `Invoke-MspkiHealthCheck.ps1` and `Start-MspkiHealthCheck`. It is used
  only together with `-MigrationPlan`; the run records only the file's name. The window has no control for it yet (no window layout in
  this session; ROADMAP M3-1).
- **`Import-MspkiOfflineRootEvidence`** (`src/Model/MigrationEvidence.ps1`) reads the one file it is given and never throws. Its answer is
  one of three:
  - **Accepted** only when the file's own list of its computer's certificates shows a certificate of an offline root of this run in that
    computer's **machine store** (`Cert:\LocalMachine\My`), where a CA keeps its own certificate. The match is by thumbprint against the
    root's certificates as this run identified them (by key, D59). A copy in a trusted root store proves nothing: every computer has one.
  - **Foreign**: the file is from a computer that does not hold the root's certificate in its machine store, holds no certificate list, or
    this run found no offline root. The reason names the computer and the root.
  - **Unreadable**: the file cannot be read or parsed, is not a results file of this product (no `mspki-healthcheck` schema), or names no
    computer (so it could not be labelled). The reason says which, in one plain line (the D61 rule: never a crash or a blank plan).
- **Stale.** The file's age is taken from its own run date. Older than 30 days, or a date that cannot be read, is stale: the label says
  "stale" and the facts it gives are **Inferred** with the reason ("may no longer be true; run the product on the root again"), never
  Confirmed. Exactly 30 days is not stale; 31 is.
- **Label.** "Evidence from <computer>, <date> (<n> days old[: stale]), read-only", shown in the plan model, the Markdown plan and the
  HTML plan, and in the source of every fact it gives.
- **For that root only.** Accepted evidence changes only a plan whose subject is that offline root. For any other subject, or when it is
  Foreign or Unreadable, the plan's facts are exactly those of the plan without the file, and the plan says why the file was not used.
- **What it adds** to the root's plan: the computer the root's key lives on (fact `ca.host`, which without the file is "not applicable: an
  offline root has no host name in the directory") and the evidence itself (fact `root.evidence`: source computer, run date, age, stale,
  file name, the matched certificate, that computer's Windows version, tool version, whether it ran as an administrator).
- **Read-only, never scripts.** Nothing from the file becomes a finding of this run, a fix offer, or a runbook command; the file's own
  findings and fix causes are not read at all (a test checks that none of them appears in the plan). This is the D28 boundary: a file from
  disk is read-only.

What it does not add: the root's CA-side settings (validity and CRL periods, publication addresses, database, CAPolicy.inf, key provider).
The product reads those only on CA hosts proven by AD Enrollment Services (D11 and D66), and an offline root has no such object, so a run
on the root does not record them today. They stay checklist items in the plan ("read on the root itself"). Whether the product may read
them on the computer it runs on when that computer is a standalone root is an owner decision (ROADMAP M3-2).

## Tests

`tests/Mig3.OfflineRootEvidence.Tests.ps1`, 18 tests: red first (18 failed, 0 passed before the import existed), then green. They cover:
accepted (label, facts, plan line, Markdown and HTML), read-only (no finding id, fix cause or catalog id from the file in the plan), stale
(45 days; 30 and 31; unreadable date), foreign (other computer; root store only; plan unchanged; evidence not applied to another server),
edited or unreadable (not JSON; wrong schema; no computer; no certificate list; missing file; plan unchanged), and the engine wiring.
The Migration Planner, entry-script, reporter, release, hygiene and documents tests were run as well: 1050 passed and 1 failed, the history scan, which reads every branch and found the public standards address `cabforum.org` that the PQC-2 branch cites; that public domain was added to the allow-list here (and on `main`), and the hygiene tests then passed (661 of 661).

## Lab

Not proven in the lab: the only offline roots are the legacy root and the pilot's root, and the prompt forbids touching the existing offline
root and the pilot hierarchy (its root stays off). A run on an offline root and the import of its file is a step for the owner (ROADMAP M3-3).

## Added in NIGHT-5 (2026-12-13): the settings of a standalone root, read on the root itself (D84)

A run on a standalone root by a local Administrator now records that CA's settings: the same values and the same read methods as for an
Enterprise CA, but on that computer only (no session, no network, so `-SkipNetwork` does not matter).

- **Which CA.** The one set up on this computer, and only when its own configuration says "standalone root". A host that AD names for an
  Enterprise CA keeps the existing rule. Any other computer: nothing is read and nothing is said.
- **Without the right.** Nothing is read. `Could not check` names local Administrators and the host. It never changes the exit code.
- **Stated, not judged.** The finding is information with the facts for a move (periods, addresses, key provider, hash, audit filter). The
  checks made for Enterprise CAs are not applied, and no fix script is offered.
- **Where it goes.** `Inventory.CaSettings`, marked `LocalStandaloneRoot`. The import above does not use it yet (ROADMAP M3-4).
- **Proof.** `tests/Night5.LocalRoot.Tests.ps1`, 14 tests, 14 failed first. No lab proof: the offline roots stayed off.

## Corrections of FIX-4 (2026-12-14; CHECK-4 C4-08, C4-09, C4-11)

- **A genuine file was refused.** Without a directory the list of the computer's certificates held only certificates with a template extension; a
  standalone root's own certificate has none. The analysis now also lists a self-signed CA certificate of the machine store, as a fact. Proven with the
  real published certificates of both offline roots of the lab (the roots stayed off) and by `tests/Fix4b.RootEvidence.Tests.ps1`, whose file is written
  by the product's own functions.
- **Edited**: a thumbprint written over another certificate's line is refused, because the line names another certificate. A file that is forged
  consistently cannot be told from a genuine one (D28: no signatures); the label names the computer and the date, and nothing from it is offered or run.
- **Refusals in plain words** (`Read-MspkiMigrationFile`): not found, a folder, not a valid name, in use, not allowed, empty, over 100 MB (refused by its
  size before it is read), not complete JSON, not a results file. Never the file's own text. Values taken from a file are shortened.
- **A date more than one day in the future** is stale, with no age shown; up to a day ahead counts as today.
