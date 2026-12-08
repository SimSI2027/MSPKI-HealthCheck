# LAB-6: the post-quantum pilot hierarchy (third PKI), 2026-12-08

**Result: stopped at the prerequisite gate. Nothing was built.** The two new servers do not run the platform Microsoft documents for
ML-DSA in AD CS, and the session's prompt says to stop the build in that case and record the exact state. No product code, test,
catalog entry or entry state changed.

Generic names (`docs/HOWTO/pqc-pilot-hierarchy.md`): root host `pqc-root01` (workgroup), sub CA host `pqc-sub01.corp.example.test`
(domain member). Planned CA names `Example-PQC-Root-CA` and `Example-PQC-Sub-CA`; planned templates `Example-PQC-WebServer` and
`Example-PQC-ComputerAuth`. Real names and addresses are kept privately.

## 1. Microsoft's guidance, checked before acting

Microsoft Learn (read 2026-12-08: ML-DSA overview, post-quantum overview, configure an ML-DSA CA, configure ML-DSA templates, configure
ML-DSA Online Responders) says:

- Server: **Windows Server 2025 with the 2026-05 security update (KB5087539) or later**; the sub CA domain-joined.
- Client: Windows 11 24H2 / 25H2 with the 2025-10 non-security update (KB5067036) or later.
- All three parameter sets (ML-DSA-44, -65, -87), pure mode, for root, sub, enterprise and standalone CAs and for OCSP signing.
- Setup picks the provider `ML-DSA:<set>#Microsoft Software Key Storage Provider`; the hash setting is `NoHash`.
- CAs must be **freshly installed** (no in-place migration). Templates must use a CNG key storage provider, compatibility Windows Server
  2008 or later, purpose **Signature** (no encryption). NDES enrolment of ML-DSA is not available yet. ML-KEM and composite certificates
  are a later phase.

Where this differs from the prompt: nothing material. The prompt's template and CA settings match Microsoft. One addition from Microsoft:
clients need the 2025-10 update to validate ML-DSA (step 5's teaching list).

## 2. Step 0: what was found

| Check (read-only) | `pqc-root01` | `pqc-sub01` |
|---|---|---|
| Product name | Windows Server 2028 Datacenter | Windows Server 2028 Datacenter |
| Display version / build | Dev / 29706.1000 (a pre-release flight build) | the same |
| Installed | 2026-12-08 | 2026-12-08 |
| Updates | one cumulative update of 2026-12-02 | the same |
| KB5087539 | absent (a Windows Server 2025 package; not applicable to this build) | absent |
| Domain | workgroup | the forest root domain |
| AD CS role | none | none |
| Time source | an internet NTP server (not changed) | `dc01` |
| `certutil -oid` for ML-DSA-44/65/87 | known, CNG names `ML-DSA:44/65/87` | known |

The gate asks for Windows Server 2025 at the KB5087539 level or later. These servers run a newer, pre-release branch. Windows' own
crypto layer knows ML-DSA there, but that does not prove AD CS support, and Microsoft documents only Windows Server 2025 at that update
level. The prompt says: if not, stop, record, do nothing else on them; when unsure, take the safer option. So the build stopped. The
root's time source was **not** changed (it belongs to step 0, but the gate forbids further changes).

The only lab change: the dev VM's WinRM client TrustedHosts list gained the root's address (allowed by the prompt; kept for the build).

## 3. Steps 1 to 8

| Step | State |
|---|---|
| 1 Root CA, 2 publish to AD, 3 sub CA, 4 templates, 5 first issuance, 6 root shutdown | Blocked by step 0. Nothing created. |
| 7 OCSP | Not built, as planned. **Record:** the planned dedicated Online Responder server should be built on Windows Server 2025 at the ML-DSA update level, so it can serve all three hierarchies (classical legacy, classical modern, post-quantum), including ML-DSA response signing. |
| 8 Baseline for PQC-1 | Blocked: it needs the hierarchy present. Runs without it would only repeat FIX-12's final runs, so none were made. The PQC-1 baseline is still to be taken after the build. |

## 4. Documents

- `docs/HOWTO/pqc-pilot-hierarchy.md`: the full procedure, numbered, with machine, account and a short "why" for each choice. Marked
  **prepared, not yet run**; values marked "(confirm)" are to be checked during the build.
- `docs/PQC-DESIGN.md`: committed as it was.

## 5. Needs the owner

1. **Platform decision:** reinstall both servers as Windows Server 2025 with KB5087539 or a later cumulative update (the documented
   platform; recommended, because the pilot should teach what customers will run), or explicitly accept the pre-release Windows Server
   2028 build for the pilot.
2. **Publishing the sub CA's CRLs:** the CA can copy its CRLs to the web folder itself only through a share it may write to. The next
   build prompt should authorise a new share of the new web subfolder, write rights for the sub CA's computer account on it, and a
   firewall rule for its address (LAB-6 allowed new files in the web folder only). Otherwise every new CRL is copied by hand.
3. **`docs/NAMING.md`** should gain rows for `pqc-root01`, `pqc-sub01`, `Example-PQC-Root-CA`, `Example-PQC-Sub-CA` and the two template
   names when the hierarchy is built (not in LAB-6's list of files it could change).
