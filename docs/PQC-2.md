# PQC-2: issued certificates per algorithm, Stage 4, and the weak-today health check

Session NIGHT-4, Part B item 4, 2026-12-10. Branch `feature/quantum-readiness-2`, made from `main` after the NIGHT-4 merge; **not merged**
(the prompt forbids merging Part B branches). Owner decision D81 (CLAUDE.md). Generic names only; logs are private.

## What was built

### PQ1-2: issued certificates counted per algorithm family and level

- **Reader** (`src/Discovery/IssuedCertificates.ps1`). The opt-in issued-certificate reader (`-IncludeIssuedCertificates`) also asks the CA
  database view for `PublicKeyAlgorithm` (an OID) and `PublicKeyLength` (a number). They describe the key; they are not key material and not a
  blob, so hard rule 7 and the reader's "never a certificate, request or key blob" stay true. The CSV keeps its nine columns.
- **Naming** (`Get-MspkiIssuedKeyCrypto`, `src/Model/CryptoAlgorithm.ps1`). The database keeps no certificate here, only the identifier and
  the length, so the key is named from those: RSA and DSA by size; an elliptic-curve key by curve only for 256, 384 and 521 bits (the NIST
  curves Windows uses) and otherwise as "<n>-bit curve" (the database does not record the curve, so nothing is guessed); post-quantum and
  composite keys by level, never a size (D51: "ML-DSA-65 · NIST category 3", although the database says 15616 bits); an unknown identifier
  as "Unknown (<OID>)"; an empty one as "Not recorded".
- **Summary** (`Get-MspkiIssuedCertificateSummary`). Per CA: `ByAlgorithm` (every certificate once, with family, level, class, count and
  how many are still valid) and `PostQuantumValid` (valid post-quantum or composite certificates, split into those issued to this computer
  or the running account and those issued to anyone else, with the top ten other requesters). The finding of each CA read also lists the
  counts per algorithm in its evidence.
- **Quantum Readiness** (`src/Analyzers/QuantumReadiness.ps1`). The coverage line "Issued certificates" is now Read, Partly read, Needs
  rights or Not read (naming each CA not read and why), or "not used" when the reader was not asked for; it is no longer "not built yet". The
  model carries `IssuedAlgorithms` (per CA and algorithm), which `QuantumInventory.json` exports.

### Stage 4, "Transition", from the issued counts

Stage 4 asks for post-quantum certificates in use outside the pilot. Until now only a certificate presented by a watched address or a PKI
service counted. Now a **still valid** post-quantum or composite certificate **issued by a CA to a requester other than this computer and the
running account** counts too. Certificates issued to this computer or the running account count as pilot evidence, as PQC-1 already did for
certificates in this computer's own store: they show that enrollment works here, not that anything outside the pilot uses them. Revoked and
expired certificates never count. The two names come from Windows (the account's own name, and `*\<computer>$` for this computer's account
in any domain); nothing is configured. This is a session decision, recorded here; the Stage 4 evidence line says which rule applied and the
counts on each side.

### D81: the weak-today cryptography health check

`Test-MspkiWeakCryptography` (`src/Analyzers/WeakCryptography.ps1`), run by the engine in its own stage (`Analysis:WeakCryptography`) after the
hierarchy review. It is a **health check**: its findings count in the score and the exit code like any other. Quantum Readiness only links to
it and still never changes the score (D53).

| Item | Weak today when | Finding |
|---|---|---|
| A CA certificate that has not expired | a SHA-1 or MD5 signature (RSASSA-PSS by the hash in its parameters); an RSA key under 2048 bits; an elliptic curve under 256 bits | Warning, `CONFIG_RISK`, Confirmed, category Hierarchy |
| A template that at least one Enterprise CA publishes | a minimum key size under 2048 bits (RSA, or DSA/Diffie-Hellman when only those providers are listed); an elliptic curve under 256 bits; a SHA-1 or MD5 request hash | Warning, `CONFIG_RISK`, Confirmed, category Template |

- **No double report.** The CA generation check already reports SHA-1 or MD5 signatures and RSA keys under 2048 bits of a CA certificate
  (as before: Fail, or Warning for a root's own signature). For the same certificate this check does not repeat what that one reported; it
  adds curves under 256 bits, which nothing checked before. Existing severities did not change.
- **Honest result (D50).** When nothing is weak it is one Pass naming how many CA certificates and published templates it checked. When the
  CA certificates or the templates could not be read it is "Not checked" (`NOT_TESTED`), never a pass.
- **Explains itself.** A new diagnosis topic, `WEAK_TODAY_CRYPTO`, with four ranked causes (an old CA renewed with the same settings, an old
  template, a SHA-1 request hash copied from an old template, a device that cannot do better), each with read-only checks and the fix. Two new
  sources, read in this session: the CA/Browser Forum Baseline Requirements (S59; RSA at least 2048 bits, only P-256, P-384 and P-521, SHA-1
  sunset) and NIST SP 800-131A Rev. 2 (S60).
- **PQ-03 links to it.** PQ-03's evidence names the health-check findings that report the items (they count; PQ-03 does not) and says that
  TLS, CRL and OCSP items are shown by Quantum Readiness only.
- **Widened by D83 (session NIGHT-5).** DSA keys in CA certificates and published templates are covered. A template that only lists a DSS
  provider counts when its minimum key size is 1024 bits or less: those providers stop at 1024 bits, so a larger minimum keeps them out.
- **The hash each CA signs with (D83).** Read from the newest object the CA signed that the run already holds: its current CRL, or (Enterprise
  CAs) a newer certificate. Published CRLs and certificates count only when the signature verifies with the CA's current certificate.
  Nothing is fetched and no CA registry is read. Watched addresses are never used. SHA-1 or MD5 is a Warning (Confirmed with a current CRL,
  Inferred from a certificate alone); one Pass names every CA found sound; no evidence is `Could not check` (NOT_DISCOVERED), which never
  sets the exit code, because the reason has its own finding. CA certificates issued by a root are judged by their own check, not here.
- **Lab proof of D83 (read-only, one build, both accounts):** seven CAs read, all sound, exit code 3 as before. The first pair of runs said
  `Could not check` for every CA: the check read live objects from the JSON-safe summary. The tests now use a real run's shape.

## Tests

`tests/Pqc2.QuantumReadiness.Tests.ps1`, 31 tests: red first (30 failed, 0 passed before any product change; the export test was added and
seen red on its own, then made green), then green. They cover the reader's columns (still no blob), the row and the unchanged CSV header,
the naming of every key family including unknown and not recorded, the summary counts and the pilot/other split, the self patterns coming
from Windows, the coverage states (not used, read, needs rights), Stage 4 not reached with only pilot certificates and reached with one
issued to another requester, the export, every weak-today case (RSA, SHA-1 request hash, small curve, unpublished template ignored, expired
CA certificate ignored, no double report, Pass, not checked), the diagnosis topic and its sources, PQ-03's link, and that the health check
is not a Quantum Readiness finding.

Changed tests: the NIGHT-1 reader test now expects ten columns (the two key columns named, still no blob); two hygiene allow-lists of public
source domains gained `cabforum.org` (and `csrc.nist.gov` in the diagnosis one). Neighbouring files (issued reader, issued filter, PQC-1,
diagnosis, knowledge, hygiene, documents, certificates) pass: 1144 and then 1023 tests, 0 failed.

## Read-only lab proof

| Run | Result |
|---|---|
| Product runs of this branch, both accounts | exit 3 as on `main`; 282 and 275 findings, one more than `main`'s final runs for each account, and that is the only difference by signature: "Weak today: the published template Example OCSP Response Signing asks for SHA-1 request signatures". A real fault in the lab (the template's request hash is SHA1). |
| The same with `-IncludeIssuedCertificates`, both accounts | the dev VM has no CA database reader (no AD CS management tools, D14): every CA "not read" with that reason; the coverage line says so, Stage 4 says "issued certificates were not read" and stays at Stage 3. |
| The product's own reader, run read-only on `pqc-sub01` and `sub-ca02` over remoting (no file written there), rows summarised by the product locally | the pilot sub CA: 2 certificates, "ML-DSA-65 · NIST category 3", both still valid, both issued to this computer, so pilot evidence (Stage 4 correctly not reached). `sub-ca02`: 23 certificates, RSA 2048, 15 still valid, none post-quantum. |

No lab setting was changed.

## Not done

- A per-CA table of the issued counts on the window page and in the report (needs window layout; ROADMAP P2-1).
- The full timed suite was not run on this branch (Part B is unmerged; the touched areas were run, see Tests).
