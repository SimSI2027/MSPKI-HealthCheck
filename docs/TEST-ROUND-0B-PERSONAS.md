# Test round 0B: persona review of the new evidence (2026-11-29)

The four reviewers of [the round 0 persona review](TEST-ROUND-0-PERSONAS.md) were role-played again, one at a time, from the **evidence of
test round 0B only** ([TEST-ROUND-0B-AUTOMATED.md](TEST-ROUND-0B-AUTOMATED.md)): screenshots and OCR text of the real window, the run's
results, the executive summary printed to PDF, the step log and the private accuracy table. Build under test: `main` at 6afd086 (after batches
1 and 2), real lab, standard user, not elevated. Review only: no product code was changed.

This page is sanitised: real names are replaced by roles (**root CA**, **issuing CA**, **root CA host**, **issuing CA host**, **NDES host**,
**this computer**, **the domain**). Screen text is quoted exactly otherwise.

What the run saw, in one line: 89 findings, **1 Fail** (NDES), 7 warnings, both CAs refused this account; the ring says **86, Needs
attention, Partial score, 13 of 19 checks ran**. Ground truth (re-observed today, read-only): NDES answers HTTP 500 to SCEP, Web Enrollment on
the root CA host is unusable, the Online Responder answers HTTP 500, and the issuing CA's delta CRL is about 32 hours past its scheduled
next publication.

**Caveat.** Personas are an estimate by the same reviewer as round 0, not real testers. They can show whether round 0's complaints were
answered; they cannot replace test round 1.

## Scores: round 0 to round 0B

| Persona | Looks | Ease | Usefulness | Weekly? | The one thing they would change now |
|---|---|---|---|---|---|
| PKI administrator | 4 → **4** | 4 → **4** | 3 → **4** | Maybe → **Yes, likely** | One CRL freshness rule: an overdue publication must reach the findings, the map and "What to do next" |
| Generalist sysadmin | 5 → **5** | 3 → **4** | 3 → **4** | Maybe → **Probably** | Show the whole verdict reason, and make Explain work on the Overview |
| Security reviewer | 4 → **4** | 4 → **4** | 2 → **3** | No → **Yes, as hygiene** | Never show a number for an area or a run that was not fully checked, anywhere (History too) |
| Manager | 4 → **4** | 4 → **4** | 2 → **4** | No → **Monthly** | Counts that agree, one page, and who acts on each action |
| **Average** | 4.25 → **4.25** | 3.75 → **4.0** | 2.5 → **3.75** | | |

Usefulness rose most (+1.25): the tool now says the one thing that is broken (NDES), puts it first, and tells each reader whether to act.
Ease reached 4.0 because the generalist's three blockers (blank start, error codes first, no verdict) are gone. Looks did not move: it was
already good, and the remaining layout faults (cut-off reasons, a second printed page) cancel the small gains.

## 1. PKI administrator

*Knows the right answer; asks: are the findings right, deep enough and trustworthy? Would I act on the walkthroughs?*

**First impression.** This is the run I wanted in round 0. "NDES answers every SCEP request with a server error" is first, red and "Act now";
the headline is true ("Their CRLs and their CA certificates were checked where they publish them; their own settings were not."); 8 of 8
warnings and failures are true, with no false alarm. The NTAuth walkthrough now marks the reinstall as the observed cause, which is what
happened in this lab. One thing still costs trust, and it is about revocation, the area I care about most.

**Round 0 issues:** P1 NDES as Information, **fixed** (Fail, "Act now", red on the map and the services page). P2 guessed CEP/CES addresses
as published, **fixed** ("Candidates (not confirmed) · 12 guessed CEP/CES addresses · none ans…", tile "12 guessed addresses not counted";
no "Web host" for the issuing CA host). P3 headline, **fixed**. P4 "Observed" on the wrong NTAuth cause, **fixed** ("both generations carry
the same CA version … this fits a CA that was rebuilt or reinstalled"). P5 "Healthy", **fixed**. P6 Web Enrollment "answers", **fixed**
("installed on *root CA host* but not usable"). P7 two identical chain lines, **fixed** ("certificate valid to 2028-07-20, current
generation" / "valid to 2028-07-09, older generation"). P8 "3 CAs", **fixed** ("4 CRLs · 2 CAs"). P9 map search, **fixed** ("2 match the
search").

| # | Severity | What I saw (screen text) | Why it is a problem |
|---|---|---|---|
| PB1 | **Medium** | Timeline: "Delta CRL · CRL 0x15 · signed by generation V0.0 · New CRL overdue · next update in 5…", details "Next publish 28 Nov 2026, 14:01 UTC". Findings: "delta CRL of *issuing CA* at ldap:///… : 59.6% of its lifetime used, 135.7 h left." **Pass**. Map: the node is green. Overview, actions and summary: nothing | The issuing CA has not published a delta CRL since 21 Nov and missed its schedule by about 32 hours. That is the earliest sign of a CA that has stopped, or cannot write to AD, and it turns into a revocation outage when the CRL expires on 5 Dec. The tool knows (the Timeline says so) and then grades it Pass everywhere I would look first. **N-1** |
| PB2 | Low | F0037 and F0038 both read "The location returns a delta CRL from CN=*issuing CA*, …"; F0042 and F0043 both "… 59.6% of its lifetime used, 135.7 h left."; the Timeline shows two identical rows "Active Directory (LDAP) · *issuing CA* · CRL 0x15 · until 5 Dec 14:11" | One AD object counted twice, because the CA names it by two URL forms (with and without the attribute part). It looks like two copies; it is one. **New (PR-4)** |
| PB3 | Low | "An OCSP responder (Online Responder) answers on *root CA host*, but no certificate or CA names it: no client will ever ask it." Service card: "Something answers (not confirmed)" beside "HTTP 500 on the standard path" | HTTP 500 is a failing responder, not one that "answers". The warning is right; the verb is wrong. **Open since round 0** |
| PB4 | Low | Findings list: the "Failing" NDES row and the Web Enrollment "Warning" row have an **empty Severity column**, while three Low warnings show "Low" | Sorting or filtering by severity puts the one failure below the Low items. **New (PR-5)** |
| PB5 | Low | NTAuth cause 1: "… This is not a renewal: the CA itself does not list that certificate." The finding's note: "A generation in NTAuth only is usually an older CA certificate that was renewed" | The CA was **not read** in this run; what does not list it is the AD Enrollment Services object. And the note argues for the renewal the evidence rules out. Small, but it is the kind of sentence that made me doubt "Observed" in round 0. **New (PR-7)** |
| PB6 | Polish | Map column "Addresses the CAs publish" holds "NDES / SCEP · NDES on *NDES host*" | No CA publishes an NDES address; it was found from template permissions and an SPN. **New (PR-8)** |

**Would I act on the walkthroughs?** Yes on all eight. NDES: the six parts are there, "Most common: 1. The SCEP application pool identity
(the NDES service account) cannot read the private key of one…" is the classic cause, and the text is honest that "only the NDES server itself
can tell which one it is". NTAuth: now on the right cause. I would add my own action for the overdue CRL, which the tool does not suggest.

**Depth.** Better than round 0: both CAs' CRLs are read from AD, both chains and every generation are checked. Still thin on the CA side for
a standard user, and the tool says so in every area ("CA settings not read (the CA hosts turned down this account)").

**Questionnaire.** Looks 4, Ease 4, Usefulness 4. **Weekly?** Yes, likely: a weekly sweep as a standard user is useful now, and catching a CA
that stopped publishing is exactly what a weekly check is for, once PB1 is fixed. **One change:** one freshness rule for every view: an
overdue publication is a Warning in the findings, on the map and in "What to do next".

## 2. Generalist system administrator

*Runs it without PKI knowledge; asks: can I follow it without help? Where do I get lost?*

**First impression.** It now opens on a welcome card, "Check the health of your certificate services", with "Run health check" and "Open an
earlier results.json", and three plain sentences on what it does and "What it never does". After the run the answer is on one line:
"Needs attention", "Finished: Action needed", "7 actions need attention". Each action has a coloured verdict: **Act now**, **Accept and
document**, **Ask the PKI owner**, **Plan a fix**. That is what I asked for. The CA refusal is plain now: "The CA host … turned down this
account's request to read the CA … This is most likely a permission on the CA host for the account running the tool (the CA owner can check
it), not a network or CA outage."

**Round 0 issues:** G1 three answers on one screen, **fixed**. G2 no verdict, **fixed**. G3 error codes first, **fixed** (the codes are now
in the evidence only). G4 six "not sure" labels, **better** (Confirmed, Referenced, Inferred, Unknown; "(ProbableCandidate)" is off the main
text). G5 seven "Not tested" layers, **fixed** (only tested layers show: "Content: Pass", "Chain: Pass"). G6 the 6 that matter buried,
**better** (the list starts with Failing, then the 7 warnings). G7 Explain, **still broken on the Overview** (Learn now ranks "CRL" first).
G8 Esc on the score note, **fixed** ("Press Esc or select anywhere else to close this.").

| # | Severity | What I saw (screen text) | Where I got lost |
|---|---|---|---|
| GB1 | **Medium** | Overview: "13 of 19 checks ran." Summary: "Partial score. 4 checks could not run". History: "1 failure · 7 warnings · 4 not checked". Overview: "2 discovery methods could not read their source (see Discovery coverage)." | 19 − 13 is 6, not 4. Three numbers for "what was not checked", and a fourth vocabulary ("discovery methods"). I cannot tell which one to believe. **New (PR-1)** |
| GB2 | Low | Explain on, Overview: "7 actions need attention. Most urgent: NDES answers every SCEP request …" with nothing underlined; Tab reaches no term | NDES, SCEP, CRL, NTAuth, AIA are exactly the words I need explained, and they are all on this page. It works on the Findings page. **R-B10** |
| GB3 | Low | Action rows at the default window size: "It is failing now: phones and network devices cannot…", "Fine when every client is a domain m…", "Only the PKI owner knows w…", "Nothing is failing yet: fix it in a planne…" | The verdict chip is whole, but the reason that tells me *whether* I need to act is cut off. I have to open each action or print the summary to read it. **New (PR-3)** |
| GB4 | Low | PKI services: "0 of 6 service types confirmed in this run • 3 with findings that need attention." and, lower down, NDES "Found in this run, failing" | Found, failing and "0 confirmed" on one page. I read "confirmed" as "found". **New (PR-6)** |
| GB5 | Polish | Blue "Observed" chips on actions 3 and 5, next to "Ask the PKI owner" and "Plan a fix" | Nothing on the Overview says what "Observed" means (Learn has it, and Explain would, if GB2 worked). I first read it as "someone is already watching it". |
| GB6 | Polish | Findings Status column: "Could not che" | Cut off (**N-5**). |

**Could I follow "What to do about it"?** Yes, for deciding: the verdict and its reason tell me whether to act, accept or hand it on, and
"Ask the PKI owner" tells me who. For doing the fix I still need the PKI owner: the walkthroughs assume you know what AIA and NTAuth are,
which is fine as long as the verdict says who owns it.

**Questionnaire.** Looks 5, Ease 4, Usefulness 4. **Weekly?** Probably: it now says plainly what needs doing and what can be accepted.
**One change:** show the whole verdict reason on the Overview, and make Explain underline the words there.

## 3. Security reviewer

*Thinks about what a tool may and may not do; asks: are template and CA security findings credible? Are false positives or negatives
dangerous? Is it really read-only and quiet?*

**Read-only and quiet: still credible.** "Read-only" badge; "NDES admin probe off" in the run options; the welcome card's "What it never
does"; copy buttons only copy; opening an earlier run changed no file; the NDES evidence says "Admin page: not requested … opt-in". The summary
footer still says "The tool only reads: it changed nothing in Active Directory, on a CA or on any server." What I cannot see from here: the
traffic, and what monitoring made of 15 runs of DCOM refusals in one afternoon.

**Round 0 issues:** S1 "Enrollment security 100 / All checks passed", **fixed on the Overview and in the summary**: "Enrollment security ·
partial · No problems found in what was checked (1 of 2 checks) · Not checked: the CAs' own template lists not read", and the summary ends
with "Not covered by this tool: CA-side settings (ESC6, ESC7, ESC11, ESC16) AD object permissions (ESC5)". That is the honest statement I
asked for. S2 NDES under Information, **fixed**. S4 Web Enrollment, **mostly fixed**: "Installed, not usable … nobody can use it from here",
and the card explains that "on plain HTTP with Windows sign-in it is an NTLM relay target (ESC8)". S5 still good.

| # | Severity | What I saw (screen text) | Why it matters |
|---|---|---|---|
| SB1 | **Medium** | History, What changed: "Enrollment security 100 → 100 same", "Directory 100 → 100 same" | The Overview says "partial" for both areas and the score note promises "an area that was not fully checked never shows 100". History brings the "100" back, and History is what gets screenshotted for a trend. **New (PR-2)** |
| SB2 | Low | History list: a purple **100** beside "Did not finish · 3 not checked" (twice); the score line peaks there; the summary's "Score over time" line has the same bump | A run that did not finish scores higher than every finished one. Same false reassurance, smaller. **N-2** |
| SB3 | Medium | "Enroll on the NDES RA template(s) …ServerEnrollmentAgent, …ServerCEPEncryption, CEPEncryption, EnrollmentAgentOffline: 2 account(s) besides the default admin groups; 1 host name(s) found from them." (Information) | Unchanged from round 0 (S3): it counts the accounts that can enroll for enrollment-agent certificates, but neither names them on the card nor says whether they are the expected NDES service account and RA user. |
| SB4 | Low | Printed summary: page 2 holds only "Not covered by this tool · CA-side settings (ESC6, ESC7, ESC11, ESC16) AD object permissions (ESC5)" and the footer | The one line an auditor most needs is the one that falls off page 1. **N-3** |

**False positives:** none (8 of 8 true). **False negatives:** one, the overdue delta CRL (PB1); not a security control, but an availability
risk. CA-side controls are still unassessed for a standard user, and **the screen now says so**, which is what matters for my report.
**Template review:** still not verifiable from this evidence (the lab facts hold no template-permission inventory); "Reviewed 43 template(s)
(24 published): 0 review finding(s)" needs a human cross-check.

**Questionnaire.** Looks 4, Ease 4, Usefulness 3. **Weekly?** Yes, as hygiene: coverage is now explicit; as a security assessment, no (it
does not claim to be one). **One change:** no number for an area or a run that was not fully checked, in every view including History.

## 4. Manager

*Reads only the executive summary; asks: does one page tell me what I need to decide, in one minute?*

**What I take away in 60 seconds:** amber "Needs attention", 86. "Most urgent: NDES answers every SCEP request with a server error", and
under "What to do first" in plain words: "**Act now** It is failing now: phones and network devices cannot get or renew certificates through
NDES." Then one thing to accept on record, one to hand to the PKI owner. My decision would be: **get NDES fixed today; accept and record the
LDAP choice; ask the PKI owner about the old CA certificate; note that the CA settings were not examined.** That is the right decision. In
round 0 it was "nothing to do".

**Round 0 issues:** M1 green "Healthy", **fixed**. M2 NDES missing, **fixed**. M3 jargon and no verdict, **mostly fixed** (verdicts and
reasons in business words; titles still technical). M4 error codes, **fixed** ("the CA hosts turned down this account"). M5 two pages,
**still 2 pages** with 4 or more runs. M6 three count vocabularies and "see Discovery coverage", **better** ("Discovery coverage" is gone from
the summary) **but the counts now disagree** (MB1). M7 "from 92 to 92", **changed**: now "from 86 to 86" with a visible bump.

| # | Severity | What I saw (summary text) | Problem |
|---|---|---|---|
| MB1 | **Medium** | "Coverage: 13 of 19 checks ran." then "Partial score. 4 checks could not run, so the score covers only what was checked." | Six checks did not run, not four. The first number I check is wrong, so I doubt the rest. **New (PR-1)**, same as GB1 |
| MB2 | Low | "Score over time: 4 runs of this forest, oldest first: from 86 to 86." with a line that rises at run 3 and falls back | What happened at run 3? (A cancelled run scored 100.) **N-2** |
| MB3 | Low | Page 2 holds only "Not covered by this tool" and the footer | One page was promised; the second page is nearly empty. **N-3** |
| MB4 | Low | "1. NDES answers every SCEP request with a server error … **Act now**"; "2. … **Accept and document**" | Only action 3 says who acts ("Ask the PKI owner"). "Act now", but who? The owner per action I asked for is half there. |
| MB5 | Low | "2 CAs could not be read (…): the CA hosts turned down this account. So these were not checked: …" | It tells me what was not checked, but not how to close the gap ("ask the CA owner to run it with an account that can read the CAs"). **New (PR-9)** |
| MB6 | Polish | "Not covered by this tool: CA-side settings (ESC6, ESC7, ESC11, ESC16) AD object permissions (ESC5)" | Codes I cannot read. Fine for the security reviewer; one plain clause would do for me. |

What works: the amber band, NDES first with its business impact, the verdict chips, "As of <date>", the area list with "Not checked: …" under
each, and the honest footer.

**Questionnaire.** Looks 4, Ease 4, Usefulness 4. **Weekly?** No; monthly, yes, now that the verdict matches the coverage. **One change:**
counts that agree, on one page, with who acts on each action.

## Remaining top issues (ranked by impact on trust and adoption)

| Rank | Issue | Personas | Sev. | Id |
|---|---|---|---|---|
| 1 | **An overdue CRL publication shows only on the Timeline**: the issuing CA's delta CRL is ~32 h past "Next publish"; the findings say Pass (lifetime used only), the map is green, the Overview, actions, score and summary are silent. | PKI, Mgr | Medium | N-1 |
| 2 | **Counts of what did not run disagree**: "13 of 19 checks ran" against "4 checks could not run" and "4 not checked" (the 4 Skipped findings, not the 6 checks), plus "2 discovery methods could not read their source". | Gen, Mgr | Medium | PR-1 |
| 3 | **History shows 100 where the Overview says partial**: "Enrollment security 100 → 100", "Directory 100 → 100"; unfinished runs score 100 and bump the trend line in the window and in the summary. | Sec, Mgr | Medium | PR-2, N-2 |
| 4 | **NDES RA template enrollers counted, not named or judged** ("2 account(s) besides the default admin groups"). | Sec | Medium | S3 (round 0) |
| 5 | **Explain underlines nothing on the Overview**, where the jargon is; "Observed" chips unexplained there. | Gen | Low | R-B10 |
| 6 | **Verdict reasons cut off** on the Overview action rows at the default window size. | Gen, Mgr | Low | PR-3 |
| 7 | **One AD CRL object shown twice** (two URL forms): duplicate findings and Timeline rows. | PKI | Low | PR-4 |
| 8 | **Online Responder "answers" with HTTP 500.** | PKI, Sec | Low | round 0 wording |
| 9 | **Executive summary on 2 pages** with 4 or more runs; "Not covered by this tool" is what falls off. | Mgr, Sec | Low | N-3 |
| 10 | **Small truth and wording faults**: Fail row with no severity (PR-5); "0 of 6 service types confirmed" beside a found, failing NDES (PR-6); NTAuth cause says "the CA itself does not list" when the CA was not read, and the note argues for a renewal (PR-7); NDES under "Addresses the CAs publish" (PR-8); no next step for closing the coverage gap in the summary (PR-9). | PKI, Gen, Mgr | Low / Polish | PR-5 to PR-9 |

Not ranked, still open from round 0B: N-4 (late cancel saves ~3.5 s after Cancel turns off), N-5 ("Could not che"), N-6 (History slow to
fill with many runs). Of round 0's top ten, nine are fixed; rank 10 is fixed except Explain on the Overview (rank 5 here), and rank 7's
owner per action is only partly there (MB4). Nothing here is High.

Note on the 0B report: step 8 in TEST-ROUND-0B-AUTOMATED.md cites "Notes N-2 and N-7", but its table ends at N-6; N-6 (step 8.3) is meant.

## TEST-ROUND-1 exit criteria, judged on the 0B evidence

| Criterion | Round 0 | Round 0B | Why |
|---|---|---|---|
| No Blocker and no High open | Fail | **Pass (provisional)** | Every round 0 High is fixed: A-1, B-3, B-5, the "Enrollment security 100", the map's guesses. The highest open items are Medium (N-1, PR-1, PR-2, S3). No Blocker: nothing changes anything, nothing calls an expired CA healthy. Provisional because no real tester has reported yet; a PKI owner could argue N-1 up to High if the CA turns out to have stopped. |
| Average ease score 4 or higher | Fail (3.75) | **Pass on the estimate (4.0)**, borderline | All four personas give 4. Exactly at the bar, and it is role-play: only real testers' scores count. GB1 to GB3 are the cheapest way to add margin. |
| High-contrast check (F-44) done by a tester | Fail | **Fail** | Still not done: synthetic keys cannot switch the theme. Needs a human. |
| Every reported false positive explained or fixed | At risk | **Pass** | 0 false positives in 0B; the map's "published" guesses and the "Web host" are fixed. The one wording issue (OCSP "answers" on HTTP 500) is on a true warning. |

**Result: 3 of 4 pass on this evidence (round 0: 0 of 4).** F-44 needs a human.

**Before round 1 starts:** the published pre-release **v0.1.0-test1** was built before test round 0 and before batches 1 and 2. A tester who
downloads it today gets round 0's defects (blank start, "Healthy 92", NDES as Information). These criteria hold for `main` at 6afd086, not for
that zip: round 1 needs a new release build first.

## What human testers should still focus on

1. **F-44 high contrast** (step 11.2), and whether the focus outline shows at every Tab stop; a screen reader on one finding (A-1 is fixed;
   now it should work).
2. **CRL freshness on your own estate**: does the tool notice a CA that has stopped publishing (N-1), and do you agree with Pass while a CRL is
   overdue?
3. **Whether the verdicts fit your estate**: is "Accept and document" right for your LDAP-only CDP and AIA? Is "Act now" ever wrong?
4. **Template security, cross-checked** against an independent assessment; and whether the RA template enrollers are the ones you expect (S3).
5. **The manager test** (step 9): sit with a manager for one minute with the summary and ask what they would do next.
6. **Places and rights**: step 14 away from the office, step 15 as an administrator (does the CA side become readable?).
7. **Mouse-only parts**: wheel zoom and drag on the map, hover in Explain, column sort, status chips, Tree view, related-object path and Back.
8. **Quiet in practice**: what your monitoring saw on the run day.
