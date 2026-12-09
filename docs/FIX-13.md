# FIX-13: the legacy OCSP fault (PQ1-8), no more IIS-store backups (F12-1), older IIS backups (F12-2) (2026-12-09)

Session prompt: the owner's decisions D56 to D58 (recorded in `CLAUDE.md`) and three parts, in order. Every lab change was written down with its
exact restore commands before it was made. The record with real names stays private. Generic lab names are used here (`docs/NAMING.md`).

## 1. PQ1-8: the legacy OCSP responder answered HTTP 500 (D58)

**Evidence (read-only first).** The responder runs on `root-ca01`, which serves OCSP for three CAs: the legacy sub CA, the modern sub CA and the
sub CA in the second tree.
- Platform: Windows Server 2028 Datacenter preview, now build 29716.1001. It moved from 29706 by a flight upgrade on 2026-12-08 (installed about
  21:13 server time, during PQC-1). Its Windows Update settings put it in the Canary preview channel with automatic download, so it will take
  more preview builds. These settings were recorded only, not changed.
- Since the start of LAB-6 it received only that upgrade, Defender intelligence and two Store app updates.
- The Online Responder service, IIS, the `/ocsp` application and its pool were all running and configured as setup leaves them. The
  responder wrote no error event.
- Every OCSP request got HTTP 500. On the server itself the ISAPI extension answered 500 with an empty body. The IIS log recorded the same
  requests as 200, because the extension writes its own status line. The product's own evidence line already warns about this.
- The cause: each of the three revocation configurations named a signing certificate that the responder keeps in its own service certificate
  store. The private keys of all three certificates no longer existed on the server. The machine store held no OCSP signing certificate at
  all. Without a key the responder cannot sign, so it answers 500. The certificates themselves were valid until 14 to 16 December.
- What the evidence does not show: why the upgrade lost the keys. Setup's log shows that the Online Responder's migration components ran,
  but it does not log the key migration. The certificate and key state is proven; the mechanism is not.

**What did not fix it, and why.**
- A restart of the service: the responder kept the old certificates, because they were not expired, only unusable.
- Assigning new certificates through the in-box `CertAdm.OCSPAdmin` interface, with the service running or stopped: on start the service
  wrote back the certificates from its own store.

**The fix, within D58.**
1. Backed up the responder's configuration and service stores (registry exports, copied privately and checked by hash).
2. With the service stopped, removed the three stale certificate entries, the ones without keys, from the responder's own service stores.
3. Started the service. The responder then enrolled a new signing certificate for each configuration from the existing OCSP response
   signing template and loaded it (Online Responder events 36 and 24, three times each). No template, CA or other role was touched.

Three certificates enrolled by hand earlier in the session, as machine-context requests from the same template, were then no longer used. They
were removed from the host. Their issued records stay in the CA databases, because no CA is changed.

**Proof.**
- Real OCSP requests for all three CAs: HTTP 200, `application/ocsp-response`, response status successful.
- The product, both accounts (exit 3): three OCSP findings Pass, Confirmed. Each answer is signed by the new certificate and current.
- `certutil -verify -urlfetch` for one certificate of each CA: `Verified "OCSP"` from the responder and "Leaf certificate revocation
  check passed". The legacy sub CA's certificate was read from its own database.
- `certutil -url` opens the graphical URL Retrieval Tool. It was not opened on the shared desktop (leave nothing running), so
  `-verify -urlfetch` made the same fetches on the console.

The preview build was not the cause in itself. The fix worked on it, so nothing about the build had to be recorded as a stop.
