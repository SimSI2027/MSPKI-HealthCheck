# MSPKI Health Check v0.1.0-test2 (test release)

A health check for Microsoft Active Directory Certificate Services (AD CS), the Windows certificate authority. This is a **test
release**: we want to learn whether it tells the truth about your PKI and whether it is easy to use.

## What it is, and what it never does

Start it on a domain-joined Windows computer. It finds your certificate authorities, templates, revocation lists, web addresses and
enrollment services by itself, checks them, and explains every problem: likely causes, how to confirm each one, how to fix it, and sources.

- **It only reads.** It never enrolls, requests, revokes, publishes, restarts or changes anything in Active Directory, on a CA or on any
  server. The only thing it writes is a folder of result files under `out\` on your computer.
- **It uses only what Windows already has** (Windows PowerShell 5.1 and .NET). Nothing to install, no configuration file, no internet access.
- **A normal domain user is enough.** More rights unlock more checks. What your account could not read is shown as "needs rights" with the
  exact right and server, never as a pass.
- **It never runs a fix script.** It can show a repair script for some problems. You read it, copy it and run it yourself, if you choose.

## Requirements

- Windows 10, Windows 11 or Windows Server, joined to the domain, with Windows PowerShell 5.1 (the blue window, not PowerShell 7).
- A normal domain account. No Domain Admin or Enterprise Admin needed.
- PowerShell in Full Language mode. The scripts are not signed: if your company allows only signed scripts or uses AppLocker, ask your
  administrator. Please never bypass the policy.

## Tell your security team first

The tool asks Active Directory and your CAs many questions in a short time. With an administrator account it also reads CA and web server
settings remotely. Monitoring tools may see this as reconnaissance.

## How to start it

1. Download the zip and `SHA256SUMS`.
2. Check the download: `Get-FileHash .\MSPKI-HealthCheck-v0.1.0-test2.zip -Algorithm SHA256` and compare with the value below.
3. Unblock the zip **before** unpacking: `Unblock-File .\MSPKI-HealthCheck-v0.1.0-test2.zip`. Then unpack it into a folder of your own.
4. Open Windows PowerShell (not "Run as administrator"), go to the `MSPKI-HealthCheck` folder and type `.\Start-MspkiHealthCheckGui.ps1`.
5. Press **Run health check**. `docs\TESTING.md` in the zip walks you through every page.

SHA-256 of the zip: `5b3d382a4022c971d4de2f3993cb5edd8af1b4f81604d8e0b40185463aa4f1f3`

The window's title bar shows **v0.1.0-test2**. The report and the result files show the version as `0.1.0`.

## What changed since v0.1.0-test1

- **Fix scripts.** 44 scripts, of which 27 are offered, 16 are under revision and 1 is withdrawn. One is offered only when your own run
  confirmed the cause it repairs. A results file opened from disk offers none.
- **More checks:** CA-side settings (with rights), real OCSP requests, enrollment web services, NDES, web server state, this computer's
  certificates, leftovers of retired CAs, a watch-list of addresses you choose.
- **New pages:** CAs and templates, Quantum Readiness (planning for post-quantum certificates; it never changes the score).
- **Honest results:** a missing right no longer looks like a pass or a failure, and a partial score says so.

The full list is in `docs\CHANGELOG.md`.

## What we would like you to try

- Run it as your normal account. Is anything it says **wrong**? A finding you know is false, or a problem it missed, is the most useful
  report of all.
- For a problem it found, open **What to do about it**. Do the causes and steps lead you to the answer?
- Look at the **Discovery map**, **CAs and templates** and **Timeline**. Do they match the PKI you know?
- Try it with the keyboard only, in dark mode, or on a laptop away from the office.
- If you are a CA or server administrator, run it once more as administrator and compare.

## How to report back

Open an issue with the "Tester feedback" template on the project's GitHub page. **The page is public**: describe what you saw in your own
words with no real names, and do not attach result files or screenshots of a real run. If the project owner needs files, send them
privately. Include the version text (press **Ctrl+K**, type `about`).

## Known limits in this release

**Fix scripts**
- 16 scripts are under revision and 1 is withdrawn. Their findings keep the guided steps. Not every cause has a script.
- The Web Enrollment sign-in script (RP-16) does not yet check that `/CertSrv` exists: run it only on the server the health check named.
- Two offered scripts (RP-16 and RP-34) end with an error message instead of the usual exit codes.
- Scripts that check an account in Active Directory may say "account not checked" in a remote session. Run them on the server itself.

**Checks**
- An NDES problem cannot always be confirmed while the service does not answer. One sign-in (SPN) fault of NDES is not detected.
- In the address table, some enrollment web service paths on a CA server show "Not checked", and an LDAP address published in two forms
  can show one of them as "Not checked".
- Weak template key sizes and weak signatures on issued certificates are not yet a health check.
- Signatures of post-quantum OCSP answers are not verified. Whether a server offers post-quantum TLS key exchange is not checked.
- In rare cases Quantum Readiness says "Not met" without enough evidence, or a single post-quantum certificate on a watched address moves
  the stage to 4. A certificate that only copies a CA's common name can be called the CA's current certificate in one warning.
- The history chart does not separate runs made with and without a watch-list. "Check again" works only for your watch-list addresses.

**Window**
- At the smallest window size some lists show only a few rows, and with the run options open a results-file banner is squeezed.
- In Windows contrast themes the focus ring on a selected row is faint.
- Quantum Readiness has no Ctrl+number shortcut, does not explain its four stage names on the page, and shows one raw value name.
- Nobody has yet tried it with a screen reader, a real Windows high-contrast display or real 125 % and 150 % screens. Please tell us.

**Not in this release:** planning a CA server migration. The latest fixes have passed their tests but have not been checked independently.
