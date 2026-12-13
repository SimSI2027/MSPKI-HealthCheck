# NIGHT-4: the last catalog cycles, the merge into main, the release zip

Session NIGHT-4, 2026-12-10, unattended (owner-approved prompt, D10). Generic names only (`docs/NAMING.md`); the real names, the
write-ahead ledger and every log are private.

## Owner decisions recorded (CLAUDE.md, D78 to D82)

Numbered from D78: D71 to D73 are on `feature/migration-planner`, D74 to D77 came to `main` with the merge of `feature/catalog-hardening`.

| Decision | What it asks | Result |
|---|---|---|
| D78 | Live-cycle authorisation: RP-16 and RP-34 on the dev VM's PKI web site only (IIS configuration copied first, hash-equal after); RP-20 one CRL on the online CA of its earlier proof | RP-20 passed; RP-16 and RP-34 not provable there (below) |
| D79 | Merge `feature/catalog-hardening` into `main` after its checks pass | Done (merge commit "Merge catalog hardening (NIGHT-3, NIGHT-4)") |
| D80 | Every document README.md or the user guide links to is in the release zip, enforced by a test | Done (below) |
| D81 | Weak-today cryptography in a CA certificate or a published template becomes a health check | Built on `feature/quantum-readiness-2` (not merged; `docs/PQC-2.md` there) |
| D82 | Offline-root evidence import for the Migration Planner | Built on `feature/migration-planner` (not merged; `docs/MIG-3.md` there) |

## Part A, item 1: RP-16, RP-20, RP-34

### RP-20: converted, live cycle passed, Offerable

The script follows the exit-code convention (D74): every ending is one "Result:" line with exit 0, 1 or 2, and the shared result block
word for word. Before it publishes, it gives Certificate Services up to 60 seconds to settle and asks the CA every 2 seconds, up to
60 seconds, until it answers (D75, the same readers as the CA restart block; a CA that is still starting cannot publish). Two endings
changed meaning: an address that answers 200 is "nothing to do" (0); any other answer that is not 404 (none, 403, 500) is now refused
(1), where the old text called it "nothing to do". After the publication, "still not 200" is exit 2 (the CA did publish).
Tests: the convention test lists RP-20, and a new test pins the CA-answer wait before `certutil -crl` and the two endings (red on the old
text: 7 failures; then green).

The cycle (fault: the base CRL file of `Example-Sub-CA2` moved out of the publication folder on `web01`):

| Step | Result |
|---|---|
| Baseline (branch build, both accounts) | exit 3; 281 and 274 findings |
| Detect, old build (`main`) | Fail `HTTP_404` with the confirmed cause `crl-file-missing-on-web`, both accounts; RP-20 offered |
| Detect, new build | the same finding and cause; not offered while Under revision; offered when treated as Offerable |
| Refusals | exit 1, nothing changed, no backup: on a computer without Certificate Services; another CA's file name; an address that does not answer. An address that answers 200: "nothing to do", exit 0 |
| Fix on `sub-ca02` | exit 0: 404 before, 200 after; the one CRL publication D78 allows (base and delta) |
| Second run | "nothing to do", exit 0 |
| Undo (the entry's own: the file moved out again) | the address answered 404 again |
| Restore | the same file moved back: hash-equal, 200, same permissions as the folder's other files |
| Fix again | not run: it would publish a second CRL, beyond D78 |
| Backup folder | Administrators and SYSTEM only; copied privately by hash and removed from the CA host |
| Final runs (both accounts) | equal to the baseline (same findings by signature) |

### RP-16 and RP-34: not converted, main's proven text kept (Offerable)

D78 allows their cycles on the dev VM's PKI web site only. That site serves `/pki`, `/certs` and two other folders; it hosts neither Web
Enrollment (`/CertSrv`, RP-16's target, proven on `root-ca01`) nor CES or CEP applications (RP-34's target, proven on `cepces01`), so no
fix, undo or second fix could be proven there, and changing the real targets was not authorised (D2). Converting the text would have
made both Under revision (D77) with no possible proof, taking two proven ESC8 fixes out of the release. Following "change less", both
keep main's text and stay Offerable; ROADMAP N4-1 says what would let a session convert them.

Found while looking, read-only: on a server without Web Enrollment, `appcmd list config "<site>/CertSrv"` answers "None" with exit 0 and
`appcmd list app "<site>/CertSrv"` returns the site's root application, so RP-16's "does not exist" refusal never fires: run on the wrong
server, main's RP-16 would write a configuration block for a folder that is not there. Not reachable through the product (it fills the
host from the finding and says where to run), but the conversion must add a real check (ROADMAP N4-1).

## Part A, item 2: main merged into the branch, full suite

`main` had nothing the branch lacked ("Already up to date"). Full suite through the harness on a 3840 x 1080 desktop: 4604 run, 4600
passed, 0 failed, 4 skipped, 30 min 28 s; leftover check "clean".

## Part A, item 3: merge into main, release zip, suite, final runs

**Merge.** `feature/catalog-hardening` merged into `main` with a merge commit, subject "Merge catalog hardening (NIGHT-3, NIGHT-4)".
`main` now carries the hardened catalog, RP-21's folder check (N3-1), RP-37's rebuilt undo and RP-20's conversion. The CLAUDE.md heading
of D74 to D77 now says they stand on `main`.

**Release zip (D80).** README.md links eight documents the zip did not carry: `docs/HOWTO/quantum-readiness.md` (the one DOCS-2 noted) and
seven project records (`AUDIT-4`, `AUDIT-4-VERIFY`, `CHECK-3A`, `FIX-15`, `PROGRESS`, `REQUIREMENTS`, `ROADMAP`). They link nothing further
(the closure was checked). Changes in `tools\dev\New-MspkiRelease.ps1`:
- the eight documents ship (allowed, required, archived);
- the link check now reads every shipped page, README.md and the how-to pages included (before: only pages directly under `docs\`), so a
  build whose README links a missing document fails;
- three of the records name the developer folder in prose; the zip's "no reference to tools\dev" check exempts exactly the linked
  records, and still covers every other file, all code included (a new planted case proves it);
- images are not documents: README.md's animation lives under `site\`, which the zip never carries (a release test pins that). Left for
  the owner (ROADMAP N4-2).

Tests (`tests/Release.Tests.ps1`): "holds every document that README.md or the user guide links to" and "the content check catches a README
link to a document that is not in the zip" failed on the old script (2 failures), then passed with the 10 earlier tests; the planted
developer-folder case passes too.

**Full suite on `main`:** 4607 run, 4603 passed, 0 failed, 4 skipped, 30 min 7 s; leftover check "clean".

**Final runs of `main`, both accounts, against NIGHT-3's final runs:** exit 3 (expected), 281 (administrator) and 274 (standard user)
findings, the same findings by signature. Every message that differs is explained: CRL lifetime percentages and hours left, and the
legacy root CRL at 78% (time); the OCSP responder's cached-answer times (time); `Example-Sub-CA2`'s base and delta CRL number moved
(RP-20's authorised publication).

**Entry states on `main`:** 27 Offerable, 16 Under revision, 1 Withdrawn (RP-33). 41 of 44 entries follow the exit-code convention; the
other three are RP-16 and RP-34 (above) and RP-33 (Withdrawn).

## Lab

One change, restored and restore-checked: the base CRL file of `Example-Sub-CA2` moved out of the publication folder on `web01` and back.
One CRL publication on `sub-ca02` (authorised). No backup folder or script copy left on any host.

## Part B (branches only, never merged)

**Item 4, `feature/quantum-readiness-2` (from the new main; record `docs/PQC-2.md` on that branch).** PQ1-2: the opt-in issued-certificate
reader also reads each key's algorithm identifier and length; each CA's summary counts certificates per algorithm family and level; Quantum
Readiness shows the coverage and exports the counts; Stage 4 also counts valid post-quantum certificates issued to requesters other than this
computer and the running account (those two are pilot evidence). D81: a new weak-today health check for CA certificates and published
templates (Warning when confirmed, no double report with the CA generation check, diagnosis topic and two read sources); PQ-03 links to it.
Red 30, then green 31. Read-only lab proof: one new real finding on both accounts (the OCSP signing template asks for SHA-1 request
signatures), exit code unchanged; the counts proven by running the product's own reader read-only on the pilot sub CA (two ML-DSA-65
certificates, both issued to this computer: pilot evidence, Stage 3 stays) and on `sub-ca02` (23 RSA 2048).

**Item 5, `feature/migration-planner` (record `docs/MIG-3.md` on that branch).** The new main merged into the branch (four add/add
conflicts, both sides kept; release tests 15 of 15). D82: `-MigrationOfflineRootEvidence` imports a results file made on the offline root,
accepted only when that computer's machine store holds the root's certificate; labelled with computer and date; stale past 30 days (its
facts then Inferred); for that root only; read-only. Foreign and edited files are refused with one plain line. Red 18, then green 18. Not
proven in the lab (the offline roots may not be touched tonight).

**Found on the way: the history scan reads every branch.** The public-history hygiene test scans `git rev-list --all`, so the PQC-2 branch's
new source address (`cabforum.org`, the CA/Browser Forum) made the test fail on `main` and on the Migration Planner branch, whose allow-lists
did not know it. It is a public standards body, like the Microsoft Learn and NIST addresses already allowed; pushed history is never rewritten
(D70), so the domain was added to the allow-list on all three branches (on `main`: red 1, then green 625 of 625).
