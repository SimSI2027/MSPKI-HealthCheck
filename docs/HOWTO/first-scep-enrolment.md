# How to make a first SCEP enrolment through NDES (lab test)

NDES (the Network Device Enrollment Service) issues certificates to devices that speak SCEP. This guide proves a lab NDES really
issues one, from a Windows admin computer, with only what Windows already has. Done this way in LAB-5 (`docs/LAB-5.md`, step 3).

Names used here (generic, see `docs/NAMING.md`):
| What | Name in this guide |
|---|---|
| The NDES server | `ndes01.corp.example.test` |
| The CA NDES sends requests to | `sub-ca03.branch.example.test` (CA name `Example-Sub-CA3`) |
| The template NDES uses | `Example-SCEPDevice` |
| Your admin computer | `web01.corp.example.test`, signed in as a Domain Admin (`CORP\pki-admin`) |
| The test tool | `tools\dev\Invoke-LabScepEnrollment.ps1` (developer-only; never shipped) |

> **What is a challenge password?** NDES hands out a one-time password on its admin page to someone allowed to ask for one. The device
> puts it in its request, and NDES issues only to a request that carries a valid one. Treat it like a password: never print, log or save it.

## Steps
1. **On web01:** find the thumbprint of `Example-Sub-CA3`'s certificate (`certutil -store -enterprise NTAuth` or the CA's AIA file).
   *Why:* the SCEP client uses it to pick the right CA certificate from NDES's answer.
2. **On web01, as the Domain Admin:** open the NDES admin page `https://ndes01.corp.example.test/certsrv/mscep_admin/` and copy the
   challenge password into a SecureString in your PowerShell window (`$pw = Read-Host -AsSecureString`). Do not paste it anywhere else.
   *If the page answers 401 by name but works by IP:* Kerberos to that name fails (an SPN or IIS authentication setting on the NDES
   server). It is a finding to fix on NDES, not something to work around in production.
3. **On web01:** run the test tool:
   ```powershell
   .\tools\dev\Invoke-LabScepEnrollment.ps1 -ScepUrl 'http://ndes01.corp.example.test/certsrv/mscep/mscep.dll' `
       -CaThumbprint <thumbprint from step 1> -ChallengePassword $pw -Subject 'CN=LAB-SCEP-TEST01'
   ```
   It makes a new 2048-bit key in your user profile (not exportable), sends the request through the Windows SCEP client and installs
   the answer. Expected: `SCEP disposition: Success (0)` and one line `Issued: CN=LAB-SCEP-TEST01 ... issuer CN=Example-Sub-CA3`.
   *Why it works:* NDES checks the challenge password, signs the request on its own registration-authority certificate and passes it to
   `Example-Sub-CA3` with the template `Example-SCEPDevice`.
4. **Clean up on web01:** `.\tools\dev\Invoke-LabScepEnrollment.ps1 -RemoveThumbprint <thumbprint printed in step 3> -Subject 'CN=LAB-SCEP-TEST01'`.
   It deletes the test certificate and its key and any request left behind. The CA keeps its record of the issued certificate: that
   is normal and is how an auditor can see the test later.

## If it fails
- `Failure` with "password": the challenge password was used already or expired; get a new one (step 2).
- `Failure` with "template" or "denied": the CA does not publish `Example-SCEPDevice`, or NDES's account may not enrol on it. The
  health check reports the first case as "NDES on ndes01 is configured to use the template ..., which its CA ... does not publish".
- HTTP 503 from NDES: its application pool is stopped (the health check says so on the NDES finding).
