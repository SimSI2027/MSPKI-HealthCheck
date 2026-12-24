# How to read Quantum Readiness

Quantum Readiness shows how far your PKI is on the way to post-quantum cryptography, measured against the NIST timeline: quantum-vulnerable
signature algorithms (RSA, ECDSA, EdDSA, DSA, at every key size) are **deprecated after 2030** and **disallowed after 2035** (NIST IR 8547).
The design is `docs/PQC-DESIGN.md`.

It is **planning information**. It never changes the PKI score or the exit code, and it has no fix scripts. Nothing is sent or
changed to build it: it reads what the run already read, plus one directory search for the operating systems of the PKI hosts.

You read it on the window's **Quantum Readiness page**, in `report.html` and in the two export files; they all say the same. The page is the
tenth page in the navigation pane and has no Ctrl+number key: select it there, follow its line on the Overview, or press Ctrl+K and type
"quantum".

Names used here are generic (`docs/NAMING.md`): the forest `corp.example.test`, a classical hierarchy under `Example-Root-CA` and a
post-quantum pilot under `Example-PQC-Root-CA`.

## Steps
1. **Any domain account (a normal user is enough):** run the check as usual, in the window or with `.\Invoke-MspkiHealthCheck.ps1`.
   An administrator of the CA hosts sees more (the CA platforms and key providers); everything else is the same for both accounts.
2. Open the Quantum Readiness page in the window, or open the report: its summary has one line such as *"Quantum readiness: Stage 3, Pilot. 5 of 7 CA certificate(s) are
   quantum-vulnerable; 3 stay valid after 2035."* It links to the **Quantum Readiness** section.
3. For your own records, take `QuantumInventory.csv` or `QuantumInventory.json` from the run folder (schema below).

## The stage
| Stage | Name | Reached when |
|---|---|---|
| 1 | Know | every CA certificate the run found has a key and signature algorithm the product can name |
| 2 | Prepare | at least one CA platform can issue ML-DSA; at least one template can issue post-quantum certificates; a capable CA publishes its CA certificate and CRL over HTTP |
| 3 | Pilot | a post-quantum hierarchy with a complete, verified chain from a post-quantum root; its CRLs fetched over HTTP in this run; a post-quantum template published on its issuing CA |
| 4 | Transition | post-quantum or composite certificates in use outside the pilot: presented by an address on the watch-list or by a PKI service, or (with `-IncludeIssuedCertificates`) still valid and issued by a CA to a requester other than this computer, the servers of this PKI and the running account |

The page shows one plain line under each stage name. A stage counts only when every stage before it is met. What a later stage already
shows is kept as a sentence of its own ("1 post-quantum certificate is already in use."), with the stage that holds the PKI back and why:
it is not met yet, or it could not be checked in full. The next step then asks for that stage first.

Each criterion is met, not met or could not check, always with the evidence. **Not met** is said only when the run looked. What it could not
read is **could not check**, and the line says why: the exact right and the host or CA it applies to (for example "local Administrators on
`ca01.corp.example.test`"), a host that did not answer, a run without network requests, or an algorithm this Windows cannot verify. The stage
then says **partial** and names what is missing. It is never raised by what was not read.

**Why a post-quantum certificate on this computer does not make Stage 4.** A certificate enrolled from the pilot's template into this
computer's store proves that enrolment works, which is pilot work. Use outside the pilot means a service presents it: add such services to
the watch-list (`docs/HOWTO/watch-list.md`) and the next run counts them.

**Issued certificates.** With `-IncludeIssuedCertificates` the run counts what each CA issued per algorithm and level. A read that was cut
short, by the row limit or because the run was cancelled, misses the newest certificates: the coverage then says "partly read", with the CA
and the number, and stage 4 says "could not check", not "not met".

## The classes
| Class | Meaning |
|---|---|
| Post-quantum | ML-DSA, SLH-DSA or ML-KEM |
| Composite | a classical and a post-quantum algorithm together (RFC 10073) |
| Quantum-vulnerable | RSA, ECDSA or EdDSA at an acceptable size today |
| Weak today | SHA-1 or MD5 signatures, RSA under 2048 bits, curves under 256 bits, DSA (not approved for new signatures, FIPS 186-5): a problem now, not in 2030 |
| Unknown | an identifier the product cannot name: shown raw, never guessed |

An item takes the worse of its key and signature class: an ML-DSA key signed with RSA is quantum-vulnerable.

## Each hierarchy
- **Post-quantum**: every signature from the root down is post-quantum (CRLs included, when they were read).
- **Mixed**: some post-quantum elements, but at least one classical signature; the weakest link is named.
- **Classical**: no post-quantum element.
- **Not classified**: an element uses an algorithm the product cannot name, or no CA certificate was read.

## The findings (PQ-01 to PQ-12)
| Id | What it says |
|---|---|
| PQ-01 / PQ-02 | quantum-vulnerable CA certificates valid after 2030 / after 2035, per hierarchy, roots first |
| PQ-03 | items weak today (cross-linked to a health check finding when one covers them) |
| PQ-04 | unknown algorithm identifiers |
| PQ-05 | a mixed hierarchy and its weakest link |
| PQ-06 | which CA platforms can issue ML-DSA: Windows Server 2025 from build 26100.32860 (KB5087539), or a Windows Server 2028 build (marked preview while it is one) |
| PQ-07 | CA keys in a legacy CSP (such a CA can never use post-quantum algorithms) |
| PQ-08 | templates able to issue post-quantum certificates: Windows Server 2008 compatibility or later, a key storage provider, the Signature purpose |
| PQ-09 | encryption and key-exchange templates: no post-quantum path in AD CS yet (a wait-and-watch card) |
| PQ-10 | the operating systems of the PKI servers this run read and of this computer (relying parties); the version alone does not prove the update level. The product never lists the other computers of your forest: check the rest of the estate with your own management tools (see the learning card "Relying parties beyond the PKI servers") |
| PQ-11 | a post-quantum hierarchy's publication: CA certificates and CRLs over HTTP and LDAP, and their sizes |
| PQ-12 | whether an OCSP responder answers for a post-quantum CA, and with which signature |

Each finding has the same three parts: what was found, why it matters, what to plan, with its sources.

## What the account changes
| Read | Normal user | Administrator of the CA host |
|---|---|---|
| CA certificates, templates, AIA, CDP, OCSP, TLS, NDES, this computer, watch-list | yes | yes |
| PKI hosts' operating system (AD computer objects of the PKI servers and this computer only) | yes | yes |
| CA platform build and update level, CA key provider | no: "Could not check: needs rights" (PQ-06 still proves a CA that already has a post-quantum certificate) | yes |

## QuantumInventory.csv and .json
One row per item. Columns: `Touchpoint` (AD, CA, AIA, CDP, OCSP, TLS, NDES, WatchList, ThisComputer), `Hierarchy` (its root),
`Item` (Certificate, CRL, DeltaCRL, OcspResponse), `Role` (Root, CA, KRA, RA, OCSP, TLS, Leaf), `Subject`, `Issuer`, `KeyFamily`,
`KeyParameter`, `KeyClass`, `SignatureFamily`, `SignatureHash`, `SignatureAlgorithm`, `SignatureClass`, `Class`, `ValidFrom`, `ValidTo`
(UTC), `After2030`, `After2035`, `SourceAddress`, `SizeBytes`, `KeyOid`, `SignatureOid`, `Thumbprint`, `RelatedCA`.
The JSON adds the stage, the counts, the hierarchy facts and the coverage. Both can feed a wider cryptographic bill of materials.

## Limits
What is not read yet is listed in `docs/PQC-COVERAGE.md`: the forest's other computers (the product never enumerates them), verification of an ML-DSA OCSP answer signature, and TLS key exchange (hybrid ML-KEM).

## Sources
NIST IR 8547 (final, October 2026); FIPS 203, 204 and 205; RFC 10073; Microsoft Learn: "What is ML-DSA support in AD CS?", "Configure a
certification authority to use ML-DSA", "Configure certificate templates for ML-DSA", "Configure Online Responders (OCSP) to use ML-DSA",
"Post-quantum cryptography in AD CS overview"; Microsoft Support: KB5087539 (OS Build 26100.32860). Addresses in
`src/Knowledge/QuantumReadiness.psd1` and `docs/KNOWLEDGE-SOURCES.md`.
