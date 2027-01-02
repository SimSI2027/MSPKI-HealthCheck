# GUI-10: the way in (January 2027)

The product is right and rich. This session makes the way into it effortless. It changes words and layout only: no engine rule, finding,
score, catalog entry or planner logic. The page below was written before the first change; "As built" at the end says what was done.

## 1. The first five minutes, as three people

Walked on the build of 1 January 2027 with a real run of the lab (284 findings, 12 warnings, score "84 or lower") at 1360 x 860 and at the
smallest window size, and with the demo world.

**The administrator with a problem** is tired and something is broken. She presses Run, waits a minute and a half, reads the headline and
opens the first action. The finding explains the fault well. Then the page says "Several causes fit, and this run cannot tell which one it
is", in one paragraph, and lists three causes with the same weight. She does not know which to try, and the look that decides is the last
sentence of that paragraph. This is the product's most common answer: for 82 of the 145 topics with several causes it is the only one a
run can give.

**The manager** looks over her shoulder for ten seconds. He sees "84", "Needs attention" and a headline. He asks two things the page
answers only in pieces: how sure is this, and what was not looked at. The pieces are under the ring, in the second sentence of the
headline, in a purple badge and in a grey line.

**The student** has never seen a CA. The welcome card tells him that the tool is safe and what to press, but not what he will get or how
long it takes, and Learn is an alphabetical list of sixty words with no place to begin. While the run is going he opens the map page, and
it tells him to run the health check.

## 2. The eight moments, ranked

| # | Who | The moment of hesitation | The one change |
|---|---|---|---|
| 1 | Administrator | "Several causes fit" reads like a shrug; the deciding look hides in a paragraph | One card, built like a good doctor's answer: what fits, what this run ruled out and by which evidence, the one quick look, what each result of the look means, what to do then. "This run found the cause" gets its own shape, word and icon, so the two differ at a glance without colour. The report and the copied text say the same |
| 2 | Manager | "How sure?" and "What was not checked?" are answered in four places | Two lines with a name each, always in the same place under the headline: **How sure** and **Not checked**. They are there also when the answer is "every cause was found" or "nothing: all checks ran" |
| 3 | Student | Learn has no beginning | A learning path of seven stops of about two minutes, built from his own PKI when a run exists and from the demo world when none does. Each stop shows the real thing in the window. Progress is kept, every stop can be skipped, and an expert never has to see it |
| 4 | All | During a run, the other pages say "Run the health check"; after Cancel, nothing near the eye says that the run is stopping | Every page that waits says that the run is going on, with its stage, and fills by itself. The hero says "Stopping: what was found so far is being saved" |
| 5 | Student, manager | Before the first run: how long, what do I get, and where do I go if I only want to understand | The welcome card says what comes out and that a run can be cancelled and keeps what it found, and offers the learning path beside Run and Open |
| 6 | Administrator | The keys are in tooltips, the palette and two documents, never in one list; the theme button cannot be reached with Tab | One list of all keys inside the window (Shift+F1, the palette, Learn). The theme button is a Tab stop |
| 7 | Manager (wide screen) | At 3,840 pixels a line runs across the whole screen; a count stands 1,900 pixels from its text | Pages keep a largest reading width and stay together in the middle |
| 8 | All | The same state has different words from page to page: "No results yet", "Run the health check, or open an earlier run, to see ...", "Nothing needs action" | One voice: one sentence pattern for "no run yet", "the run is going on", "could not check" and "nothing to do", written down in `docs/GUI-DESIGN.md` and held by a test |

The "New here?" note is part of moments 3 and 5: it offers the learning path as well as the tour, and stays on one line at the smallest size.

## 3. Rules kept

- Nothing here changes the score, the exit code, a finding or the order of the causes. The card of moment 1 only shows what the engine
  already decided: its conclusion, its ranking, its evidence and the quick look of `src/Knowledge/Diagnosis.Evidence.psd1`.
- The learning path is part of the product. It never changes score or exit code, and it teaches only what a public source confirms: every
  stop names its sources, and `tests/Gui10.LearningPath.Tests.ps1` holds that.
- Every status keeps an icon and a word. Keyboard, screen reader names, the three themes, the smallest size, 125 % and 150 %, and the
  speed limits hold for everything that was touched.
