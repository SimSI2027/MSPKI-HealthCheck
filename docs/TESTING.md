# Testing MSPKI Health Check on a real domain: test round 2

This page is for the people who try the tool on a real, domain-joined Windows computer. You do not need to be a PKI or
PowerShell expert: every step says what to press and what you should see. Plan about an hour for the whole list; each step
stands on its own, so you can stop at any point.

The tool only **reads**. It does not change Active Directory, a certificate authority (CA), the registry or any server. The only
thing it writes is a folder of result files on this computer, under `out\` in the tool's folder.

What we want to learn from you: whether the window tells the truth about your PKI, whether it is easy to understand, and whether
anything in the window misbehaves. A finding that you know is wrong is the most useful thing you can report.

## Test round 2 at a glance

- **Version under test: v0.1.0-test2.** The plan of the earlier round, with the roles, the severities and the exit criteria this round keeps,
  is in [TEST-ROUND-1.md](TEST-ROUND-1.md).
- **New since round 1:** the **CAs and templates** page (step 4b), the **Quantum Readiness** page (see "The window in one minute"), **Copy fix
  script** (step 16: read it, never run it as part of the test) and the newer sections of the report (step 17). What a normal user may not
  read now says **needs rights**, with the exact right and server (step 15).
- **If you have 30 minutes:** steps 1, 3, 4, 4b, 9, 13 and 16. The whole list takes about an hour.
- **Nobody has tried these yet, so they help most:** a Windows contrast theme (step 11.2), a screen reader, a screen at 125 % or 150 %, and a
  laptop away from the office (step 14).
- **Report back** with the **Tester feedback** template on the project's GitHub page: describe what you saw in your own words, and never post
  real names, result files or screenshots of a real run there. The page is public. If the project owner needs files, send them privately
  (see "What to report").

## Before you start

- Use a Windows computer that is **joined to the domain**, and log on with your normal domain account.
- Use **Windows PowerShell 5.1** (the blue window called "Windows PowerShell"). Not "PowerShell 7".
- **Tell your security team first.** The tool asks Active Directory and the CAs a lot of questions in a short time (templates,
  CA properties, web addresses found in certificates). Monitoring tools may treat that as reconnaissance. A heads-up avoids a false
  alarm.

### Get the tool (5 minutes)

1. Open the project's Releases page on GitHub (https://github.com/SimSI2027/MSPKI-HealthCheck/releases) and find the release of this
   test round: **v0.1.0-test2**. Download two files from it: the zip (`MSPKI-HealthCheck-v0.1.0-test2.zip`) and
   `SHA256SUMS.txt`. Use only the release zip, not "Download ZIP" on the code page: the release is the build everyone tests.
2. **Check that the zip is the one that was published.** Open Windows PowerShell in your Downloads folder and type:
   `Get-FileHash .\MSPKI-HealthCheck-v0.1.0-test2.zip -Algorithm SHA256`
   **You should see** a long hexadecimal value. Open `SHA256SUMS.txt` in Notepad: the line for the zip must show exactly the same value
   (capital or small letters do not matter); the release page shows it too. If it differs, do not use the zip; download it again and tell the project owner.
3. **Unblock the zip before you unpack it**, so that Windows does not block every script inside it:
   `Unblock-File .\MSPKI-HealthCheck-v0.1.0-test2.zip`
   (Or: right-click the zip, Properties, tick **Unblock**, OK.)
4. Unpack it into a folder of your own, for example `C:\Tools` (right-click, **Extract All...**): you get `C:\Tools\MSPKI-HealthCheck`
   with the two start scripts, `src`, `docs` and `tests\fixtures`. Nothing has to be installed and no internet access is needed after this.
5. If Windows still says that running scripts is disabled, ask your administrator (see "If something goes wrong"). Please do not turn
   the execution policy off to get past this.

### Which version you have

The title bar shows the version next to the name (for this round **v0.1.0-test2**). For the full details press **Ctrl+K**, type
`about` and press Enter. **You should see** a notice at the bottom right with the version, the commit it was built from, the date of
the run on show and the PowerShell version; the same text is copied to the clipboard. **Paste it at the top of every report** you send. The report, the
result files, the exports and the run log name the same version.

## Start the window

1. Open **Windows PowerShell** the usual way (not "Run as administrator").
2. Go to the tool's folder, for example: `cd C:\Tools\MSPKI-HealthCheck`
3. Type `.\Start-MspkiHealthCheckGui.ps1` and press Enter.
   (If it says it needs a single-threaded session, type `powershell.exe -STA -File .\Start-MspkiHealthCheckGui.ps1` instead.)

**You should see:** a window with a navigation column on the left and the **Overview** page showing a welcome card with two buttons,
**Run health check** and **Open an earlier results.json**, and an Environment panel with this computer's domain ("Known after a run" for what only a run can tell) and a badge
that says whether the window runs as a standard user or as Administrator.

## The window in one minute

The navigation column on the left has twelve pages. Ctrl+1 to Ctrl+9 open the first nine in the order shown; Learn is F1. The two planning
pages have a letter: Ctrl+Shift+Q opens Quantum Readiness (the tenth page) and Ctrl+Shift+M opens Plan a migration.

| Page | Shortcut | What it shows |
|---|---|---|
| Overview | Ctrl+1 | The health score, the areas that make it up, "What to do next", and a live map of the run |
| Findings | Ctrl+2 | Every result of the run, with search and filters |
| CAs and templates | Ctrl+3 | Every CA under its root, which CA publishes which template, and what each CA issued (when the run read it) |
| Discovery map | Ctrl+4 | How the run found your PKI: CAs, the addresses they publish, the servers behind them |
| Timeline | Ctrl+5 | What runs out when: CA certificates, CRLs, and the chain of a certificate |
| Objects | Ctrl+6 | Every object the run saw (CAs, hosts, templates, addresses ...), grouped by type |
| PKI services | Ctrl+7 | Web Enrollment, CES, CEP, NDES, OCSP and the Intune connector |
| History | Ctrl+8 | Earlier runs, the score over time, and what changed between two runs |
| Run log | Ctrl+9 | The run step by step |
| Quantum Readiness | Ctrl+Shift+Q | How far your PKI is on the way to post-quantum cryptography: the stage and the next step, the 2030 and 2035 timeline, each hierarchy, the inventory |
| Plan a migration | Ctrl+Shift+M | A plan for replacing one PKI server: whether it can be moved, what you need first, what depends on it, and a runbook |
| Learn | F1 | The PKI words used in the window, explained in plain language, with search; a learning path of seven short stops; the list of all keys |

The **Quantum Readiness page** is planning information: it never changes the score or the exit code, and it has no fix scripts. As a normal
user you will often see "Partial evidence" there. That is expected: a line the run could not read says "Could not check" and names the exact
right and server that would unlock it. Please report a line that says "Not met" although the run could not look.

The **Plan a migration** page plans and never acts: it runs no command and never changes the score or the exit code. Choose one of your PKI
servers and press **Make the plan** (an offline root can bring the results file made on the root itself). Read the answer, look at what
depends on the server, and open the runbook: you copy one step at a time, and nothing is run. On the Discovery map, the **Migration view**
shows the same plan in three states: Now, During cutover and After. Please do **not** carry out a plan in this test round: read it and
report what is wrong, unclear or missing for your PKI.

Other keys that work everywhere: **F5** runs a health check, **Esc** stops a run (or clears a search box), **Ctrl+O** opens an earlier
run, **Ctrl+K** opens the command palette (a search box for every page, command, object and finding), **F6** moves between the parts of
the window, **Alt+Left** goes back in a details pane, **Ctrl+F** jumps to the search box of the page. **Shift+F1** shows every key of
the window in one list.

Top right: the **Explain** button (an open book) turns Explain mode on and off. In the title bar, the **theme** button switches between
"follow Windows", light and dark.

## The test, step by step

Tick each step off. If something is not as described, write down the step number and what you saw (see "What to report").

### 1. A first run (about 5 minutes)
1. On the welcome card press **Run health check** (or F5).
2. **You should see:** the Run button greys out and Cancel turns on. The Overview shows the run as it happens: a map that grows as the
   run finds CAs and addresses (solid blue while it is being checked), and a progress line. The status bar at the bottom names the
   current step and address. You can move the window and switch pages while it runs; it never freezes.
3. Press **Ctrl+9** during the run: the Run log fills with lines (warnings amber, errors red). Press **Ctrl+1** to go back.
4. When the run finishes, the Overview shows:
   - a **headline** sentence at the top that says, in one line, how your PKI is doing;
   - the **health score ring** (0 to 100) with a band (for example Healthy, Needs attention, At risk) and, if one area limits the
     score, "Held down by ...". If some checks could not run (for example for lack of rights), it says **Partial score**;
   - **area bars** (CA hierarchy, Revocation, Publication, Enrollment security, Enrollment services, Directory). Select a bar: the Findings page opens filtered to that area;
   - **What to do next**: up to five actions, most urgent first (with "All N actions" when there are more), each with its most probable cause;
   - the finished **map** card, with **Replay discovery** to watch the run again.
5. Under the headline read the two lines **How sure** and **Not checked**. The first says for how many of the findings that need
   attention this run found the cause; the second says what the run could not read (or that it read everything).
6. Select **How is this scored?** next to the ring: a plain-language explanation opens.
7. If you like, start a second run and open another page (for example Ctrl+4) while it is going on: the page says that the run is in
   progress. It must not tell you to run the health check.

**Good means:** the run finished, the list of CAs is the one you expect, and nothing is marked **Error** with the code
`INTERNAL_ERROR` (that means the tool itself hit something unexpected; please report it).

### 2. The tour (1 minute)
1. After the first run the window offers a short tour in a note beside the page title (**New here?**, with **Take the tour** and
   **Learning path**). If you missed it: Ctrl+K, type `tour`, Enter.
2. **You should see:** five stops, each pointing at one part of the window (the score, What to do next, the map, CAs and templates, Ctrl+K and
   Explain). **Next**, **Back** and **Close the tour** work with the mouse and with Enter / Esc.

### 3. What to do about a problem (5 minutes)
1. On the Overview, select the first action under **What to do next** (or select any finding that is not green on the Findings page).
2. **You should see** on the right, under **What to do about it**: first one card that says how far the run got with the cause. Either
   **Cause found** (a closed frame and a check mark) with the evidence, or **Not decided yet** (a dashed frame and a question mark) with
   the causes that fit, the causes this run ruled out and why, **the one quick look**, what each result of the look means and what to do
   then. Below the card: what the problem means, the likely causes in order, what this run observed for each, how to check each one, how
   to fix it, who fixes it, and the sources.
3. Check three things: the first cause is plausible for your system; a cause marked **Most likely** has a fact listed under
   "Observed in this run" (otherwise it says **Most common**); and no "how to check" step asks you to change anything.
4. Select the copy button next to one check and paste into Notepad: it is the text you saw, and nothing ran.
5. Tick the box of one check. Close the window, start it again and open the same run (Ctrl+O): the box is still ticked.

### 4. Findings (3 minutes)
1. Press **Ctrl+2**. Type a word in the search box (for example `crl`). Select a status chip (Fail, Warning ...). Try the Severity,
   Category and Confidence lists and **Group by category**. Click a column heading to sort.
2. Right-click a row and copy it; select several rows and press Ctrl+C.
3. **Export filtered view**: a notice at the bottom right says where the CSV was written (inside the run folder).
4. **Remove every filter** brings the full list back.

### 4b. CAs and templates (4 minutes)
1. Press **Ctrl+3**. **Hierarchy** shows every CA under the CA that signed it, one block per root. Check it against what you know:
   the right root above each CA, the type, the end date of each CA certificate. An offline root must read "Offline root CA" with
   "Expected off", never as failing or "could not check". Select a CA: the pane on the right lists what it serves.
2. Select **Templates**. One row per certificate template, one column per CA. A cell is an icon and a word: **Published** (the CA
   confirms it), **AD says so** (the CA was not read), **AD only** / **CA only** (Active Directory and the CA disagree), or empty.
   Try the chips (**On no CA**, **With findings**), the search box (Ctrl+F) and the CA filter; select a template and read its details
   (purposes, validity, where the subject comes from, who may enrol). Move with the arrow keys; Enter goes to the details.
3. **Export CSV** writes the rows on show into the run folder; **Copy** (or Ctrl+C) copies the selected rows.
4. Select **Issued certificates**. Unless you turned the option on, the page says the certificates were not read, what the option reads
   and why it is off by default, with a button to the run options. If you have the AD CS management tools and may read the CA, turn
   **Issued certificates** on in Run options and run again: you get the counts, what expires in 30, 60 and 90 days, and a table.

**Good means:** the hierarchy matches your PKI; nothing is cut off; every state says in plain words why something is not there.

**Good means:** every result says how sure it is: **Confirmed** (seen), **Referenced** (named somewhere), **Inferred** (concluded) or **Unknown** (the tool could not see enough to say, for example a check that could not run).
A guess must never say Confirmed.

### 5. Discovery map (3 minutes)
1. Press **Ctrl+4**. You see the map of your PKI: each CA, the addresses it publishes (CDP, AIA, OCSP ...) and the servers behind them.
   Red dashed links are addresses that fail.
2. Zoom with **Ctrl+plus** / **Ctrl+minus** and the mouse wheel, fit the map with **Ctrl+0**, drag to pan.
3. Turn on **Only problems**: only failing, warning and could-not-check objects stay, with the path to them. Press Esc to clear.
4. Press Ctrl+F and type part of a host name: the map shows the matches.
5. Select a node: its details open on the right. **Replay** plays the discovery again; **Export** saves the map as a PNG in the run folder.
6. Choose **Tree** (top of the page): the same objects as an indented list.

### 6. Timeline (3 minutes)
1. Press **Ctrl+5**. It opens on what runs out first, selected and open on the right.
2. Check against what you know: each CA certificate's end date (**Certificates**) and each CRL's next update (**CRLs**). With
   "Copies at each address" on, there is one row per address that served the CRL; an older copy at one address is worth a look.
3. The "As of the run" date is the time of the run, not today.
4. Choose **Chain**: the chain from a certificate up to its root, and what the run got from every address. Select a row: it opens on
   the right; **Alt+Left** goes back.

### 7. Objects and PKI services (3 minutes)
1. Press **Ctrl+6**. Every object is listed by type with a count at the bottom. Search for a host name; choose a type; tick
   "Only objects that need attention".
2. Select a host: the right side explains what it is, shows its addresses, DNS names, TLS names and web server, where it was seen and,
   in an amber block, anything expected but missing. Select a related object, then another: a path appears at the top; **Back** returns.
3. Press **Ctrl+7**: one card per PKI service. Check it against what you know: which servers run Web Enrollment, NDES and OCSP; that
   CES and CEP say "none" when you have none; that the Intune connector says it was only checked on this computer.

### 8. History and compare (needs two runs; 3 minutes)
1. Run the health check a second time (F5) and wait for it to finish.
2. Press **Ctrl+8**. Both runs are listed under your forest, newest first, with their scores, and a small score-over-time line.
3. On the right, **What changed** compares the run on show with the run before it: New problems, Resolved, and what changed in between.
4. Select an older run and choose **Compare** (or press Enter): the comparison is now against that run. Nothing is written; the earlier
   results are only read.

### 9. Executive summary (2 minutes)
1. On the Overview select **Executive summary** (or Ctrl+K, `executive`).
2. **You should see:** a notice that the summary was written, and one page opens in your browser: the headline sentence first, the
   score, the areas, the first three actions, and what was not checked. It is meant for a manager.
3. Check that the first line is a whole sentence (it must not start with a stray time such as "00 UTC:"), and print it to PDF from the
   browser: it fits on one or two pages.
4. Open an earlier run (Ctrl+O) and make the summary again: it says "As of <date>" and that it is an earlier run.

### 10. Explain mode and Learn (3 minutes)
1. Select the **Explain** button (top right). PKI words on the page get a dotted underline; point at one: a short explanation appears.
   Select Explain again to turn it off.
2. Press **F1** (Learn). Search for `CRL`, `AIA` or `NTAuth`: each word has a short and a longer explanation and related words.
   Search for nonsense: a "no match" text and a **Clear the search** button.
3. Select **Learning path** at the top of the list. Seven numbered stops; **Done, next stop** and **Back** move, and the numbers jump. Each stop
   shows something of your own PKI (with a run on show) or of an example company (without one), and ends with one thing to try. Open
   stop 4, *Why a CRL can stop a company*. Please tell us whether a colleague who is new to PKI would follow it.
4. Select **All keys** at the top right of the page (or press **Shift+F1** anywhere): every key of the window in one list. **Esc** closes
   it and puts you back where you were.

### 11. Themes (1 minute)
1. Select the **theme** button in the title bar (with the keyboard: Tab reaches it, Enter or Space presses it): it goes from "follow
   Windows" to light, then dark, then back. Every page stays readable.
2. If you can: turn on a Windows **high contrast** theme (Settings > Accessibility > Contrast themes). The window follows it whatever the
   theme button says. Turn it off again afterwards.

### 12. Command palette and keyboard only (3 minutes)
Put the mouse aside for this step.
1. Press **Ctrl+K**, type part of a finding's text (for example `crl`) and press Enter: the finding opens with its walkthrough.
2. Press **F6** a few times: the focus moves between the navigation, the command bar, the list and the details. You can always see where
   the focus is.
3. Ctrl+K, type `services`, Enter: the PKI services page. Ctrl+K then Esc: the focus is back where it was.
4. Ctrl+K, `export`, Enter: a notice appears at the bottom right instead of a Windows message box.
5. Tab through the Overview: every button, bar and action can be reached and started with Enter or Space.

### 13. Cancel, close, open (3 minutes)
1. **Cancel:** press F5 and, after a few seconds, Esc (or **Cancel**). Within a few seconds the run stops; a note says the results are
   partial, and the files were still written.
2. **Closing during a run:** press F5 and close the window with the X. The window says it is stopping, then closes by itself. The
   newest folder under `out\` holds a `results.json`.
3. **An earlier run:** Ctrl+O and choose a `results.json` from an earlier run. Nothing is scanned; every page shows that run, with a note
   that says so.
4. **A wrong file:** Ctrl+O and choose a file that is not a results file (any text file). A message says what is wrong and the window
   stays as it was.

### 14. Away from the office (5 minutes; a laptop)
This checks what the tool says when it cannot reach the domain, for example at home without VPN.
1. Disconnect from the corporate network: unplug the network cable or turn off Wi-Fi to the office, and turn the VPN off. (Staying on a
   home internet connection is fine.) A VPN that reaches your domain controllers counts as the domain network, so it must be off for this
   step.
2. Start the window and run the health check.
3. **You should see** this headline at the top of the Overview, word for word:
   "Only this computer was checked: Active Directory could not be read. Connect to the domain network and run again to see the PKI."
   The score is not given as if the whole PKI was checked: the ring says "Not scored" with the reason (Active Directory could not be read) and the areas that need AD say "not scored". The tiles
   say "Not read: Active Directory could not be reached" instead of 0.
   (If you are on the office network and a domain controller **refuses** your account instead, the headline says "Only this computer was
   checked: Active Directory refused this account the read of the PKI configuration (permission denied). Ask the directory owner why this
   account may not read the Public Key Services container, then run again to see the PKI." That is a different case: please report it.)
4. On Findings, look for the certificates of this computer that come from your company PKI. Each one says whether its chain was checked
   from this computer's own certificate stores. A healthy one says it "chains to a trusted root ... every signature verified". One whose
   issuer is not on this computer says so and is a warning, not healthy.
5. Nothing is downloaded in this mode. Reconnect to the office network afterwards and run again: the full check comes back.

### 15. Run as an administrator (5 minutes)
Some checks need more rights than a normal user has (the CA-side settings such as auditing, or the list of certificates a CA issued).
For a normal user they say **needs rights**: that is expected, it is not a fault and not a pass, and it does not make the run
"incomplete". The report section **Which right unlocks which check** says which right each one needs.
1. Close the window. Open Windows PowerShell with **Run as administrator** (with an account that can read the CAs, if you have one),
   start the window again and run.
2. **You should see:** the badge in the title bar says Administrator, and fewer checks say "needs rights".
3. History (Ctrl+8) shows both runs; **What changed** lists what the extra rights revealed.

### 16. Copy fix script (5 minutes; read only, run nothing)
Use results from a run you just made in this window: a results file opened with Ctrl+O is a read-only report and offers no scripts.
1. On the Findings page (Ctrl+2) turn on the **Fix script** chip: only findings with a repair script for a confirmed cause remain. If the chip is not
   there or nothing remains, your PKI has none of the faults the catalog covers: say so in your report and go to step 17.
2. Select one and press **Open fix script**. **You should see**, in this order: what is wrong, why it happens, why the fix works, risk
   and restart, rights and where to run it, the values, the script, how to verify, how to undo, and the lab proof with dates.
3. Values the tool is not sure of read `<REPLACE-ME:Name>`, and the screen counts them. **Copy** and **Save** work; nothing runs.
4. **Do not run the script** on a production system as part of this test. Tell us whether you understood what it would do, whether
   you would trust it, and anything that worried you.

**Good means:** you could explain to a colleague what the script changes, how to check it worked and how to undo it.

### 17. The report (5 minutes)
1. Open `report.html` from the run folder (it opens by default after a command-line run). It works offline.
2. Look at **CAs and templates** (every CA under its root), **Addresses the run found**, **This computer's certificates**,
   **Decommission readiness** and **Which right unlocks which check**.
3. **Decommission readiness**: for each CA, does the list of what still depends on it match what you know? The verdict should be
   **Not ready** for a CA that is in use. Without the issued-certificate option, it must say that the certificates it issued were not
   checked, never "Nothing found".

**Good means:** each section agrees with the window and with what you know about your PKI.

## For the project owner: the keyboard-focus check (REVIEW-FINAL F-43, about 15 minutes)

**Done on 2026-11-29**: light theme, all 15 steps OK; dark theme, steps 1, 6 and 12 OK (recorded in docs/REVIEW-FINAL.md §12). Kept here so it can be repeated after changes to the window.

The developer snapshots cannot show keyboard focus (they are drawn without a keyboard). This check needs a person with a real keyboard.
**What focus looks like:** a 2-pixel rounded outline in the focus colour around the control (inside the edge on list rows and cards). At
every step below, you must be able to say which control has the focus **without moving the mouse**. If you cannot, note the step number.

**Setup (2 minutes).** Use the example results so that every screenshot holds only `example.test` names and may be shared:
1. Start the window (see "Start the window"). Put the mouse aside and do not touch it until the end.
2. Press **Ctrl+O**, type the full path of `tests\fixtures\demo-results.json` in the tool's folder, press Enter.
3. If you want screenshots: **Win+Shift+S**, then the window, after each step marked with a camera (📷). Name them `f43-<step>.png`.

| # | Press | You should see |
|---|---|---|
| 1 | **Ctrl+1**, then **F6** until the outline is in the left column | The outline on the selected page (Overview) in the navigation column 📷 |
| 2 | **Down** three times, then **Up** once | The outline moves page by page (Findings, CAs and templates, Discovery map, then back to CAs and templates); the page shown may follow it |
| 3 | **Enter** | The page CAs and templates opens. Press **Ctrl+1** to go back to the Overview |
| 4 | **F6** until the outline is in the command bar (Run health check, Open results, ...) | The outline on one button of the command bar 📷 |
| 5 | **Tab** five times, slowly | The outline moves button by button from left to right; a greyed-out button (Cancel) is skipped |
| 6 | **F6** until the outline is on the Overview content, then **Tab** | The outline reaches the score ring, "How is this scored?", "Executive summary", the area bars and the actions in reading order 📷 |
| 7 | On an area bar: **Enter** | The Findings page opens filtered to that area. Note where the outline is now 📷 |
| 8 | **Tab** until a status chip (Fail, Warning ...) has the outline, then **Space** | The chip turns on or off; the outline stays on it 📷 |
| 9 | **Tab** into the findings list, **Down** twice, **Enter** | The outline is on a row (an outline inside the row edge); the details open on the right |
| 10 | **F6** until the outline is in the details on the right, then **Tab** | The outline reaches the links and copy buttons of "What to do about it" one by one 📷 |
| 11 | **Alt+Left** | The details go back one step; the outline is still visible somewhere sensible (note where) |
| 12 | **Ctrl+K**, type `time`, **Down**, **Down** | The palette opens with the outline (or highlight) on its search box, then on the second result row 📷 |
| 13 | **Esc** | The palette closes and the outline is back exactly where it was before step 12 |
| 14 | **Ctrl+4**, then **Tab** until a node of the map has the outline | The outline on one map node (CA, address or host) 📷 |
| 15 | Select the **Explain** button with Tab and press **Space** twice | Explain mode turns on and off; the outline stays on the button |

**Report back:** for each step, OK or what you saw instead (and the screenshot if there is one). The steps where the outline disappears,
jumps to a place you did not expect, or is too faint to see in light and in dark theme (switch with the theme button in the title bar and
repeat steps 1, 6 and 12) are the findings. When done, record "F-43 done" with the date in `docs/REVIEW-FINAL.md`.

## For GUI review rounds: the full frame set (FIX-3, from REVIEW-GUI-1)

Every GUI round, the builder's and the independent judge's, renders and looks at the **full** frame set, not a chosen subset. One call
of the developer tool `Render-MspkiReviewSet.ps1` renders it (it lives in the repository's developer tools folder and is never shipped):
`-UserResults <normal-user results.json> -AdminResults <administrator results.json>`.

- **A normal-user run** (made by the owner from a standard-account window; `RunInfo.IsAdmin` is false, the tool refuses anything else) and
  **an administrator run**. Some defects show only in one of them (REVIEW-GUI-1 D4 was visible only in the normal-user run).
- **The simulator's estate sample** (two hierarchies, an offline root, issued certificates read: the populated state).
- **Every state of the issued-certificates view**: not requested, component not present, permission denied, populated, capped, partial
  (for the five that are not the populated sample, only the "CAs and templates" frames are kept).
- Each in the light and the dark theme, at the window's minimum size and at 1920 x 1080.

The frames go to `out\review-set\<time>\` with an index (`review-set.txt`: each set, its frame count and time). The lab runs hold real
names: the frames stay under `out\` and are never committed. A round whose report does not say it looked at this set is incomplete.

## For developers and sessions: leave nothing running (RECOVER-1)

Sessions run unattended on a desktop the owner also uses. On 2026-12-02 the owner found about 25 windows left there that answered every
click with a beep, and had to restart the computer. Since then every session ends with nothing of the product or its tests running:

- **Run the suite with the harness**, not with `Invoke-Pester` in your own window:
  `powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1` (optional `-Path tests\A.Tests.ps1,tests\B.Tests.ps1`,
  `-TimeoutMinutes 90`, `-ResultFile <file>`). It runs Pester in its own process, so every window a test makes belongs to that process;
  past the time limit, or when the run is interrupted, that process and everything it started are ended. Then it runs the leftover check.
  The test process inherits your environment. The history checks, the release zip and the review-set renderer need `git`: the harness
  looks for it on PATH and then in its usual places (Git for Windows for all users or for this user, a portable copy in a `tools` folder
  beside the repository) and puts the folder it found on the path of the test process only. When the repository folder belongs to another
  account it tells git to trust that folder for the same process only; no git configuration is written. A full suite with no git, or
  with a git that cannot read the repository, is refused within seconds in one plain line (exit code 4, no test run, nothing failed),
  as a full suite on a desktop below 1920 x 1080 is. `-CheckOnly` says on a `Git:` line where git is. Set `MSPKI_PRIVATE_NAMES_FILE` for
  the private-name history check.
- **The leftover check** (`-CheckOnly`) lists every process and window of the product or its tests that is still there: a PowerShell
  process running a test, an entry script or a developer tool; a message box or WPF window of any PowerShell process; and any window whose
  title shows product content (the product window, a report, an executive summary, the demo site in a browser). Exit code 0 means clean.
  The full suite runs the same check as its last test file (`tests\zzz-NoLeftovers.Tests.ps1`), which also fails if any test tried to show
  a dialog or hand a file to the shell, or if a window test ran over its time limit.
- **At the start and at the end of every session**: `powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1 -CheckOnly`.
  A session is not finished until it reports "clean".
- In tests, the GUI never shows a Windows message box or the open-file dialog and never hands a file to the shell: the one seam
  `Assert-MspkiGuiNoTestDialog` refuses it and the test fails at once (tests\TestHelpers.ps1 turns the guard on). Window tests run their
  window through `Invoke-TestStaWindow` (a time limit that closes the window and stops the script) and `Close-TestStaRunspace` in `finally`.

**Closing leftover windows by hand** (if the check is not clean, or a window will not respond):

1. `powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1 -CheckOnly -CloseLeftovers` asks each leftover PowerShell window to
   close (like its X button) and ends leftover test processes. It never closes another program's window (a browser showing a report): close
   those yourself.
2. If a window still beeps when clicked, a hidden dialog owns it. Press **Alt+Tab** and look for a small window titled "MSPKI Health
   Check" or with a warning icon: answer it with **Enter** or **Esc**.
3. Still stuck: **Ctrl+Shift+Esc** (Task Manager) > **Processes** > end **Windows PowerShell** entries whose command line (right-click >
   Properties, or the "Command line" column) names `tests\`, `Start-MspkiHealthCheckGui.ps1` or `Invoke-MspkiHealthCheck.ps1`. Their
   windows close with them. Never end the PowerShell window that runs the Claude Code session itself.
4. If even Task Manager does not respond, sign out and in again (**Ctrl+Alt+Del** > **Sign out**) before restarting the computer.

## What to report

Start every report with the version text from **Ctrl+K, About** (see "Which version you have"). For each step that did not behave as
described: the step number, what you did, what you expected and what you saw. Also report:

- a result that you know is wrong (a CA listed as unreachable that is up, a certificate reported as expired that is not);
- a **Fail** on a web address that other computers reach fine;
- any text that you did not understand;
- anything marked **Error** with `INTERNAL_ERROR`.

Then send `results.json` and `run.log` from the run folder (`out\<date-time>\`; the Run log page has **Open the run folder**).

**Warning: these files contain real names.** They hold the names of your servers, domains, CAs, templates, accounts and web addresses.
Treat them like any other internal document.

- **Never commit them to git, and never post them publicly** (no issue tracker, public chat or forum). The project is public on the
  internet.
- Send them only through a private channel to the person who asked for them. A zip file is fine.
- `report.html`, `findings.csv`, the executive summary, exported CSV and PNG files and screenshots contain the same names: the same rule
  applies.

## The run folder

Every run writes a new folder named like `out\20261121-093015\` (year, month, day, hour, minute, second):

| File | What it is |
|---|---|
| `report.html` | The full report. It opens in a browser and works offline. |
| `findings.csv` | The same results as a table for Excel. |
| `results.json` | Every result with its evidence, and how the run went. **Send this file back.** The window opens it with Ctrl+O. |
| `run.log` | A step-by-step diary of the run with times. **Send this file back.** |
| `endpoints.csv` | Every address that was found, with who names it and what it answered. |
| `template-matrix.csv` | Which certificate template is published on which CA. |
| `local-certificates.csv` | The certificates of this computer and of the account that ran the check. |
| `decommission-readiness.csv` | For each CA: what still depends on it. |
| `QuantumInventory.csv`, `QuantumInventory.json` | The keys and signatures that were found, for the page Quantum Readiness. |
| `ca-certificate-<name>-<number>.cer` | One file for each CA certificate that was found (public certificates, no keys). |
| `executive-summary.html` | Only when you made one (step 9). |
| `migration-plan.html`, `migration-plan.json`, `migration-compare.json` | Only when you saved a migration plan, or compared two runs, into this folder. |

## The command line (optional)

The same check runs without the window: `.\Invoke-MspkiHealthCheck.ps1` in Windows PowerShell 5.1. It writes the same folder and ends
with an exit code (type `$LASTEXITCODE` to see it again):

| Exit code | Meaning |
|---|---|
| 0 | Everything passed or did not apply. |
| 2 | Some information worth a look, no warnings. |
| 3 | At least one warning. |
| 4 | At least one failure, for example an expired certificate or a web address that does not answer. |
| 5 | The run is incomplete: a check could not be completed (not supported on this computer, an error, a CA that did not answer for an unknown reason, a service that could not be tested), or you stopped it. A check that is not applicable or skipped by design does not count. |
| 6 | The run is incomplete because the account lacks permission for checks a normal user is expected to complete. Checks that only an administrator can complete do not cause it. |

## What the tool does and does not do

- It only reads. It does not enroll, request, revoke, publish, restart or change anything.
- It only contacts addresses it found in Active Directory, in the CAs, in certificates and CRLs, or in local policy. It does not scan
  your network.
- Web checks are plain anonymous requests. They do not send your credentials and do not use a proxy (unless you turn on "Use the system
  proxy" in **Run options**).
- It does not send the anonymous request to the NDES admin page unless you turn it on in Run options, because on a wrongly configured
  server that request makes the server create a challenge password. Leave it off for these tests.
- It does not contact directory servers outside your forest, even if a certificate names one.
- It needs no extra software: only Windows PowerShell 5.1 and what comes with Windows.

## If something goes wrong

| What you see | What to do |
|---|---|
| "Running scripts is disabled on this system" | Ask your administrator. Do not turn the execution policy off. |
| "... is not digitally signed. You cannot run this script on the current system" (the company allows only signed scripts: an AllSigned policy or AppLocker) | The test release is **not signed** in this round. Ask your administrator to allow or sign the tool's folder for the test, or use another computer where that is allowed. Never bypass the policy (no `-ExecutionPolicy Bypass`, no copying the code into another window). Nothing was changed. |
| "cannot run in this PowerShell session ... Constrained Language Mode" | Windows restricts unsigned scripts here (AppLocker or Windows Defender Application Control). Ask the administrator who manages that policy to allow or sign the scripts, or use another computer. Nothing was changed. |
| The window says this computer is not joined to a domain | Use a domain-joined computer (or see step 14 for a laptop away from the office). |
| It is very slow | Wait, or lower "Timeout per probe" in **Run options**. Esc stops the run and keeps what it found. |
| You only want to see that it starts | In **Run options** tick "Skip network (read Active Directory only)". No other server is contacted. |
| Many "permission denied" results | Normal for a normal user. See step 15. |
| The window stops answering | Wait one minute, then close it, and report the step and the last lines of the Run log (`run.log` in the run folder). |
