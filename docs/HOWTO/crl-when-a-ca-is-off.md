# What happens to a CRL when a CA is off, and how to be ready for it

For a beginner. Everything in the tables was measured in the lab on 24 and 25 December 2026 (`docs/LAB-8.md` section 7, `docs/LAB-9.md`).
Names are generic (`docs/NAMING.md`).

> **In one sentence:** a CA may be off for as long as its last CRL is valid, and not one minute longer.

## Why it happens
A **CRL** is the list of certificates that a CA has cancelled. The CA signs it and gives it an end date (*Next Update*). Whoever checks a
certificate needs a list that has not run out. Only the CA can sign a new one, and a CA that is off cannot.

Three things look at the list:

1. **Computers that check a certificate** (sign-in with a smart card, VPN, Wi-Fi, many web clients).
2. **The CAs under this CA.** Each time Certificate Services starts, the CA checks its own certificate against the list of the CA above it.
3. **The OCSP responder.** It answers from the same list. It is no way around a list that ran out.

## What works, and for how long
### A computer that checks a certificate

| Situation | Result |
|---|---|
| The CA is off, its CRL is still valid | works. **A CA that is off is not the fault** |
| The web server with the CRL is down, but the computer fetched the CRL before | works until that CRL runs out |
| The web server is down and the computer has no copy | refused at once. Certificates that name another address still work |
| The CRL is only in the directory, no domain controller answers, but the computer has a copy | works until the CRL runs out |
| The same, without a copy | refused after about 15 seconds of waiting |
| The OCSP service was stopped, its web part still runs | the web part answers from its memory: good answers for a while |
| The web part of the OCSP responder is down too | works with a copy, refused without one |
| **The CRL has run out and the CA is off** | **refused at once: directory, web and OCSP addresses alike.** A copy does not help |
| The OCSP signing certificate has run out and the CA is off | OCSP answers fail from that moment. Refused, unless the certificate also names a CRL address |

"Refused" is what a program does that insists on the check. A program that does not check, or that ignores "could not check", goes on.

### A CA that is started

| Situation | Result |
|---|---|
| A valid CRL of the CA above is within reach | starts at once |
| No domain controller answers, but the CA has a copy of the CRL | starts, after about one minute |
| No domain controller answers and there is no copy | **does not start** (error 0x80092013). Windows shows the service as "running" for about a minute before it stops. It did not start by itself when the domain controller was back; started by hand it ran at once |
| The CRL of the CA above has run out | **does not start**, whatever else is up |

### The OCSP signing certificate
The responder signs its answers with a certificate of its own that lasts only about two weeks and is renewed by the CA. If the CA is off when it
runs out, the responder has nothing to sign with. So with OCSP a CA cannot be off longer than the shorter of the two: its CRL, or the rest
of this signing certificate.

Measured with a signing certificate of a few minutes: every check passed up to its last second and failed at the first try after it, although the CRL
was valid for another week. The responder's log says event 34 (it could not reach the CA for a new one) and event 23 (no signing certificate).
**When the CA was back, the responder still failed for more than a minute; a restart of the Online Responder service repaired it at once.**

### Sign-in with a smart card
Not tried, because it needs a change on a domain controller. Microsoft says that the domain controller checks the user's certificate and the user's
computer checks the domain controller's certificate, so a CRL that ran out stops the sign-in on either side.

## How to see it
1. Run the health check. It needs no special rights for this.
2. **Timeline, "CRLs"**: under the CRL of each root there is one line: *"Sign the next CRL by 12 May 2027. After 26 May 2027 the CAs under this root
   do not start again after a restart, and their certificates are refused."* Put the first date in your calendar.
3. **Findings**: "The CRL of the offline root ... Sign the next one by ...", "The root CA ... signs CRLs that last only ...", or a CRL that has run out.
4. On a CA that does not start: Application log, events 48 and 100 with 0x80092013.
5. By hand, on any computer: `certutil -verify -urlfetch <certificate file>`. Do not test on the CA itself, or on a server that was a CA before: Windows
   keeps the CA's own CRL there, and the test passes although every address is down.

## Repair it now
1. Switch on the CA whose CRL ran out. On it: `certutil -crl`.
2. If the CRL is copied by hand (an offline root): copy it to every address that its certificates name, web and directory
   (`certutil -dspublish -f <CRL file>`).
3. Check: `certutil -verify -urlfetch <certificate file>` on another computer.
4. Start Certificate Services on the CAs under it: `Start-Service CertSvc`. Wait a minute and look again: "running" in the first minute proves nothing.
5. If an OCSP responder still answers with an error: `Restart-Service OCSPSvc`.
6. A computer that remembers the failure: wait until the remembered answer runs out, or restart that computer. The memory that matters belongs to
   the *services* on it: `certutil -urlcache * delete` clears only the memory of the person who runs it (measured: 12 entries went, all 32 of the
   services stayed).

## Repair it for good
- **A root that is off, or often off:** a CRL of 6 to 12 months and **no delta CRL**. On the root:
  ```powershell
  certutil -setreg CA\CRLPeriod Months
  certutil -setreg CA\CRLPeriodUnits 6
  certutil -setreg CA\CRLDeltaPeriodUnits 0
  Restart-Service CertSvc
  # The CA needs a few seconds before it can publish. Without this wait the next command fails and no CRL is written.
  $n = 0; do { Start-Sleep 2; $n++; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30)
  certutil -crl
  ```
  It must end with "command completed successfully". `0x800706ba` means that the CA did not answer yet: run `certutil -crl` again.
  Then copy the CRL to its addresses, and put the date of the next one in the calendar, two weeks early.
- **Two addresses, not one.** Publish the CRL on a web address and, if you like, in the directory. A CA that starts before any domain
  controller answers then still finds it.
- **An address that does not work must go.** If the base CRL cannot be written to one of the CA's addresses, Windows does not write the delta CRL
  anywhere (0x80004004).
- **A CA that will be off for planned work** (a move, an update): first publish a CRL that lasts longer than the work and the way back, without a delta CRL.
  Set the periods back only while the CA is stopped: a running CA publishes a short CRL again as soon as the period is set back.

## What not to do
- Do not switch off revocation checking on the CA (`CRLF_REVCHECK_IGNORE_OFFLINE`) and leave it like that. It is for minutes in an emergency.
- Do not switch it off on the clients: they then accept cancelled certificates.
- Do not give a root a CRL of a week because it is the default. That default is for a CA that is always on.
- Do not choose years either: a certificate that the root cancels stays trusted wherever the old CRL is remembered.
- Do not rely on OCSP to cover for a CRL that ran out. It answers from that same CRL.
