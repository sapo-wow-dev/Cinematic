# Range Vision rows: test ledger

Range Vision's page rebuilt (2026-12-11, Tools/range-vision-alerts-plan.md):
a row per place (Look, Range, When), a Show in row each, the picked row's
looks as buttons, every art its own. Kit steps rows and tworows in
Dev/RangeHintTest.lua; dry run Tools/offline/rangerowskit.lua.

## Runs

- q23a9 (rangehint rows tworows, Forever): 16 pass, 1 fail, 1 skip. Fail: 2
  of Under you's 16 buttons not clear, the step didn't say why. Skip:
  tworows needed a melee attack, the user's level 6 mage has none.
- q3dab (same, Forever): tworows all pass on two ranged spells (Shoot 30,
  Fireball 35). The 2 buttons named: below the window's bottom, over Close
  (the page not scrolled to them: a test gap, not the page's).
- qad9d (rows, Forever): 17 pass, 0 fail, every button scrolled into view.
  The shots stopped at the last buttons: each row's Test unseen.

## Reevaluation before run 4

- Broke: run 1 lacked a log of what covered a button and assumed a melee
  attack on every character; run 2 found the scroll gap. Each fixed in its
  own small step and proven by the next run. Nothing in the page broke.
- Unknown: can the page scroll far enough to show each row's Test button
  (Under you's under 16 buttons, Nameplate's under 10), clear of Close and
  the window's edge?
- Covers: rows now scrolls to each row's Test and checks it shown and clear,
  its shot taken there; that answers it in one run, no action needed.

## Run 4: qe69c (rows, Forever)

22 pass, 0 fail. Every row's Test scrolled to, shown, clear; the shots show
Under you's Self highlight tick, Test and "Move it in Edit Mode." under its
16 buttons, and Nameplate's Test under its 10. Settled.

## Run 5: Self highlight its own row (rows tworows, Forever)

The user: "why isnt self highlight its own row?" Built: a sixth row (Look:
the game's parts, each mix; its own Range, When, Show in), the tick on
Under you gone, Migrations.lua's RangeSelfRowMove copying Under you's row
where it was on. Offline: rangeplaces (its own spell holds the ring, the
move), rangelooks (its list and tiles), rangerowskit (now pumps the looks'
driver and keeps written settings: both gaps hid the ring's check).
- Unknown: does the Self highlight row sit clear in game, its 8 buttons and
  Test reachable; does the game's ring follow its own spell (held out of
  the long spell's reach, let go back in) while the trail follows the short
  one?
- Covers: rows (its row, buttons, Test, shot) and tworows (the ring on the
  long spell, a shot both out). No action beyond an enemy targeted.

Result qe9b1: 33 pass, 1 fail. tworows all pass: the ring held out of
Fireball's reach (Frostbolt 143 on its row), let go back in; the shot shows
the game's circle under you. Settled. The fail: Click's ring tick 12 px past
the window (the page a row taller, the step didn't scroll: a test gap).
Seen in the shots: Self highlight's Show in Combat "-", every other row In
combat (RangeSelfRowMove copied only with the tick on). Fixed: it copies
always (V2), rows checks it, and scrolls to Click's Test first.

## Run 6: rows (Forever)

- Unknown: Click's ring tick clear once scrolled to; Self highlight's row
  ticked In combat like Under you's after V2 runs on your saved settings.
- Covers: rows, both verdicts. Nothing to do.

Result q4912: 26 pass, 0 fail. Self highlight's row In combat as Under
you's (true, true); Click's ring tick and Test clear once scrolled to. All
7 shots: every row In combat, each row's looks and Test in view. Settled.
