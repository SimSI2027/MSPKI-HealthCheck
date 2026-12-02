# Changelog

Everything that changed since the published pre-release **v0.1.0-test1** (GitHub release "v0.1.0-test1 (test round 1)", 2026-11-29),
grouped for a tester. The version number has not changed yet (owner decision D9: no release without the owner). Every item below is
"built and tested here, awaiting independent verification" unless it says otherwise; the session records are in `docs/PROGRESS.md`
and the lab proofs in `docs/SCENARIOS.md`.

## What you will notice first

- **"Copy fix script".** A finding that a proven repair script exists for shows a **Proven fix script** card in its details, in the window
  and in `report.html`. The script opens on one screen in a fixed order: what is wrong, why it happens, why the fix works, risk and
  restart, rights and where to run, the values (filled only from the finding; anything uncertain stays `<REPLACE-ME:...>`), the script,
  how to verify, how to undo, and the lab proof. The tool **never runs a script**: you copy or save it, read it, and run it yourself.
  The catalog has **40 offerable scripts** (RP-01 to RP-41; RP-27 was disproven in the lab and is not in it), each proven in the lab by
  inject, detect, fix, verify and undo. See `docs/USER-GUIDE.md` "Copy fix script".
- **The "CAs and templates" page** (Ctrl+3): every CA under the CA that signed it (an offline root shows as "expected to be off", never as
  a fault); which CA publishes which template and whether AD and the CA agree; and, when the run option is on, the certificates each CA
  issued and what expires within 30, 60 and 90 days.
- **"Needs rights" is no longer "incomplete".** A check that only an administrator can complete (the CA-side settings, the CA database
  reads) says "needs rights" but no longer makes a normal user's run end with exit code 5 or 6 (owner decision D19). The exit-code
  precedence is 4 > 6 > 5 > 3 > 2 > 0.

## New checks

- **CA-side settings**, read-only, when the account may read them (an administrator of the CA host): auditing, the policy and interface
  flags behind ESC6, ESC11 and ESC16, and who holds "Manage CA" / "Manage certificates" (ESC7). A normal user gets "needs rights".
- **ESC15** (an old schema-version-1 template that takes the subject from the request) as an Inferred condition.
- **A real OCSP request**: one anonymous RFC 6960 request to each responder address from CA configuration or a verified certificate; a
  stopped responder, an answer from its cache, and a responder that still says "good" for a certificate a verified CRL lists as revoked.
- **Enrolment web services (CES and CEP)**: the authentication type and CA of each published CES address; the CEP found on CES hosts
  (including the key-based-renewal path); the service account (its SPN, whether it is enabled, its delegation to the CA, read from AD by
  any user); Windows sign-in over plain HTTP (relay risk); key-based renewal published without the CA's renew-on-behalf-of flag; a CES
  that fronts a stopped CA. "Sign-in required" (HTTP 401/403) is reported as found and answering, the expected answer, never as a fault,
  and the tool never sends credentials to it.
- **NDES**: kept and named when its registration-authority templates are unpublished; evidence from the CA database also counts copies
  of the RA templates.
- **This computer's certificates**: which certificates the local computer holds from the company PKI; a certificate whose template no CA
  publishes any more "cannot be renewed".
- **Leftovers of a retired CA**: when an Enterprise CA's host does not answer, its AIA, CDP, KRA, NTAuth and trusted-root entries are each
  named as a leftover, with when it may go and a proven clean-up script (RP-37 to RP-41) that refuses a CA that still answers.
- **Decommission readiness** (report section and `decommission-readiness.csv`): for each CA, what still depends on it (valid certificates
  it issued, CA certificates it issued, templates only it publishes, this computer's certificates, services, directory entries) and a
  plain verdict: "Not ready", "Ready except for the listed items" or "Nothing found", with what could not be checked.
- **Two hierarchies** are shown as two hierarchies, each under its own root.

## New output

- `results.json` gains the hierarchy, the template matrix, the address table, this computer's certificates, decommission readiness and,
  with the run option, the issued-certificate inventory. Older results files still open.
- New files in the run folder: `template-matrix.csv`, `endpoints.csv`, `local-certificates.csv`, `issued-certificates.csv` (with the
  run option), `decommission-readiness.csv`, and the CA certificates the run read as public `.cer` files.
- New `report.html` sections: every CA under its root, the template matrix, the addresses of the run with each layer's result, this
  computer's certificates, "Which right unlocks which check", the proven fix scripts, and decommission readiness.
- New command-line options: `-IncludeIssuedCertificates` and `-IssuedCertificateMaxRows` (the issued-certificate inventory, off by
  default), `-DecommissionCA` (limit decommission readiness to named CAs).

## Better diagnosis

- Causes are ranked on what the run actually saw (a cause with evidence is marked "Observed in this run"), with more than 150 topics in
  the knowledge base, each with its sources (`docs/KNOWLEDGE-SOURCES.md`).
- Many first causes corrected after lab scenarios: a stopped web site or application pool, an expired or wrong TLS certificate on an
  alias, a stopped CA behind a CES, an Online Responder serving cached answers, double escaping in a CRL address, a wrong Content-Type.

## The window

- Nothing is cut off at the minimum window size or at full HD (a test walks every page at both sizes).
- Plain-language names for screen readers on every page; the palette (Ctrl+K) finds CAs, templates and fix scripts.
- Ctrl+1 to Ctrl+9 follow the navigation pane from the top; Learn is F1.
- The window stays responsive on large estates (500 templates x 20 CAs, 50,000 issued certificates): heavy work runs in the background,
  and the measured actions on the window's thread are within the 50 ms rule except the few listed in docs/ROADMAP.md.

## Fixed

59 product defects were found in lab scenarios since the pre-release; 56 are fixed, each test first, and 3 are open (C3-07, C3-10,
C3-18). The full list with their status is in `docs/SCENARIOS.md` section 2.3 (N1-xx, F2-xx, B2-xx, F4-xx, C3-xx); defects from the
reviews are in `docs/REVIEW-GUI-1.md` and `docs/AUDIT-5.md`.

## Unchanged

Read-only scan engine; Windows PowerShell 5.1 and in-box components only; no installation and no configuration; only hosts and
addresses found in authoritative sources are contacted; web requests are anonymous; it works for a normal domain user.
