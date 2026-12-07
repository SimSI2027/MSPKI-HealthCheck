# How to give the lab router a certificate from your own CA

The router's web interface starts with a self-signed certificate, so every browser warns. This guide replaces it with a certificate
from the lab's own sub CA, without ever locking you out of the router. It was done this way in session LAB-5 (`docs/LAB-5.md`, step 1).

Names used here (generic, see `docs/NAMING.md`):
| What | Name in this guide |
|---|---|
| The router (pfSense) | `router01.corp.example.test`; LAN address `192.0.2.1`, root-domain address `198.51.100.1` |
| The domain controller with the DNS zones | `dc01.corp.example.test` |
| The sub CA that issues the certificate | `sub-ca02` (CA name `Example-Sub-CA2`), under the offline root `Example-Root-CA2` |
| The template | `Example-TLSWebServer` (Web Server copy: subject from the request, Server Authentication) |
| Your admin computer | `web01.corp.example.test`, signed in as a Domain Admin (`CORP\pki-admin`) |

> **Why a template that takes the subject from the request?** The router makes its own key and names itself in the request (DNS name and
> both IP addresses). Only a template with "Supply in the request" puts those names into the certificate. Never switch on the CA-wide flag
> `EDITF_ATTRIBUTESUBJECTALTNAME2` for this: it lets *any* request on *any* template ask for any name.

## Before you change anything
1. **On web01, in the router's web interface (account `admin`):** Diagnostics > Backup & Restore > Download configuration. Keep the file
   in a private folder, never in a repository: it holds the router's secrets.
   *Why:* one file restores everything if a step goes wrong.
2. **On web01:** prove a second way in works *before* you touch the certificate: `ssh` to the router as `admin` (for example `ssh -l admin 198.51.100.1`) and run a harmless command
   (for example `uname -a`). If the web interface breaks later, this is how you undo it. The Hyper-V console of the router VM is the third way.
3. Write down the name of the certificate the web interface uses now (System > Advanced > Admin Access > SSL/TLS Certificate). Undo is
   choosing it again.

## Make the key and the request on the router
4. **Router web interface:** System > Cert Manager > Certificates > Add/Sign. Method: *Create a Certificate Signing Request*.
   Key RSA 2048, digest SHA-256, type *Server*, common name `router01.corp.example.test`, alternative names: DNS
   `router01.corp.example.test`, IP `192.0.2.1`, IP `198.51.100.1`. Save, then export the request (.csr) to web01.
   *Why on the router:* the private key never leaves the router; only the request travels.

## Issue it from the sub CA
5. **On web01 (Domain Admin):** `certreq -submit -attrib "CertificateTemplate:Example-TLSWebServer" router.csr router.cer`
   and choose `Example-Sub-CA2`. If the template needs a CA manager's approval, the request waits ("pending") with a request ID.
6. **On the sub CA host (a CA manager):** `certutil -resubmit <request ID>`. Then **on web01:** `certreq -retrieve <request ID> router.cer`.
   *Why on the CA host:* approving needs the CA administration component, which a normal admin workstation may not have.
7. Check the certificate on web01: `certutil -dump router.cer` shows the three alternative names and `Example-Sub-CA2` as issuer.

## Put it on the router
8. **Router web interface:** System > Cert Manager > CAs > Add: import `Example-Root-CA2` and then `Example-Sub-CA2` (certificate only,
   no key). Leave "Add this certificate to the trust store" off; the router only needs to present the chain.
9. Cert Manager > Certificates: on the request you made in step 4, choose *Update CSR* and paste `router.cer`.
10. System > Advanced > Admin Access: SSL/TLS Certificate = the new certificate. Save. The web interface restarts within seconds.
    Keep the old self-signed certificate in the list: it is the one-click undo.

## DNS name
11. **On dc01 (Domain Admin):** add one A record and its PTR: `router01` in `corp.example.test` pointing to `198.51.100.1`
    (`Add-DnsServerResourceRecordA -ZoneName corp.example.test -Name router01 -IPv4Address 198.51.100.1 -CreatePtr`). Nothing else.

## Prove it
12. **On web01 and on dc01 (read-only):** open `https://192.0.2.1` and `https://router01.corp.example.test`. Both must show the new
    certificate with no warning; the chain is `router01` > `Example-Sub-CA2` > `Example-Root-CA2`. The health check's watch-list
    (`docs/HOWTO/watch-list.md`) shows the same in one line per address.
    If an address does not answer at all from one computer, that is the network between the subnets (router rules), not the
    certificate: write it down and leave the rules alone.

## Undo (if anything goes wrong)
- Web interface works: System > Advanced > Admin Access, choose the old certificate, Save.
- Web interface broken: over SSH, set the web interface back to the old certificate (its reference from step 3) and restart the web
  interface, or restore the configuration file from step 1 (Diagnostics > Backup & Restore).
