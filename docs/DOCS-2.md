# DOCS-2: public documents made true for test release 2 (2026-12-10)

Documents only: no code, test, catalog entry, entry state, image, version or lab change.

## 1. What changed
- `docs/CHANGELOG.md` "Unreleased": everything since DOCS-1 (FIX-12 to FIX-15, Quantum Readiness engine and report section, CA identity by
  key, exact rights messages, commit guard).
- README: the rights principle near the top; a beginner's "Quantum Readiness" section; Safety lists the two reads Quantum Readiness adds;
  Status names the last independent check (CHECK-3A) and what has not been checked since.
- User guide: rights principle, "Reading a Could not check message", lookalike leftovers, removal undo, new section 10 "Quantum Readiness".
- Quantum Readiness how-to: says the window page is not there yet.
- ROADMAP: one line, the Migration Planner is in development on a branch.

## 2. Statements made more cautious than asked
- The principle reads "**The health check** never needs Domain Admin or Enterprise Admin", followed by one line about repair scripts:
  several catalog entries the user runs themselves need Enterprise Admins or another administrator role (their `RightsNeeded`).
- "The report names exactly which": two lines in the window are still worded loosely (ROADMAP N2-1); the user guide says so.

## 3. Checks
- Catalog statements match main: 44 entries, 27 Offerable, 16 Under revision, 1 Withdrawn.
- Every relative Markdown link in the tracked documents resolves.

## 4. For release preparation
- The release zip does not include `docs/HOWTO/quantum-readiness.md`. The README links it, so that link is dead inside the zip; the user
  guide names the file without a link. Adding it to the file list in `tools\dev\New-MspkiRelease.ps1` is a code change, not made here.
