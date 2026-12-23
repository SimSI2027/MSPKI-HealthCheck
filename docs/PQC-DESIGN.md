# Quantum Readiness: design

**Status:** design, approved by the owner. Built in PQC-1 (engine) and the next GUI session (window page).
**Applies to:** MSPKI Health Check, 0.1.x line.
**Rules this design never bends:** read-only; in-box components only; AV/EDR-safe; runs as a normal domain user; Windows PowerShell 5.1.

---

## 1. Why this section exists

Every certificate in a Microsoft PKI today is signed with RSA or elliptic-curve cryptography. A large enough quantum computer would break both. Two facts make this a "now" problem, not a "someday" problem:

- **The tools exist.** Windows Server 2025 AD CS can issue ML-DSA (FIPS 204) certificates since the May 2026 security update (KB5087539). Windows 11 and Windows Server 2025 have had ML-DSA and ML-KEM in CNG since November 2025.
- **The dates exist.** NIST IR 8547 (final, October 2026) deprecates all quantum-vulnerable signature algorithms (RSA, ECDSA, EdDSA) after 2030 and disallows them after 2035, at every key size.

A CA certificate issued today often lives 10 to 20 years. A root created in 2026 with RSA can still be in use in 2040. Most organisations cannot answer the first question of any migration: *what do we have, and what stops us from starting?* This section answers that, and teaches why.

## 2. What it is, and what it is not

**It is** an inventory of the cryptography in the discovered PKI, a readiness stage with a clear next step, a timeline, and learning material.

**It is not:**
- a health check. It never changes the PKI score or the exit code (same rule as the watch-list and the OCSP cache note);
- a fixer. No fix scripts. Each blocker gets a "what to plan" card instead;
- a compliance verdict. It never says "compliant" or "non-compliant";
- a network scanner. It reads only what the run already discovers, plus the user's watch-list;
- a TLS key-exchange test (hybrid ML-KEM in Schannel). That is a later phase (section 12).

## 3. Where it reads (every certificate touchpoint)

Every place the product already discovers is read for its algorithms. The session building this produces a coverage matrix in `docs\PQC-COVERAGE.md` listing each touchpoint, what is read, which account can read it, and any gap (gaps go to ROADMAP, not built silently).

| Touchpoint | What is read | Account |
|---|---|---|
| AD: Certification Authorities, AIA, NTAuth, Enrollment Services, KRA containers | each certificate's key and signature algorithm, validity | normal user |
| AD: Certificate Templates | schema version and compatibility, key algorithm, provider list (CSP or KSP), purpose (signature, encryption, both), minimum key size | normal user |
| AIA addresses (HTTP and LDAP) | the CA certificates served there | normal user |
| CDP addresses (HTTP and LDAP) | each CRL's signature algorithm, size, next update | normal user |
| OCSP | response signature algorithm, responder certificate | normal user |
| CEP and CES | the TLS certificate each presents | normal user |
| NDES | the RA certificates in the GetCACert answer, the TLS certificate | normal user |
| CA server (admin read) | OS build and whether the ML-DSA-capable update level is present; CA key provider (legacy CSP, CNG software KSP, HSM KSP); CA hash algorithm | administrator only, "Could not check" otherwise |
| AD computer objects | operating system and version of members (relying-party readiness) | normal user |
| Watch-list addresses | the certificate each presents | normal user |
| This computer's certificates | key and signature algorithm of each | normal user |
| Issued certificates (only with -IncludeIssuedCertificates) | counts per algorithm family and level, never a per-certificate list in the default view | rights to the CA database |

No PQC crypto API is needed. Algorithms are identified from the OIDs in the certificate, CRL and template data, so the section works on any Windows the product supports. The product never calls `.Key` or any provider on an unknown algorithm.

## 4. The algorithm table (single source of truth)

One data file, `data\CryptoAlgorithms.psd1`, holds every algorithm the product can name. Adding a new algorithm is one entry, no code change.

Fields per entry: `Oid`, `Name`, `Family`, `Kind` (PublicKey, Signature or both), `Parameter` (bits, curve or level), `ClassicalBits` or `NistCategory`, `QuantumVulnerable` (true or false), `WeakToday` (true or false), `Standard` (FIPS 186-5, FIPS 204, FIPS 205, RFC), `OidStatus` (Final or Draft), `Source` (where the OID was verified).

**Starting list.** Every OID below is verified against the NIST Computer Security Objects Register or the IETF RFC before it is committed; anything unverified is entered as Draft or left out.

| Family | Entries |
|---|---|
| RSA | rsaEncryption (with key size from the key), RSASSA-PSS, sha1/sha256/sha384/sha512 WithRSAEncryption, md5WithRSAEncryption |
| ECDSA | id-ecPublicKey with P-256, P-384, P-521; ecdsa-with-SHA1/256/384/512 |
| EdDSA | Ed25519, Ed448 |
| DSA | id-dsa, dsa-with-sha1/sha256 |
| ML-DSA (FIPS 204) | ML-DSA-44, ML-DSA-65, ML-DSA-87 (the pure forms used by AD CS); HashML-DSA variants if present |
| SLH-DSA (FIPS 205) | all twelve parameter sets |
| ML-KEM (FIPS 203) | ML-KEM-512, -768, -1024 (public keys in KEM certificates) |
| Composite ML-DSA | the IETF LAMPS composite signature OIDs, marked Draft until final |

**Classes shown to the user** (one for the key, one for the signature):
- **Post-quantum**: ML-DSA, SLH-DSA, ML-KEM.
- **Composite**: classical plus post-quantum in one certificate.
- **Quantum-vulnerable**: RSA, ECDSA, EdDSA, DSA at acceptable sizes today.
- **Weak today**: SHA-1 or MD5 signatures, RSA under 2048, curves under 256. A problem now, not in 2030.
- **Unknown**: OID not in the table. Shown with its raw OID; never guessed.

## 5. Chains, not just certificates

A chain is only as quantum-safe as its weakest signature. An ML-DSA certificate signed by an RSA CA can be forged once RSA falls.

For each discovered hierarchy the product reports one fact:
- **Classical**: every key and signature is quantum-vulnerable.
- **Mixed**: at least one post-quantum element, but at least one quantum-vulnerable signature in the chain. The weakest link is named.
- **Post-quantum**: every signature from root to issuing CA is post-quantum or composite, and the CRLs are signed the same way.

This is a fact per hierarchy, never the headline.

## 6. The headline: readiness stage

Four stages. The overall stage is the last one of the unbroken run from stage 1 whose criteria all hold (owner decision D100, 2026-12-14; until then the
highest one). What a later stage already shows stays as a sentence of its own. One plain line under each stage name says what it means (D101).
The page always shows the next step in one plain sentence.

| Stage | Name | Criteria |
|---|---|---|
| 1 | **Know** | Every CA certificate the run found has a classified key and signature (no Unknown), and the run could read enough to be sure. If coverage is partial, the stage says "Know (partial)" and names what could not be read, like the partial PKI score. |
| 2 | **Prepare** | At least one CA platform can issue ML-DSA (Windows Server 2025 at the required update level or later, CNG key provider); at least one template is PQC-capable (compatibility Windows Server 2008 or later, CNG, signature purpose); CRL and CA certificate distribution is over HTTP. |
| 3 | **Pilot** | A post-quantum hierarchy exists: a complete chain from a post-quantum root, its CRLs published and fetchable, at least one post-quantum template published on its issuing CA. |
| 4 | **Transition** | Post-quantum or composite certificates are in use outside the pilot: seen on watch-list addresses, in this computer's store, or counted in issued certificates (with the option on). |

There is no "Done" stage. Even a fully post-quantum signing PKI still has key exchange and encryption ahead (ML-KEM is not yet in AD CS).

## 7. Findings

Prefix **PQ-**. All are severity Info or Advisory. None changes the PKI score or the exit code. Each has: what was found, why it matters, what to plan, and a learning link.

| ID | Finding |
|---|---|
| PQ-01 | Quantum-vulnerable CA certificate valid after 2030 (deprecation date). |
| PQ-02 | Quantum-vulnerable CA certificate valid after 2035 (disallowed date). Roots first. |
| PQ-03 | Weak today: SHA-1 or MD5 signature, RSA under 2048, curve under 256. Cross-links to an existing health check if one covers it. If none does, it is listed in ROADMAP as a candidate health check (owner decides); this section still never changes the score. |
| PQ-04 | Unknown algorithm OID (shown raw). |
| PQ-05 | Mixed chain: post-quantum element under a quantum-vulnerable signature; names the weakest link. |
| PQ-06 | No CA platform able to issue ML-DSA (or "Could not check" for a normal user, with the right that unlocks it). |
| PQ-07 | CA key on a legacy CSP: that CA can never use post-quantum algorithms; a new CA is the path (crypto agility). |
| PQ-08 | Templates: none PQC-capable; count of templates at Windows Server 2003 compatibility. |
| PQ-09 | Encryption and key-exchange templates: no post-quantum path in AD CS yet (ML-DSA signs only). A "wait and watch" card, not a problem. |
| PQ-10 | Relying parties: how many AD computers run an OS family that can validate ML-DSA. Says plainly that the OS version alone does not prove the update level. |
| PQ-11 | Post-quantum hierarchy found: CRL and CA certificate publication, reachability, sizes (post-quantum signatures and keys are several times larger; LDAP-only distribution is flagged). |
| PQ-12 | OCSP for a post-quantum CA: whether any responder answers for it, and with which signature algorithm. |

## 8. The window page: "Quantum Readiness"

Its own entry in the page list. Built in a Fable GUI session to the same standard as the rest of the window. Content, top to bottom:

1. **Stage stepper**: the four stages, the current one lit, the next step in one sentence ("Next: build a post-quantum pilot hierarchy alongside your current one").
2. **Timeline**: 2026 to 2040, with the 2030 and 2035 lines. Every CA certificate drawn as a bar coloured by class. A root that outlives 2035 is obvious at a glance. Clicking a bar opens the CA certificate sheet.
3. **Hierarchies side by side**: one card per hierarchy with its chain as algorithm chips (for example "RSA 4096 / SHA-256" then "ML-DSA-65") and its Classical, Mixed or Post-quantum fact.
4. **Inventory table**: every certificate and CRL, filterable by class, family, hierarchy and touchpoint. One Tab stop, keyboard-sortable.
5. **Blockers and plan cards**: one card per PQ finding that applies, each with "what to plan" and "why".
6. **Learning cards**: "Why roots come first", "Signatures versus key exchange", "Pure versus composite certificates", "What AD CS supports today", "What 2030 and 2035 mean". Each links to its source.
7. **Export**: inventory as CSV and JSON.

Colours never carry meaning alone: every class also has a label and an icon. Works in high contrast and at 125% and 150%.

## 9. Report and executive summary

- The HTML report gets a "Quantum Readiness" section with the same content in static form (stage, timeline as a table, hierarchy facts, findings, learning links).
- The executive summary gets one line, for example: "Quantum readiness: Stage 1, Know. 9 CA certificates are quantum-vulnerable; 3 stay valid after 2035."
- A results file opened from disk shows the section read-only, like everything else.

## 10. Export (cryptographic inventory)

`QuantumInventory.csv` and `QuantumInventory.json`, one row per item: touchpoint, hierarchy, subject, issuer, role (root, issuing, OCSP, RA, TLS, CRL), key family and parameter, signature family and hash, class, valid from, valid to, after 2030, after 2035, source address. Generic schema, documented in the HOWTO, so it can feed a wider cryptographic bill of materials.

## 11. Proof

- **Fixtures**: a real certificate for every family in the table, including ML-DSA-44, -65 and -87, composite where obtainable, an unknown OID and a SHA-1 certificate. Created in-box on a machine that supports them where possible; otherwise taken from published examples with their source noted.
- **Lab**: three hierarchies give real data: the legacy hierarchy (classical, "bad example"), the modern hierarchy (classical, good practice) and the post-quantum pilot hierarchy (ML-DSA offline root and ML-DSA issuing CA). Expected lab result: Stage 3, Pilot, with the two classical hierarchies listed under PQ-01 and PQ-02.
- **Both accounts**: every row checked for the normal user and the administrator; administrator-only reads show "Could not check" for the normal user.
- **Red then green**: the product's behaviour on the post-quantum hierarchy before PQC-1 is recorded first and becomes the failing tests.

## 12. Later phases (ROADMAP, not now)

- TLS key exchange: whether an address negotiates hybrid ML-KEM (Schannel), read-only.
- Composite certificate issuance when AD CS supports it.
- ML-KEM certificates when AD CS supports them.
- Smart card and Windows Hello key trust readiness.
- A guided "build your pilot hierarchy" learning path inside the product.

## 13. Sources (verify current wording when building)

- Microsoft Learn: Post-quantum cryptography in AD CS overview; What is ML-DSA support in AD CS; Configure an ML-DSA certification authority; Configure certificate templates for ML-DSA (learn.microsoft.com, windows-server/identity/ad-cs/).
- Microsoft Security Community blog, 18 November 2025: PQC APIs generally available in Windows Server 2025, Windows 11 and .NET 10.
- NIST FIPS 203 (ML-KEM), FIPS 204 (ML-DSA), FIPS 205 (SLH-DSA).
- NIST IR 8547, Transition to Post-Quantum Cryptography Standards (final, October 2026).
- NIST Computer Security Objects Register (algorithm OIDs).

## 14. Decisions taken while building (PQC-1, 2026-12-08; recorded here as decisions, the sections above are unchanged)

- **Signature check (D49).** Where the product cannot verify an algorithm itself it asks Windows' in-box certificate enrollment verifier
  (CertEnroll `CheckPublicKeySignature`), not the chain engine (Audit 4 M-5 bans it: it fetches addresses by itself).
- **Algorithm table location.** `src/Knowledge/CryptoAlgorithms.psd1` (the product's data folder), not `data/`.
- **Platform (D52).** Judged by build number: 26100 needs update level 32860 or later; a higher build is a Windows Server 2028 build,
  marked preview while the host reports a pre-release channel, quoting the host's own product name when it differs; a lower build cannot.
  A CA whose own certificate has a post-quantum key proves its platform by existence, which a normal user can see.
- **PQ-10 bounded (owner decision D54, PQ1-1, taken while building).** Section 7's "how many AD computers" is replaced: the product
  never enumerates the forest's computer objects (hard rule 4 stands, with no opt-in). PQ-10 covers only the PKI servers the run already
  reads and this computer, and says so; its learning card "Relying parties beyond the PKI servers" tells administrators to check the wider
  estate with their own management tools. The window model carries the same scope sentence (`RelyingPartiesScope`).
- **Stage 4 (section 6).** A post-quantum certificate only in this computer's store is counted as pilot evidence, not "in use outside the
  pilot": Stage 4 needs a watch-list address or a PKI service presenting a post-quantum or composite certificate (or, later, issued counts).
- **Issued certificates.** Not counted yet: the reader has no algorithm column (ROADMAP PQ1-2).
- **Hierarchy fact "Not classified".** A hierarchy with an element the product cannot name is not classified rather than guessed.
- **Severity.** Planning findings that ask for a decision (PQ-01, 02, 03, 05, a legacy CSP, no capable template, LDAP-only publication)
  are "review required"; the others are information. A read that needs rights is "Could not check (needs rights)", never a pass (D50).
