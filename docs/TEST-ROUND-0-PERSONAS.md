# Test round 0: persona review of the evidence (2026-11-29)

Nobody was available for test round 1 yet, so four reviewers were role-played, one at a time, from the **evidence of test round 0 only**:
the screenshots and OCR text of the real window, the run's findings, the executive summary (printed to PDF) and the private accuracy table
(see [TEST-ROUND-0-AUTOMATED.md](TEST-ROUND-0-AUTOMATED.md)). Version under test: **v0.1.0-test1**, real lab, standard user, not elevated.
No product code was changed.

This page is sanitised: real names are replaced by roles (**root CA**, **issuing CA**, **root CA host**, **issuing CA host**, **NDES host**,
**this computer**, **the domain**). Screen text is quoted exactly otherwise.

What the run saw, in one line: 84 findings, 6 warnings, 0 fails; both CAs refused this account (`0x800706BA`); the score ring says
**92, Healthy, Partial score**. Ground truth adds: the NDES host answers HTTP 500 to every SCEP request (SCEP is broken), the issuing CA's
CRLs are in AD but were not checked, and Web Enrollment on the root CA host is unusable (403 on HTTP, HTTPS handshake closed).

## Scores

| Persona | Looks | Ease | Usefulness | Weekly? | The one thing they would change |
|---|---|---|---|---|---|
| PKI administrator | 4 | 4 | 3 | Maybe | Never show **Healthy** when both CAs were not read and a service is failing; make NDES HTTP 500 a warning in "What to do next" |
| Generalist sysadmin | 5 | 3 | 3 | Maybe | Give each action a plain verdict: **act now / accept if deliberate / ask the PKI owner**, with who does it |
| Security reviewer | 4 | 4 | 2 | No (yes as hygiene) | Replace "Enrollment security 100, All checks passed" with what was and was not assessed |
| Manager | 4 | 4 | 2 | No (monthly) | One page: a verdict that matches the coverage, three actions in business words, an owner for each |
| **Average** | **4.25** | **3.75** | **2.5** | | |

## 1. PKI administrator

*Knows the right answer; asks: are the findings right, deep enough and trustworthy? Would I act on the walkthroughs?*

**First impression.** The window is clean and calm, and the walkthrough is the best part: cause ranked, "Why this run points to it", a
copy-the-check button with a real read-only command (`certutil -viewstore -enterprise NTAuth`). Five of six warnings match what I know
about the lab, the "could not check" findings are honest, and there is no false Fail. Then the details start to cost trust.

| # | Severity | What I saw (screen text) | Why it is a problem |
|---|---|---|---|
| P1 | **High** | NDES card: "Something names this service, but it did not answer this run." Badge "Named, not confirmed". Finding: "NDES host … (ProbableCandidate) accepts connections but did not answer as a SCEP service." Status **Information** | The NDES host answers **HTTP 500** to GetCACaps and GetCACert. It *did* answer: it answered with a server error. The RA templates, the service account's SPN and the path (500, not 404) prove it is NDES. SCEP is broken and the tool files it under Information, out of "What to do next" and out of the summary (B-3). |
| P2 | **High** | Overview map, column "Addresses the CAs publish": six "CEP · Kerberos / certificate / user name" and "CES · …" nodes under each CA, "CEP over HTTPS · *root CA host*"; served by "*issuing CA host* · Web host". Tile: "16 Published addresses" | My CAs publish **no** CEP or CES address. These are the 12 constructed guesses that finding 38 itself says "did not answer as a working service; 0 answered". And the issuing CA host has no web server at all (finding 73: "No web server answered at all"), yet the map calls it "Web host". The map states two things that are false about my PKI. **New.** |
| P3 | Medium | Headline: "2 CAs could not be read (*root CA*, *issuing CA*), so their CRLs and certificates were not checked." | The Timeline shows the root CA's base and delta CRL checked and "Healthy", and the chain findings say "Chain of *issuing CA* is complete and every signature verifies". The headline contradicts the window. Meanwhile the issuing CA's CRLs **are** in AD and were not read ("Could not check · CRLs not read", B-4). **New wording issue, plus B-4.** |
| P4 | Medium | NTAuth walkthrough: "Most likely · Observed in this run — 1. The CA certificate was renewed with a new key." Why: "the CA lists this generation as a historical one of its own signing certificates" | The CA was **not read** in this run, so "the CA lists" cannot be what was observed (the source must be the AD enrollment object). Both generations show "CA certificate V0.0", which is the mark of a reinstall, not a renewal (a renewal raises the index). Cause 2 ("rebuilt or reinstalled with the same name") is the true one in this lab. An "Observed" badge on the wrong cause is what makes me distrust every other "Observed". **New.** |
| P5 | Medium | Band "Healthy", ring 92, beside "Partial score" | Both CAs unread and NDES failing; "Partial score" is a small purple chip, "Healthy" is the big green word (B-5). |
| P6 | Low | "Web Enrollment (/certsrv/) answers on *root CA host*." (Information) | It answers 403, and HTTPS on that host closes every handshake: Web Enrollment is unusable (B-6). |
| P7 | Low | Findings 23 and 25 both read "Chain of *issuing CA* is complete and every signature verifies." | Two identical lines; it does not say which generation each one is. **New.** |
| P8 | Low | Timeline footer "2 CRLs · 3 CAs" | The forest has 2 CAs; 3 is the number of CA certificates (B-15). |
| P9 | Low | Map search "ndes": "19 of 19 objects · nothing matches the search" | The one failing service is not on the map at all. (TEST-ROUND-0-AUTOMATED says the search "shows the matches"; the OCR text of both the light and dark runs says nothing matches.) **New.** |

**Would I act on the walkthroughs?** On four of six warnings, yes: LDAP-only AIA/CDP, the unnamed Online Responder, the closed TLS handshake
and the dead SAN alias have the right top cause and a read-only check. On the NTAuth one I would act, but on cause 2, not on the one the tool
marks "Observed". On the CA access finding ("Certificate Service DCOM Access … does not contain Authenticated Users … [Most likely]") the
advice is plausible and the check is read-only; it is unconfirmed, and the tool says so ("Inferred"). I would not act on anything NDES,
because the tool does not say it is broken.

**Depth.** Good for AD-side data (containers, NTAuth, chain, publication). Thin whenever the CA cannot be read, which for a standard user is
the normal case in a hardened estate: no CA flags, no CRL of the issuing CA, no NDES evidence from the CA database. The tool is honest
about that, but it should then read what *is* readable (the CRL objects in AD, B-4).

**Scores:** Looks 4, Ease 4, Usefulness 3. **Weekly?** Maybe: after changes, and only run as an account that can read the CAs.
**One change:** never say Healthy while both CAs are unread and a service fails; raise NDES HTTP 500 as a warning.

## 2. Generalist system administrator

*Runs it without PKI knowledge; asks: can I follow it without help? Where do I get lost?*

**First impression.** It opens on an **empty grey page** with only "Ready. Press Run to start a health check, or open an earlier
results.json." in the status bar (B-2). After the run it looks very professional, and the "New here?" tour helps. The ring, the green bars
and "What to do next" are clear at a glance. I get lost as soon as I try to decide whether to do anything.

| # | Severity | What I saw (screen text) | Where I got lost |
|---|---|---|---|
| G1 | Medium | Ring "92 · Healthy"; same screen "5 actions need attention"; status bar "Finished: Needs review" | Is it healthy or does it need attention? Three answers on one screen. |
| G2 | Medium | Action 1: "Revocation and CA certificate data is published only over LDAP" — "Most common: It is a deliberate or inherited choice: an Enterprise CA can serve a domain-only audience with LDAP alone, and nobody added an HTTP location." | The headline calls this "Most urgent", and the first cause says it may be on purpose. Do I fix it, leave it, or ask someone? Nothing says "if all your clients are domain members, you can accept this". |
| G3 | Medium | "DCOM reported "RPC server unavailable", error 0x800706BA, but it answered within 20 ms on TCP 135" and "the local group "Certificate Service DCOM Access" on the CA host" | Error codes, DCOM and port numbers in the first sentence. The plain point ("the CA refused your account; ask the CA owner to check one group") is in there but buried. |
| G4 | Medium | "Named, not confirmed", "Something answers (not confirmed)", "(ProbableCandidate)", "Referenced", "Inferred", "Unknown" | Six ways to say "not sure", one of them an internal code name. Which ones should worry me? |
| G5 | Low | Details of the first Findings row ("Using domain controller …"): "Checked layers — DNS: Not tested — TCP: Not tested — TLS: Not tested — HTTP: Not tested — Redirect: Not tested — Content: Not tested — Chain: Not tested · Discovery: Pass"; "Status: Information · Status code: OK" | Seven "Not tested" lines on a finding that is fine look like seven failures. "Information" and "OK" for the same thing. |
| G6 | Low | Findings opens with "Warning 6 · Could not check 3 · Skipped 2 · Information 45 · Pass 24 · Not applicable 4" all shown | 84 rows; the 6 that matter are mixed with 45 information rows. |
| G7 | Low | Explain mode on the Overview: nothing is underlined (B-10) | The words I needed explained (LDAP, NTAuth, AIA container, Online Responder) were not decorated. Learn is good once found ("No term or concept matches the search", "Clear the search"), but search "CRL" puts "Certification authority" first (B-14). |
| G8 | Low | "How the score works … Select anywhere else to close this." | Esc does not close it (B-7). |

**Could I follow "What to do about it"?** I could copy the checks and run them, and they are clearly read-only. I could not tell who
should make the fix, or whether the fix is worth doing. The walkthrough is written for someone who already knows what AIA and NTAuth are.

**Scores:** Looks 5, Ease 3, Usefulness 3. **Weekly?** Maybe, if it told me plainly when nothing needs doing.
**One change:** a plain verdict per action (act now / accept if deliberate / ask the PKI owner) and who owns it.

## 3. Security reviewer

*Thinks about what a tool may and may not do; asks: are template and CA security findings credible? Are false positives or negatives
dangerous? Is it really read-only and quiet?*

**Read-only and quiet: credible.** "Read-only" badge in the title bar; run options say "NDES admin probe off"; copy buttons only copy
(no process started); opening an earlier run changed no file; the executive summary footer says "The tool only reads: it changed nothing
in Active Directory, on a CA or on any server." Nothing on screen contradicts it. What the window cannot show me: the traffic itself, and
what our monitoring will make of 13 runs of DCOM refusals and LDAP reads in one afternoon.

| # | Severity | What I saw (screen text) | Why it is dangerous |
|---|---|---|---|
| S1 | **High** | "By area: Enrollment security 100" and in the summary "Enrollment security 100 All checks passed"; finding "Reviewed 43 template(s) (24 published): 0 review finding(s)." | The evidence (not the screen) says "Patterns evaluated: ESC1, ESC2, ESC3, ESC4, ESC9, ESC13". CA-side settings (subject-name flags, CA permissions, request encryption, disabled extensions) need the CA, which **was not read**. "All checks passed" on a run that could not read either CA is a **dangerous false reassurance** that an auditor would copy into a report. **New.** |
| S2 | **High** | NDES: "Named, not confirmed", Information | A failing SCEP service on an RA with enrollment-agent rights is both an outage and an attack-surface question (who holds the RA certificates?). Under Information it drops out of every list I would export (B-3). |
| S3 | Medium | "Enroll on the NDES RA template(s) …ServerEnrollmentAgent, …CEPEncryption, CEPEncryption, EnrollmentAgentOffline: 2 account(s) besides the default admin groups" (Information) | Enrollment-agent templates are high-value. The finding is right to report who can enroll, but it does not say whether those 2 accounts are expected (the NDES service account and RA user) or names them on the card. |
| S4 | Medium | "Web Enrollment (/certsrv/) answers on *root CA host*." | I need to know whether the relay exposure (ESC8) was assessed. It was not applicable here (HTTP returns 403, HTTPS is broken), but the screen does not say "relay exposure: not reachable", it says "answers". |
| S5 | Low | Two "Could not check" CA findings name a group and COM permissions as the likely cause | Good: it does not over-claim ("Inferred"), and the checks are read-only. |

**False positives:** none seen (0 Fail; 6 of 6 warnings true). **False negatives:** NDES failure, issuing-CA CRLs, unusable Web Enrollment,
and (by construction) every CA-side control. A false negative on the security area is the worse error, because "100" is what gets quoted.
**Credibility of the template review:** not verifiable from this evidence (the lab facts hold no template-permission inventory); "0 review
findings" needs a human cross-check (see the last section).

**Scores:** Looks 4, Ease 4, Usefulness 2. **Weekly?** No as a security tool; yes as hygiene if coverage is explicit.
**One change:** say what was assessed: "Templates: 6 patterns checked, 0 found · CA settings: not read (needs CA access)".

## 4. Manager

*Reads only the executive summary; asks: does one page tell me what I need to decide, in one minute?*

**What I take away in 60 seconds:** "92, Healthy". Then "5 actions need attention" and "2 CAs could not be read". Then three actions in
words I do not know. My decision would be **"nothing to do"**, which is wrong: a certificate service for devices is broken today and the
two most important servers were not examined.

| # | Severity | What I saw (summary text) | Problem |
|---|---|---|---|
| M1 | **High** | Green "Healthy" chip, "92 out of 100", next to "Partial score. 5 checks could not run, so the score covers only what was checked." | The decision word is green. The caveat is grey body text. A manager stops at the green word (B-5). |
| M2 | **High** | Nothing about NDES anywhere on the page | The one item with a business impact (phones and network devices cannot get certificates) is missing (B-3). |
| M3 | Medium | "Most urgent: Revocation and CA certificate data is published only over LDAP." and "Most common: It is a deliberate or inherited choice …" | Jargon, and the "most urgent" item may be no problem at all. No impact ("who is affected?"), no owner, no effort. |
| M4 | Medium | "Could not read the CA … (0x800706BA: the RPC server is unavailable)." "… not reliable without Microsoft Graph." | Error codes and product names in the "did not check" list; it should say "the CAs refused this account: ask the CA owner to rerun it with read access". |
| M5 | Low | Printed: **2 pages** (page 2 is the "did not check" list and the footer) | J6 promises one printable page. |
| M6 | Low | "6 warnings. 2 discovery methods could not read their source (see Discovery coverage)." | "Discovery coverage" is a window section the reader of a printed page cannot see. Three count vocabularies (warnings, checks, discovery methods) in one box. |
| M7 | Polish | "Score over time … from 92 to 92" | Fine, but two runs on the same afternoon are not a trend; say "first runs, no trend yet". |

What works: the honest footer ("it is not a certification", "Causes are probable, never proven"), "As of <date>", the "What this run did not
check" section, and the plain area list.

**Scores:** Looks 4, Ease 4, Usefulness 2. **Weekly?** No; monthly with a trend, if the verdict matches the coverage.
**One change:** a verdict that cannot be green while coverage is partial, and three actions in business words, each with an owner.

## Top 10 issues across all personas (ranked by impact on trust and adoption)

| Rank | Issue | Personas | Sev. | Id |
|---|---|---|---|---|
| 1 | **"Healthy" verdict on partial coverage**: green "Healthy 92" while both CAs were not read and NDES fails; "Partial score" is a small chip. Repeated in the executive summary, where it is the only thing a manager reads. | all | High | B-5 |
| 2 | **NDES HTTP 500 not raised**: "Named, not confirmed" / "did not answer this run" for a host that answers 500 to every SCEP request; absent from "What to do next", the summary and the map. | PKI, Sec, Mgr | High | B-3 (+P9) |
| 3 | **"Enrollment security 100 / All checks passed"** with both CAs unread; only 6 template patterns evaluated, CA-side controls not assessed, and the screen does not say so. | Sec, Mgr | High | new |
| 4 | **Map presents guesses as facts**: 12 constructed CEP/CES URLs under "Addresses the CAs publish", "16 Published addresses", and a host with no web server labelled "Web host". | PKI, Gen | High | new |
| 5 | **Headline contradicts the window**: "so their CRLs and certificates were not checked" while root CRLs and both chains were checked; the issuing CA's CRLs, readable in AD, were not. | PKI, Mgr | Medium | B-4 + new |
| 6 | **"Observed in this run" on the wrong cause**: NTAuth walkthrough says "the CA lists this generation" when the CA was not read; both generations are V0.0 (reinstall), so cause 2 fits. | PKI | Medium | new |
| 7 | **No "do I need to act?" verdict or owner per action**: the "most urgent" action's first cause is "a deliberate or inherited choice". | Gen, Mgr | Medium | new |
| 8 | **Raw internals on screen**: `0x800706BA`, "DCOM", "TCP 135", "(ProbableCandidate)", "Status code OK", seven "Not tested" layers on a fine finding, six different "not sure" labels. | Gen, Mgr | Medium | new (B-11 similar) |
| 9 | **Page content invisible to assistive technology**: screen-reader users cannot read a finding; a procurement blocker in many companies. | (adoption) | High | A-1 |
| 10 | **First impression**: blank Overview at start; Findings opens on all 84 rows with 45 Information rows at equal weight; Explain underlines nothing on the Overview. | Gen | Medium | B-2, B-10 |

Next in line: Web Enrollment "answers" for 403 (B-6), duplicate chain lines (P7), "3 CAs" (B-15), Esc on the score note (B-7), 2-page
summary (M5).

## TEST-ROUND-1 exit criteria, judged today

| Criterion | Today | Why |
|---|---|---|
| No Blocker and no High open | **Fail** | High open: A-1, B-3, and from this review ranks 1 (B-5 raised to High from a manager's and security reviewer's view), 3 and 4. No Blocker: nothing changes anything, and nothing calls an expired CA healthy. |
| Average ease score 4 or higher | **Fail (3.75)** | The generalist's 3 pulls it down (blank start, jargon, no verdict per action). Personas are an estimate, not a substitute. |
| High-contrast check (F-44) done by a tester | **Fail** | Not done; synthetic keys could not switch the theme. Needs a human. |
| Every reported false positive explained or fixed | **At risk** | No false Fail. But a PKI admin would report the map's 12 CEP/CES "published" addresses and the "Web host" with no web server as false; they are neither explained on screen nor fixed. |

## What human testers should focus on

Automation and role-play cannot judge these:

1. **Truth on your own estate.** Different shapes from this lab: HTTP CDPs, OCSP in use, CES/CEP in use, several forests, an offline root,
   renewed (not reinstalled) CAs, a CA your account *can* read. Every false alarm and every miss you know of is the most valuable report.
2. **Template security, cross-checked.** If you have an independent assessment of your templates (a recent audit or another tool's output on
   your own estate), compare it with "Reviewed … 0 review finding(s)" and with what is *not* covered. A missed risky template is a High.
3. **Whether "Healthy" feels honest** to you after reading the whole Overview, and whether a manager reading only the summary decides the
   right thing. Sit with the manager for step 9 and ask what they would do next.
4. **Quiet in practice.** Ask your security team what their monitoring saw on the run day (LDAP queries, DCOM refusals on the CA hosts, web
   probes). Only they can see it.
5. **Accessibility.** F-44 high contrast (step 11.2), a screen reader on one finding (A-1 means it will likely fail), and whether the focus
   outline is visible at every Tab stop inside pages.
6. **Mouse and touch**: wheel zoom and drag on the map, hover in Explain mode, column sort, status chips, Tree view, related-object path
   and Back.
7. **Places and rights**: step 14 on a laptop away from the office, step 15 as an administrator (does the CA become readable and do the
   issuing CA's CRLs and NDES evidence appear?).
8. **Time to the first useful insight** and whether you would come back: "Would you use this weekly?" is the adoption question; tell us
   what would make the answer yes.
