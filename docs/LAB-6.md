# LAB-6: the post-quantum pilot hierarchy (third PKI), 2026-12-08

**Result (run 2): the pilot is built and verified, and the PQC-1 baseline is recorded.** An ML-DSA-87 offline root and an ML-DSA-65
enterprise sub CA run on the Windows Server 2028 preview (owner decision D46). Two post-quantum templates exist, both issued a certificate,
and both chains verify over HTTP. No product code, test, catalog entry or entry state changed.

Run 1 (earlier the same day) stopped at the prerequisite gate because the servers do not run Windows Server 2025 with KB5087539; its record
is section 10. The owner then accepted the preview for the pilot (D46), authorised CRL publishing through a share (D47) and the naming rows
(D48).

Generic names (`docs/NAMING.md`): root host `pqc-root01` (workgroup), sub CA host `pqc-sub01.corp.example.test` (domain member), CA names
`Example-PQC-Root-CA` and `Example-PQC-Sub-CA`, templates `Example-PQC-WebServer` and `Example-PQC-ComputerAuth`, web subfolder
`/pki/pqc/` on `pki.corp.example.test`, share `PKIPQC$`. Real names and addresses are kept privately. The beginner's procedure is
`docs/HOWTO/pqc-pilot-hierarchy.md`.

## 1. Step 0: the gate

| Check | Result |
|---|---|
| Sub CA host name and domain | as planned; member of the forest root domain |
| Build, both servers | Windows Server 2028 Datacenter preview, build 29706.1000 |
| Preview expiry | **2027-10-15** (Microsoft's announcement of build 29706); ROADMAP L6-6: move the pilot CAs to a supported release before then |
| Root time source | changed from an internet time server to `dc01` (resync OK; clocks agree within a second) |
| AD CS role on the root | installed (no restart) |
| ML-DSA-87 with the Microsoft Software Key Storage Provider | **offered**: the provider lists `ML-DSA` (and `Composite-ML-DSA`, `ML-KEM`, `Composite-ML-KEM`); setup accepts `ML-DSA:87#Microsoft Software Key Storage Provider`; the real install succeeded (step 1) |

## 2. Steps 1 to 7

| Step | Result |
|---|---|
| 1 Root CA | Standalone root, ML-DSA-87 key (20,736-bit public key) and signature, `NoHash`, 20 years, no CDP or AIA in its own certificate, 7,476 bytes. HTTP-only CRL and certificate addresses on `/pki/pqc/`; issued CA certificates 10 years; auditing on (filter 127 and the Windows audit policy). First CRL: next update **2027-05-28**, two days before the classical offline root's, signed ML-DSA-87, 4,824 bytes; regular period then set to 26 weeks. |
| 2 Root in AD | `certutil -dspublish`: Certification Authorities and AIA, CRL under CDP. No GPO changed. |
| 3 Sub CA | Enterprise subordinate, ML-DSA-65 key (15,616 bits), signed by the root (ML-DSA-87), path length 0, 10 years, HTTP-only addresses, base CRL weekly and delta daily, auditing on. Its CRLs reach the web folder by themselves through the new share (`PKIPQC$`: Change for the sub CA's computer account and Administrators only, NTFS Modify for the computer account). **No firewall rule was added**: an enabled built-in rule already allowed SMB on the domain profile (D47). AD CS added: Enrollment Services, AIA, KRA, an NTAuth value (NTAuth now 5), Cert Publishers membership, and a CDP container holding its install-time CRL. |
| 4 Templates | `Example-PQC-WebServer` (copy of Web Server; name supplied in the request, so CA manager approval) and `Example-PQC-ComputerAuth` (copy of Workstation; name from AD): schema for Windows Server 2008 / Vista, Key Storage Provider, `ML-DSA:65`, purpose Signature, key usage digital signature. Enrol only for Domain Admins and the dev VM's computer account; published on the pilot sub CA only. |
| 5 First issuance | One certificate each for the dev VM's machine store, key and signature ML-DSA-65, not bound to anything. `certutil -verify -urlfetch` passed for both on the dev VM (every element fetched from `/pki/pqc/`, root CRL and sub CA base and delta CRLs verified, leaf revocation check passed) and on the sub CA. |
| 6 Root shut down | After the sub CA was issued and both CRL sets were published. It stays off. |
| 7 OCSP | Not built (as planned; ROADMAP L6-3). |

## 3. What went wrong during the build, and the fix (teaching material)

1. **`certreq -accept` refused the sub CA certificate** (0x80094004, "the requested property value is empty"): the request was made by CA
   setup, not by `certreq`. Fixed in-box: `certutil -addstore My` + `certutil -repairstore My <thumbprint>` (links the ML-DSA key;
   "Signature test passed"), then setup again with `-CertificateID`.
2. **`certreq -retrieve` writes Base64.** The first copy on the web folder was Base64 text; it was replaced with the DER file from the CA's
   `CertEnroll` folder before any client fetched it.
3. **The CA refused the first versions of the templates** (event 77: "[msPKI-Hash-Algorithm] Element not found"; requests denied with
   0x80094800 "template not supported by this CA"). The templates were made by script, and the script left out the hash entry that the
   console always writes. With `msPKI-Hash-Algorithm` = `SHA256` added, the CA loaded both templates and issued ML-DSA certificates.
4. **The install-time CRL in AD.** Setup published the sub CA's first CRL to AD with its default LDAP setting, before the HTTP-only change.
   Nothing points to it and the CA never updates it, so the health check reported it as an outdated CRL in AD. It was exported and deleted
   (it would have expired a week later).

## 4. Clients that cannot validate ML-DSA

Tested: the dev VM (Windows 11, build 26300) and the sub CA: both validate. The other lab clients were not changed in LAB-6 (not in the
prompt's list). From AD, read-only: two Windows 11 24H2 and one 25H2 client, last seen in July 2026, with an unknown update level (they
need KB5067036 or later), and several servers that AD calls "Windows Server 2025" but that report a preview build. Teaching point: **the
operating system name in AD does not prove ML-DSA support** (PQ-10 in `docs/PQC-DESIGN.md` says the same).

## 5. Lab state left behind

Both pilot servers built (the root switched off). On the PKI web server: folder `C:\PKI\pqc` with five files, share `PKIPQC$`. In AD: the
objects listed in steps 2 to 4. In the dev VM's machine store: the two pilot certificates (and the pilot root in its enterprise Root
store, from AD). WinRM TrustedHosts unchanged from run 1. Nothing else was changed.

## 6. Documents

`docs/HOWTO/pqc-pilot-hierarchy.md` now describes what was done ("prepared, not yet run" and every "(confirm)" resolved), with the preview
note and the production platform. `docs/NAMING.md` has the pilot's rows (D48). CLAUDE.md records D46 to D48.

## 7. Microsoft's guidance (checked in run 1, still followed)

Server: Windows Server 2025 with KB5087539 or later (the lab uses the preview by D46). Clients: Windows 11 24H2/25H2 with KB5067036 or later.
All three parameter sets in pure mode; setup's provider `ML-DSA:<set>#Microsoft Software Key Storage Provider` with `NoHash`; freshly
installed CAs only; templates with a CNG key storage provider, compatibility Windows Server 2008 or later and purpose Signature; no NDES
enrolment of ML-DSA yet; ML-KEM and composite certificates later.

## 8. The PQC-1 baseline: what today's product shows

Runs of the product at the LAB-6 base (no product change), both accounts, on the dev VM, with the pilot present. Four pairs were taken
(A to D); the pilot findings are the same in all four.

**Discovered: yes, completely.**
- The sub CA as an Enterprise CA ("5 Enterprise CA(s) (5 answered), 7 CA certificate(s)"); its CA-side settings pass for the administrator
  and are "needs rights" for the normal user (not counted, D19).
- The root from AD's Certification Authorities and AIA: a standalone root, valid to 2046; its CRL "lasts 171 days and has 170 days left".
- AD containers, NTAuth (5), the local Root, CA and NTAuth stores, the two templates (AD and CA lists agree), HTTP AIA and CDP of both CAs
  (the first URL Windows tries; "published correctly" by CRL number), and both certificates in the machine store.

**How algorithms are named:** ML-DSA-87 and ML-DSA-65 (Windows' own names for the OIDs), for keys and signatures. The key size is read as
0, so the hierarchy text says "key ML-DSA-87 0 and signature ML-DSA-87".

**Errors and wrong statuses (the PQC-1 work list; ROADMAP L6-7 to L6-9):**
1. **The product's own signature check cannot verify ML-DSA** ("Unsupported signature algorithm"). Each pilot chain is reported as "The
   signatures in the chain of ... could not be checked on this computer" (Information, UNSUPPORTED), although Windows on the same
   computer verified both chains (step 5). UNSUPPORTED is an "incomplete" code, so **the pilot alone turns the run into exit 5 for both
   accounts** (pair A). The same gap shows on the root's AIA address ("its key could not be verified"; links inside it are not followed),
   on every pilot CRL ("Signature: could not be checked"), and in the coverage (the sub CA's certificate is not counted as checked).
2. **A Pass that says too much:** the CA-generation finding says "chain, validity within its issuer, key ... and signature ... are fine"
   (Pass, chain status "not tested") although the signature was not checked.
3. **The install-time CRL in AD** (section 3, item 4) was a Warning, "publication may still be in progress", although the CA no longer
   publishes there. True to the data, misleading in its reason; removed from the lab after pair A.
4. **No readiness content yet** (no stage, no PQ findings, templates never named with their algorithm): expected; PQC-1 builds it.

**Differences to FIX-12's final runs, explained.** FIX-12: administrator 212 findings, normal user 207, both exit 3.
- Pair A (administrator 262, normal user 257, exit 5): about 50 new findings per account, all about the pilot (above); counters in the
  AD findings up by the pilot's objects. Exit 3 to 5 because of difference 1. The rest moved with time only (CRL lifetimes and numbers, a
  second-tree CA's base CRL passing 75% of its life and becoming a Warning, the OCSP cache note, the local enrolment-failure note now
  naming the two refused pilot requests of section 3).
- Pairs B, C, D (administrator 245 to 250, normal user 240 to 241, exit 4): the pilot's stale AD CRL is gone (two Warnings fewer), but
  **the second tree's CA did not answer within 20 s** (Fail), with its follow-on findings. Its read took about 1.3 s in FIX-12's final
  run, 16.6 s in pair A, and timed out afterwards. Direct read-only calls from the dev VM in the same minutes answered intermittently
  (once in 16 ms, once "RPC server unavailable", once an object-exporter error). Its service kept the same process. The pilot sub CA answered
  in 150 to 360 ms throughout. Nothing in the second tree was changed in LAB-6. The cause is not established, because the session may not
  read that host's logs. It is listed for the owner (section 9). Until it is resolved, the lab's exit code is 4 for a reason that has
  nothing to do with the pilot.

The detail (with real names) is kept privately; PQC-1 starts from pair A's pilot findings (red first).

## 9. Needs the owner

1. **The second tree's CA answers slowly or not at all over RPC since about 2026-12-09 00:30 UTC** (section 8). Please look at that host
   (event logs, load, its CA exchange certificate, which is one week old) or allow a session to read it.
2. ROADMAP L6-6: plan the move of both pilot CAs to a supported release before **2027-10-15** (a CA backup and restore lab).
3. Optional: test ML-DSA validation on the Windows 11 lab clients (section 4) in a later session that may change them.

## 10. Run 1 (earlier the same day): stopped at the gate

Run 1 found the same platform (Windows Server 2028 preview, build 29706) and stopped, because its prompt required Windows Server 2025 at
the KB5087539 level. It changed only the dev VM's WinRM TrustedHosts list, wrote the prepared HOWTO and this record, and committed
`docs/PQC-DESIGN.md` as it was.
