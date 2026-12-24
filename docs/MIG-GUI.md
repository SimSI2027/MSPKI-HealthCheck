# The "Plan a migration" page: design (MIG-GUI, 2026-12-24)

**For:** an administrator who has to move a CA and fears it. **Goal:** after ten minutes on this page they think "now I can do this".
**Built on:** the finished planner engine (`docs/MIGRATION-DESIGN.md`). The page computes nothing again: every verdict, word, step and
date is the engine's. **Rules it never bends:** it plans and never acts; it changes nothing and runs no command; it never changes the
PKI score or the exit code (owner decisions D110, D111 in `CLAUDE.md`).

## 1. The reader's journey: five steps, one rail

The page is one journey with a rail of five numbered steps across its top. One step is on show at a time; the rail is always there, so
the reader can go back and forth freely (it is a path, not a wizard that locks). Steps 2 to 5 open when a plan exists.

| Step | The reader asks | What the page answers with |
|---|---|---|
| **1. Choose a server** | "Which server can I plan for, and should I?" | Every PKI server of the run as a card: its name, what it is (CA server, offline root, server without a CA), its CAs, its roles in plain words, its Windows version when the directory names it, and **a reason to move it only when the run read one** (an older Windows release, a preview build, several jobs on one server). Under it, two optional boxes for the new server's name and Windows version, with the sentence that they are only words for the plan: nothing contacts the new server. One primary button: **Make the plan**. Below: six learning cards, so the first visit teaches before it asks. |
| **2. The answer** | "Can I do this, how hard is it, and what do I need?" | The verdict in words with its counts ("Ready with prerequisites: 3 prerequisites, 1 risk"), never a number. The complexity with the drivers that applied, by name. **"Before you start, you'll need:"** every right (where, the least-privilege alternative, its source) and every machine. **What was not read**, naming the exact right and host, in the quiet "needs rights" look: partial evidence is said in the heading, in a pill and in this box, and never looks like a fault. Then what must be done first (blockers, prerequisites, risks, what is not known), each with its evidence and the idea behind it, and the two checklists a tool cannot fill (consumers outside the PKI, other client networks). |
| **3. What depends on it** | "What moves, what stays, what must keep answering?" | The same facts as a picture and as a list. The picture is the **Migration view of the Discovery map** (section 2); this step leads to it with one button and holds the list form for keyboard and screen-reader users: every object with its state now, during the cutover and after, and the addresses that must keep answering, each with its remedy and its end date. |
| **4. The runbook** | "What exactly do I do, where, as whom, and how do I get back?" | The seven phases as a row of stages with their step counts and the reader's own ticks. One phase on show: its steps on the left, one step opened on the right with **machine, account and context, rights, why, command, expected result, how to check, and its way back**. "Copy command" and "Copy step" copy that one step. A value the run could not confirm stands out as a marked placeholder, in the list and in the command. |
| **5. Prove it** | "Did the move keep what it had to keep?" | Pick the run made before the move. The page compares it with the run on show: what stayed the same (the CA's key and certificates, its addresses, its CRL, its templates), what moved as planned, what stopped answering and what is left over, each with a word and an icon, and one line that counts them. |

**The offline root.** When the server chosen is an offline root, step 1 shows "Add evidence from the offline root": a results file made
by running the product on the root itself. The page shows its label (computer, date, age, "stale" after 30 days, "read-only"), every
refusal as the engine's sentence with its next step, and, wherever an accepted file is shown, the engine's sentence about forged files,
word for word.

**Exports.** One button writes the plan as Markdown, HTML and JSON into the run's folder with the engine's own writer and says where.

**States.** No results yet: what the page will show, and the Run button. A run in progress: "The plan is ready when the run finishes".
Results without a PKI server: said plainly. A plan being built: the rail shows "Building the plan" (the work is off the window's thread).
A results file opened from disk: the plan can be read, but "Copy" and "Export" are off, with one line that says why and "Run the health
check now" (the same boundary as fix scripts: live run or not).

## 2. The Migration view of the Discovery map

A third view beside "Map" and "Tree", never a second map page. It draws the engine's own view data: the same objects, ids and positions
in all three states (columns: servers; CA, key, database and roles; addresses; aliases; templates and consumers).

- **Three states, one switch:** Now, During cutover, After. An object never changes its place; what changes is its line of text (the
  engine's sentence for that state), its look, and the links. Going from Now to After, the links from the CA, its key and its database
  let go of the old server and are drawn to the new one: that is the moment the plan "clicks". With Windows animations off, nothing
  moves: the new state is simply shown.
- **Marked by shape and words, then colour:** the cutover order is a numbered circle; a blocker is an octagon with the word "Blocker";
  an address that must keep answering has a double outline and the words "Must keep answering" (its end date is in its details); the
  server that is not built yet, or switched off, has a dashed outline and says so. Evidence is a word with its icon on every object ("Confirmed", "Inferred",
  "Not known", "Needs rights", "Does not apply"); a link's line style follows its evidence and its tooltip says what the link means.
- **Beside the map:** with nothing selected, the step sequence by phase; selecting a step lights the objects it touches. With an object
  selected: what it is, its three states, its evidence lines, its remedy if it must coexist, the rules that concern it, and the runbook
  steps that touch it, each a button that opens that step on the planner's page.
- **Keys:** one Tab stop; the arrow keys move between objects; Enter opens one; Ctrl+0 fits the view, Ctrl+plus and Ctrl+minus zoom;
  Esc closes the object that is open.

## 3. Place, keys and words

- The eleventh working page, before Learn. **Ctrl+Shift+M** opens it and **Ctrl+Shift+Q** opens Quantum Readiness: the two planning
  pages, which stand apart from the health check, have a letter; Ctrl+1 to Ctrl+9 stay the first nine places; F1 stays Learn; Ctrl+0
  stays "fit" on the map. The keys are in the tooltips, the command palette, the README table and the user guide (the window has no
  key list of its own).
- The command palette also reaches: choose a server, the answer, the Migration view, the runbook, before and after, export.
- Ticks are the reader's own marks ("3 of 8 marked done"), kept with the run like the marks of the guided checks. The page never says
  that the product did, checked or finished a step.
- A rule or a step keeps the id the exported plan gives it, as a quiet tag, so the window and the written plan can be read side by side.

## 4. As built (what the session added to the design)

- **The servers are read when the results are shown**, in the background worker, with the rows of the Timeline and of "CAs and
  templates". The answer is kept, and the page builds its cards when it is opened (or at once, when it is the page on show): the
  first full suite showed that building them during the first show of a result kept the window without input for 171 ms (limit 166);
  with the answer kept it is 150 ms, as before this page existed. Measured from the key to the servers on show, median of five, each
  on a newly shown run: 91 ms (limit 120); about 6 ms every time after that.
- **The planner's answers carry their own request numbers.** Showing results starts a new generation of background work, which drops
  what was asked before; the planner asks in the last step of the show and judges its answers by its own numbers.
- **Twelve pages at the minimum height:** in a short window each line of the page list is 2 px lower, so the last page is not cut.
- **The card of an object on the map** has a border as its ground and a rectangle as its outline (only a shape can be dashed; only a
  border is seen by the contrast audits). The order badge of a selected object is outlined instead of filled.
- **Developer frames:** `tools\dev\Render-MspkiMigrationFrames.ps1` hands a results file over as a run of the window, because a plan
  from a file opened from disk is for reading only.

- **The button that makes the plan never scrolls away.** A run with ten servers has two screens of cards; "Make the plan" and its
  line stand in a bar under the list. For an offline root the line says that a results file made on the root can be added further
  down. The cards stand two in a row, and a row is as tall as its taller card (not as tall as the tallest card of the list).
- **The two cards of the answer keep their own height:** a short "How hard is it?" beside a long "What this run did not read" is not
  stretched into an empty box.
- **Fit on the map:** a real plan is tall (a column of templates), so shown whole it would sit at 60 % with text too small to read.
  "Fit" shows the whole plan only when that keeps it at 80 % or more; otherwise the plan fits the width and scrolls down.
- **Defects the tests found before a reader could** (each red first, then repaired): a run shown while the page was open left the page
  empty; a request made too early in the show was dropped; the page list was 12 px too tall at the minimum height; a selected object
  of the map failed the contrast audit; the icon of "Make the plan" had the colour of its button; the legend's order badge had no
  ground the audit could see; the step lists kept their rows' old width after the window was made smaller (7 px of the tick cut);
  marks missing from spoken names; rules that do not apply were not shown; a step without a way back showed nothing. The first full
  suite found six more: the first show of a result was held 171 ms by the planner's cards; a font size outside the type ramp and
  four bold texts (one weight for emphasis: SemiBold); a power-button icon for "Switched off" (now a ring); the rows of the map's
  list named in a shared style instead of in the list; a snapshot frame of the Findings page claimed as the planner's.

## 5. Decided against

| Not built | Why |
|---|---|
| A second map inside the planner's page | One map, one set of objects and ids (owner decision of NIGHT-2). Two pictures of the same PKI would drift apart. |
| Objects that change place between the three states | The eye loses them. Fixed places, changing links and words, make the difference between two states readable. |
| A readiness number, or a progress bar that fills | A number suggests precision the evidence cannot give; a filling bar suggests the product did the work. |
| "Copy all", a script export, a "Run" button | The runbook is read and done one step at a time by a person. The product never runs or assembles it. |
| Buttons for the scenarios not built yet | A dead button is a broken promise. The page says in one sentence what this version plans. |
| A wizard with Next and Back only | The reader must be able to jump: to the runbook from the map, back to the answer from a step. |
| A plan for every server at once | Ten plans cost seconds and answer a question nobody asked. A plan is built for the server chosen. |
| A guessed reason to move | Only what the run read: the Windows release from the computer account, a preview build, the roles found. |
| Hiding a step whose values are missing | The step is shown with its marked placeholder: the reader sees what to find out, and where it goes. |
| Copy and Export for a results file from disk | The same boundary as fix scripts: a file can be edited; commands are copied only from a live run. |
| Colour as the only mark | Every state has a shape or an icon and a word; the three themes and high contrast show the same facts. |
