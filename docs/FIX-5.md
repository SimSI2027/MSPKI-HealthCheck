# FIX-5: the findings of CHECK-5, and a product that can say "I cannot tell yet" (December 2026)

Names are generic (`docs/NAMING.md`). "Administrator" is the lab's administrator on `web01`; "standard account" is its standard account, not elevated.

## 1. Six new faults, and the answers expected of them (written before the first was planted)

They are in no other document of this project. For each: what is really wrong, what the product can know from what it reads, and the answer that counts as right. Three kinds of
answer are counted apart: **the true cause is named**; **"several causes fit", the true one is in the list and the quick look would find it**; **wrong** (another cause is called the
cause, or a sentence is false). A fault that is not seen at all is counted as not seen.

| Fault | Where | What is really wrong | What counts as right |
| --- | --- | --- | --- |
| Y-01 | test address on `root-ca01` | The web server sends every request for the CRL on to an old server name that DNS no longer knows (a redirect that was left behind) | The CRL cannot be fetched. The redirect to that name is the cause: the answer of the server itself shows it. Not "the CRL file is missing", not "the web server is down" |
| Y-02 | `sub-ca02` | Certificate Services is stopped **and** its start type is "Disabled", so it stays stopped after a restart of the computer, and "start the service" alone fails | Administrator: stopped, and the start type is named, before or with the advice to start it. Standard account: the CA does not answer; several causes fit, "the service is stopped" among them |
| Y-03 | `ndes01` | The web pool of NDES was set from its service account to the built-in pool identity, which may not use the keys of the registration certificates | NDES does not answer devices as it should. From the network several causes fit: the pool's account or its rights must be in the list. No confirmed cause without a read of the pool |
| Y-04 | `root-ca01` | The web server refuses requests of the kind POST for the OCSP address (a filter rule); the kind GET still works, so some clients work and others do not | The responder's refusal is reported with the code that came back. Several causes fit, a filter or rule of the web server among them. Not "the responder service is stopped" |
| Y-05 | `cepces01` | The folder of the certificate enrolment web service demands a client certificate, although the address is published for Windows sign-in | The refusal is reported. Several causes fit; "the folder demands a client certificate" is in the list with the quick look that shows it. Not "the service account is disabled" |
| Y-06 | test address on `root-ca01` | The CA certificate's address holds a bundle (PKCS #7) in place of the single certificate. Windows clients may still be able to use it | The bundle is called what it is. Not "the certificate of another CA" and not "the file is missing". If Windows can use it, no failure is claimed |
