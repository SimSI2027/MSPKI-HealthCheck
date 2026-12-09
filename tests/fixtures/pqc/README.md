# Quantum Readiness test fixtures (PQC-1)

Public certificates and CRLs only (DER). No private key exists for any of them anywhere: the keys of the generated files lived only in the
memory of the generator and were discarded. Every name is fictional (`example.test`), except the two published RFC test vectors below.

| File | Family | How it was made |
|---|---|---|
| `mldsa87-root.cer`, `mldsa65-sub.cer`, `mldsa44-leaf.cer` | ML-DSA (FIPS 204): a two-tier hierarchy like the AD CS pilot (ML-DSA-87 root, ML-DSA-65 sub CA) and a leaf | generated, see below |
| `mldsa87-root.crl`, `mldsa65-sub.crl` | ML-DSA-signed CRLs of that hierarchy | generated |
| `mlkem768-leaf.cer` | ML-KEM-768 (FIPS 203) public key, signed by the ML-DSA-65 sub CA | generated |
| `rsa3072-root.cer`, `mldsa65-sub-under-rsa.cer` | a mixed chain: an ML-DSA-65 CA certificate signed by an RSA root | generated |
| `slh-dsa-sha2-128s-root.cer`, `slh-dsa-shake-192s-root.cer`, `slh-dsa-sha2-256s-root.cer` | SLH-DSA (FIPS 205), both hash families and all three levels | generated |
| `ed25519-root.cer`, `ed448-root.cer` | EdDSA (RFC 8410) | generated |
| `dsa2048-root.cer` | DSA 2048 with SHA-256 | generated |
| `mldsa65-ecdsa-p256-sha512-rfc10073.cer`, `mldsa44-rsa2048-pss-sha256-rfc10073.cer` | Composite ML-DSA | **published**: the self-signed `x5c` certificates of RFC 10073 Appendix E (test vectors), https://www.rfc-editor.org/rfc/rfc10073 |

**Generated** with `tools\dev\New-MspkiPqcFixtures.ps1` (developer-only, never shipped) and OpenSSL 3.5, on 2026-12-08: Windows PowerShell 5.1
cannot create these families in memory with in-box components. RSA, ECDSA, SHA-1 and unknown-OID certificates are not files here: the tests
create them in memory with the in-box .NET `CertificateRequest` class (see `TestHelpers.ps1`).

The real ML-DSA certificates of the lab's pilot hierarchy carry real lab names, so they cannot be committed (CLAUDE.md, rule 2); the lab
proof of PQC-1 (`docs/PQC-1.md`) uses them on the dev machine instead.
