# Quantum Readiness: coverage of the certificate touchpoints

Built in PQC-1 (2026-12-08) to `docs/PQC-DESIGN.md` section 3. One row per touchpoint: what the product reads there, how, which account
it needs, and what is not read yet. Every run also writes this as `Inventory.QuantumReadiness.Coverage` (the "What was read" table of the
report), with the counts of that run. Gaps are on the ROADMAP (PQC-1 follow-ups).

| Touchpoint | Read | How (code) | Account | Gap |
|---|---|---|---|---|
| AD: Certification Authorities, AIA, NTAuth, Enrollment Services | key and signature algorithm, validity of every CA certificate | `Inventory.CACertificates` (existing AD reader), classified by `Get-MspkiCertificateCrypto` | normal user | none |
| AD: KRA container | key and signature algorithm of each KRA certificate | `Inventory.Kra`, recorded as sightings by the analyzer | normal user | none |
| AD: Certificate Templates | schema version (compatibility), provider list (CSP or KSP), key spec, private-key flags (server and client compatibility), the post-quantum settings (`msPKI-RA-Application-Policies`: asymmetric algorithm, hash, key usage), minimum key size | `src/Discovery/Templates.ps1` (`Providers`, `KeySpec`, `KeyFlag`, `CryptoSettings`), judged by `Get-MspkiQuantumTemplateProfile` | normal user | none |
| AIA addresses (HTTP and LDAP) | the CA certificates served there, with size | `Test-MspkiLeadEndpoint` records a sighting (`src/Model/CryptoInventory.ps1`) | normal user | none |
| CDP addresses (HTTP and LDAP) | each CRL's signature algorithm, size, this and next update | same | normal user | none |
| OCSP | the signature algorithm of the answer and the certificates the responder sent | `Test-MspkiOcspResponderAnswer` records sightings | normal user | the answer's signature is named, and verified only where the existing OCSP check verifies it; an ML-DSA answer signature is not verified yet (ROADMAP PQ1-3) |
| CEP and CES | the TLS certificate each presents | the run's own TLS handshakes (probe cache), for hosts this run proved to serve PKI | normal user | none (only when the run made the handshake) |
| NDES | the CA and RA certificates of the GetCACert answer; the TLS certificate | `ConvertFrom-MspkiNdesCaCertificate` records sightings; TLS as above | normal user | none |
| CA server (administrator read) | OS build and update level (UBR), product name, display version; CA key provider (legacy CSP, CNG software KSP, TPM KSP, other KSP such as an HSM), CNG public-key and hash algorithm | `src/Discovery/CAConfiguration.ps1` (read-only registry read on proven CA hosts, D11), `Platform` on each CA settings row | administrator of the CA host | a normal user sees "Could not check: needs rights", except that a CA whose own certificate has a post-quantum key proves its platform by existence |
| AD computer objects | operating system and version of the PKI hosts this run proved, and of this computer | `Get-MspkiHostOperatingSystem` (`src/Discovery/HostAccount.ps1`): one global catalog search by DNS host name, then one base read in the host's own domain | normal user | the forest's other computers are never counted: hard rule 4 forbids enumerating domain computers, and owner decision D54 (PQ1-1) keeps it so; the learning card "Relying parties beyond the PKI servers" sends administrators to their own management tools for the wider estate |
| Watch-list addresses | the certificate each presents | `src/Analyzers/WatchList.ps1` records sightings | normal user | none |
| This computer's certificates | key and signature algorithm of each certificate in CurrentUser\My and LocalMachine\My | `src/Analyzers/LocalEvidence.ps1` records sightings | normal user | none |
| Issued certificates (`-IncludeIssuedCertificates`) | counts per algorithm family and level | read (PQC-2, branch `feature/quantum-readiness-2`) | rights to the CA database, and the CA database reader (AD CS management tools) on the computer that runs the product | the public-key algorithm identifier and key length of each issued certificate; certificates issued to this computer or the running account count as pilot evidence, others as in use (Stage 4) |

## What the classification knows

`src/Knowledge/CryptoAlgorithms.psd1` is the single source of truth (design section 4): RSA (with key size), RSASSA-PSS, ECDSA (P-256, P-384,
P-521), EdDSA (Ed25519, Ed448), DSA, ML-DSA-44/65/87 and HashML-DSA, all twelve SLH-DSA parameter sets, ML-KEM-512/768/1024 and the
composite ML-DSA signatures of RFC 10073. Anything else is **Unknown**: shown with its raw identifier, counted as neither post-quantum nor
classical, and never guessed (PQ-04). Fixtures for every family are in `tests/fixtures/pqc` (see its README).

## Tests

`tests/Pqc1.QuantumReadiness.Tests.ps1`: every family, an unknown identifier, SHA-1, the template reader and profile, the platform verdict
(D52), hierarchy facts, the stage, the findings, the normal user, exit neutrality (D53), the report section, the exports and a results file
opened from disk.
