# Automated tester (developer only)

Drives the **real** MSPKI Health Check window from outside its process, the way a person would, and records evidence for each
TESTING.md step. Never shipped and never referenced by `src\`, the entry scripts or `demo\`.

- `TesterUia.ps1`: the harness. Starts the window (Windows PowerShell 5.1, STA, normal user) with its output under
  `out\test-round-0\runs`, finds controls by their **accessible names** with the in-box UI Automation client, presses them, sends keys
  (F5, Ctrl+K, F6, Tab, Alt+Left, Esc), reads the clipboard, takes screenshots, and reads what is on screen with the in-box Windows OCR
  (`Windows.Media.Ocr`). Every check is recorded with a screenshot and the text read from the window.
- `TesterSteps*.ps1`: TESTING.md steps 0 to 13, the robustness scenarios (R1 five runs, R2 three cancels, R3 open the last five runs)
  and the high-contrast attempt (HC), one function per step.
- `TesterSteps5.ps1` (GUI-1): steps `PKI` (the "CAs and templates" page: hierarchy, matrix and issued certificates, keyboard only) and
  `KEYS` (Ctrl+1 to Ctrl+9 and F1 follow the navigation pane). These read the page through UI Automation, not OCR: page content is in
  the automation tree since the fix of defect A-1. Run them on an opened results file, for example the estate sample:
  `... Invoke-MspkiTesterRound.ps1 -Steps PKI,KEYS -OpenResults out\estate-sample\estate\results.json -Evidence <folder under out\>`.
- `TesterSteps6.ps1` (FINISH-1, FIX-7): `LIVE` (F5, a check run live in the window), `FIXJOBS` (every offered fix script: open,
  read the cause, copy, save; the saved file is looked for where the status line says it went), `CHOOSER` (a finding with several
  fitting scripts: the list, Tab to each "Open", the second chosen, copied and saved), `RETIRE` and `ADDR`. Since D28 only a live run
  offers fix scripts: run `-Steps LIVE,FIXJOBS,CHOOSER`; on a file opened from disk `FIXJOBS` checks the read-only report instead.
- `Invoke-MspkiTesterRound.ps1`: runs chosen steps in one window session, for example
  `powershell.exe -NoProfile -STA -File tools\dev\tester\Invoke-MspkiTesterRound.ps1 -Steps 0,1,2,3 -Theme Light -Scenario A`.
- `Export-MspkiTesterFindings.ps1`: flattens a results.json for the accuracy review.
- `Probe-MspkiTesterWindow.ps1`: saves the UI Automation tree of every page (to learn names).

## Why OCR and keyboard probing

In v0.1.0-test1 the page content is not in the UI Automation tree at all (test round 0, defect A-1: the TabControl template has no
`PART_SelectedContentHost`), and the focus inside a page is reported as the bare window. So the harness:

- finds and presses everything **outside** the pages by name (navigation, command bar, status bar, title bar, tour, palette);
- reaches page content with the keyboard and the command palette, as a keyboard user would;
- reads page content from the screen with OCR;
- finds a copy button or a check box in the details pane by pressing **Space** on each Tab stop and watching the clipboard and the
  run's `gui-state.json` (Space never follows a link).

Once A-1 is fixed, `Get-TesterControl` finds page controls by name too, and the OCR checks can be replaced by reading the texts.

## Rules

- Evidence goes to `out\test-round-0\` only (git-ignored). It holds **real names**: never commit it.
- The lab is for observation only. The harness runs the product as a standard user; it changes nothing on any server.
- The high-contrast scenario turns Windows high contrast on with the in-box shortcut and always turns it off again.
- The executive-summary step closes only the browser tab it opened (by its title).
