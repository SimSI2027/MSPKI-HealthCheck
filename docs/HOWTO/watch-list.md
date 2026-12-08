# How to watch the certificates of your own addresses (watch-list)

The health check finds PKI addresses by itself. The watch-list adds addresses *you* care about (a router, a web site, a management
page) and reads the certificate each one presents. Built in LAB-5 (`docs/REQUIREMENTS.md` 11.12, WL-01 to WL-06).

Names used here are generic (`docs/NAMING.md`): the router `router01.corp.example.test` (`192.0.2.1`, `198.51.100.1`), the computer the
check runs on `web01.corp.example.test`.

> **Why a separate list?** The tool never goes looking for hosts it was not told about (it does not scan networks). An address you
> type is your own instruction, so the tool may contact it, and only it: one TLS handshake, nothing else is sent, no sign-in.

## Steps
1. **On web01, any domain account (a normal user is enough):** open Windows PowerShell 5.1 in the tool's folder.
2. Run the check with your addresses:
   ```powershell
   .\Invoke-MspkiHealthCheck.ps1 -WatchAddress router01.corp.example.test, https://198.51.100.1, 192.0.2.1:443
   ```
   Accepted forms: a host name, `host:port`, an IP address (`[IPv6]:port` with brackets), or an `https://` address (the path is ignored).
   Without a port the tool uses 443. An address with a user name or password in it is refused and the password is never kept.
3. Read the result: one finding per address, plus `Inventory.WatchList` in `results.json`. For each address:
   subject, alternative names (DNS and IP), the chain this computer built, days left, whether the chain is trusted here, and whether the
   name you used is in the certificate.

## What the results mean
| You see | Meaning | What to do |
|---|---|---|
| Pass | Trusted here, name matches, more than 30 days left | nothing |
| Warning, `OBJECT_EXPIRING` | 30 days or less left (a CA in the chain: the CA thresholds) | renew before the date |
| Fail, `OBJECT_EXPIRED` | expired | renew now |
| Fail, `TLS_UNTRUSTED_ROOT` | this computer does not trust the root (often a self-signed or a lab CA) | deploy the root by Group Policy, or replace the certificate |
| Fail, `TLS_PARTIAL_CHAIN` | a CA certificate in the middle is missing | the server should send its chain, or publish the CA certificate (AIA) |
| Fail, `TLS_NAME_MISMATCH` | the name you used is not in the certificate | use the name the certificate holds, or reissue with it |
| Warning, `TIMEOUT` / `TCP_FAIL` / `DNS_FAIL` | the certificate could not be read from here | check the network path; a blocked path between subnets is not a certificate fault |

Each non-passing finding also lists likely causes, how to confirm each and how to fix it (topics `WATCHED_*`).

## Notes
- With `-SkipNetwork` nothing is contacted; each address says "not tested".
- The window shows the same data: "CAs and templates", view "Watch-list", where you can also add and remove addresses.
- Watch-list results never change the PKI score or the exit code.
- In the lab, the router's LAN address timed out from web01: traffic between those subnets is blocked by design. That is recorded,
  not "fixed" by opening router rules.
