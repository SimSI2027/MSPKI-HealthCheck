# LAB-5 (2026-12-06): router certificate, watch-list, first SCEP enrolment, live cycles, PKI path check

An unattended session with the owner's written plan (the session prompt; D2, D10). Every lab change was written into a private
write-ahead ledger, with its exact restore commands, before it was made. Generic names only (`docs/NAMING.md`); the lab's real names stay
in the private folder.

| Step | What | Result |
|---|---|---|
| 0 | Test harness: desktop size | Done (red 5/5, then green 5/5) |
| 1 | Router web certificate from the lab's own sub CA | Done; proven from the dev VM and from dc01 |
| 2 | Watch-list in the engine (`-WatchAddress`) | Done (red 40/40, then green 40/40); lab proof against the router |
| 3 | First SCEP enrolment through NDES | Done; test certificate and key removed again |
| 4 | Live cycles RP-15, RP-17, RP-02 | RP-17 passed (Offerable); RP-15 not passed; RP-02 skipped (the prompt's rule) |
| 5 | Read-only network check of every PKI path | Done; all published paths agree with the product; gaps L5-G1 to L5-G3 in ROADMAP |
| 6 | Guides in `docs/HOWTO/` | Done (four guides) |

## 0. Harness
`tests\Invoke-MspkiTestSuite.ps1 -CheckOnly` now also prints the desktop size and whether it is large enough. A full suite on a desktop
smaller than 1920 x 1080 does not start: it prints one line ("Full suite refused: the desktop is W x H ...") and exits with code 4, so
the wide-screen GUI checks are never counted as failures of a too-small screen. Tests: `tests/Lab5.Harness.Tests.ps1` (5).

## 1. Router certificate
- **Before any change:** the router's full configuration was downloaded to the private folder, and a second way in (SSH as `admin`)
  was proven with read-only commands, with the one-line rollback written down. The router had been upgraded since the last session and
  had renewed its own self-signed certificate; that was recorded, checked against the router's network address and its configuration,
  and not changed.
- **Key and request on the router:** RSA 2048, SHA-256, server type; alternative names DNS `router01.corp.example.test`,
  IP `192.0.2.1` (LAN) and IP `198.51.100.1` (root-domain interface). The key never left the router.
- **Issued by `Example-Sub-CA2`** with the existing template `Example-TLSWebServer` (Web Server copy, subject from the request, Server
  Authentication, approval by a CA manager). No new template was needed. `EDITF_ATTRIBUTESUBJECTALTNAME2` and every CA-wide flag
  were left alone. Valid one year.
- **On the router:** the root and sub CA certificates imported (not added to the router's own trust store), the certificate placed on
  the request entry, and the web interface switched to it. The old self-signed certificate is kept: rollback is one setting. Each
  change was checked against a configuration diff: only the intended entries changed.
- **DNS (owner authorisation):** one A record `router01` -> `198.51.100.1` and its PTR in the root domain's zones. Nothing else.
- **Proof:**

| From | `https://192.0.2.1` | `https://198.51.100.1` | `https://router01.corp.example.test` |
|---|---|---|---|
| dc01 (read-only) | new certificate, chain trusted, name OK, revocation OK | same | same |
| dev VM | TCP timeout (traffic between those subnets is blocked: recorded, router rules not touched) | new certificate, chain trusted | new certificate, chain trusted, name OK |

The chain both computers built: `router01.corp.example.test` > `Example-Sub-CA2` > `Example-Root-CA2`. Guide: `docs/HOWTO/router-certificate.md`.

## 2. Watch-list
The user lists addresses; the run reads the certificate each one presents with one TLS handshake (never rejected, nothing else sent)
and reports subject, alternative names (DNS and IP), the chain built on this computer, expiry (30 days for the server certificate, the
CA thresholds for the chain), chain trust and whether the name used matches. Requirements WL-01 to WL-06 (`docs/REQUIREMENTS.md` 11.12),
data in `docs/DATA-MODEL.md`, four guided topics (`WATCHED_*`, sources S56 to S58). The window's screen is GUI-7's work.

Lab proof (administrator run with `-WatchAddress` for the three router addresses): the DNS name and `198.51.100.1` passed (matched by
DNS name and by IP address; chain `router01` > `Example-Sub-CA2` > `Example-Root-CA2`, 364 days left); `192.0.2.1` is a Warning
`TIMEOUT` with the topic "certificate could not be read" (the blocked path above). Guide: `docs/HOWTO/watch-list.md`.

## 3. First SCEP enrolment
`tools\dev\Invoke-LabScepEnrollment.ps1` (developer-only, in-box `X509Enrollment` SCEP client) enrolled from the dev VM through
`ndes01` to `Example-Sub-CA3` with the template `Example-SCEPDevice`: disposition Success, a 2048-bit key, valid one year. The challenge
password was held only in memory as a SecureString. Afterwards the certificate and its key were removed from the dev VM; the CA keeps its
record. Found on the way, recorded and not changed: the NDES admin page refuses Kerberos by its host name (the NDES service account holds
the SPN and the site uses kernel-mode authentication without the application pool's credentials), so the page was reached by address
with NTLM and the NDES certificate pinned. Guide: `docs/HOWTO/first-scep-enrolment.md`.

## 4. Live cycles
| Entry | Fault | Detected | Offered | Fix, undo, refix, second run | Restore check | Result |
|---|---|---|---|---|---|---|
| RP-15 | NDES application pool stopped on `ndes01` | Both accounts: Fail `SERVICE_FAILING`, Inferred (HTTP 503 from the HTTP driver) | No: `ndes01` is only a *probable* NDES host (named by RA template permissions); no published SCEP address names it, so the cause `ndes-pool-stopped` is not confirmed (D23) | The catalog script ran anyway: fixed; second run "nothing to do" | Pool and site started, GetCACaps 200; final reading = baseline | **Not passed**: stays Under revision (as FIX-8 DM-9) |
| RP-17 | `Example-SCEPDevice` (the template NDES's registry names) removed from `Example-Sub-CA3`'s published list only (owner authorisation; that CA only) | Administrator: Fail `NOT_CONFIGURED`, Confirmed, with the registry and AD evidence; normal user: "needs rights" (no remote management on `ndes01`) | Yes, after the stamp was turned on (below); both values filled from the finding | Fixed; undo (the inject again) brought the fault back; refix; second run "nothing to do"; backups for Administrators and SYSTEM only, removed | List equal to the backup; the CA lists the template again; final reading = baseline | **Passed**: Offerable |
| RP-02 | (none) | | | | | **Skipped** (the prompt's rule): its cause is "no reverse zone" and its script only creates a whole /24 zone. The dev VM's PTR lives in the same zone as the Cloud PKI client's (D30) and every PKI host's, so the only fault RP-02 repairs would delete that record. Stays Under revision |

**The RP-17 engine change.** FIX-6 built the read (the templates an NDES server is configured to use, from its registry, compared with
its CA's published list) but held the cause stamp "until a recorded lab finding proves RP-17" (the lab NDES's CA could not be changed
then). This session recorded that finding with the unchanged build first, then turned the stamp on: `service-template-unpublished`
is confirmable, `Test-MspkiNdesTemplatePublication` stamps it on the NDES host's own finding, RP-17 is about the topic
`NDES_TEMPLATE_UNPUBLISHED`, and its two values (CA name, template name) are filled from the finding's message (only an exact single-CA
match; nothing is guessed). Red then green: `tests/Fix6.NdesTemplates.Tests.ps1`. The forest-wide RA-template finding
(`NDES_RA_TEMPLATE_UNPUBLISHED`) never carries the cause (it does not read which NDES needs the templates): its coverage row stays guided
and names RP-17 as `NotConfirmedHere` (`src/Knowledge/FixCoverage.psd1`, tested in `tests/Fix4.Coverage.Tests.ps1` and `tests/Fix2.Ndes.Tests.ps1`).

**Entry states after LAB-5** (44 entries):
| State | Count | Entries |
|---|---|---|
| Offerable | 24 | RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 16, **17**, 18, 19, 20, 21, 22, 24, 26, 28, 34, 35, 36, 42 |
| Under revision | 17 | RP-02, 05, 06, 14, 15, 23, 25, 29, 30, 31, 32, 38, 39, 40, 43, 44, 45 |
| Withdrawn | 3 | RP-33, 37, 41 |

Coverage table (`docs/FIX-MODE.md` section 11): 171 topics; offerable fix script 23; guided steps only 99; nothing yet 11; nothing to repair 38.

## 5. PKI path check from the dev VM
`tools\dev\Test-LabPkiPaths.ps1` (developer-only) took the 61 addresses one administrator run found and checked each from the dev VM:
DNS, TCP, one anonymous GET (no credentials, no proxy, no redirect; CRL must be DER, CA certificate must parse; 401 = sign-in required),
or for LDAP a base read of the one attribute the address names. The last column is the product's own table for the same run
(`Inventory.EndpointTable`). Guide: `docs/HOWTO/pki-path-check.md`.

| # | Kind | Address (generic) | Found as | Path from the dev VM | Content / answer | The product's table |
|---|---|---|---|---|---|---|
| 1 | AIA | `http://pki.corp.example.test/pki/Example-Root-CA2.crt` | published | open | HTTP 200, CA certificate parses | Pass/OK |
| 2 | AIA | `http://pki.corp.example.test/pki/Example-Sub-CA2.crt` | published | open | HTTP 200, CA certificate parses | Pass/OK |
| 3 | AIA | `http://pki.corp.example.test/pki/Example-Sub-CA3.crt` | published | open | HTTP 200, CA certificate parses | Pass/OK |
| 4 | AIA | `ldap:///CN=Example-Root-CA2,CN=AIA,...?cACertificate?...` | published | open | cACertificate: 1 value(s), first 1307 bytes | Pass/OK |
| 5 | AIA | `ldap:///CN=Example-Root-CA,CN=AIA,...?cACertificate?...` | published | open | cACertificate: 1 value(s), first 911 bytes | Pass/OK |
| 6 | AIA | `ldap:///CN=Example-Sub-CA,CN=AIA,...?cACertificate?...` | published | open | cACertificate: 1 value(s), first 1371 bytes | Pass/OK |
| 7 | AIA | `ldap:///CN=Example-Sub-CA2,CN=AIA,...?cACertificate?...` | published | open | cACertificate: 1 value(s), first 1992 bytes | Pass/OK |
| 8 | AIA | `ldap:///CN=Example-Sub-CA3,CN=AIA,...?cACertificate?...` | published | open | cACertificate: 1 value(s), first 1985 bytes | Pass/OK |
| 9 | CDP | `http://pki.corp.example.test/pki/Example-Root-CA2.crl` | published | open | HTTP 200, DER CRL | Pass/OK |
| 10 | CDP | `http://pki.corp.example.test/pki/Example-Sub-CA2.crl` | published | open | HTTP 200, DER CRL | Pass/OK |
| 11 | CDP | `http://pki.corp.example.test/pki/Example-Sub-CA3.crl` | published | open | HTTP 200, DER CRL | Pass/OK |
| 12 | CDP | `ldap:///CN=Example-Root-CA2,CN=root-ca02,CN=CDP,...?certificateRevocationList?...` | published | open | certificateRevocationList: 1 value(s), first 716 bytes | Pass/OK |
| 13 | CDP | `ldap:///CN=Example-Root-CA,CN=root-ca01,CN=CDP,...?certificateRevocationList?...` | published | open | certificateRevocationList: 1 value(s), first 1211 bytes | Pass/OK |
| 14 | CDP | `ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,...` | published | open | certificateRevocationList: 1 value(s), first 812 bytes | Pass/OK |
| 15 | CDP | `ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,...?certificateRevocationList?...` | published | open | certificateRevocationList: 1 value(s), first 812 bytes | Not checked (L5-G2) |
| 16 | CDP | `ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,...?certificateRevocationList?...` | published | open | certificateRevocationList: 1 value(s), first 1682 bytes | Pass/OK |
| 17 | CDP | `ldap:///CN=Example-Sub-CA3,CN=sub-ca03,CN=CDP,...?certificateRevocationList?...` | published | open | certificateRevocationList: 1 value(s), first 1261 bytes | Pass/OK |
| 18 | CEP | `https://root-ca01.corp.example.test/ADPolicyProvider_CEP_Certificate/service.svc` | standard path on a PKI host | open | HTTP 404 | Not checked (L5-G1) |
| 19 | CEP | `https://root-ca01.corp.example.test/ADPolicyProvider_CEP_Kerberos/service.svc` | standard path on a PKI host | open | HTTP 401, sign-in required | Not checked (L5-G1) |
| 20 | CEP | `https://root-ca01.corp.example.test/ADPolicyProvider_CEP_UsernamePassword/service.svc` | standard path on a PKI host | open | HTTP 404 | Not checked (L5-G1) |
| 21 | CEP | `https://enroll.corp.example.test/ADPolicyProvider_CEP_Certificate/service.svc/CEP` | standard path on a PKI host | open | HTTP 404 | Not checked (L5-G1) |
| 22 | CEP | `https://enroll.corp.example.test/ADPolicyProvider_CEP_Kerberos/service.svc/CEP` | standard path on a PKI host | open | HTTP 401, sign-in required | Not checked (L5-G1) |
| 23 | CEP | `https://enroll.corp.example.test/ADPolicyProvider_CEP_UsernamePassword/service.svc/CEP` | standard path on a PKI host | open | HTTP 400 | Not checked (L5-G1) |
| 24 | CEP | `https://enroll.corp.example.test/KeyBasedRenewal_ADPolicyProvider_CEP_Certificate/service.svc/CEP` | standard path on a PKI host | open | HTTP 403 | Not checked (L5-G1) |
| 25 | CES | `https://root-ca01.corp.example.test/Example-Root-CA_CES_Certificate/service.svc` | standard path on a PKI host | open | HTTP 404 | Not checked (L5-G1) |
| 26 | CES | `https://root-ca01.corp.example.test/Example-Root-CA_CES_Kerberos/service.svc` | standard path on a PKI host | open | HTTP 401, sign-in required | Not checked (L5-G1) |
| 27 | CES | `https://root-ca01.corp.example.test/Example-Root-CA_CES_UsernamePassword/service.svc` | standard path on a PKI host | open | HTTP 404 | Not checked (L5-G1) |
| 28 | CES | `https://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES` | published | open | HTTP 403 | Information/HTTP_401_403 |
| 29 | CES | `https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES` | published | open | HTTP 401, sign-in required | Information/HTTP_401_403 |
| 30 | CES | `https://enroll.corp.example.test/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES` | published | open | HTTP 400 | Pass/OK |
| 31 | FreshestCRL | `http://pki.corp.example.test/pki/Example-Sub-CA2+.crl` | published | open | HTTP 200, DER CRL | Pass/OK |
| 32 | FreshestCRL | `http://pki.corp.example.test/pki/Example-Sub-CA3+.crl` | published | open | HTTP 200, DER CRL | Pass/OK |
| 33 | FreshestCRL | `ldap:///CN=Example-Root-CA,CN=root-ca01,CN=CDP,...?deltaRevocationList?...` | published | open | deltaRevocationList: 1 value(s), first 741 bytes | Pass/OK |
| 34 | FreshestCRL | `ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,...` | published | open | deltaRevocationList: 1 value(s), first 599 bytes | not in the table (L5-G2) |
| 35 | FreshestCRL | `ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,...?deltaRevocationList?...` | published | open | deltaRevocationList: 1 value(s), first 599 bytes | Pass/OK |
| 36 | FreshestCRL | `ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,...?deltaRevocationList?...` | published | open | deltaRevocationList: 1 value(s), first 1370 bytes | Pass/OK |
| 37 | FreshestCRL | `ldap:///CN=Example-Sub-CA3,CN=sub-ca03,CN=CDP,...?deltaRevocationList?...` | published | open | deltaRevocationList: 1 value(s), first 997 bytes | Pass/OK |
| 38 | NDES | `https://root-ca01.corp.example.test/certsrv/mscep/mscep.dll` | standard path on a PKI host | open | HTTP 500 | Information |
| 39 | NDES | `https://ndes01.corp.example.test/certsrv/mscep/mscep.dll` | standard path on a PKI host | open | HTTP 200 | Pass/OK |
| 40 | OCSP | `http://root-ca01.corp.example.test/ocsp` | published | open | HTTP 500 | Pass/OK |

21 more addresses: standard CEP, CES and NDES paths on the CA hosts sub-ca01.corp.example.test, sub-ca02.corp.example.test, sub-ca03.branch.example.test; TCP 443 timed out from the dev VM (no web server there); the product reports them as not discovered / not checked.

Reading: every published path is open from the dev VM and agrees with the product. A plain GET of the OCSP responder answers 500,
which is normal (no OCSP request in it); the product's real anonymous OCSP request passes. Gaps in the product's own reporting went to
`docs/ROADMAP.md` ("LAB-5 follow-ups"), not built: L5-G1 (standard CEP/CES paths that the run probed show "Not checked" in the table),
L5-G2 (an LDAP address published in two forms: the second form "Not checked" or missing), L5-G3 (an owner decision: may a user-listed
service address count as a reference, which would let RP-15 be confirmed on the lab's NDES).

## 6. Guides
`docs/HOWTO/router-certificate.md`, `docs/HOWTO/first-scep-enrolment.md`, `docs/HOWTO/watch-list.md`, `docs/HOWTO/pki-path-check.md`:
numbered steps naming the machine and the account, with short "why" notes.

## Final runs (both accounts, compared with FIX-8's final runs)
Both exited with code 3, as in FIX-8: the administrator run had 216 findings and the normal user's 211 (FIX-8: 216 and 211). Compared
finding by finding, no finding was added or lost and no status, confidence, confirmed cause or offered script changed. Every difference
is explained: CRL lifetime percentages that grew with time (`Example-Sub-CA2`'s and `Example-Sub-CA3`'s base CRLs, from the CA and from
LDAP), and the newest local certificate event, which is now the deletion of the step-3 SCEP test certificate.

## Test suite
During the session the shared desktop changed from 3840 x 1080 to 1366 x 768 (the owner's viewer window; outside this session's
control). The harness then refused the full suite with its one line and exit code 4, as step 0 intends. A partial run without the five
wide-screen GUI files (182 of 187 files, 3,730 tests) found two real faults of this session, both fixed: three watch-list rule names were
passed through a variable, so the static rule-name check did not see them (now written out at each call), and the window's stage list
lacked the new stage `Probe:WatchList` (label added). Its other eight failures were timing budgets and the History page while the screen
was small; all passed in the full suite below.

| Run | Desktop | Tests | Passed | Failed | Skipped | Time | Leftover check |
|---|---|---|---|---|---|---|---|
| Full suite through the harness (final) | 3840 x 1080 | 3,809 | 3,807 | 0 | 2 | 21 min 6 s | clean |

The final runs above were made before the two fixes; neither changes what a run reports (the same rule names and the same stages).

## For the owner
- RP-15: decide L5-G3 (a user-listed SCEP address as a reference), or publish a SCEP reference in the lab; until then RP-15 cannot be
  confirmed on the lab NDES.
- RP-02: a cycle needs a subnet whose reverse zone holds no record that must not change (D30).
- The NDES admin page refuses Kerberos by its host name (SPN on the service account with kernel-mode authentication): a lab finding to
  fix on NDES if wanted, not changed here.
- The router's LAN address is not reachable from the dev VM's subnet (by design of the router rules); recorded, not changed.
