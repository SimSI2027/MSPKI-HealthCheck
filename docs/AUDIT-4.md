# Audit 4: release audit before human testing

- **Date:** 2026-11-28
- **Commit audited:** `6f698a3` (HEAD of `main`; the live demo site is built from the same commit).
- **Scope:** (1) the REVIEW-FINAL fix pass and regressions; (2) safety: read-only, AV/EDR-safe, Windows PowerShell 5.1 with nothing
  installed as a normal user, `tools\dev\` never referenced; (3) the new "away from the office" local-evidence mode (DS8), with high
  scrutiny; (4) credentials: every bind, credentialed request and TLS handshake, attacked as someone who controls one plain-HTTP download;
  (5) privacy across all history (counts only); (6) demo site and CI; (7) test and documentation quality.
- **No product code was changed.** Only this file and `docs/PROGRESS.md` are committed. `ref/` was not opened.
- **Method.** Code reading with line numbers; independent greps and AST scans; scratch Pester probes (loopback servers, in-memory
  `example.test` certificates; not committed); fresh scenario data and fresh `-Snapshot` frames under `out\audit4\` (not committed); one
  real run against the lab as a standard user (observation only, counts only); the live demo site and the GitHub settings read through
  public or read-only API calls. Lab output stayed in the session scratch folder. Nothing in this file names a lab host, domain, account or
  person.

## Verdict in one line

Safe to put in front of human testers: the read-only, credential and privacy guarantees hold, and every REVIEW-FINAL Blocker and High is
fixed. **One High remains in the new away-from-the-office path (H-1: a forged or broken certificate is reported as a confirmed, healthy
Enterprise certificate)**, the testers' guide still describes the old window (M-4), and the executive summary of an opened run starts
with a broken headline (M-3, a regression of the F-01 fix). The verdict and its conditions are at the end.

## Summary of results

| Area | Result |
|---|---|
| 1. REVIEW-FINAL fixes | Every item marked Fixed is fixed (code plus a fresh frame, a headless run of the window's helpers, the live site or a test). Two regressions in the fixes: M-3 (F-01) and M-2 (F-25). Still open as stated: F-13, F-14/D-46, F-45, F-41, F-42, D-47 (accepted), F-43 and F-44 (owner) |
| 2. Safety | **Holds.** Every write is behind an output-folder guard; registry, stores, AD and CA are opened read-only; no key is created; no banned pattern; 168 PowerShell files parse with the 5.1 parser; a real run as a standard user with only in-box modules wrote 4 files and loaded no non-Windows assembly; `src\` never names `tools\dev\` |
| 3. Away from the office | **No download**, proven with a positive control. Signature checks are correct. **The findings overstate** what was checked (H-1). Event parsing is language-neutral but drops or loses records on a few malformed shapes (L-1 to L-3) |
| 4. Credentials | **Holds.** Nothing since audit 3 widens a target. Sign-in challenges are never answered; off-host, scheme-relative and UNC redirects are never followed |
| 5. Privacy | **Clean.** 0 private-map names and 0 personal or machine identifiers in 2,134 reachable objects, messages, identities, paths and refs. Both name-scan exceptions are as narrow as stated, proven on planted repositories. Demo certificates and every committed media version are fictional. One latent hazard in the developer snapshot tool (M-2) |
| 6. Demo site and CI | **Sound**, one honesty gap: the link preview never says "simulated" (M-1). Least-privilege workflow, every action pinned to the SHA of its tag (the nested one too), the Pester hash matches the Gallery package, no secrets |
| 7. Quality | Tests assert behaviour (no existence-only test in 987 `It` blocks); the suite is green twice in a row; gaps in M-5 and L-5; README and TESTING out of date (M-4) |

---

## Findings, ranked

### High

#### H-1 Away from the office: a forged, broken or expired-issuer certificate is reported as a confirmed, healthy Enterprise certificate
- **Where:** `src/Analyzers/LocalEvidence.ps1`
  - `:333` a certificate counts as "from an Enterprise CA" because it carries a template extension; anyone can put one into a self-made
    certificate, and `:352` states "Only an AD CS Enterprise CA writes the certificate template extension";
  - `:345-350` the status comes only from the certificate's own end date; the chain verdict of `Get-MspkiLocalChain` (`:126-132`) is
    printed as evidence but never changes the status;
  - `:369` the finding is always `Confidence = 'Confirmed'`;
  - `:363-366` every chain step becomes an `issuedBy` relation with source `LocalStore:SignatureVerified`, including the step whose
    signature failed (`:117-118` adds the step before it stops), so the graph links a forged certificate to the real CA;
  - `:381` and `:388` "need attention" counts only expired or expiring certificates;
  - the window repeats it: the Timeline's object note says "A certificate in a store of this computer that this PKI issued".
- **Shown** (scratch probes, mocked stores, in-memory `example.test` certificates, `AdRead = $false`):

  | Case | Chain evidence | Finding | Summary |
  |---|---|---|---|
  | Genuine chain | "a trusted root; every signature verified" | Information / OK / Confirmed | 0 need attention |
  | Forged leaf (the issuing CA's name and key id, attacker key) | "BROKEN: a signature does not verify" | **Information / OK / Confirmed**, "from an Enterprise CA, valid until ..." | **0 need attention** |
  | Wrong issuer (signed by the root key) | BROKEN | **Information / OK / Confirmed** | **0** |
  | RSA signature, ECDSA CA of that name | BROKEN | **Information / OK / Confirmed** | **0** |
  | Self-signed leaf with a template extension | "built from this computer's stores:, a root that is NOT in the trusted Root store" | **Information / OK / Confirmed** | **0** |
  | Root only in the intermediate store | "a root that is NOT in the trusted Root store" | **Information / OK / Confirmed** | **0** |
  | Expired intermediate, leaf in date | "... (EXPIRED) ... every signature verified" | **Information / OK** | **0** |
  | Leaf not valid until 30 days from now | "every signature verified" | **Information / OK** | **0** |
  | Two CA certificates naming each other | "longer than 6 certificates or looping" | Information / OK | 0 |
  | Expired leaf | trusted root | Warning / OBJECT_EXPIRED / Medium | 1 |

  The chain code itself is right in every case (section 3.2). The defect is that the finding, the summary and the graph do not use its answer.
- **Why High:** hard rule 8 ("never present an Inferred result as Confirmed") and the owner's own test for this path ("its findings must
  never overstate what was checked"). A user away from the office cannot check it another way, and `CurrentUser\My` is writable by the user
  (any process running as the user can drop such a certificate there).
- **Fix (small):**
  1. Grade the chain: `Invalid` -> Fail (High: the certificate is not what it claims); `UntrustedRoot`, `IssuerMissing` (offline, Windows
     cannot download the issuer either), an expired step, a certificate not yet valid -> Warning; `TooLong` -> Warning. Count them in
     "need attention" and in the summary line.
  2. Wording and confidence: "carries the template extension of an AD CS Enterprise CA"; `Confirmed` only when the chain ends at a trusted
     root with every signature valid, otherwise `Inferred`; "is normally written by" instead of "Only ... writes".
  3. `issuedBy` relations only for steps whose signature is `Valid` (or `Unchecked`, as `Inferred`, with a source that says so).
  4. A self-signed leaf: "the certificate is self-signed" instead of an empty chain.
  5. Tests: the ten cases above, each asserting status, confidence, the summary count and the relations (with M-5).

### Medium

#### M-1 Link previews never say the data is simulated
- **Where:** `site/index.html:17` (`og:description`: "Read-only, no configuration, no install. It finds your CAs ..."), `:16` (`og:title`),
  and `site/assets/media/og-overview.png` (the 1200 x 630 preview image: a real-looking window, score 34 "At risk", no "Simulated" mark).
  Only `og:image:alt` (`:23`), the page description (`:9`) and `twitter:description` (`:26`) say "simulated" or "fictional". Teams, Slack and
  LinkedIn show the title, `og:description` and the image; the alt text is not shown.
- **Effect:** a shared link shows an "At risk" PKI window with nothing saying that the company is fictional. The site itself is labelled
  everywhere (banner with `role="note"`, "Simulated" pill, How page, README caption).
- **Fix:** put "simulated company" into `og:description` (for example "Interactive demo on a simulated company: ...") and burn a small
  "Simulated company · demo data" label into `og-overview.png` where it is generated (`tools/dev/demo-site/New-MspkiDemoMotion.ps1`); a site
  test that `og:description` carries the word.

#### M-2 Developer snapshots render this computer's real domain and account
- **Where:** `src/Gui/GuiApp.ps1:833` (welcome note "This window runs as DOMAIN\user"), `src/Gui/GuiView.ps1:942` (Environment panel
  before a run: session domain and `DOMAIN\user`), `src/Gui/GuiApp.ps1:1313` (F-25: the error-state checks get `USERDNSDOMAIN`). The snapshot
  mode (`src/Gui/GuiSnapshot.ps1:256-258`) does not replace them.
- **Shown:** in the fresh frame sets the welcome frame (`00`), the error frame (`04`, `nltest /dsgetdc:<real domain>`) and the running frames
  (`02`, `03a`-`03e`: Environment panel "Domain" and "Run as") show this lab computer's real DNS domain, NetBIOS domain and user name. Frames
  of a finished or opened run show the identity from the results file (demo world), as they should.
- **Why it matters:** snapshot frames are the raw material of the public media (hero clip, GIF, poster, Open Graph image). Today every
  committed version of those files was checked frame by frame (section 5) and holds demo data only, because the motion script crops to the
  map card and uses finished-run frames. But nothing enforces that: the history scan reads text, not pixels, so a future crop or a
  running-state frame would publish a lab name unseen. The tool's own guard message already says "they can contain real names".
- **Fix:** in snapshot mode take the identity from the results (or fixed `CORP\user`, `corp.example.test`), never from the session; a window
  test that, in snapshot mode, no text in the visual tree contains `USERDNSDOMAIN`, `USERDOMAIN` or `USERNAME`.

#### M-3 The executive summary of an opened run starts with "00 UTC: ..." (regression of the F-01 fix)
- **Where:** `src/Gui/GuiSummary.ps1:74`: `$Headline -replace '^As of [^:]+:\s*', ''`. The window passes its headline
  (`src/Gui/GuiSummary.ps1:152`), which for an earlier run opened from disk begins "As of 20 Nov 2026, 09:00 UTC: ..." (`src/Gui/GuiApp.ps1:988`).
  `[^:]+` stops at the colon inside the time.
- **Shown** (the window's helpers, headless, on fresh scenario data): the first line of the page meant for a manager reads "00 UTC: only
  this computer was checked ...", "00 UTC: everything checked is healthy ...", "00 UTC: 8 actions need attention ...". A summary of a run
  just made in the window has no "As of" and is not affected.
- **Fix:** strip with `'^As of .+? UTC:\s*'` (or pass the headline without the prefix); a test with a headline that carries a time.

#### M-4 The testers' guide and the README describe the old window
- **Where:**
  - `docs/TESTING.md:129-133` (steps 1-5): "the Summary tab shows a welcome page", "the **Summary** tab opens with a health banner (green,
    amber or red ...), four tiles ..., a tile per status and per severity", "the **Run Log** tab". The window opens on the Overview (score
    ring, areas, What to do next, live map) and has a Run log page.
  - `docs/TESTING.md:9`: "The tool has never run against a real AD CS before" (it has, many times).
  - `docs/TESTING.md` has no step for the newest features a tester should try: away from the office (DS8), Explain mode, the Learn page
    (Ctrl+9), the tour, the executive summary (GX10), a keyboard-only pass and high contrast (REVIEW-FINAL F-43, F-44).
  - `README.md:61-125` ("Using the GUI"): the same old Summary / tabs description; `:113` "Ctrl+1 to Ctrl+8" (the window has Ctrl+1 to
    Ctrl+9, Learn is Ctrl+9); no Explain, Learn, tour or executive summary.
  - `README.md:137`: "No `Add-Type`"; the product uses `Add-Type -AssemblyName` for the in-box WPF assemblies and System.Web.Extensions
    (allowed by CLAUDE.md rule 6). Say "no `Add-Type` that compiles code".
  - `README.md:161-163` (Status): "WP1-WP8 are done and the tool is ready for an audit".
- **Effect:** human testers follow `docs/TESTING.md` step by step. Steps that name controls that no longer exist produce false bug reports
  and leave the new pages untested.
- **Fix:** rewrite steps 1-5 for the Overview; add steps for away from the office (network cable out or VPN off), Explain, Learn, the tour,
  the executive summary and a keyboard-only pass; refresh the README GUI section, `:137` and the Status.

#### M-5 Two safety properties of the new path have no regression test
- **Where:** `tests/LocalEvidence.Tests.ps1:147-183`, `tests/Hygiene.Tests.ps1`.
- **Missing:**
  - The "no download" guarantee rests on `src\` never calling the Windows chain engine (`X509Chain`, `.Verify()`,
    `Get-AuthenticodeSignature`, `SignedCms.CheckSignature`). Nothing enforces it: one `X509Chain.Build` added later would make every
    off-network run fetch AIA and CDP URLs (the positive control in 3.1 shows that the chain engine does fetch them).
  - No test gives the stage a forged, wrongly issued or expired-issuer certificate (H-1).
- **Fix:** a hygiene test that bans those APIs in `src\`, a loopback test like probe P1, and the H-1 cases as tests.

### Low

#### L-1 Event-log parsing drops or loses records on unusual shapes
- `src/Discovery/LocalEvidence.ps1:115`: `[int]$ev.System.EventID` throws when `EventID` carries a `Qualifiers` attribute (it is then an XML
  element). Lifecycle events on this machine have none (checked); Application events do. A non-numeric id and an unparseable `TimeCreated`
  (`:118`) throw too.
- `:151`: a record that throws is dropped silently while `:152` still counts it, so the evidence "N event(s) read" and the message
  "M event(s)" (`src/Analyzers/LocalEvidence.ps1:262` and `:267`) can disagree, with no word about unread records.
- `:182`: in `Get-MspkiEnrollmentEvent` one record without `TimeCreated` fails the whole read (shown: `Read = False`, "You cannot call a
  method on a null-valued expression"), so every autoenrollment event is lost and an Error finding appears. Unnamed `<Data>` and a `Message`
  that throws are handled.
- Localised logs are handled: parsing reads the event XML (`UserData`, named `EventData`), never the rendered text; codes are matched with
  `IgnoreCase` (`src/Model/Diagnosis.ps1:139`), so `0x8007054b` in a localised message still ranks the cause.
- **Fix:** take the id from the record (`$e.Id`) or from `EventID.'#text'`; parse the time with `TryParse`; a try/catch per record in
  `Get-MspkiEnrollmentEvent`; report "K record(s) could not be read".

#### L-2 An expiry warning without a thumbprint becomes "Certificate []", "no longer in the store"
- `src/Analyzers/LocalEvidence.ps1:282-288`: an event 64 without `ObjId` groups under an empty thumbprint and says "the certificate [] was
  about to expire; it is no longer in the store (renewed or removed)", which the run cannot know. Shown in a probe. **Fix:** skip it or say
  "an unnamed certificate".

#### L-3 An unknown Lifecycle action reads as "no Lifecycle event says how it was installed"
- `src/Analyzers/LocalEvidence.ps1:17-21`: only `Enroll, Installed, Replaced, Renew, Import` count; an event with another `<Action>` token is
  ignored and the text says that no event exists (confidence Inferred). **Fix:** "a Lifecycle event exists (action X) but does not say how".

#### L-4 Wall-clock budgets in the window tests can fail under load
- 14 assertions measure real time: `tests/GuiMap.Tests.ps1:401-405` (down to 5 ms for a pan), `tests/GuiHistory.Tests.ps1:298, 323`,
  `tests/GuiTimeline.Tests.ps1:400, 436`, `tests/GuiKeyboard.Tests.ps1:136`, `tests/GuiLearn.Tests.ps1:175`,
  `tests/GuiPalette.Tests.ps1:97`, `tests/Gui.Tests.ps1:110, 127`, `tests/Model.Tests.ps1:263`. Both full runs of this audit were green, but
  PROGRESS records three of them failing while the runner held 10 GB.
- **Fix:** tag them `Perf`, run them in their own pass, and assert on the median of three samples.

#### L-5 The media exception of the name scan has no self-test
- `tests/Hygiene.Tests.ps1:473-475`: "host and IP patterns still read media" is true (proven in section 5 with the test's own code), but no
  test plants a host or an address in a `.png`, `.gif` or `.mp4`. **Fix:** add the planted-media case of probe P5.

#### L-6 Local CEP settings the user can write are trusted as authoritative
- `src/Discovery/LocalPolicy.ps1:12` reads `HKCU\Software\Microsoft\Cryptography\PolicyServers` (the user's own settings) and
  `src/Analyzers/EnrollmentServices.ps1:77` registers those URLs with `-Trust 'Authoritative'`; their host then passes
  `Test-MspkiTrustedLeadHost` for redirects and the trust-failure handshake.
- **No credential effect:** HTTP stays anonymous, and an LDAP bind needs an LDAP URL from an authoritative or verified lead, which a CEP entry
  is not. Outside the plain-HTTP attacker model (writing HKCU needs code running as the user). **Fix:** register `Local:CEP:HKCU` leads as
  `Unverified` (they are still probed, anonymously).

#### L-7 "Could not be reached" also when Active Directory refused the read
- `src/Discovery/PkiContainers.ps1` sets `Answered` only for found or not found, so a refused read of Public Key Services gives
  `Inventory.AdRead = $false` (`src/Discovery/Invoke-MspkiDiscovery.ps1:134`); the window then says "Not read: Active Directory could not be
  reached" (`src/Gui/GuiView.ps1:850`) and the stage says "connect to the domain network". Rare (Authenticated Users read the Configuration
  partition by default). **Fix:** keep the reason (unreachable or refused) and word both.

#### L-8 Documentation gaps for DS8
- `docs/DATA-MODEL.md:23` still says LocalCertificate is "certificates issued by a discovered CA"; off-network runs add Enterprise certificates
  without a discovered CA, CA certificates from the local stores, the relation source `LocalStore:SignatureVerified` and `Inventory.AdRead`.
- `site/assets/app.js:146` ("How this demo is made") lists the replaced boundary as "directory reads, CA calls, DNS, TCP, TLS, HTTP, this
  computer's stores and the clock"; `tools/dev/demo-site/Boundary.psd1` also replaces the event logs, the enrollment policy (registry) and
  SID lookups.

#### L-9 Repository and Pages hardening (settings, not code)
- `main` has no branch protection or ruleset (a force push can rewrite public history); allowed actions are "all" and SHA pinning is not
  required at repository level (the workflow pins anyway); Dependabot is off (it would keep the pins current).
- GitHub Pages sends no `X-Frame-Options`, `frame-ancestors` or `X-Content-Type-Options`, and `frame-ancestors` is ignored in a `<meta>` CSP.
  The site has no state-changing action, so framing is harmless; record it as a platform limit in `docs/DEMO-SITE.md`.
- **Fix:** protect `main` (no force push, no deletion), require SHA-pinned actions, enable Dependabot version updates for GitHub Actions.

---

## 1. REVIEW-FINAL fixes re-checked

Fresh proof, made for this audit: scenario data regenerated at HEAD (`out\audit4\site-data`, all 10 scenarios); `-Snapshot` sets for
`off-network` at the minimum size (1080 x 700) and `healthy` and `expired-crl` at 1360 x 860 (219 frames); the window's own helpers run
headless on `off-network`, `healthy`, `expired-crl` and `rpc-denied` (headline, score, areas, tiles, actions, executive summary text); the
live site as served.

| ID | Proof now | Verdict |
|---|---|---|
| F-01 | Summaries: headline first; unscored areas say why and how many findings they hold ("Not scored: Active Directory was not read (5 findings listed in Findings)") | Fixed; **regression M-3** (the headline of an opened run starts "00 UTC:") |
| F-02 | Off-network tiles: "—, Not read: Active Directory could not be reached"; CA certificates "2, seen on this computer" (`src/Gui/GuiView.ps1:847-855`) | Fixed (wording L-7) |
| F-03 | `healthy` frame: 100, Healthy, Partial score pill, "everything checked is healthy; 2 checks need more rights or are not supported here"; summary the same | Fixed |
| F-04 | Live page: "Get the tool" in the title bar, "Get MSPKI Health Check on GitHub" in the hero, footer link | Fixed |
| F-05 | Regenerated `expired-crl`: action 1 "A CRL has expired", three Critical / High rows first in Findings | Fixed |
| F-06 | `src/Gui/GuiMission.ps1:97-98`, `:139`; GuiMission tests | Fixed |
| F-07 | Off-network Timeline: "This computer" group, first in "Runs out first", "No issue date in the results" | Fixed |
| F-08 | Off-network PKI services: "Not checked: Active Directory was not read" and the header sentence | Fixed (no test names the text) |
| F-09 | Off-network coverage: words, each code once, "(4 attempts)", "Why and what to do" on every row | Fixed |
| F-10 | Minimum size: the Run buttons and the whole error card with its causes in the first screen (frames `00`, `04`) | Fixed |
| F-11 | Live: static first view with all 10 scenarios, Open Graph and Twitter tags, version and commit stamped | Fixed; preview label M-1 |
| F-12 | Map: "CEP · Kerberos", "CES · certificate", "CEP · user name" | Fixed |
| F-15 | Category names in words (test); "1 failing" in the headline counts | Fixed |
| F-16 | Findings grid: "in AD (LDAP) · Alcyo…", "at the CA (base CRL)…" | Fixed |
| F-17 | "has expired (17 Nov 2026, 09:00 UTC)" in the pane; formatted demo clock on the live site | Fixed |
| F-18 | Sentence on the off-network map card; no "This computer" node (as stated) | Partly, as stated |
| F-19 | Summaries list every check that did not run and one limits sentence | Fixed |
| F-20, F-21, F-22 | Tests; `rpc-denied` headline names "Alcyone Lodestar Root CA could not be read"; no partial note without a score | Fixed |
| F-23, F-24 | Running frame: Executive summary greyed out; live map with solid blue and dashed rings, no amber, legend sentence | Fixed |
| F-25 | Error frame: the checks carry the domain | Fixed; **side effect M-2** (the real session domain in developer frames) |
| F-26 to F-34 | Live site: the two copy fixes, groups with "Start here", stamped version, JPEG poster 61 KB, cropped clip; unknown-route text, grid icon and legend in `app.js` | Fixed (F-33 partly, as stated) |
| F-35, F-37, F-38, F-40 | Off-network action 1 merges both DC findings and is Observed; glossary holds Observed, not scored, Discovery coverage, domain controller, autoenrollment | Fixed |
| Site supply chain | Section 6 | Fixed |
| Open | F-13 (large map), F-14 / D-46 (routing), F-45, F-41 (still "Forest: Known after a run" beside a known domain in the running frames), F-42; D-47 accepted; F-43 (keyboard focus) and F-44 (real high contrast) for the owner | Open, as stated |

**Regressions looked for:** the full suite is green twice; the lab tally of HEAD equals that of the audit-3 commit (4.3); the only
regressions found are M-3 and M-2.

## 2. Safety

### 2.1 Read-only
| Check | Result |
|---|---|
| File writes in `src`, the entry scripts and `demo` | Every write call is in three files and behind a guard: `src/Reporters/OutputFolder.ps1:62-96` (`Assert-MspkiOutputPath` / `Write-MspkiOutputFile`, the only engine writer: refuses any path outside the run folder), `src/Gui/GuiState.ps1:8-18` (`Test-MspkiGuiPathInside`: strictly inside the output root, `..` resolved first; gui-state.json, gui-settings.json, the map PNG, the executive summary as `.html` only) and `src/Gui/GuiSnapshot.ps1:256` (developer snapshots, inside `out\` only) |
| Registry | 9 `OpenSubKey` calls, every one with `$false`; no `Set-ItemProperty`, `CreateSubKey`, `SetValue` or `reg add` |
| AD | no `CommitChanges`, `SetInfo`, `Put`, `PutEx`, `DeleteTree`, `MoveTo`, `Rename`, LDAP modify / add / delete request or property assignment |
| CA | two COM objects only: `CertificateAuthority.Request` (`src/Discovery/CAProperty.ps1:71`, `GetCAProperty`) and `CertificateAuthority.View` (`src/Discovery/NdesEvidence.ps1:27`); no `Submit`, `SetCAProperty`, `ResubmitRequest`, `RevokeCertificate`, `PublishCRL`, `ImportCertificate` or `DenyRequest`; no `X509Enrollment` object |
| Keys and stores | every `X509Store` opened `ReadOnly, OpenExistingOnly` (4 sites); no key creation, `New-SelfSignedCertificate`, `PersistKeySet`, PFX import or store `Add` / `Remove`; certificates and PKCS #7 are built only after a content-type check, with `EphemeralKeySet` (`src/Model/Certificate.ps1:13-31`, `:86-99`) |
| Real run | standard user, not elevated, `-NoProfile`, module path reduced to `$PSHOME\Modules`: exit 6, 84 findings, 0 Error findings, 23 s; the run folder holds exactly `findings.csv`, `report.html`, `results.json`, `run.log` |
| Outside the tool's control | Windows may cache what its TLS chain engine fetches (the N13 limit) and PowerShell keeps a module analysis cache; neither is a write by the tool |

### 2.2 AV/EDR-safe
No `Invoke-Expression`/`iex`, encoded command, `-ExecutionPolicy`, hidden window, `Start-Process`, `DownloadString`, `WebClient`,
`Invoke-WebRequest`, `[ScriptBlock]::Create`, `NewScriptBlock`, reflection (`NonPublic`, `BindingFlags`, `Assembly::Load*`), `Marshal` or
`certutil` call in `src`, the entry scripts or `demo`. `Add-Type` appears only as `-AssemblyName` for `PresentationFramework`,
`PresentationCore` and `WindowsBase` (`src/Gui/GuiApp.ps1:30-32`) and `System.Web.Extensions` (`src/Model/JsonReader.ps1:42`).
`FromBase64String` appears once, in `src/Model/BinaryData.ps1:33`. `Invoke-Item` opens only a file the run wrote, or the `report.html` next
to a results file the user chose (`Invoke-MspkiHealthCheck.ps1:115`, `src/Gui/GuiApp.ps1:1322-1335`; paths come from the file's location,
never from its content). The window has no hyperlink, `Process.Start` or web control; `app.js` uses no `innerHTML`, `eval` or `new Function`;
the HTML report and the executive summary encode every value.

### 2.3 Windows PowerShell 5.1, nothing installed, normal user
- All 168 `.ps1`/`.psm1`/`.psd1` files in `src`, `demo`, `tests`, `tools` and the two entry scripts parse with the Windows PowerShell 5.1
  parser, 0 errors (PS7-only operators would not parse). No PS7-only cmdlet or parameter (`-Parallel`, `-AsHashtable`, `-AsByteStream`,
  `utf8NoBOM`, `Join-String`, `Test-Json`, `$PSStyle`, `$IsWindows`). The manifest says `PowerShellVersion = '5.1'` and
  `CompatiblePSEditions = @('Desktop')`.
- The real run loaded only in-box modules (CimCmdlets, DnsClient, Microsoft.PowerShell.*) and the tool's own, and 0 assemblies from outside
  the GAC and the Windows folder.
- `tools\dev\`: no file in `src` or the entry scripts names it or its scripts. Only `site/index.html:10` names the build script, in a comment
  that the build removes.

## 3. The away-from-the-office path (DS8), high scrutiny

### 3.1 No download (probe P1)
- **By reading:** `Get-MspkiLocalChain` (`src/Analyzers/LocalEvidence.ps1:72-134`) finds each issuer in the pool (LocalMachine Root and CA)
  by key id or name and checks the signature with `Test-MspkiSignature` (`src/Model/Signature.ps1:98-145`: the issuer's public key through
  `RSACertificateExtensions` / `ECDsaCertificateExtensions`, no chain engine). Nothing in `src` calls `X509Chain`, `.Verify()`,
  `Get-AuthenticodeSignature` or `SignedCms`. Stores are read through `X509Store` and copied from `RawData`; the Enterprise stores through
  registry key names. No lead is registered from a local certificate, so no URL in it is ever probed.
- **Positive control:** a certificate whose AIA points to a loopback HTTP server, built with `X509Chain` (revocation online): **1 request**.
  The listener sees what the Windows chain engine fetches.
- **The stage:** the same kind of certificate (AIA and CDP on loopback HTTP and loopback LDAP, issuer missing from the local stores, so the
  chain engine would have to download it) through `Invoke-MspkiLocalEvidenceAnalysis` with `AdRead = $false`, twice (root present and
  absent): **0 HTTP requests, no LDAP connection**. The evidence says "stops at Example Issuing CA: ... Windows has to download it", which is
  true.
- **This computer's real stores** (standard user): the real reads and `Get-MspkiLocalChain` over the 4 personal certificates (2 with a
  template extension; chain ends 2 trusted root and 2 issuer missing, where the chain engine would fetch), with the process's TCP connections
  sampled every 20 ms: **0 new remote endpoints**.

### 3.2 Signature verification (probe P2)
Correct in every case: a forged leaf (right name and key id, other key), a leaf signed by the wrong CA key, an RSA signature checked against
an ECDSA CA and a self-signed certificate are never "Valid"; of two CAs with the same name the one whose key verifies is picked; an expired
issuer is marked EXPIRED; a loop stops at 6. What the finding then says is H-1.

### 3.3 Event-log parsing (probe P3)
Language-neutral by design (XML `UserData` and named `EventData`, time parsed with the invariant culture, codes matched case-insensitively).
Real events on this machine checked for shape only (Lifecycle: ids 1002, 1004, 1006, no `Qualifiers`; Application: event 64 with
`Qualifiers` and named `Context` and `ObjId`). A DTD in the XML expands internal entities only, and event XML comes from the Windows renderer,
so that is not reachable. Malformed shapes: L-1 to L-3.

### 3.4 Honesty of the findings
The headline, score note, tiles, areas, PKI services and executive summary say that Active Directory was not read (section 1). The
per-certificate findings, the summary count and the graph overstate (H-1).

## 4. Credentials re-proven

### 4.1 What changed since audit 3 (`84dadff..6f698a3`)
Network-relevant changes are seams only: the request moved into `Invoke-MspkiHttpRequest` (`src/Probes/WebProbes.ps1:108-166`: one
anonymous GET, `AllowAutoRedirect = $false`, `UseDefaultCredentials = $false`, `Credentials = $null`, `PreAuthenticate = $false`, a proxy only
with `-UseSystemProxy`); stopwatch, clock, computer-name and SID-lookup wrappers; probe events. No new `DirectoryEntry`, `DirectorySearcher`,
`LdapConnection`, web client, remote CIM/WMI, UNC or SMB access. The LDAP gate (`Test-MspkiLdapHostAllowed`, `src/Model/HostScope.ps1`) and
the redirect gate (`Test-MspkiTrustedLeadHost`, `src/Model/LeadRegistry.ps1`) are unchanged; certificate links become leads only when the
download is `Validated` (`src/Analyzers/EndpointHealth.ps1:736-744`), CRL links only when the CRL signature verifies (`:761-769`). DS8 adds no
network call.

### 4.2 One plain-HTTP answer, at HEAD (probe P4)
| Answer | Result |
|---|---|
| `401` with `WWW-Authenticate: Negotiate`, `NTLM` or `Basic` | one request each, never repeated; **0 `Authorization` headers** |
| `407` with `Proxy-Authenticate: Negotiate` | one request; no `Proxy-Authorization` |
| `302` to another host name | `HTTP_REDIRECT`, not followed |
| `302` to `//evil.example.test/x` (scheme-relative) | read as `http://evil.example.test/x`, not followed |
| `302` to `\\evil.example.test\share\x.crt` | read as `file://...`, not followed, no request |
| Forged CA certificate, forged CRL with a Freshest CRL link, referral, redirect to `file:` / `ftp:` / `ldap:` | covered by `tests/Credential.Behaviour.Tests.ps1` and `tests/Audit3.N9.Tests.ps1`, green at HEAD |

**Verdict:** verified again. No path sends Windows credentials to a host chosen by unverified data. The documented limit stays: during a TLS
handshake the Windows chain engine contacts the hosts in the server certificate's AIA anonymously (audit 3 N13).

### 4.3 No regression on the lab
The audit-3 commit (`84dadff`) and HEAD were run back to back against the lab as the same standard user: **identical** tally (exit 6, 84
findings, the same count in every category / status / status-code bucket).

## 5. Privacy (counts only)

| Check | Result |
|---|---|
| The 29 names of the private map, plus this session's domain, computer, logon server and user name and the owner's personal name and e-mail, in every reachable object (2,134 objects, 36 MB: blobs, trees, commits) as text and as UTF-16, in messages, identities, paths and ref names | **0** everywhere |
| Commit identities | 145 commits, one identity as author and committer: `ED` with the GitHub noreply address |
| `C:\Users\<name>` paths in any reachable object | **0** |
| The suite's own history scans (pattern scan and private-list scan) | green, 0 |
| Refs | `main` only (local and remote); no tags, no stash |
| `.exa` exception (`tests/Hygiene.Tests.ps1:33`) | exact: the test's own scan (taken from the file by AST) passes the one cut-off string (`pki28` + `.corp.exa...`) and catches `pki27` + `.corp.exa...` |
| Media skip (`tests/Hygiene.Tests.ps1:473-475`) | e-mail pattern only, `.png`, `.gif`, `.mp4` only: on a planted repository the same scan **finds** a host in a `.png`, an address in an `.mp4` and an e-mail in a `.jpg`, and skips only the e-mail in the `.gif` (L-5) |
| Demo certificates and CRLs (19 certificates including those in the PKCS #7, 7 CRLs) | every name, URL and DN is in the demo world (`alcyone-orbital.example`, `flightops.example`); no address outside the documentation ranges; against the 132 certificates in this lab computer's stores and the certificates of a real lab run: **0** equal thumbprints, serials, key ids or public keys |
| Demo generator | `tools/dev/demo-site/New-MspkiWorldPki.ps1` makes keys in memory and writes public DER only; neither it nor the world, motion or build scripts read a store, AD, a CA or the network |
| Media, every committed version | frames of both versions of `discovery.mp4` and `discovery.gif`, the deleted PNG poster, the JPEG poster and `og-overview.png` show only demo-world names and the demo identity ("ALCYONE\ops-analyst"); metadata holds only the encoder tag |
| Live site | `index.html`, `app.js` and `scenarios.json` as served: commit `6f698a3`, demo world only |
| Developer snapshots (not committed) | carry the real session identity in welcome, error and running frames: M-2 |

## 6. Demo site and CI

| Check | Result |
|---|---|
| CSP | `<meta>` CSP `default-src 'self'; img-src 'self' data:; media-src 'self'; style-src 'self'; script-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'`; `referrer no-referrer`; no inline script or style; `app.js` builds the DOM from elements and text |
| Headers (live) | HTTPS enforced with HSTS; no `X-Frame-Options`, `frame-ancestors` or `nosniff` (Pages cannot set them; L-9) |
| No-JS fallback | the served page holds the intro, the four promises, both calls to action, all 10 scenario links in groups, a poster with alt text and a one-sentence `<noscript>`; no `@...@` placeholder left; version `0.1.0` and commit `6f698a3` stamped |
| Meta tags | only the public repository URL, the site URL, version and commit; nothing from the build machine |
| Honesty labels | banner on every route (`role="note"`), "Simulated" pill, How page, README caption: present. Link preview: **missing** (M-1) |
| Workflow permissions | top level `contents: read`; only the deploy job has `pages: write` and `id-token: write`; the repository default token is read-only and cannot approve pull requests; triggers `push` to `main` and `workflow_dispatch` only (no `pull_request_target`) |
| Action pins | all five actions pinned to a full SHA, and each SHA **is** the commit of its tag (resolved through the GitHub API); the action nested in `upload-pages-artifact` is pinned by SHA too |
| Pester | the recorded SHA-256 equals the hash of the package downloaded from the PowerShell Gallery today; the module's Authenticode signature is checked after extraction; the version is asserted |
| Secrets | none used; no repository secret or variable; `persist-credentials: false`; secret scanning and push protection on; 0 secret-like strings in the tree |
| Pages environment | deployments from `main` only |
| Last Pages run | built 10 scenarios on Windows PowerShell 5.1, 27 generator and site tests green, deployed |
| Other supply chain | runner images `windows-latest` / `ubuntu-latest`; the build runs only this repository's code; no package install besides the verified Pester. Hardening: L-9 |

## 7. Quality

### 7.1 Tests prove behaviour
An AST scan of the 987 `It` blocks (1,887 tests with their data rows) found none whose assertions are only existence or type checks and none
without an assertion. The fix-pass tests (`tests/ReviewFinal.Tests.ps1`, the F-01 case in `tests/GuiSummary.Tests.ps1`, the site tests)
assert exact wording, counts and order on crafted input. Gaps: M-5 (no download, forged chains), M-3 (no headline with a time), L-5 (media
skip), L-1 (malformed events); F-08 and F-30 are proven by frames, not by a test.

### 7.2 Flaky and slow tests
- Two full runs back to back: 1,887 passed both times (341 s and 336 s); no flake. The wall-clock budgets are the known risk (L-4).
- Slowest files: `Hygiene.Tests.ps1` 74 s (the two history scans take 27 s and 17 s and grow with every commit), `DemoGenerator.Tests.ps1`
  52 s, `Gui.Tests.ps1` 26 s.

### 7.3 Documentation against the product
- README and TESTING: M-4. DATA-MODEL and the site's How page: L-8.
- In-app help matches the window: the navigation tooltips name Ctrl+1 to Ctrl+9; the glossary holds the F-38 terms; "How is this scored?"
  opens the score explanation.
- The site's How page is accurate apart from L-8: the module is imported unchanged; an unanswered question stops the build
  (`tests/DemoGenerator.Tests.ps1`, run in CI before deploy); names use `.example` and addresses `192.0.2.0/24`.

## Runs

| Run | Result |
|---|---|
| Full suite at `6f698a3` (Pester 5.7.1, Windows PowerShell 5.1, `MSPKI_PRIVATE_NAMES_FILE` set, so the private-list history scan ran) | **1887 run, 1887 passed, 0 failed, 0 skipped** (341 s) |
| Second full run, straight after | **1887 passed, 0 failed** (336 s) |
| Probes (scratch, not committed) | P1 no download and P2 chain cases and P3 event shapes (17 tests); P4 HTTP attacker; P5 name-scan exceptions on planted repositories; history scan; demo PKI comparison; real-store sampler; headless summaries; 219 fresh frames |
| Lab (observation only, standard user, counts only) | HEAD and `84dadff`: exit 6, 84 findings, identical tallies |

## Ready for human testing?

**Yes, with conditions.** Nothing found puts a tester's environment at risk: the tool is read-only, sends no credentials to a host chosen by
unverified data, runs as a normal user on Windows PowerShell 5.1 with nothing installed, and the public repository and site hold no lab or
personal data. Every REVIEW-FINAL Blocker and High is fixed.

**Conditions before the test round starts:**
1. **H-1** fixed (grade the local chain, `Inferred` unless the chain verifies to a trusted root, relations only for verified links, with
   tests). If it cannot be fixed first, leave the away-from-the-office mode out of the round and tell the testers that its per-certificate
   verdict does not yet look at the chain.
2. **M-4** done for `docs/TESTING.md` at least: the window steps match the current window and include away from the office, Explain, Learn,
   the tour, the executive summary and a keyboard-only pass.
3. **M-3** fixed (one line and a test): the executive summary is what testers will hand to their managers.
4. REVIEW-FINAL's own gate: the owner's keyboard-focus session (**F-43**); real high contrast (F-44) may follow in the round if the owner
   accepts it in writing.

**Before any new public media or demo build:** M-2 (snapshot identity) and M-1 (preview label).

**Known issues the testers can be told about:** L-1 to L-3 and L-7 (local evidence wording on unusual input), and the open REVIEW-FINAL items
F-13, F-14/D-46, F-45, F-41, F-42 and D-47. M-5, L-4, L-5, L-6, L-8 and L-9 do not affect testers.

## Fix log

Each fix starts with a test that fails on the audited behaviour; the test then passes with the fix. The commit is the one that holds the
fix (a row is completed with its hash by the next commit).

| ID | Status | Commit | Test |
|---|---|---|---|
| H-1 | Fixed: away from the office the verdict follows the local chain. A signature that does not verify gives Fail / SIGNATURE_INVALID / High; a self-signed certificate or an untrusted root CHAIN_UNTRUSTED_ROOT; an expired CA certificate, a certificate not yet valid or a looping chain CHAIN_INVALID; an issuer missing locally CHAIN_PARTIAL; each counts in "need attention". Confidence is Confirmed only when every signature verifies to a trusted root and every CA certificate is in date, otherwise Inferred. The wording says "carries the template extension of an AD CS Enterprise CA" and "is normally written by". New diagnosis topic LOCAL_CERT_CHAIN (ranked causes, read-only checks, fixes, sources). The window's note for a certificate on this computer no longer says "that this PKI issued" | `a8a67d5` | `tests/LocalEvidence.Tests.ps1` "Away from the office: the verdict follows the local chain": 11 cases (genuine, forged, wrong issuer, RSA on an ECDSA CA, self-signed, root not trusted, expired issuer, not yet valid, loop, expired leaf, issuer missing), each asserting status, code, confidence, wording, the summary count and the links |
| M-5 | Fixed: an `issuedBy` link only from a verified signature (Confirmed) or an unchecked one (Inferred, source `LocalStore:SignatureUnchecked`), never from a failed one. A hygiene rule bans the Windows chain engine and download APIs (`X509Chain`, `.Verify()`, `Get-AuthenticodeSignature`, `SignedCms`, `CheckSignature`, `HttpClient` ...) in every code file, with a self-test; the local-evidence files and the signature check may call no network, directory or probe API; a loopback test (probe P1) proves 0 HTTP requests and no LDAP connection | `a8a67d5` | `tests/LocalEvidence.Tests.ps1` "never creates an issuedBy link from a signature that failed" and "makes no network request"; `tests/Hygiene.Tests.ps1` "Audit 4 M-5" and the `chain engine` pattern |
| M-3 | Fixed: `Get-MspkiGuiSummaryHeadline` removes "As of <when>: " by the exact time the window shows, or else up to the first colon that is not followed by a digit, and starts the rest with a capital. A headline without "As of" is left whole | `476a177` | `tests/GuiSummary.Tests.ps1` "starts with the whole headline of an earlier run, whatever colons its time holds" (six time shapes, with and without the time passed) and "leaves a headline without As of whole" |
| M-4 | Fixed: `docs/TESTING.md` rewritten for the current window, window first: start, the nine pages with their shortcuts, then 15 numbered steps that each say what to press and what to see (first run and Overview, tour, walkthrough, Findings, Discovery map, Timeline, Objects and PKI services, History and Compare, executive summary, Explain and Learn, themes and high contrast, command palette and keyboard only, cancel / close / open, away from the office, administrator run); "never run against a real AD CS" removed. README: the window section rewritten (page table, walkthrough, executive summary, Explain and tour, palette, themes, away from the office), `Add-Type` worded as "no Add-Type that compiles code (in-box assemblies only)", Status brought up to date | `431be63` | `tests/Docs.Tests.ps1`: the pages and Ctrl+1..9 read from `MainWindow.xaml` and the shortcut handler must appear as table rows in both documents; every feature has a step in TESTING; none of the old window's words; the Add-Type wording |
| M-2 | Fixed: before a run the window takes its identity from `Get-MspkiGuiSessionIdentity`, which in snapshot mode returns the demo world's (`ALCYONE\ops-analyst`, `alcyone-orbital.example`): the welcome note, the Environment panel and the error-state checks (F-25) all use it. Shown folder paths go through `Format-MspkiGuiShownPath` (in snapshot mode the profile folder becomes `%USERPROFILE%`, so a path cannot carry the user name). `Start-MspkiHealthCheckGui.ps1 -Snapshot` makes the window in snapshot mode before anything is drawn; a window made otherwise is redrawn when snapshots start. Every frame now records in `frames.csv` how many visible texts name this session (`SessionNames`, a count only) and warns when it is not 0 | `6887482` | `tests/Gui.Tests.ps1`: "in snapshot mode shows the demo identity, never this session's domain or user" (planted session domain, the real user name, a scanner self-test) and, in the snapshot test, `SessionNames` = 0 for every frame |
| M-1 | Fixed: `og:title`, `og:description`, `twitter:title` (and the alt texts) say "simulated company" / "all data is fictional". `og-overview.png` re-rendered from a fresh `expired-crl` snapshot with a visible "Simulated company - demo data" label in a band above the score card (`New-MspkiDemoMotion.ps1 -OgLabel`, `-OgOnly`); the new crop also keeps the status bar and the earlier-run info bar (a local folder) out of the image. Recorded in `docs/DEMO-SITE.md` | `96aea03` | `tests/DemoSite.Tests.ps1` "says in every link preview that the data is simulated" (seven tags of the built page, and the label in the generator) |
| L-1 | Fixed: the Lifecycle event id is read from the element text when `EventID` carries `Qualifiers`; a non-numeric id is 0 and a time that does not parse is empty (`TryParse`), so the record is kept. A record that still cannot be read is counted per log (`Unread`) and in the autoenrollment read; one record without a time no longer fails the autoenrollment read. The finding says "N event(s) read, K record(s) could not be read" | `59aa334` | `tests/Audit4.Lows.Tests.ps1` "L-1" (four cases) |
| L-2 | Fixed: an event 64 without `ObjId` becomes "Autoenrollment expiry warning (no certificate named)": a Low warning that says the event does not name the certificate, so the tool cannot tell which one or whether it is still in a store | `59aa334` | `tests/Audit4.Lows.Tests.ps1` "L-2" |
| L-3 | Fixed: when Lifecycle events exist but none says how the certificate was installed, the origin says "a Lifecycle event on this computer names it (action X) but does not say how it was installed" (Inferred) | `59aa334` | `tests/Audit4.Lows.Tests.ps1` "L-3" |
| L-6 | Fixed: a CEP address from `HKCU\Software\Microsoft\Cryptography\PolicyServers` (`Local:CEP:HKCU`, writable by the user) is registered as an `Unverified` lead (still probed, anonymously); Group Policy and HKLM entries stay `Authoritative` | `59aa334` | `tests/Audit4.Lows.Tests.ps1` "L-6" |
| L-7 | Fixed: discovery keeps why AD was not read (`Inventory.AdReadIssue`: `Unreachable` or `Refused`, from the error class of the Public Key Services read). The local-only summary and per-certificate notes, the window's tiles and its no-CA card say "refused this account ... ask the directory owner" instead of "could not be reached ... connect to the domain network" | `59aa334` | `tests/Audit4.Lows.Tests.ps1` "L-7" (engine, analyzer and window helpers) |
| L-4 | Fixed: every wall-clock budget (the 14 of the audit) goes through `Get-TestPerfBudget` (`tests/TestHelpers.ps1`): the budget is scaled by how fast the machine is when the tests run (a fixed CPU workload, median of three, against the idle dev VM's 132 ms; at least 1, at most 4; `MSPKI_PERF_FACTOR` multiplies it for a known slow runner). The palette search is the median of three runs (`Measure-TestMedian`). Every timed test carries the tag `Perf`, so `-TagFilter Perf` runs them in a pass of their own and `-ExcludeTagFilter Perf` leaves them out | `7d6fd1c` | `tests/TestQuality.Tests.ps1`: an AST scan that fails on any timed assertion with a bare budget (it named exactly the audit's 14 before the fix) and on a timed test without the `Perf` tag, with a self-test |
| L-5 | Fixed (the scan was right; the self-test was missing): planted repositories prove that host and address patterns read `.png`, `.gif` and `.mp4`, that an e-mail address in a `.jpg` is found, and that only the e-mail pattern skips `.png` and `.gif`. A mutation check (the media exclusion widened to every pattern) makes three of the six cases fail | `7d6fd1c` | `tests/Hygiene.Tests.ps1` "reads media for host names and addresses; only the e-mail pattern skips .png, .gif and .mp4" (six cases) |
| L-8 | Fixed: `docs/DATA-MODEL.md` describes LocalCertificate away from the office (CurrentUser and LocalMachine, the template extension, the local chain's CA certificates), the `issuedBy` sources `LocalStore:SignatureVerified` / `LocalStore:SignatureUnchecked` and `Inventory.AdRead` / `AdReadIssue`. The demo site's How page names every replaced input (certificate stores, event logs, enrollment policy and services, account lookups) | `7d6fd1c` | `tests/Docs.Tests.ps1` "DATA-MODEL and the demo site's How page ..." (the How page is checked against `tools/dev/demo-site/Boundary.psd1`) |
| L-9 | Repository side fixed: `.github/dependabot.yml` (weekly GitHub Actions version updates; the workflow never runs on a pull request). `docs/DEMO-SITE.md` §9 records the Pages header limit (no `X-Frame-Options`, `frame-ancestors` or `nosniff`; harmless for a stateless demo) and the settings only the owner can change. **Owner:** protect `main` (no force push, no deletion), allow select actions and require full-SHA pins, turn on Dependabot alerts and security updates | `d6b5131` | `tests/Docs.Tests.ps1` "Repository and Pages hardening that lives in the repository" |
| F-43 (REVIEW-FINAL) | Prepared for the owner: `docs/TESTING.md` "For the project owner: the keyboard-focus check" (about 15 minutes): example data only (`tests\fixtures\demo-results.json`, so screenshots may be shared), what the focus outline looks like, 15 numbered key presses with what to see and where to take a screenshot, light and dark. The session itself is still the owner's | `57edac0` | `tests/Docs.Tests.ps1` "The owner's keyboard-focus checklist" |

**Full-suite runs after the fix pass (2026-11-29).** Run 1: 1,943 tests, 1,940 passed, 3 failed, all wall-clock checks, under heavy memory
pressure (807 s against the audit's 341 s): the Overview map's 99th-percentile slice (93 ms), the Timeline page switch (218 ms) and the
timeline model (766 ms). The model check was a bare budget the L-4 scan missed (its variable did not name a time); it now goes through
`Get-TestPerfBudget` with the `Perf` tag. Run 2 did not happen: Claude Code stopped the background run because the computer was critically
low on memory. **Both full runs are still to be done on an idle machine** (`Invoke-Pester -Path tests`; with `-ExcludeTagFilter Perf` first if
the machine is busy, then `-TagFilter Perf` on its own).
