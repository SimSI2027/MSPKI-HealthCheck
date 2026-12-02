# Parity with the previous toolkit (v2.5.0)

Session NIGHT-1 (2026-11-30), from `docs/REF-INVENTORY.md` and targeted searches of `ref/` (page titles, button texts, function names
only; no code was copied and no name was carried over). "New tool" means the engine, the reports and the window as of commit `b61da99`.
Work packages (PW-n) are added to `docs/ROADMAP.md`. Things the old tool did that this project decided against (config file, ICMP ping,
`certutil` as the engine, default credentials on every request, Excel through COM) are listed at the end and get no work package.

## Views and features

| # | Old tool feature | In the new tool | Gap | Proposed design | WP |
|---|---|---|---|---|---|
| 1 | **Summary** page: one row per inspected CA (certificate, CRL state, CES endpoints cell, double-click opens the CA certificate) | Yes: Overview page (CA cards, score, coverage), report Summary, CA findings | No "open the CA certificate" from a CA card | A CA card action "Show certificate" that opens the in-box certificate dialog for the public certificate already in the results (no file written) | PW-1 |
| 2 | **Template Matrix** page: templates × selected CAs, amber when not published on every CA, double-click for settings and permissions | Engine and reports since NIGHT-1 C1 (`Inventory.TemplateMatrix`, report section, `template-matrix.csv`); not in the window | No window page, no per-template detail pane. **GUI-1 (2026-11-30): built** (page "CAs and templates", view Templates; awaiting independent verification) | A "CAs and templates" page: the matrix as a grid (frozen template column, one column per CA, cell states with icon and text), filter "published on no CA / disagreements / risky", a detail pane per template (facts, who may enroll, linked findings) | PW-2 |
| 3 | **Security Review** page: template configuration review for templates on the selected CAs | Yes, stronger: ESC1-4, 9, 13 with every condition, severity, Unpublished step-down, knowledge topics; Findings page filters | ESC15 and the CA-side ESC6/7/11/16 are not checked (coverage says "beyond") | Already tracked (A5-12 and the CA-flag reads that need CA admin rights) | (existing) |
| 4 | **Health checks** page: tiles, nine checks, a plan preview, cancel | Yes: one run with stages, live events, cancel, coverage model, Timeline | No "preview what will be contacted" before the run | A "What this run will contact" list built from the lead registry after discovery, shown while the probes run | PW-3 |
| 5 | **Endpoints** page: every AIA/CDP/OCSP/CES/CEP/NDES URL, probe one row on demand, open in a browser, export CSV | Yes as a list (PKI services page, map) with per-layer results; endpoints are in `findings.csv` | No re-probe of one endpoint, no "open in browser", no endpoint-only CSV | Window: "Check again" for one endpoint (same bounded probe, only leads from the run); "Copy address"; `endpoints.csv` from the lead registry | PW-4 |
| 6 | **SCEP / CA database** page: certificates issued from NDES templates, filters (template, requester, date), row cap, CSV | Engine reads the NDES templates' rows for NDES evidence; NIGHT-1 C2 adds the opt-in issued-certificate inventory (`issued-certificates.csv`, summary in results.json) | No window page, no filters. **GUI-1 (2026-11-30): built** (view "Issued certificates" of the "CAs and templates" page, opt-in run option; awaiting independent verification) | An "Issued certificates" page (REQUIREMENTS IC-01 to IC-05): summary tiles (expiring 30/60/90 days, by template, top requesters, from unpublished templates), a grid with filters, honest status when the component or the right is missing | PW-5 |
| 7 | **AD PKI Stores** page: certificates in Root, AIA, NTAuth, Enrollment Services, double-click for the certificate | Yes: Objects page (entity graph: where each certificate is seen and expected) | Same as row 1 (no certificate dialog) | Covered by PW-1 | PW-1 |
| 8 | **This Computer** page: local certificates issued by the discovered CAs, "only differences", "show all issuers" | Engine: local evidence (trust stores, enrollment policy, lifecycle events); findings only | No list of this computer's certificates in the window | A "This computer" section on the Objects page: certificates in the computer and user stores that chain to a discovered CA, with template, expiry and the store; no private key is touched | PW-6 |
| 9 | **Activity Log** page: log view, open the log file, clear the view | Yes: Run log page | None | | |
| 10 | **Settings**: environment config file, thresholds | Thresholds are parameters with defaults (no config file by design) | The window cannot change thresholds | A "Run options" panel with the threshold parameters (session only, never saved) | PW-7 |
| 11 | Certificate details dialog, save the certificate to a file | Evidence lines with thumbprints | No dialog, no save | PW-1; save only into `out\` through the output guard | PW-1 |
| 12 | Template details dialog (settings and permissions) | Template facts in findings and, since C1, in the matrix | No window dialog. **GUI-1: built** as the details pane of the Templates view (purpose, who may enroll, risk findings, CAs that publish it) | Part of PW-2 | PW-2 |
| 13 | Admin help text (rights each check needs) | Coverage model says what was refused and why; knowledge topics say the rights | No single "what rights give what" page | A Learn topic generated from the coverage checks: check, right needed, who has it by default | PW-8 |
| 14 | CEP: SOAP `GetPolicies` request and parsing of the policy response | GET-level reachability only | Policy content (templates offered through CEP) not read | Opt-in switch, one **anonymous** POST only to CEP URLs from local policy or AD (owner decision D13, 2026-11-30: no Kerberos, no credentials of any kind); compare the offered templates with the matrix. **FIX-2:** not built: the CEP service has no anonymous mode, so under D13 the request could read nothing. **Closed by owner decision D16 (2026-11-30)** | PW-9 (closed) |
| 15 | Exports: CSV, Excel, HTML; headless mode | CSV, JSON, HTML, exit codes; command line | No .xlsx (deferred by design: pure OpenXML only) | Unchanged decision (REQUIREMENTS §6) | |
| 16 | Legacy references from a hand-made host list | Stale references classified from evidence (REQUIREMENTS §5.9) | None (by design) | | |
| 17 | Self-test with synthetic certificates and CRLs | Pester suites with generated fixtures (2,000+ tests) | None | | |

## Not carried over (decided earlier)
Configuration file and environment lists; ICMP ping; `certutil` as the engine (`-ping`, `-cainfo`, `-getreg`, `-view`); default
credentials on every HTTP request; URLs built from configured mirror folders; Excel through COM; the WinForms window in the engine file.

## Status of every feature (FIX-5, 2026-12-01)
"Done": the engine, results.json, the reports and the window have it. "Done except the screen": the data is in results.json (and a CSV or a
report.html section where a table is natural); the window screen is described in `docs/GUI-DESIGN.md` section 14 and is built in a GUI
session. All FIX-5 work is awaiting independent verification.

| # | Old tool feature | Status | Where (FIX-5) |
|---|---|---|---|
| 1 | Summary page, double-click opens the CA certificate | Done except the screen | The CA certificates of the run as public `.cer` files beside results.json (`Inventory.CaCertificateFiles`, PW-1); the window's certificate dialog is the screen |
| 2 | Template Matrix page | Done | GUI-1 page "CAs and templates" (PW-2); B2-04 names the administrator groups (FIX-5 B4) |
| 3 | Security Review page | Done | ESC1-4, 6, 7, 9, 11, 13, 15, 16 (FIX-2); every pattern accounted for in the coverage |
| 4 | Health checks page with a plan preview | Done except the screen | `Inventory.EndpointTable`: every address, where it was found and whether the run contacts it (PW-3); report.html "Addresses the run found"; a live "what this run will contact" list is the screen |
| 5 | Endpoints page (every URL, probe one, open in a browser, CSV) | Done except the screen | `Inventory.EndpointTable`, `endpoints.csv`, report section with each layer's result (PW-4); "check one again" and "copy address" are the screen |
| 6 | SCEP / CA database page | Done | GUI-1 view "Issued certificates" (PW-5); CA column by default with several CAs (FIX-5 B7) |
| 7 | AD PKI Stores page (double-click for the certificate) | Done except the screen | Objects page for the stores; the certificate files of row 1 for the dialog |
| 8 | This Computer page | Done except the screen | `Inventory.LocalCertificates`, `local-certificates.csv`, report "This computer's certificates" (PW-6) |
| 9 | Activity Log page | Done | Run log page |
| 10 | Settings (thresholds) | Done except the screen | The thresholds are parameters with defaults and are recorded in `RunInfo.Parameters` (PW-7); a session-only options panel is the screen |
| 11 | Certificate details dialog, save the certificate | Done except the screen | Row 1: the public `.cer` files are already saved inside the run folder |
| 12 | Template details dialog | Done | The Templates view's details pane |
| 13 | Admin help text (rights each check needs) | Done except the screen | `src/Knowledge/Rights.psd1` and report "Which right unlocks which check", with this run's state per check (PW-8); a Learn topic is the screen |
| 14 | CEP `GetPolicies` request | Not carried over (decision) | Closed by owner decision D16: anonymous web requests only, and CEP has no anonymous mode |
| 15 | Exports: CSV, Excel, HTML; headless mode | Done | CSV (findings, template matrix, issued certificates, endpoints, local certificates), JSON, HTML, exit codes; no .xlsx by design |
| 16 | Legacy references from a hand-made host list | Done | Stale references from evidence |
| 17 | Self-test with synthetic certificates and CRLs | Done | The Pester suites |

Counts: before FIX-5: done 8, open 8 (rows 1, 4, 5, 7, 8, 10, 11, 13), not carried over by decision 1. After FIX-5: done 8, done except the
screen 8, not carried over by decision 1, open 0.

BUILD-3 (2026-12-02): no row changed. Beyond the old tool, the product now also reads the enrolment web services' accounts (SPN, state,
delegation), names the leftovers of a retired CA, and reports decommission readiness per CA (report section and CSV; the window screen is
GUI-DESIGN §15).