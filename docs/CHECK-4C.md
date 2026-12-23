# CHECK-4C: are the last repairs in, and can both branches be merged? (2026-12-23)

This check tests the repairs of session FIX-4C against the findings of `docs/CHECK-4B.md` and the list "For CHECK-4C" in `docs/ROADMAP.md`. The builder's records are
treated as claims to test. Nothing is fixed here: no product code, test, catalog text, entry state or window file was changed, and nothing in the lab. Names are generic
(`docs/NAMING.md`); "the standard account" is the dev VM's standard account.

## 1. State

| Check | Result |
|---|---|
| Local and origin agree | Yes, after a fetch: `main` `eb08704`, `feature/quantum-readiness-2` `decf40d`, `feature/migration-planner` `fdd6f27`, all as named in the order |
| Both branches stand on `main` | Yes: each contains all of `main`, and neither conflicts with it |
| The branches against each other | Conflicts in six files: `docs/FIX-MODE.md`, `docs/PROGRESS.md`, `docs/ROADMAP.md`, `src/Knowledge/FixCoverage.psd1`, `tools/dev/demo-site/Boundary.psd1`, `tools/dev/demo-site/SimBoundary.ps1` |
| Working copy | On `main`, nothing uncommitted, no stash |
| An earlier run of this check | None |
| Leftover check at the start | Clean; desktop 3840 x 1080, 100 %, no contrast theme |
| Also on origin | One new branch of the dependency robot (a workflow action, one version up). Not part of this check, left alone |

## 2. Fresh baseline

Two read-only runs of `main` for each account (one per account at the same time). The first pair started 14 minutes after the dev VM itself had booted, while a lab server was
still warming up, so **the second pair is the baseline**.

| Run | Standard account | Administrator |
|---|---|---|
| FIX-4C, 2026-12-14 | exit 3, 274 findings | exit 3, 281 findings |
| First pair, 11:55 | exit 4, 255 | exit 4, 261 |
| **Baseline: second pair, 12:00** | **exit 4, 256** (2 Critical, 4 Fail, 10 Warning) | **exit 4, 262** (2 Critical, 4 Fail, 11 Warning) |

**What changed in the lab by itself: one server is off, and three things follow from it.** The product says all of this itself, with the evidence.

| What | Seen in the runs | Findings |
|---|---|---|
| The legacy root CA host (`root-ca01`) does not answer on any port | It published its last delta CRL on 2026-12-17, so it went off soon after | Its reads are missing (CA properties, its own CRLs, settings, template list, Web Enrollment, CEP/CES addresses); 2 Fail (RPC, port 80) |
| Its CRLs in the directory ran out | Delta CRL 2026-12-18, base CRL 2026-12-19 | 2 Critical (expired), 1 Fail (no usable CRL address) |
| Certificate Services on the legacy sub CA (`sub-ca01`) is stopped | It cannot check its own certificate without the root's CRL, so it does not start | 1 Fail (service stopped), its reads are missing, 2 Warnings (its delta CRL is overdue; the present one is valid until 2026-12-27) |
| The OCSP responder on `root-ca01` is silent | Same host | 3 Pass and the response-cache note are gone, 1 Information (no answer) |

Between the first and the second pair only NDES changed: it did not answer SCEP at 11:55 and answered at 12:00.

Every difference between FIX-4C's runs and the baseline (administrator: 43 findings gone, 24 new; standard account: 42 gone, 24 new) belongs to a row of the table above, except four
pairs in each that only carry the next CRL number of a CA that works normally. **Unchanged:** the seven CA certificates, the five Enterprise CAs, the 52 templates, the 11 PKI certificates of the dev VM,
and the Windows builds of the servers that answered. Nothing was renewed and no Windows update shows.

Exit code 4 instead of 3 is right: there are Fail and Critical findings now. Switching `root-ca01` on is up to the owner; this check may not touch the lab.

## 3. `feature/quantum-readiness-2`: C4B-04

**Closed, and with it C4-04.**

| Check | Result |
|---|---|
| The page "Issued certificates", its main text and its details pane | Both name the key algorithm and length (`src/Gui/GuiPki.ps1:850`, `:1245`). They now list exactly what the reader asks the CA's database for: its ten columns |
| The pane's other states (reader missing, needs rights, not read) | Use the same sentence |
| The test | Builds the page and the pane with the product's own view functions and takes the columns from the reader's own list. 10 of 10 pass; with the old `GuiPki.ps1` the 2 new ones fail |
| The report and the exports never carried the text | Confirmed twice: no reporter holds such a sentence, before or after the change, and none of the real report, results, CSV, log and plan files of the last sessions contains it |

No new finding. **Verdict: the branch may be merged.**