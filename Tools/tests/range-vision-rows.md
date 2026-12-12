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

## Run 7: Click's own When and range (clickwhen, Forever)

Built 2026-12-12 (the plan: Tools/range-vision-row-pickers-plan.md's last
part). Offline: rangelooks.lua (each When in and out of range, a late answer,
none, friend and corpse, one range question a click and none at rest, the
Test's clicks, Under you's When no longer turning the click's colors over),
rangeplaces.lua (saved settings), rangerowskit.lua (this step dry-run), Menu
Lab (Click's three popups).

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| C1 | Does C_Spell.IsSpellInRange answer at the target change, or a moment after? | forever | At once, out of range (false, ask 1) | q4fea |
| C4 | And in range at once too, so While in plays? | forever | yes (true, ask 1); a click out of range drew nothing | q8f62 |
| C2 | Click's row and its When popup clear, its style page's two parts in place? | forever | yes | q4fea + shots |
| C3 | The ring in each color on the screen in the Test? | forever | yes, read off the ring (0.94/0.54, 0.43/0.82); the shots came after it faded | q4fea |

C1 at once: done. C1 late: the code already asks again 0.05 s apart, 6 asks
at most; its "ask" count says whether that's enough. Never: C1's log line has
the answer 0.4 s later, so the wait can be set from it.

Result q4fea: 9 pass, 0 fail, no errors, all 5 shots opened. The enemy was
out of range, so an "in range" first answer wasn't seen: the test took any
distance, a test gap. Run 8 (clickin): one click on an enemy in range, When on
While in, the ring kept up for the shot.

Result q8f62: 2 pass, 0 fail, no errors. The far click before it answered out
and drew nothing; the near one answered in and drew, in the in range color.
Both steps proven, every question answered. Settled.

## Run 9: the click line's speed (clickspeed, Forever)

The user, 2026-12-12: "faster if they are far away and slow if they are close
... should be one constant fast rate". Cause: Speed was the seconds to reach
you, whatever the way (0.35 s for 100 px and for 900 px). Now seconds a screen
height: the flight is Speed times the click's way (click.way, measured once, at
its first draw). The bolt's speeding up and the lightning leader's slowing down
are gone too. Offline: rangelooks.lua (each shape from 100, 400 and 900 px: the
same px a second on every frame), rangerowskit.lua (this step dry-run), the
snapshot (only the lightning's leader changed), the lab's click looks.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| S1 | On the real screen, each shape there at its speed from 0.08, 0.25 and 0.45 of it? | forever | yes, 8 of 9 flights within a frame; Lightning from 0.08 not measured | q0d03, reread |
| S2 | Does 0.35 s a screen height look right, near and far? | forever | Right | q0d03, the user's answer |

Result q0d03: 2 pass, 8 fail, no errors; the fails are the test's. Other
clicks (ways 0.39, 0.49, 0.30, 0.32, none of the test's or the Test button's)
were in flight, and it read them as its own. Each flight against the way of the
click it was reading, times 0.35 s: 8 of 9 landed in the very frame due. The
ninth (Lightning, 0.08) was first seen already landed. Now the step waits for
the first line to be free and follows only its own click; the dry run throws other clicks
in. Settled, no rerun: the flight is the same code for all three shapes.

## Click's in range color: a cool blue (offline only, 2026-12-12)

The user: "when in range can the default click colors be more like a cool
blue?" The line's and the ring's In range color start at 0.36, 0.72, 1 (a
green, 0.43, 0.82, 0.47, before). The saved green is cleared once
(ns.RangeClickInBlue), a picked color stays. Offline: rangeplaces.lua (the
clearing, the new default blue), rangelooks.lua (in range draws the default,
out of range doesn't), drawn old beside new. No run: q8f62 proved an in range
click draws in its In range setting; only that setting's number changed.
