# Frame log with context: plan (2026-12-18)

Status: PLAN ONLY. Nothing built. Needs the user's OK (open decisions at the end).

## Why

A player (Papyrus, mage, Forever, BetterBlizzFrames loaded) says his player frame hides for half a second and
comes back. Two `/cine log` files and a Frame log screenshot (`/cine why`, Frame log, Only Player Frame) came back,
and none of them could say what the frame did:

- The frame's alpha reads secret on Forever (rules `forever.alpha.secret-sticks`, `forever.alpha.effective-nil`),
  so most lines read "set its opacity" with no value.
- Writes within MERGE (1 s) fold into one line (`AddLine`, UI/WhyChanges.lua:195), so a half-second dip is
  inside a line.
- A line has no fight or Calm Timer state, so it cannot be matched to what the player was doing.

What it DID settle (run so far): only Cinematic wrote to his player frame (no other addon). That stays useful.

Runs 1-7 of the calmhp test (Tools/tests/calm-hp-flash.md) did not reproduce it. Without more data from the
player's side we are guessing. This makes his own paste carry the data.

## What gets added to each line

All plain values we already hold on our own entry for that frame (`state.entry`), read when a line is made or
merged, never per write:

| Field | Source | Why |
|---|---|---|
| `fight` | `InCombatLockdown()` (flag) | in a fight or not |
| `calm` | `ns.AfterFightCause()` -> cause, seconds ago | Calm Timer open, which cause |
| `fade` | `entry.alpha` (our own fade, plain) | where OUR fade was |
| `target` | `entry.fadeTarget` | which way it was going |
| `curve` | `entry.curveDrawn` | the game's secret curve drawing it |
| `ease` | `entry.ease and entry.ease.n` | the ease moving (the 1.5 s moves) |
| `share` | `entry.manaSecret` set / nil | frame follows health/power share |
| burst | first `at`, last `at`, write count, last write secret? | a dip's length as a gap, not hidden |

A merged line keeps the state of its FIRST write (what started it) and of its LAST (where it ended), so
`start -> end` reads as one line: `fight no, calm 3s fight, fade 1.00 -> 0.00, curve no -> yes, ease 0 -> 1`.

Not added, cannot be: the actual opacity and health (secret on Forever). Said plainly in the panel's heading.

## Where it shows

1. Copy log (`CopyLog`, UI/WhyChanges.lua:706): one more indented line under each line with the fields
   above, plus a burst line (`3 writes over 1.50 s, last secret`). This is what a player pastes.
2. The panel row: the existing text unchanged; the fields in the row's tooltip only (no layout change, so no
   Menu Lab or overlap work).
3. Fold lines (CineMode switching ~170 frames): the context of the burst's first write only, once.

## Files

- `UI/WhyChanges.lua`: a `Context(state, line)` helper called from `AddLine` (new line: fill start; merge:
  fill end, `line.writes += 1`); `CopyLog` prints it; row tooltip prints it. English text only now (no
  translations till release, memory rule).
- `Tools/offline/whychanges.lua`: new checks (below).
- `Dev/CalmHpTest.lua`: a step check that the frame log's lines match the test's own sampler (below).
- `Tools/tests/why-changes.md`: ledger row.
- Not touched: Frames.lua, Core.lua (read-only calls), settings, saved variables.

## Performance (written before coding, per AGENTS.md)

- Runs: when a line is made or merged: a few lines a second at most (STACKS_MAX = 40 stacks/s already caps
  the expensive path; the context read is cheaper than the stack read it follows).
- Reads: `InCombatLockdown`, `ns.AfterFightCause` (a table read and a subtraction; check it allocates nothing),
  six fields of an existing table.
- Allocation: none per write; one small table per line, made with the line (lines are capped at
  LINES_MAX_ALL = 200). Reuse fields on the line table instead of a nested table.
- Panel shut: nothing runs (hooks only count, as now). Header comment of the file (the "Cost" paragraph) gets
  the new line.
- Measure: Tools/offline run with the fold of ~170 frames and a burst of writes, before and after: ms per
  write and bytes allocated. Must be within noise of today's.

## Tests

Offline (`python -I Tools/offline/run.py Tools/offline/whychanges.lua`, forever and retail):

1. A merged fade keeps first and last context (fight/calm/fade/target) and a write count.
2. A dip: write 0, 0.5 s gap, write 1.0 -> two bursts with the gap recorded, not one line.
3. Secret write: the line says secret; context still plain; no error.
4. Fold line: one context, not 170.
5. Copy log prints the context under each line; nothing for a line with no entry.
6. Caps: still LINES_MAX_ALL; no growth when the panel is shut.
7. A nil `ns.AfterFightCause` (a part left out) prints no calm field instead of erroring (module stand-ins trap).

In game (one run, `calmhp`, regen step):

8. Open the Frame log on the player frame during the watch (the test logs `/cine why`'s copy text through
   `ns.WhyCopyText` or the same builder, a small exported function), then check: its fight and calm fields
   agree with the test's own sampler lines (`calm fight FIGHT` / `calm nil` at the same seconds), and the plain
   100% line appears where the sampler's fade reaches 1.00. This is the first test that the log is TRUE.
9. Errors block empty; shots still show the reference HP bar.

## Existing players

No setting, saved key, default or profile changes. Panel text only. Declared in Tools/upgrade-declared.txt as
"no change" if the check asks. Not listed in What's new (a dev/support tool on a page few use) unless
/whats-new says otherwise at commit time.

## Order (one build, one run, one commit; no phases)

1. Build helper + AddLine/CopyLog/tooltip changes.
2. Offline checks 1-7, luacheck, offline perf compare.
3. Export a copy-text builder and add check 8 to calmhp.
4. Queue ONE run: `calmhp regen`, hands off after the fight. Read the log, open every shot.
5. Update ledger; commit (pre-commit hook as usual; What's new skill first).

## Open decisions (the user's)

1. Player-facing or dev only? Player-facing makes pasted logs longer (about +1 line per entry) but it is the
   point of the change. Recommended: player-facing, behind the existing Copy log button only.
2. Keep the half-second gaps: record burst starts/ends always, or only for frames whose line is secret
   (cheaper)? Recommended: always, it is a few numbers.
3. Reply to Papyrus: wait for the build and ask for ONE fresh Frame log copy, rather than asking for more
   screenshots now. Nothing sent to him yet.

## Not known (do not treat as causes)

- Whether the player's flash is on screen at all, or what triggers it (class, combat flow, BetterBlizzFrames,
  the 0.5 s ease gap are only candidates).
- That his "set its opacity" bursts are the ease; they match its 2 s spacing, unverified on his side.
