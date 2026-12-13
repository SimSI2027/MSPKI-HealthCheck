# Test round 1 (the earlier round, v0.1.0-test1): plan for testers

> **Testing v0.1.0-test2? That is test round 2.** Start with [TESTING.md](TESTING.md). This page is the plan of the earlier round. Round 2
> keeps its roles, severities and exit criteria.

> ## ⚠️ Privacy first: read this before anything else
>
> The files a run writes hold **your company's real names**: servers, domains, CAs, templates, accounts and web addresses.
> That is true of `results.json`, `run.log`, `report.html`, `findings.csv`, the executive summary, exported CSV and PNG files, and any
> screenshot of the window taken on a real run.
>
> - **Never post them publicly**: not in a GitHub issue, not in a public chat or forum. The project is public on the internet.
> - **Share them only privately with the project owner**, through the private channel you were given. A zip file is fine.
> - In a GitHub issue, **describe** what you saw in your own words, with no real names and no files attached. "The CRL of our issuing
>   CA at the second web server" is enough.
>
> The only screenshots you may post publicly are of the example data (`tests\fixtures\demo-results.json`, opened with Ctrl+O), which
> holds only made-up `example.test` names.

## Purpose

MSPKI Health Check looks at a company's Microsoft certificate services (AD CS: the certification authorities, their revocation lists,
templates and web services) and says, in plain language, what is healthy, what is broken and what to do about it. It only reads: it
changes nothing anywhere, needs no installation, and runs from a folder with the Windows PowerShell that comes with Windows.

This round asks real people on real company networks three questions: **Does it tell the truth? Is it easy to understand? Would you use
it?**

**Version under test in that round:** **v0.1.0-test1** (GitHub Release "v0.1.0-test1 (test round 1)"). What changed since then is in
[CHANGELOG.md](CHANGELOG.md);
how every page and report section works is in [USER-GUIDE.md](USER-GUIDE.md). Check your version with **Ctrl+K, `about`** in the
window; paste that text at the top of every report.

## Who (3 to 5 testers)

| Tester | Why we need them | Focus |
|---|---|---|
| A PKI administrator | Knows what the right answer is | Are the findings right? Any false alarm or anything missed? |
| A generalist system administrator | Runs it without PKI knowledge | Can they follow "What to do about it" without help? |
| A security reviewer | Thinks about what a tool may and may not do | Is it really read-only and quiet? Does anything leak? |
| A manager | Reads only the executive summary | Does one page tell them what they need to decide? |

One person can cover two roles. The manager needs only TESTING.md step 9 (about 10 minutes, with someone who made the summary).

## Where

- Windows computers **joined to the domain**, with **normal user accounts** (no administrator rights needed or wanted for most steps).
- **At least one laptop away from the office** (at home, without VPN: TESTING.md step 14).
- **At least one run as an administrator** (TESTING.md step 15), to see what extra rights reveal.
- **At least one run with a Windows high-contrast theme** (Settings > Accessibility > Contrast themes, for example **Night sky**: TESTING.md
  step 11.2). This check (REVIEW-FINAL F-44) has not been done yet; the round must do it. Report whether every page stays readable and
  where the focus outline is hard to see.
- Different sites or network segments are a bonus: the tool contacts only addresses it finds, and what answers can differ by place.

## Setup (about 10 minutes, nothing to install)

1. **Tell your security team first** that you will run a read-only PKI health check on a given day. It asks Active Directory and the
   CAs many questions quickly, which monitoring tools may flag.
2. Download the release zip and `SHA256SUMS` from the project's GitHub Releases page (TESTING.md, "Get the tool").
3. **Check the SHA-256** with `Get-FileHash` and compare it with `SHA256SUMS`. If it differs, stop and tell the project owner.
4. **Unblock** the zip (`Unblock-File`), then unpack it.
5. Start the window: open Windows PowerShell (not as administrator), go to the folder and type `.\Start-MspkiHealthCheckGui.ps1`.

No installation, no administrator rights, no extra software and no internet access (after the download) are needed. If your company
allows only signed scripts, see TESTING.md "If something goes wrong": this test release is not signed; ask your administrator, never
bypass the policy.

## Tasks

Everything is in [TESTING.md](TESTING.md), steps 1 to 17, each with "You should see" and "Good means". Steps new since v0.1.0-test1:
**4b** (the "CAs and templates" page), **16** ("Copy fix script": read it, never run it as part of the test) and **17** (the report's
newer sections, including decommission readiness). Step **15** now expects **needs rights** (not "permission denied") for the checks
only an administrator can complete.

**Recommended order (about 1 hour 15 minutes):** 1 (first run) → 2 (tour) → 3 (what to do about a problem) → 4 (Findings) → 4b (CAs
and templates) → 16 (Copy fix script) → 5 (Discovery map) → 6 (Timeline) → 7 (Objects and PKI services) → 17 (the report) → 10 (Explain
and Learn) → 9 (Executive summary) → 12 (keyboard only) → 11 (themes) → 13 (cancel, close, open) → 8 (History: needs a second run) →
15 (as administrator) → 14 (away from the office, later at home).

**Short version for busy testers (about 30 minutes):** steps **1, 3, 4, 4b, 9, 13 and 16**. If you have five more minutes on a laptop at
home, add step 14.

## What to report

Report through the private channel (files) or a GitHub issue with the **Tester feedback** template (descriptions only, no real names,
no files). Every report starts with the **version text** from Ctrl+K, About.

Most valuable first:

1. **Wrong or doubtful findings.** A false alarm (a Fail or Warning about something you know is fine) or a miss (a real problem the tool
   did not mention). These matter most. Say what the tool said, what is true, and how you know. A **fix script** offered for a finding
   it does not fit, or a script you would not trust, counts here too.
2. **Confusion.** Any word, sentence or screen you did not understand, or advice you could not follow.
3. **Anything broken.** A step that did not do what TESTING.md says, a freeze, an error, anything marked `INTERNAL_ERROR`.
4. **Your scores**, 1 (poor) to 5 (excellent):
   - **Looks**: is it pleasant and clear to look at?
   - **Ease**: could you do the steps without help?
   - **Usefulness**: did it tell you something worth knowing?
5. **Two questions:** Would you use this weekly? (yes / no / maybe, and why) What **one thing** would you change?

## Severity

The project owner assigns a severity to each report:

| Severity | Meaning | Example |
|---|---|---|
| **Blocker** | Unsafe or untrue in a way that could cause harm; testing cannot go on | The tool changes something or runs a script; it says "healthy" about an expired CA; a fix script would damage a healthy system |
| **High** | A main task fails, or a finding is wrong in a way that misleads | A false Fail on a working web address; the run never finishes |
| **Medium** | Works, but confusing or wrong in a way a careful user would notice | Advice that does not fit the situation; a misleading count |
| **Low** | A small fault with an easy workaround | A label cut off at one window size |
| **Polish** | Looks or wording | Spacing, a clumsy sentence |

## Timeline

| When | What |
|---|---|
| Day 0 | Release published; testers get the link and this page; testers tell their security teams |
| Days 1 to 5 | Testing (any order; the short version is fine for busy testers) |
| Day 6 | Last reports in; the project owner sorts them by severity |
| Day 7 | Short summary to all testers: what was found and what will be fixed |

## Exit criteria (the round is done when)

- **No Blocker and no High** report is open.
- The **average ease score is 4 or higher**.
- The **high-contrast check (F-44)** has been done by at least one tester, and anything it found is sorted by severity like any other report.
- **Every reported false positive is explained or fixed** (explained means: the tool was right and the tester agrees, or the wording now
  makes it clear).
- **No fix script was offered for a finding it does not fit**, and at least two testers (one a PKI administrator) read a fix script
  (step 16) and could say what it changes, how to verify it and how to undo it.
- At least one normal-user run and one administrator run were compared (step 15), and every "needs rights" was understood as "not
  checked with this account", not as a fault or a pass.

Then the fixes go into the next release, and the next round (if any) widens the group.
