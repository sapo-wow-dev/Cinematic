# ControllerForever flicker (support case, Discord, 2026-12-10)

A player on Forever (Cinematic v2.1.49, gamepad UI on, ControllerForever
3.9.67 with Gathering, LootRoll, Meter, Quests, WindowSkins; 4K, ui scale
0.80) sees "a flashing thing". Cinematic alone: fine. ControllerForever on:
it flashes (the player, 19:31). What flashes: not said yet.

Test: `/cine debug cfflicker` (Dev/ControllerForeverFlickerTest.lua). Every
frame CineMode manages, the game's HUD, UIParent and every top-level
ControllerForever*/Cinematic* frame: alpha turns and show flips per draw.

## Runs

- qed8e (run 1): our 14 CF parts, your profile + their 13 changes. Idle, CineMode on,
  walk: no frame flickered (568-585 frames). Marked cut-off: the back step's
  own reload came before the queue saved; every step had run.
- q30f2 (run 2): their 5 parts only (solo parts list, new). Same: nothing flickered.
  Settings window open through the watches. Same cut-off marking.
- q5f6b (run 3): wasted. Another session's totalRP3 solo was on; solo refused,
  ControllerForever never loaded, steps 2-5 skipped, and back's solo off
  ended that other solo. Fixed: solo step fails if another solo is on; back
  only undoes its own.

- q3200 (run 4): fresh profile (defaults + their 13), QoL out, their 5 parts,
  Elwynn. Nothing flickered (549 frames: idle, CineMode on, walk: 0 moved).
  Saved DONE (no cut-off now). Setup's one FAIL: 17 changes, not 13: the 4
  extra (lowHealthBloodReach(Sides) 0.4, padValuesMode=pad,
  shoulderCamFrames=false) come from today's code, not v2.1.49's
  (padValuesMode and the gamepad copy arrived in v2.1.50, 45a891a4).
  Screenshots: UI up with CineMode off, faded on, the walk moved; nothing odd.
  Result: not reproduced on the player's profile either. Next: what flashes
  and when, from the player.

## Reevaluation before run 4

- Broke: the runs reproduced the player's addons but not the player. Runs 1-2
  used your heavily set Cinematic profile with their 13 changes on top; the
  player is a fresh install whose Welcome window made their profile from the
  defaults (and left Quality of Life out). Run 3 broke on the test itself
  (another solo on), and runs 1-2 were marked wasted by the test's own last
  reload.
- Unknown:
  - What flashes for the player (screen, chat, bars, plates, camera)?
  - Does it happen with a profile like theirs (defaults + 13, QoL out)?
  - Does it need a fight, a target, an NPC talk, a loot roll or a menu?
  - Do their ControllerForever settings (likely near fresh) matter, against
    your heavily set ones? Does its camera view being on matter?
  - Does 3.9.67 against our 3.9.68 matter?
  - Do ShotSwap, TargetLens or ForeverLootSparkles play a part (not installed here)?
- Covers: run 4 answers the second question only: setup makes the fresh
  profile and checks its changes match their 13, QoL left out at the solo
  reload; idle, cine and walk watch every frame. It can't answer what
  flashes (only the player can say), fights/targets/menus (not in this run,
  added once the player says when), their CF settings (no copy of them), the
  CF version, or the addons not installed here.

## Run 5 (q2c2d): CF Chat Skin on (Opacity 70, Fade When Quiet 10 s)

No flicker: 549 frames, each chat frame one turn. ChatFrame1 set by Cinematic
(one fade, ~45 steps 0-0.70) and once by ControllerForever (0.00, its quiet
fade). Counts only, no order: the order logging was added for run 6.

## Run 6 (q4ce7): CF Layout Opacity 50, CineMode on 10 s then off 6 s

REPRODUCED. CF's layout fade (ControllerForever_Layout.lua:2903-2915,
3202-3255) re-sets GamepadMainActionBarFrame to its own alpha ~10x/s and
never yields that bar (:2906). With CineMode on: GamepadMainActionBarFrame
and ControllerForeverPadDisplay 11 alpha turns in 10 s, 12 hand-offs;
Cinematic set 0.00 x6, CF 0.50 x71, then [C] 0.89-1.00 (no Lua stack, caller
not known). CineMode off: 0 turns, 0 hand-offs. The player's words match: "my
button layers... trying to fade but then can't".

After the run, CinematicDev.lua has clashesFound.GamepadMainActionBarFrame =
"ControllerForever": the unreleased clash finder (bd40f14f, after v2.1.50)
named CF and gave it the bar. Cinematic's 6 sets then stopping fits its
6-in-10-s count. Not known: whether that entry was written in this run or by
an earlier clash test.

Screenshot: CF's own menu was open ("Your buttons are ready", its first-run
popup) over the screen during the watch. Not known whether that changed what
was measured.

## Reevaluation before run 7

- Broke: runs 1-5 ran with every ControllerForever fade idle (your Layout
  Opacity 100, no hide rules, skins off), because I read CF's skins first and
  not its layout fade. Run 6 set Layout Opacity 50 and reproduced it. The
  player then confirmed "my button layers": the gamepad bar.
- Unknown:
  - Does the unreleased clash finder (bd40f14f) catch it with no saved clash,
    and how fast? Run 6 ended with one saved, not known from when.
  - After it hands the bar to CF (Theirs), is the flicker gone with CineMode
    still on?
  - What sets the bar from 0.89 to 1.00 with no Lua stack ([C], run 6)?
  - Which of Layout Opacity, Show on Press, Hide While Mounted/Resting the
    player has on (only they can say).
- Covers: run 7's layoutfade step. CF's menu closed first, the bar's clash
  forgotten (ns.ForgetClash), Layout Opacity 50, CineMode on 15 s (finder
  named? when?), 8 s more (no flicker, under 2 hand-offs), CineMode off 6 s;
  the clash and Layout Opacity put back. Doesn't cover Show on Press or the
  hide rules (same loop, applyFade, so same fight), fights, or the [C] caller.

## Run 7 (q22e5): clash cleared, Layout Opacity 50, CineMode on 15 + 8 s, off 6 s

FIXED BY THE CLASH FINDER (bd40f14f, unreleased). With no saved clash, it
named ControllerForever for GamepadMainActionBarFrame 8.0 s after CineMode
came on. First window: 11 turns, 12 hand-offs (Cinematic 0.00 x6, CF 0.50
x74) until then. After it: 0 turns, 0 hand-offs for 8 s with CineMode on,
and 6 s with it off; the bar stays at CF's 0.50 (Theirs: CF fades it,
CineMode leaves it alone). [C] 0.50 x100 a window: a caller with no Lua
stack, not known which. The saved clash and Layout Opacity were put back.

Shot: the Conflicts picker ("Two versions of the same thing", Theirs / Ours,
"Decide later") was open mid-screen over the game with CineMode on, worded
"its own version of 1 things". The commit names a chat line, not a window.
Not known: whether the picker opening here is meant.

## Support build (Support/ControllerForever.lua), runs q9206 to q6c32, 2026-12-10/11

- qf674 (cfflicker layoutfade on the support): the player's case FIXED with no
  clash: no flicker from the first second, bar 0.00 with CineMode on, its own
  0.50 off. Two hand-off verdicts failed: hand-offs are inside its own
  SetAlpha call (our hook), never drawn. Verdicts now judge what's drawn.
- q8b7e (cfsupport): Show on Press 50%, Chat Skin, talk box all PASS.
- q9206 / q6dd5 (addon kit): stance chip and bag counter NOT COVERED (groups
  "stance"/"bags" don't exist: now "bars"); 10 post-hooks declared. q6dd5: 0 FAIL.
- q4441, q8576: "its buttons stay at 0 after a login with our row hidden" -
  a WRONG reading. q6c32's probe: it keeps LB, RB, L3, R3, ST, SE at 0 itself
  (its Layout fade at 1, no row of ours on them); the missing-buffs row is at
  its own 0 too. (2026-12-28, qf3c4: q6c32's reading was itself wrong, that 0
  was ours, see cf-keyboard.md Q6.) The fix built on that reading (its Layout look forced while we
  fade) was taken out: it would have brought those buttons up.

### Reevaluation at run 7

Wasted: q4441 and q8576 (2 runs) judged buttons by "the first shown
shoulder" and a frame's alpha without asking whose it was. Should have been
one run with the Probe line (its state + ours per frame) from the start.
Changed: Probe() logs both sides on every judged frame; the veil and rows
checks judge only frames it has up by its own write. Next: one confirming
run of cfsupport (rows veil afterveil), then stop.
