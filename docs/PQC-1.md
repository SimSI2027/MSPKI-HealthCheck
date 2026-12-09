# PQC-1: Quantum Readiness engine and the three ML-DSA defects, 2026-12-08

**Result.** The three ML-DSA defects found by LAB-6 are fixed (red first, then green). The Quantum Readiness engine is built to
`docs/PQC-DESIGN.md` (everything except the window page): inventory from every touchpoint, classification, a fact per hierarchy, the
readiness stage with its next step, findings PQ-01 to PQ-12, a model for the window page, a report section with an executive line, and the
QuantumInventory exports. Lab proof for both accounts: **Stage 3, Pilot**; the pilot hierarchy **Post-quantum**; the legacy and modern
hierarchies **Classical**; Quantum Readiness changes no exit code. Owner decisions D49 to D53, and D54 and D55 from the finish, are in `CLAUDE.md`.

Generic names (`docs/NAMING.md`): legacy hierarchy `Example-Root-CA` (host `root-ca01`, which also serves the legacy OCSP responder) and
`Example-Sub-CA` (`sub-ca01`); modern hierarchy under the offline `Example-Root-CA2` with `Example-Sub-CA2` (`sub-ca02`) and
`Example-Sub-CA3` (`sub-ca03.branch.example.test`); pilot `Example-PQC-Root-CA` (`pqc-root01`, off) and `Example-PQC-Sub-CA` (`pqc-sub01`).

## 1. Part 0: the slow sub CA in the second tree
LAB-6 saw `Example-Sub-CA3` time out after 20 s. At the start of PQC-1 it was not slow: the product read it in about 130 ms for both
accounts, a direct CA property read took 2 to 48 ms and a CA ping answered in 15 ms. The cause of LAB-6's slowness was not established; it
had cleared by itself. **Action: none** (the prompt asked for evidence only if it was still slow; nothing in the lab was changed).

## 2. The defects (ROADMAP L6-7 to L6-9)
| # | Defect | Fix | Proof |
|---|---|---|---|
| L6-7 | The product's own signature check could not verify ML-DSA, so each pilot chain was "could not be checked" (UNSUPPORTED) and the run was incomplete (exit 5) for both accounts, although Windows verified both chains. | An algorithm the product cannot verify itself goes to Windows' in-box certificate enrollment verifier (CertEnroll `CheckPublicKeySignature`, for certificates and CRLs). If Windows cannot verify it either, the result is "Not checked: this Windows can't verify <algorithm>" with a learning note: exit-neutral, never "incomplete" (D49). | `tests/Pqc1.Defects.Tests.ps1`: 11 tests, red 11 of 11 on the old code, green 11 of 11. Lab: both pilot chains Pass, pilot CRLs verified. |
| L6-8 | The CA-generation finding said "chain ... key ... and signature ... are fine" (Pass) without checking the signature. | The generation finding checks the signature (verified, verified by Windows, invalid or not checked) and says which; without certificate data it points to the chain finding (D50). A sweep of the lab run found no other Pass that claims an unchecked fact. | same tests; lab messages read "its signature verified (checked by Windows on this computer)". |
| L6-9 | Post-quantum keys were named with a bit size of 0 ("ML-DSA-65 0"). | Post-quantum keys carry their level: "ML-DSA-65 · NIST category 3" (D51). | same tests; no "ML-DSA-nn 0" anywhere in either lab run. |

## 3. What was built, by design section
| Design | Built |
|---|---|
| 3 Touchpoints | Crypto sightings (`src/Model/CryptoInventory.ps1`) recorded by the existing readers: AIA, CDP, OCSP (answer and responder certificates), NDES (GetCACert), watch-list, this computer's stores, KRA; TLS certificates from the run's own handshakes with PKI hosts. New reads: template provider list, key spec, private-key flags and post-quantum settings (`msPKI-RA-Application-Policies`); CA host build, update level, product name and key provider (administrator, D11); the operating system of the PKI hosts (one global catalog search, then one base read in the host's own domain). Coverage per touchpoint: `docs/PQC-COVERAGE.md`. |
| 4 Algorithm table | `src/Knowledge/CryptoAlgorithms.psd1` with `src/Model/CryptoAlgorithm.ps1`: RSA, RSASSA-PSS, ECDSA, EdDSA, DSA, ML-DSA, HashML-DSA, all twelve SLH-DSA sets, ML-KEM, composite ML-DSA (RFC 10073). Unknown identifiers stay Unknown with the raw OID. |
| 5 Chains | One fact per hierarchy: Post-quantum, Mixed (with the weakest link), Classical, or Not classified; CRL signatures count. |
| 6 Stage | Stages 1 to 4 with each criterion met, not met or could not check, the evidence, the next-step sentence, and "partial" naming what was not read. |
| 7 Findings | PQ-01 to PQ-12 (`src/Analyzers/QuantumReadiness.ps1`), category QuantumReadiness, each with what was found, why it matters, what to plan and sources (`src/Knowledge/QuantumReadiness.psd1`). |
| 8 Window page | Data only: `Inventory.QuantumReadiness` (stage, stages, timeline bars and lines, hierarchies with chips, inventory rows and columns, templates, platforms, relying parties, cards, learning cards, classes with label and icon, coverage, counts). The page itself is a GUI session (ROADMAP PQ1-5). A progress label and a category word were added to the GUI model as data. |
| 9 Report | A "Quantum Readiness" section (stage, timeline table, hierarchies, plan cards, platforms, templates, inventory, what was read, learning cards) and one executive-summary line; a results file opened from disk shows the same, read-only. |
| 10 Export | `QuantumInventory.csv` and `QuantumInventory.json` in the run folder; schema in `docs/HOWTO/quantum-readiness.md`. |
| 11 Proof | `tests/Pqc1.QuantumReadiness.Tests.ps1` (41 tests: every family, unknown OID, SHA-1, templates, D52 platform verdicts, hierarchy facts, stage, both accounts, exit neutrality, report, exports, loaded results); lab proof in section 5. |

Quantum Readiness never changes the PKI score or the exit code (D53): every finding carries the source `Analysis:QuantumReadiness`, which
the exit code ignores. It has no fix scripts.

## 4. Deviations from the design, and why
- **Signature verifier.** Windows' certificate enrollment verifier, not the chain engine: Audit 4 M-5 bans the chain engine because it
  fetches addresses by itself. Composite ML-DSA with RSA-PSS and SLH-DSA are unknown to this Windows build, so they are "Not checked" (D49).
- **Data file location.** `src/Knowledge/` (the product's data folder), not `data/`.
- **Fixtures.** Made with OpenSSL on the dev machine (keys in memory only, `tools/dev/New-MspkiPqcFixtures.ps1`); the composite fixtures
  are the published RFC 10073 examples (`tests/fixtures/pqc/README.md`).
- **D52 by build number.** Build 26100 needs update level 32860 (KB5087539); a higher build is reported as a Windows Server 2028 build,
  "(preview)" while the host reports a pre-release channel, quoting the host's own product name when it differs (one lab host on build
  29667 names itself Windows Server 2025); a lower build cannot. A CA whose own certificate has a post-quantum key proves its platform by
  existence, which a normal user can see.
- **PQ-10 bounded (D54).** Only the PKI hosts the run proved and this computer: hard rule 4 forbids enumerating domain computers. The owner
  decided (D54, PQ1-1 closed) that there is never a forest-wide enumeration; PQ-10, a new learning card "Relying parties beyond the PKI
  servers" and the window model (`RelyingPartiesScope`) say what was covered and send administrators to their own management tools for the
  wider estate. Red first: 5 behaviour tests failed on the Part 2 code, then all 9 PQ1-1 tests passed (3 of them guard the bound).
- **Stage 4.** A post-quantum certificate only in this computer's store counts as pilot evidence, not "in use outside the pilot"; Stage 4
  needs a watched address or a PKI service presenting one. The design listed this computer's store as Stage 4 evidence; the cautious
  reading was chosen because those certificates come from the pilot's own templates.
- **Issued certificates.** Not counted: the issued-certificate reader has no algorithm column (ROADMAP PQ1-2).
- **Lab expectation "PQ-01 and PQ-02" for both classical hierarchies.** The legacy root's certificate ends in 2031, so the legacy
  hierarchy gets PQ-01 (after 2030) and not PQ-02 (after 2035); the modern hierarchy gets both. The product reports what is true.
- **Hygiene scan.** The history scan read `web.example.test` inside a binary certificate fixture as the name without its `.test` (the next DER byte is
  the letter-like `0`); the scanner now treats a match followed by `.test` as part of an example.test name. No fixture was rewritten.

All decisions are also recorded in `docs/PQC-DESIGN.md` section 14.

## 5. Lab proof (final runs, both accounts)
| | Administrator | Normal user |
|---|---|---|
| Stage | 3, Pilot (partial: 1 of 5 CA hosts not read: needs rights, the CA in the second tree) | 3, Pilot (partial: 5 of 5 CA hosts not read: needs rights) |
| Pilot hierarchy | Post-quantum (ML-DSA-87 root, ML-DSA-65 sub CA; CRLs ML-DSA-87 and ML-DSA-65) | same |
| Legacy and modern hierarchies | Classical | same |
| Findings | PQ-01 (legacy and modern), PQ-02 (modern), PQ-06 4 of 5 platforms able, PQ-07 no legacy CSP, PQ-08 4 of 52 templates able (2 post-quantum), PQ-09, PQ-10, PQ-11, PQ-12 (no OCSP for the pilot) | same, except PQ-06 1 of 5 able (the pilot, by its certificate) and PQ-07 "Could not check (needs rights)" |
| Exit code | 4 | 4 |
| Exit code recomputed without the Quantum Readiness findings | 4 (unchanged) | 4 (unchanged) |

**The exit code 4 is not caused by PQC-1.** During the session the legacy root CA host moved to a newer preview build (29706 to 29716)
and the legacy sub CA host was briefly unreachable (one run saw its RPC port refused; a minute later it answered, and the final runs
were made after that). From then on the legacy OCSP responder answers HTTP 500 to every request (three Fail findings); the
Online Responder service itself is running. Without those three findings the exit code is 3, the same as at the end of Part 1. The lab was
only observed (no change outside Part 0).

**Compared with the LAB-6 baseline (its final run, exit 4 for both accounts):**
1. The pilot chains go from "could not be checked" (UNSUPPORTED) to Pass (Part 1).
2. The pilot's delta CRL is now followed and checked: a link inside a CRL is followed only after its signature verified (hard rule 4),
   and the ML-DSA CRL signature now verifies.
3. `Example-Sub-CA3` answered this time (in LAB-6 it timed out), so its normal checks return (about 15 Pass and information findings) and
   its LAB-6 follow-on warnings disappear; its CA database is "not read: reader not installed", by design.
4. The legacy OCSP answers change from Pass (and the cache note) to HTTP 500: the lab fault above.
5. `Example-Sub-CA3`'s base CRL is now past 75% of its lifetime (Warning): time passing.
6. Ten Quantum Readiness findings are new (the normal user's PQ-07 is "Could not check").

## 5a. Finish: full suite and memory
Second full suite through the harness (3840 x 1080): 4,241 run, 4,237 passed, 0 failed, 4 skipped, 23 min 51 s; leftover check clean.
The first run had 10 failures that PQC-1's engine did not cause (a user-guide link to a how-to the release did not ship, since DOCS-1; the
NIST source host not yet allowed by the demo-world name check); both were fixed. Peak memory of the harness process tree: 2.0 GB (the Pester
process 1.9 GB, falling back to 1.4 GB), against 1.0 GB at about 2,000 tests in November: it grows with the test count; no leak was found.

## 6. Coverage gaps (ROADMAP PQ1-2 to PQ1-7; PQ1-1 closed by D54, PQ1-8 is the lab's OCSP fault)
Relying parties beyond the PKI servers (by design, D54: the administrator's own tools); issued certificates per algorithm; verification of an ML-DSA OCSP answer
signature; TLS key exchange (hybrid ML-KEM); the window page; a health check for weak leaf signatures and template key sizes; composite
ML-DSA with RSA-PSS until Windows knows it. Details: `docs/PQC-COVERAGE.md`.
