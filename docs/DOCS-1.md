# DOCS-1: public documents made true for the build at HEAD (2026-12-08)

Documents only: no code, test, catalog entry, entry state, image, version or lab change.

## 1. AUDIT-6B findings 51 to 54

| Finding | What changed |
|---|---|
| A6B-51 | README "Safety" already described the administrator's remote registry read (added earlier). Added: the IIS state read, the watch-list handshake, the direct DNS and global catalog questions, and IIS in the warning to the security team. USER-GUIDE now warns the security team too, and its privacy box says that the issued-certificate option writes requester account names to `results.json` and `issued-certificates.csv`. |
| A6B-52 | (a) "Each script proven" replaced by the rule of today (offered only for a confirmed cause) and the entry states. (b) "A clean-up script refuses a CA whose host still answers" removed; the guide says to read each script's Safety text and that a script cannot know everything. (c) and (d) the RP-44 sentence and the RP-37 to RP-41 pairing are gone with the rewritten CHANGELOG. (e) `docs/TEST-ROUND-1.md` unchanged: its exit criterion is a goal of the test round, not a claim about the build; the defects that had already broken it (A6B-01, A6B-10) have since been worked on. |
| A6B-53 | OCSP request count corrected (README, CHANGELOG). "An administrator-only check does not make a run incomplete" is kept: the one exception was closed in FIX-6 (A6B-27). "Cause not known" for a stopped CA service now says it appears only when the account is refused. USER-GUIDE no longer names a session. README names the test harness, not `Invoke-Pester`. |
| A6B-54 | Playbook: the first hand-run records of RP-01 to RP-05 moved to the end and marked as history; entry format describes what the entries really hold; stale "Proven fixes" paragraph replaced; new index by finding with one line per entry on how the lab puts the fault there; RP-37 and RP-41 state lines now say under revision. Lab guide: new title; `root-ca02` no longer "left running". The broken path the audit names was not found. Left as is: lab guide headings that carry session names. |

## 2. Other work
- Catalog statements: 44 entries, 27 Offerable, 16 Under revision, 1 Withdrawn (`docs/FIX-12.md` section 4) in README, USER-GUIDE,
  CHANGELOG and the playbook; dated status notes in REQUIREMENTS, ROADMAP and FIX-MODE 12.8 are marked as history. RP-16, 19, 28, 32
  and 34 are described by their current state only.
- Router rules for the forest trust: `docs/LAB-BUILD.md` section 13 (new 13.9) and one line in `docs/SCENARIOS.md` now say they are
  applied and proven (28 of 30 checks; the 2 failures are the partner forest's selective authentication).
- User rules since D27 added to README ("Rules worth knowing") and the user guide.
- `docs/CHANGELOG.md`: "Unreleased" draft (Added, Changed, Fixed, Safety). It replaces the earlier session-by-session text.
- Links: every Markdown link in the tracked documents resolves; one wrong test file name in `docs/GUI-DESIGN.md` corrected.
