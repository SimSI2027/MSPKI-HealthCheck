# How to check every PKI network path from one computer (lab tool)

A certificate is only usable where its CRL, CA certificate and responder addresses can be reached. This guide checks every such
address the health check found, from the computer you sit at, with a developer-only tool, and compares the result with the product's
own table. Done in LAB-5 (`docs/LAB-5.md`, step 5).

Generic names (`docs/NAMING.md`): the computer `web01.corp.example.test`; the PKI web alias `pki.example.test`.

> **Why a second tool?** The health check reports what it found. An independent check of the same addresses catches places where the
> product's report and the real network disagree. Differences become roadmap items; the tool itself is never shipped.

## Steps
1. **On web01, any domain account:** run the health check once (`.\Invoke-MspkiHealthCheck.ps1 -NoOpen`). Note the run folder.
2. **Same window:** run the path check on that run's results:
   ```powershell
   .\tools\dev\Test-LabPkiPaths.ps1 -ResultsPath .\out\<run>\results.json -CsvPath .\out\paths.csv
   ```
   For every address the run found (CRL, delta CRL, CA certificate, OCSP, CEP, CES, NDES; LDAP where a CA publishes it) it checks:
   DNS, a TCP connection to the port, then one anonymous GET (no password, no proxy, redirects not followed). A CRL must be DER, a CA
   certificate must parse. For LDAP addresses it reads the one attribute the address names (your Windows sign-in is used, as for any
   domain read). HTTP 401 means "answers, sign-in required": the tool never sends credentials.
3. Open `paths.csv`. The column `Path` says whether the network path works (`open`, `TCP timeout`, `TCP refused`, `no DNS answer`,
   `LDAP failed`); `Result` says whether the content is right.
4. Compare with the product's table: in `results.json`, `Inventory.EndpointTable.Rows` (or the report's "Addresses the run found").
   Every published address should be "Pass" in both.

## How to read differences
- **Standard-path candidates time out** (for example CEP on a CA host that has no web server): normal. The product tried them only
  because the host is a proven PKI host; it reports "not discovered".
- **OCSP answers HTTP 500 to a plain GET**: normal for a GET without an OCSP request; the product sends a real (anonymous) OCSP request.
- **A published address fails here but not on another computer**: the network between them (firewall, router rules, DNS) is the cause.
  Record it; do not change router rules to make a check pass.
