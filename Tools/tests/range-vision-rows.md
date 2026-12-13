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

## Run 10: Press out and Press in (press, Forever)

The user, 2026-12-12: a press of an attack as a When, not rows of their own
("what about adding keypress as a when event?"), then "Yes, build it" to the
mockup. Two When choices on every ranged row (not Click's): Press out (an
attack pressed, the enemy too far for it) and Press in (it goes off), held
1.5 s; the Range cell then picks which attacks count. The events:
UNIT_SPELLCAST_FAILED and UNIT_SPELLCAST_SENT, the range asked as you press.
Offline: rangepress.lua (each reason a press shows nothing, mashing, a new
target, a death, a secret spell, nothing heard or asked with no row on a press,
the page), rangerowskit.lua (this step dry-run), Menu Lab (every row's popups,
14 attacks listed).

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| P1 | Out of a fight, does a press too far away fire UNIT_SPELLCAST_FAILED with its spell? (in a fight: yes, saved logs 2026-12-01) | forever | | |
| P2 | How long after the key is it heard? | forever | | |
| P3 | Does UNIT_SPELLCAST_SENT come only for a press in range? | forever | | |
| P4 | The two popups clear, each attack with its key? | forever | | |
| P5 | Do both looks come up on the real screen? | forever | | |

Retail in fights: not checked (the events can be secret there).

Result q41fd: 6 pass, 0 fail, no errors, all 4 shots opened. P1 yes (Claw,
Faerie Fire). P2 1 ms for a press too far (one at 32), 58 to 153 ms for one
going off. P3 yes: all 5 SENT answered in range; in range presses on cooldown
fired FAILED and showed nothing new. P5: the march under you yes; the brackets
not seen, nameplates were off (nameplateShowEnemies 0): a test gap, the step
took the row's own answer for it. P4 no: its When popup ran past the window's
right edge (Open read the popup's place after the game had pushed it back on
screen; the step checked its buttons, not the popup), and Claw and Rake weren't
listed (both inside macros, the list read plain spells only). Both fixed,
rangepress.lua has each.

### Run 11 (pressfix, Forever)

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| P6 | Both popups inside the window, by the screen's edge? | forever | | |
| P7 | What does GetActionInfo give for a macro, and are its attacks listed with their key? | forever | | |
| P8 | The brackets on a real nameplate on a press too far? | forever | | |

Result qdd10: 4 pass, 1 fail, no errors, all 3 shots opened. P6 yes, both 4 px
inside the window (the window was mid-screen; by the screen's edge it's proven
offline only). P7: GetActionInfo gives a macro button's spell in the form
you're in now and "spell" (Moonfire 8928 in caster form), GetMacroSpell nil on
it; Claw [1], Rake [2], Ferocious Bite [3], Shred [R] listed in cat form. P8
yes, whole, in the look's own bronze. The fail is the kit's: PlateSetup noted
the settings before CineMode, turned off a moment earlier, let go of its own
(q41fd's log has that 1 s after). The player's own (enemies 0) was back. Fixed:
PlateSetup waits 1.5 s first. The list changed with the form: now the button's
macro is found by its name and that spell, every form's attacks listed.

### Run 12 (pressmacros, Forever, hands off)

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| P9 | Every attack in each macro button listed, whatever the form (GetActionText the macro's name)? | forever | | |
| P10 | The plate setup put back exactly with CineMode on before? | forever | | |

Result q11e9: 2 pass, 0 fail, no errors. P9 yes: 17 macro buttons, 22 attacks
(Claw with Moonfire, Rake and Pounce with Wrath, Ferocious Bite with Starfire,
Ravage with Shred), none missing, read in 1.9 ms as the list opens. P10 yes.
Settled on Forever. Open: retail in fights (the cast events can be secret
there), and the When popup by the screen's edge (offline only).

## A really far target shows only its name (fartarget, Forever)

The user, 2026-12-12: "by default if i target a really far enemy the nameplate
shows up but with range vision i only see the name". Read first: Range Vision
writes no plate setting and has no code that hides a plate, and the user's
saved Nameplate look is None. nameplateCheckDistanceForTarget is 0 (its help:
"If false, show our target's nameplate even if they're very far away") and
nothing of ours writes it. The user's own nameplateShowEnemies is 0: enemy
plates are on only while CineMode (or a kit test) holds them on.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| F1 | The far target: no plate at all, or a plate with its bar hidden? | forever | open: never shown. The user saw a whole nameplate on this target | qeb3d |
| F2 | Does either change with Range Vision on and off, CineMode on? | forever | NO on this target: plate and bar up both ways | qeb3d |
| F3 | The same with CineMode off, enemy plates as the user has them, and on? | forever | NO on this target: off (the user's 0) no plate and no name either way; on, plate and bar both ways | qeb3d |

Tree: F1 a plate, bar hidden -> ours: Cinematic's plate parts or fades, the
log's alphas say which frame. F2 or F3 differs with Range Vision -> Range
Vision. F3 only with enemy plates off -> the game's setting, not Range Vision.
No plate in any state -> the game's: distance, MaxDistance and unit visible logged.

## Show for at least (keep, Forever)

The user, 2026-12-12: the camera and edge effects are "quick jarring if you
happen to target an enemy right before you cross the range threshold". A
slider per row, under the When popup's buttons (the user's pick of place),
1.5 s to start with: Tools/range-vision-min-time-plan.md. Offline:
rangekeep.lua (each rule), rangerowskit.lua (this step dry-run), Menu Lab
(the popup), rangelookssnap.lua (at 0, every look as it was).

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| K1 | On a real target, crossed at 0.3 s: both up 1.5 s, the camera one move out and one back? | forever | up 1.53 s; the moves: K3 | qb6b0, q451a |
| K2 | The slider in Camera's When popup: inside it, its words clear of its bar? | forever | yes | qb6b0 |

Result qeb3d: 3 pass, no errors, all 7 shots opened (a Murloc Warrior, Riverglades).
Not settled: the name-only case never came up (the user clicked "Its
nameplate"), so this says only that Range Vision changes nothing on a target
that has its plate. How far it was isn't known (no yards from the game), so a
target past nameplateMaxDistance (60) may not have been tested. The step's name
read errored (text has no GetEffectiveAlpha): fixed. Still needed: a target
that shows only its name as the run starts.

The user, 2026-12-12: always plays in CineMode, so the report is with CineMode
ON (enemy plates held on, the game's NPC names held off). The CineMode-off
rows above do not bear on it. Open: F1 with CineMode on.

Result qb6b0: 4 pass, 0 fail, no errors, both shots opened. K1: both up 1.53 s,
crossed at 0.30 s, the letterbox still up in the shot 0.6 s in. K2 yes. But the
log says more than the verdict did: the one zoom move was 18.43 to 15.00, IN,
and nothing brought it back. The player stood past the farthest zoom (factor 1,
15 yards), and the game takes an ask out from there as "to 15". An older fault
of Camera breathes, not of the time. Fixed: at or past the farthest, no move.
The step's verdict only counted moves: keepzoom checks their way and the return.

### Next run (keepzoom, Forever)

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| K3 | From 10 yards: out, still out after crossing, back to 10? | forever | yes: 9.99, 11.49, 9.99 | q451a |
| K4 | From past the farthest: the camera doesn't move? | forever | yes: 18.39 throughout | q451a |

## Target frame (targetframe, Forever)

The user, 2026-12-12: "maybe we could add some stuff to the target frame itself
too"; picked from mockups: a row after Nameplate with Faded portrait and
Portrait ring. Read first: the portrait is 58 px, the game writes its vertex
color (half gray when someone else tapped it) and alpha, never its gray.
Offline: rangeframe.lua (put back in every state, each Style shape, made out of
fights, no garbage), rangerowskit.lua (this step dry-run), Range lab (both
looks moving), Menu Lab (the row, its popups, Show in).

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| T1 | Gray and darker on the real portrait, then exactly what the game had? | forever | | |
| T2 | The ring just inside the game's gold, under the level and the dragon, joints unseen? | forever | | |
| T3 | Thirds full by step, closes with its glint, gone? | forever | | |
| T4 | Inside a round and a hex Style portrait? | forever | | |
| T5 | In CineMode, in step with the target frame? | forever | | |
| T6 | The menu: the row, its three looks with their pictures, the preview's frame? | forever | | |

Offline only: a friend, a corpse or no target put back at once; a fight's own
first time (made after it); a tapped mob's half gray kept.

Run 2 of fartarget: all in CineMode; goes on only once the user clicks Only its
name; plate, bar and name read at each click; what /cine why says of the plates;
Range Vision on, off, on again.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| F4 | The name-only target with nameplateMaxDistance 100 instead of 60: a plate? | forever | | |

F4 yes -> the plate distance is the cause, not Range Vision: offer a longer one
in CineMode. F4 no, F1 no plate -> the game's own limit. F1 a plate with its
bar hidden -> ours, the why lines name the row.

Result q451a: 3 pass, 0 fail, no errors. Settled on Forever; not run on retail
(offline passes there).

**qeef9 (run 2, 2026-12-12 10:44): SKIPPED by the user, nothing answered**,
F1, F2, F4 open. Run in The Hall of Thanes; the user's issue: "not seeing
anything in this dungeon which is concerning". From the log: in CineMode,
"All plates on" let go at 10:42:36 (PlatesForcedHere is false in "Instances"),
nameplateShowEnemies back to the saved 0, never 1 again up to the /reload.
So no enemy plates there, Range Vision or not. Setup's fault: the step didn't
say "outside a dungeon" and didn't log nameplateShowEnemies at its start.
Fix planned, not made (waits for the user's OK): hold the enemy plate settings
on in dungeons and raids too in CineMode, friendly ones as they are.

Result q58b2 (an elite, its dragon up): 12 pass, 1 fail, no errors, all 9 shots
opened. T2 to T5 yes: the ring inside the gold, under the dragon and the level,
no joints seen, thirds by step, closed with its glint, gone; inside a round and
a hex portrait; in CineMode with the frame. T6 yes but the Portrait ring
button's picture: its ring drawn for a 58 px portrait on a 30 px one (a new
region answers 0 wide till it's laid out). Fixed: previews give their size.
T1 not settled, the step's fault: it refreshed only the drawing, so the row
just switched on was never asked its range (the log: no "Frame shown" till the
next change; the bench does the same). The menu refreshes both. Waste: yes.

### Run 2 (targetfade, Forever)

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| T1 | Gray and darker on the real portrait, then exactly what the game had? | forever | | |
| T7 | The Portrait ring button's ring inside its portrait? | forever | | |

Result q8353: 2 pass, 0 fail, all 3 shots opened. T1 yes (color 0.55, gray 1,
then exactly 1 and 0 again). T7 yes. Its 2 errors (Profiler.lua:377) are the
reload's: Effects.lua failed to load, another file's edit; claimed there.
Settled on Forever. Not seen in game: retail, a mob someone else tapped, a
square portrait, the ring first due in a fight (all offline).

### The ring's animations (ringanims, Forever)

The user, 2026-12-12: "needs an animation. looks bad just static", then "could
we make those all options?": Still, Sweep (the default), Breathe, Live tips,
Closing echo, Chase, Turning dashes, as swatches under the Portrait ring tile
and as Animation on its Style tab, with Speed. Offline: rangeframe.lua (one
loop set at a time, at rest, stopped as it closes, made out of fights, the
shapes), Range lab (each over time), Menu Lab (the popup), rangerowskit.lua (the
step dry-run). Breathe toned down there: at its brightest it hid the fill.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| A1 | Do the popup's seven pictures move, and can each be told apart at 46 px? | forever | yes: six move, all apart in two shots | q45b2 |
| A2 | Does each loop on the real frame while our own frames rest? | forever | yes | q45b2 |
| A3 | Coming in: does a pulsing piece fade without a jump (its from and to set while it plays)? | forever | not told: GetAlpha says what was set (1.00), not the animated alpha | q45b2 |
| A4 | Still moving after the frame was hidden and shown? | forever | yes, the loops never stopped | q45b2 |
| A5 | On a hex portrait: breathing inside it? | forever | yes | q45b2 |
| A6 | Style tab: Animation and Speed fit? | forever | Animation yes; Speed below the shot, not seen | q45b2 |

Plan: all yes -> done. A3 jumps -> fade by the group's own frames (Halo's way)
or stop it as the flash covers it. A4 no -> play again from the frame's OnShow.

Result q45b2: 13 pass, 0 fail, no errors, every shot opened. Sweep's and Chase's
streak nearly lost over the lit part: made brighter, wider and longer after it
(offline only). "Flash as it closes" was cut on its row: now Closing flash.

## The Sound row (sound, Forever)

2026-12-12, the user asked for a sound coming in and out of range, then "Yes,
build it" (our Sounds panel picks them). Tools/range-vision-sound-plan.md.
Offline first: rangesound.lua on both clients, the step's dry run, Menu Lab.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| S1 | Does each crossing play its own sound once, in CineMode, and a run of crossings only one? | forever | yes | q6433 |
| S2 | Does the game play all eight, and how long is each? | forever | all eight; 0.15 s the chimes and clicks, bells 2.3 and 3.7, latch 3.6 and 1.0 | q6433 |
| S3 | The row, its popup and the Sounds panel beside it: clear, nothing over anything? | forever | | |
| S4 | A pick replaces the last, None turns it off and closes the panel? | forever | | |
| S5 | Your Ambience volume untouched? | forever | yes (0.6) | q6433 |

Result q6433: stopped at the page, 5 pass, 1 fail, no shots. The speaker button
went through GreyUnless with no Refresh, so the page's refresh stopped (known
error greyunless-no-refresh). Offline missed it: the stand-in answered any
missing Refresh. It answers nil now, and the dry run failed the same way
before the fix. Waste: half, S3 and S4 still open.

Result q2c8c: 9 pass, 1 fail, no errors, all 4 shots opened. S4 yes. S3: the
row, its Show in row, the speaker and the popup yes; the Sounds panel no: mid-
screen, over the settings, the popup over its list, its Pop out button blank.
Cause: a window is made already shown, so its first Show fires no OnShow and
DockBeside never placed it (Backups and a camera script's Share too). Fixed in
DockBeside (Skin.lua). The offline Show never fired OnShow: rangesound.lua now
does it the game's way for the panel's first open.
Also in the log: the minimap sweep's error at Core.lua:33 (NameKey compared a
name before asking if it's secret), not this feature's: fixed, forevernames.lua.

### Next run (sound, Forever)

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| S3 | The Sounds panel, on its first open: beside the settings, clear of the popup, Pop out labeled? | forever | yes | q53ac |

Result q53ac: 10 pass, 0 fail, no errors, all 4 shots opened. Settled on
Forever. Not seen in game: retail, Backups and a camera script's Share docking.

Not asked of the run: how they sound (by ear, the user's call), retail.

## Reevaluation before run 4
- Broke: that the user could always find a name-only target (qeb3d had none), and that the place didn't matter (qeef9 ran in a dungeon, where CineMode kept no enemy plates on: its own bug, fixed in ff2be957).
- Unknown: F1 (no plate, a locked one, or one with its bar hidden), F2 (Range Vision on and off on that target), F4 (a plate at 100 yards), and whether the name alone is only how it looks for a moment as you click (F5).
- Covers: F1 the look at each click, the locked list and the why lines; F2 the three stages; F4 the last stage; F5 each target picked is read at 0.1, 0.6 and 2 s. Outside a dungeon only: the step waits for it. Can't find one ends it, the picks logged. It can't give the distance in yards (the game doesn't say).

Result qdf52 (run 4, 2026-12-12 12:13, Riverglades): CUT OFF by a /reload, on
the old box (the user: "this is so confusing"). F1, F2, F4 open. F5 in part:
two targets picked, both with a whole nameplate (the user's clicks say so
too), fading in as picked: 0.04 and 0.07 at 0.1 s, 0.38 and 0.42 at 0.6 s, 1.00
by 2 s. The name's own alpha read 1.00 from the start, without its frame's: not
proof it showed alone. Now read with it. The box asks one thing at a time and
the step reads the nameplate itself; no run on that version yet.

## The beacon over the unit (beaconcenter, Forever)

2026-12-12, the user: "range vision nameplate icons aren't centered over the
unit. we need to consider with and without the level box" (their shot: the
ring right of the name, over the bar and level box's shared middle). Cause:
the beacon hung on the holder that reaches round the level box. The game adds
the box past the bar's end and leaves the bar over the unit (Camelot's
NamePlateLevelFrame.xml, UpdateAnchors). Now on HealthBarsContainer, Layout's
move of the bar undone (ns.PlateLayoutBarShift). Offline: rangelooks.lua on
both clients, platelayout.lua. The brackets and arrows still go round both.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| B1 | Ring's middle on the unit's middle, level box shown? | forever | yes | q76d3 |
| B2 | The same, level box hidden? | forever | yes | q76d3 |
| B3 | The same, Layout's Balanced on (the bar moved left)? | forever | yes (bar 20 left, undone) | q76d3 |

Plan: all yes -> done. One off -> its log line has what the ring hung on, the
shift and the lift; the guide line shows by how much.

Result q2644 (run 5, 2026-12-12 12:26, Riverglades): skipped by the user, who
reported: "our rule turns on nameplates for targets" (the Target section's
Nameplates row, plateAlwaysYourTarget, is on). So the step asked for something
that row rules out. The targets read 2 s on (picks 1, 3, 6) had their
whole nameplate; its name fades in with its bar (F5: no). F1, F2, F4 open, the
cause not known. Checked and not it, as far as the logs show: pressfix's 10:13
FAIL (compared with CineMode still off), 436d3031 (needs a key press or a
setting changed). fartarget isn't to be queued to hunt for one: a watch at the
end of Dev/RangeHintTest.lua writes a "nameonly" line when it happens in play.

Result qb2f0 (run 1, 2026-12-12 12:32, Riverglades): stuck at the ask, skipped
by the user, no shots; B1-B3 open. The test's fault: the kit turned CineMode
off, which left nameplateShowEnemies at 0, so no target had a nameplate, and
the box never said so. Now the step turns nameplates on itself (PlateSetup
crowd, put back after) and the box says what's missing; the offline dry run
starts with them off.

Result q76d3 (run 2, 2026-12-12 12:58, Riverglades): 10 pass, 0 fail, no
errors, all 3 shots opened: the ring's middle on the guide line and over the
mob in each. Settled on Forever. Not seen in game: retail (offline only).

## The click line's landing over the shoulder (offline, not run in game yet)

2026-12-12, the user's video, then: "an issue without the cinematic layout but
shoulder cam on". Cause: that layout turns Frames follow you on; with it off
Under you's spot stays at 0.5, 0.40 and every click landed there. Now the
landing adds where the camera has you (ns.ShoulderYouFromSpot). Offline:
clicklanding.lua, at the video's settings: -0.074 of half across and 0.261 up,
the video's feet at -0.071 and 0.248. Under you's own looks still stay at
their spot with Frames follow you off.

## The release audit's fixes (release, both clients)

2026-12-12: eight fixes and the polish (cards Tools/audits/2026-12-12-range-vision-engine.md,
-looks.md, -theme.md). Offline on both clients: rangespellmatrix, rangecameramatrix,
rangethemematrix, rangenotes; the step dry-run in rangerowskit.lua. Click's
three pictures are new files: the game restarted once before the run.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| A1 | Does one user of C_Spell.EnableSpellRangeCheck turning a spell off silence it for another (the Cooldown Manager's red icons)? | both | forever: NO, counted per user (rule all.spellrange.check-counted); retail: the same | q0000, q590a |
| A2 | Auto's pick and the attacks read, macros' among them, on a real character? | both | forever: yes, Fireball (bars; she has no attack macros); retail: yes, Lava Burst | q60d2, q590a |
| A3 | Camera breathes: out and back, and your own zoom kept? | both | forever: yes, 9.02, 10.52, 9.02; yours at 6.52 left there; retail: the same | q60d2, q590a |
| A4 | Camera leans: 0 in range, up out of range, yours back, no warning? | both | forever: yes, 0.00, 0.50, yours back; the warning not proven (Shoulder Cam had it quiet already); retail: the same, no warning, and nothing had quieted it before | q60d2, q590a |
| A5 | Click's line: its new pictures load; gone at once as Range Vision goes off? | both | forever: yes, both shots opened; loaded by a /reload, no restart; retail: gone at once; its pictures not seen, the Settings window was over the shot | q60d2, q590a |
| A6 | A spell with a least range too far, and too close: the game's own answers? | both | open (needs one on the bars, logged if so) | |
| A7 | Too far and Goes off in a fight on retail (the cast events can be secret)? | retail | out of a fight yes (1 ms after the key, the looks up within 0.1 s); in a fight yes, both (q01b3, below) | q590a, q01b3 |
| A8 | Faded portrait on retail's target frame? | retail | yes, and back exactly | q590a |

Plan: A1 leaves it on -> done. Silences -> never turn one off that the Cooldown
Manager shows. A7 secret -> the page says those two Whens don't work in fights
on retail, or they're left out there. A3 to A5 any no -> fix, offline first.
Not covered: switching enemies in and out of range (offline, logic only).

Result q60d2 (Forever, level 6 mage, Elwynn): 6 pass, 0 fail, no errors. A1 not
settled: only Fireball was free to ask about, the step needs three. Now its own
step, sharedcheck, with Range Vision off, so her own attacks count. A6: no
spell with a least range on her.

Result q0000 (Forever): 1 pass, no errors. Shoot on: told 3 times; Frostbolt on
twice, off once: told 3; Fireball on and off: told 0. Nothing to fix for A1.

Result q590a (retail, shaman 90, BetterBlizzPlates on): 15 pass, 0 fail, no
errors, all 9 shots opened. The brackets go round BetterBlizzPlates' bar. No
spell with a least range on her either: A6 stays offline only.

## Nothing while you're dead (offline, not run in game yet)

The user, 2026-12-12: "range vision should not work while you are dead". The
master gate asks it too (card Tools/audits/2026-12-12-range-vision-dead.md).
Offline: rangedeadmatrix.lua, every part by nine moments, both clients.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| D1 | Dying with an enemy targeted: all of it gone, and back once you're alive? | both | open | |
| D2 | A hunter feigning death: still works? | both | open | |

## Too far and Goes off in a fight (press, retail)

2026-12-12, before the release (Tools/range-vision-release-plan.md). A7's other
half. q590a passed with no press in a fight: the step watched 6 s for some but
never asked, and no verdict needed one; the enemy hit may have died at once. Now
it asks for both in a fight, on a training dummy, and needs both. The popups and
the presses out of a fight are left out, proven (q41fd, q590a), but in a full
run. Dry run in rangerowskit.lua, the spell named and hidden.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| F1 | Goes off: a press in range, in a fight: is the spell named, the look up? | retail | yes, Chain Lightning | q01b3 |
| F2 | Too far: the same, out of range? | retail | yes, Lightning Bolt, 1 ms after the key | q01b3 |

Plan: both yes -> done, the rule gets retail. Hidden -> the page says those two
Whens don't work in a fight on retail; no further run.

Result q01b3 (retail 71423, shaman 90, Silvermoon City, in the open): 3 pass, 0
fail, no errors. Settled. Not covered: a dungeon, a raid or PvP, where the game
may restrict more.

## Out of the dev copy (everylook, landing, Forever)

2026-12-12 (Tools/range-vision-release-plan.md). Offline, both clients, the
player copy: rangehintplayer.lua (files, pictures, pages, key, off for a new
player, each look on and off), rangesmoke.lua (/cine prerelease's check),
welcomeforever.lua range, Menu Lab of its two pages.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| R1 | Every look shown by /cine prerelease's check, nothing left once off, settings and the game's back? | forever | Yes: 20 looks, nothing left, game settings back | q7ccf |
| R2 | Click's line landing on your feet with Shoulder Cam on and Frames follow you off? | forever | On you sideways. Height: Under you's spot, at your hips at zoom 9, not your feet | q5877 |

Plan: R1 no -> the line names the look or the setting: fix it. R2 off your feet
-> ns.ShoulderYouFromSpot, with the logged numbers in clicklanding.lua.
D1 (dying) isn't asked of anyone: Dev/RangeHintTest.lua writes a "rangedead"
line each time you die with Range Vision on. The row popups with the gamepad
UI's cursor: not checked in game (drawn and clean in the Menu Lab).

q5877's fail, the kit's: CineMode going off at the run's start hands your game
settings back a frame later and on; everylook read "before" in between and so
put CineMode's back as yours (six names, nameplateShowEnemyMinus,
nameplateShowOnlyNameForFriendlyPlayerUnits), saved at the reload. Now the kit
waits 1.5 s first (testkit.lua pins it) and Dev/RangeHintTest.lua gives them
back once (done, 20:06:35, checked at the 20:11 reload; that part taken out).
