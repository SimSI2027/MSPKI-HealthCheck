# NIGHT-3: catalog hardening (exit codes, CA restarts, RP-37's undo)

Session NIGHT-3, 2026-12-10, unattended (owner-approved prompt, D10). Branch `feature/catalog-hardening`, made from `main`; never merged,
`main` never changed. Part 0 (the Migration Planner rights items and the NDES teaching fault) is on `feature/migration-planner`
(`docs/MIG-2.md` §5 and §6). Generic names only (`docs/NAMING.md`); the real names, the write-ahead ledger and every log are private.

## Owner decisions applied (CLAUDE.md on this branch, D74 to D77)

Numbered from D74 because `feature/migration-planner` already holds D71 to D73.

| Decision | What it asks | Where it shows |
|---|---|---|
| D74 (F11-2) | Every catalog entry follows the exit-code convention: 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway (use the printed backup). No entry ends by throwing an error block. | 40 of 44 entries (below) |
| D75 (D45) | Every entry that restarts Certificate Services waits for the CA to answer: a read every 2 s, up to 60 s, as RP-01. Its printed undo line waits too. | RP-05, 06, 07, 08, 09, 26, 36 |
| D76 (F15-2) | RP-37's undo restores every value it removed (D60); its state is decided by the next independent check. | Part 2 |
| D77 | On this branch an Offerable entry whose script changes goes Under revision and comes back only after a passed live cycle of this build in this session. Main's states never change. | Every changed Offerable entry |

## The convention as built

- **One result block, word for word in every converted entry** (`tests/CatalogBlocks.ps1`, the canonical text): `$changed` and `$undo`,
  `Exit-Result <code> '<one plain sentence>'` (prints the sentence, then the undo line once there is one, then exits), and a `trap` that
  turns any unexpected error into exit 1 ("Nothing was changed") before the change and exit 2 ("stopped partway", with the backup folder
  and the undo line) after it. `$changed = $true` is set on the line before the first change.
- **A header line** in each script's help block, before "Undo:": `Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was
  changed; 2 = stopped partway (...)`.
- **The CA restart block** (D75) for the entries that restart Certificate Services: a settle wait before the change (up to 60 s, a read
  every 2 s; a CA that is stopped is refused with exit 1 and nothing changed, because a restart would start a CA that may be stopped on
  purpose), then stop, start and ask the CA (`certutil -ping` against its own configuration) every 2 s until it answers, up to 60 s.
  A CA that does not answer is exit 2 with one plain sentence. The printed undo line ends with the same wait ("The CA answers again.").
- **Unit tests**: `tests/Night3.CatalogHelpers.Tests.ps1` (the blocks themselves) and `tests/Night3.CatalogConvention.Tests.ps1` (every
  converted entry: the block word for word, no `throw`, no top-level `return`, every exit prints a "Result:" line, 1 says nothing was
  changed, 2 says stopped partway, no exit 1 after the change, the restart block where a restart is made). Each entry was added red
  (failing on the old text), then made green.

## Part 1: Offerable entries, by how often a live run offers them

Every cycle followed the per-scenario procedure: write-ahead ledger entry with the exact restore, fault injected only on the component the
entry repairs, the old build (`main`) and the new build run as the administrator and as the standard user, the offer checked (old build:
offered; new build: not offered while Under revision, offered when treated as Offerable), refusals, fix, the printed undo (or the entry's
own undo), fix again, a second run ("nothing to do", exit 0), the restore check, and final runs of both accounts equal to the baseline.
Every backup folder was checked (Administrators and SYSTEM only), copied privately by hash and removed.

| Entry | Where (generic) | Fault | Result |
|---|---|---|---|
| RP-42 | the management computer (web01) | the lab's own baseline fault (`Example-Sub-CA` missing from Cert Publishers of the second tree) | Passed; refusals exit 1; Offerable |
| RP-04 | AD (NTAuthCertificates) | an earlier certificate of `Example-Sub-CA` published again | Passed; refusal of the current certificate exit 1; Offerable |
| RP-38, 39, 40 | AD only | a ghost CA (`TEST-...-Ghost, CA+3`, comma and plus sign) with AIA, CDP and KRA objects | Passed; refusal with a live host exit 1, no backup; undo hash-equal; Offerable |
| RP-12 | AD (`Example-Sub-CA`'s Enrollment Services object) | a published template name with no template object (a clearly named test name) | Passed; Offerable |
| RP-35 | AD (`Example-Sub-CA2`'s Enrollment Services object) | one template name removed | Passed; refusals (ESC1-like template, unknown template) exit 1; Offerable |
| RP-11 | AD (`Example-Sub-CA2`'s AIA object) | the current certificate replaced by another one | Passed; refusals exit 1; Offerable |
| RP-22 | web01 (`/pki`) | double escaping off | Passed; refusals exit 1; no IIS-store backups; Offerable |
| RP-13 | AD (`Example-Sub-CA`'s CDP object) | an older delta CRL written back to the directory only (no CRL made on any CA) | Passed; Offerable |
| RP-09 | sub-ca02 | CA security entry (ESC7 pattern) | Passed; refusals: not a CA host, default administrator entry, CA stopped; CA answered after 5 s; Offerable |
| RP-08 | sub-ca02 | request encryption not enforced | Passed; Offerable |
| RP-36 | sub-ca02 | renew-on-behalf flag missing | Passed (the old time-out parameter removed: the shared wait replaces it); Offerable |
| RP-26 | sub-ca02 | SID extension disabled | Passed; Offerable |
| RP-07 | sub-ca02 | subject alternative names from request attributes (ESC6) | Passed; Offerable |
| RP-18 | root-ca01 | Online Responder service stopped | Passed; the undo left the revocation configurations in error, the fix cleared them; Offerable |
| RP-10 | AD (NTAuthCertificates) | `Example-Root-CA`'s certificate removed | Passed; refusal of a certificate no Enterprise CA holds (`Example-Root-CA2`) exit 1; Offerable |
| RP-21 | web01 (`/pki`) | `.crl` served as `text/plain` | First cycle found a flaw (below); fixed, cycle repeated and passed; Offerable |
| RP-17 | AD (`Example-Sub-CA3`'s template list) | the NDES template removed | Passed; the CA reloaded its list about two minutes after the fix; Offerable |

**Not converted, still Offerable (recorded, not counted as failures):** RP-20 (its fix publishes a new CRL on a CA, which this session
may not do), RP-16 and RP-34 (their fix changes IIS Windows-authentication settings, which this session may not touch). Converting their
text would have made them Under revision (D77) with no permitted live proof. They keep main's text, which ends with `throw`.

**Already converted before this session:** RP-01, 03, 15, 19, 24, 28 (FIX-11, FIX-12); unchanged.

### What the cycles found

- **RP-21 accepted a mistyped folder.** `appcmd` accepts any path under a site, so the "not an IIS path" refusal never fired: a run with a
  folder that does not exist wrote a configuration block for it, could not verify, and ended with exit 2 (honest, but a leftover). Main's
  script has the same flaw. The script now checks, before the backup, that the site exists and that the test address lies inside the
  folder (exit 1, no backup otherwise); a unit test pins it (red, then green). The stray block was removed (the configuration file is
  hash-equal to the copy taken before) and the cycle was repeated on the corrected build.
- **Main's RP-37 crashes on a CA name with a comma** ("invalid dn syntax") and still ends with exit 0 (Part 2).
- **RP-10:** after the undo and the fix the directory returns NTAuth's values in another order. The set is the same; the order carries no
  meaning and cannot be set.
- **RP-17:** the CA reads its template list from the directory on its own schedule; a reading taken right after the fix shows the expected
  "AD and CA differ" warning until the CA reloads (about two minutes here). The script already says so.

## Step 5: Under revision entries (text and tests only)

RP-02, 05, 06, 14, 23, 25, 29, 30, 31, 32, 41, 43, 44, 45 follow the convention; RP-05 and RP-06 also carry the restart block. Their
states are unchanged: each is held by something outside this session (an owner decision, an engine gap that leaves the cause
unconfirmable, or an independent check), so no live cycle could change it. Two text decisions: RP-32 and RP-25 report exit 2 after a
rollback or a pool restart (they acted, so "nothing was changed" would not be honest); RP-43's list-only run (no rule named) is exit 1.
RP-33 stays Withdrawn and unchanged.

## Part 2: RP-37's undo (F15-2, D60)

- **Red.** Four unit tests failed on main's text: the backup kept only a fixed list of eleven attributes and the access list; the undo
  set the access list through `$n.ObjectSecurity` (the ADSI adapter resolves that to an attribute); nothing named what an undo cannot give
  back; the CA name went into the path unescaped. Live, on the ghost CA, main's script stopped with "invalid dn syntax" and exit 0.
- **Green.** RP-37 now uses RP-38 to RP-40's proven pattern: every value of the object goes to one backup record, with the whole
  security descriptor read through `.psbase` (owner, group, access list, and the audit list when readable); the lines "Undo cannot
  restore:" (the GUID and the creation and change stamps the directory sets itself) are printed before anything changes; CA names are
  escaped (RFC 4514 in paths, RFC 4515 in filters); every ending follows the convention. It still refuses while the CA's AIA, CDP, KRA or
  NTAuth entries remain, and still proves retirement from the DNS servers of the host's own domain and the directory.
- **Ghost-CA cycle** (test objects only): refusals with exit 1 while the ghost's AIA, CDP and KRA existed and while its host name pointed
  at a live computer; the product named the ghost with the confirmed cause "retired CA host" for both accounts; the offered text removed
  the object (exit 0); the printed undo re-created it **hash-equal** (eight values, owner Enterprise Admins, an explicit access entry and
  the audit list); fix again (exit 0); second run nothing to do (exit 0); the ghost removed; the Public Key Services snapshot and
  NTAuthCertificates equal to before; final runs equal to the baseline.
- **State:** Under revision, as D76 says; the next independent check decides.

## Entry states on this branch

| State | Main | This branch | Entries |
|---|---|---|---|
| Offerable | 27 | 27 | RP-01, 03, 04, 07, 08, 09, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21, 22, 24, 26, 28, 34, 35, 36, 38, 39, 40, 42 |
| Under revision | 16 | 16 | RP-02, 05, 06, 14, 15, 23, 25, 29, 30, 31, 32, 37, 41, 43, 44, 45 |
| Withdrawn | 1 | 1 | RP-33 |
| **Follow the convention** | 6 | **40 of 44** | all but RP-16, RP-20, RP-34 (Offerable, not converted) and RP-33 (Withdrawn) |

Every Offerable entry whose text changed went Under revision and came back after its own passed cycle (D77), so the counts equal main's.

## Finish checks

- **Full suite** (through `tests/Invoke-MspkiTestSuite.ps1`, desktop 3840 x 1080): 4596 run, 4592 passed, 0 failed, 4 skipped,
  29 min 29 s; leftover check "clean".
- **Final runs against DAY-3's runs of `main`**, both accounts: same exit code (3) and the same 281 (administrator) and 274 (standard
  user) findings. The one difference, the same for both: the legacy root's base CRL passed 75% of its lifetime between the runs (74.1%
  then 76.7%, Pass then Warning "expiring"); time alone, no lab change (this session may not publish a CRL).
- **Lab:** every change restored and restore-checked (19 ledger entries, all DONE); no backup folder, script copy or test object left on
  any host; the Public Key Services snapshot and NTAuthCertificates equal to the values before the cycles that touched them.

## What remains

- RP-16, RP-20, RP-34: convert when a session may prove them live (an IIS-authentication change, a CRL published on a CA), or with an
  owner decision to convert the text and leave them Under revision.
- RP-33 (Withdrawn): convert with its rebuild.
- RP-37: the independent check of the rebuilt undo (D76).
- The Under revision entries keep their own open items (owner decisions and engine gaps in `docs/ROADMAP.md`).
