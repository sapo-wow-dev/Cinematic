# Post-mortem: BetterBlizzPlates addon support
Date: 2026-12-11. Runs: 6 (budget 3), 3 wasted. Ledger: Tools/tests/party-background-bbf.md

## Runs (from the queue's history)
  run 1 q09e1 detached bbfhide | why first | answers: does each party background stay on screen when the Players row is hidden with BetterBlizzFrames' solid background on; is it in FadeLooseParts' list, does it read secret, and does its range update put it back to 1 | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 2 qdc6a detached bbfon bbfhide | why setup | answers: does each party background stay on screen when the Players row is hidden with BetterBlizzFrames' solid background on; is it in FadeLooseParts' list, does it read secret, and does its range update put it back to 1 | forever DONE pass=0 fail=0 skip=1  WASTED (all-skip)
  run 3 q4fa0 detached bbfon bbfhide bbfback | why setup | answers: does each party background stay on screen when the Players row is hidden with BetterBlizzFrames' solid background on; is it in FadeLooseParts' list, does it read secret, and does its range update put it back to 1 | forever STOPPED pass=1 fail=1 skip=0  WASTED (stopped)
  run 4 q911d detached bbfon bbfhide bbfback | why test-bug | answers: with the Players row hidden and BetterBlizzFrames' solid background on: is each party background (and frame) last set down by us, or set back up by its range update, and does anything of ours set it down again within a second | forever DONE pass=3 fail=1 skip=0
  run 5 qb022 detached bbfon bbfhide bbfback | why missed-state | answers: where the party frames are and the alpha of the frames over them; does the background BetterBlizzFrames sets back to 1 while the row is hidden show on screen (shots with frames up, right after its update, 1 s on) | forever DONE pass=4 fail=0 skip=0
  run 6 q874c detached bbfon bbfhide bbfback | why next-build | answers: with the fix, a background BetterBlizzFrames detaches and sets to 1 while the Players row is hidden is set down at once on retail; nothing at the party frames' spot in the shots; no errors | retail DONE pass=3 fail=2 skip=0

## What went wrong
- q09e1: BetterBlizzFrames was off for the character: all skip.
- qdc6a: enabled it per character, which doesn't take on Forever (engine rule forever.addons.enable-no-character, already known): all skip.
- q4fa0: called GetEffectiveAlpha on a Texture, which Forever lacks: error, stopped.
- q911d, qb022: worked, but both called BetterBlizzFrames' setup BEFORE hiding the row, so the background was detached before our list was built. That's the one order that hides the hole. q911d also judged by the last SetAlpha its hooks saw, and had no shot with the frames up, so its FAIL meant nothing.
- q874c (the fix, retail): the fix worked; two false FAILs from the test's judging (a never-detached part counted as up; nested hook order).
- The user: "circular testing/reasoning... look at the code and tell". Reading FadeLooseParts and KeepRangeBackgroundSolid to the end found the cause in minutes.

## What would have caught it before the run
Reading both sides' code to the end before run 1: when our list is built (the tile's first fade) against when BetterBlizzFrames detaches (its first range update). That gives the order, the offline test (Tools/offline/looseparttile.lua fails on the old code), and one confirming run. Runs 1-3 needed the engine rule and the Texture API checked first (known.py).

## Changes made because of it
- .claude/skills/test/SKILL.md:125: another addon's report means reading both sides to the end and writing down WHEN each acts; the test sets things up in the player's order.
- .claude/skills/test/SKILL.md:132: judge what shows by a shot at a logged spot, never by the last SetAlpha a hook saw.
- Dev/DetachedFadeTest.lua bbfhide: logs each member's rect and the frames over it, shoots with the frames up, un-detaches before hiding, and judges "at once" by our list.

## Cause
cause: missed-state
