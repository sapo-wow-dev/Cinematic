# Post-mortem: Support: party power bars wrong in Hearthside + theme art
Date: 2026-12-26. Runs: 7 (budget 3), 3 wasted. Ledgers: Tools/tests/party-power-themes.md, skin-guards.md (runs 6, 7)

## Runs (from the queue's history)
  run 1 q66f9 themeart 7 | why first | answers: Q1 Q2 Q3 Q4: is the power bar covered or miscolored, in which themes, and by what | forever DONE pass=1 fail=0 skip=0  WASTED (test-bug)
  run 2 qaa03 themeart 7 | why test-bug | answers: Q3 Q5 Q6, and Q1 Q2 with part-empty bars: does the game's own redraw put the health bar over the power bar, and does our dress put it right | forever STOPPED pass=1 fail=1 skip=0  WASTED (stopped)
  run 3 qb4ef themeart 7 8 | why test-bug | answers: Q5 Q6: party bars after the game's own redraw; Q7: the housing pieces are on this client; Q8: how Hearthside looks on the real frames at 70, 100, 130 % | forever DONE pass=8 fail=27 skip=0  WASTED (test-bug)
  run 4 q6ce0 themeart 7 8 | why test-bug | answers: Q10: party bars right after the game's own redraw; Q11: bars protected or not in a fight; Q8: Hearthside on the real frames at 70, 100, 130 %, no stray lines at 70 % | forever DONE pass=25 fail=11 skip=0
  run 5 q6ec2 themeart 8 | why new-question | answers: Q8: Hearthside on the real frames at 70, 100, 130 %, on whichever screen size | forever DONE pass=20 fail=0 skip=0
  run 6 q7929 skinguards | why next-build | the four skinning fixes | forever DONE pass=6 fail=4 skip=0
  run 7 q2223 skinguards 1 2 3 4 7 | why setup | the same with FlareUI's bars and minimap off where ours must show | forever DONE pass=12 fail=0 skip=0

## What went wrong
- Run 1: the PASS judged nothing. A fill's place is secret, and "not judged" counted as fine; the bars were full, so one that never goes down couldn't show.
- Run 2: the test called the game's own UpdateArt and set bar values from our code. That tainted the game's health checks (22 errors) and stopped it.
- Run 3: the theme never reached the unit frames: the user's own look on that page (`styleThemeReachUnit` off, a cut shape) keeps a theme off it.
- Run 4 (not wasted: it proved the fix): the art's places were measured on one sheet; a 1920x1200 screen has others. An error, the big frames undressed.
- Run 6: FlareUI's saved profile had its action bars and minimap on, so our looks stood aside; and its bars are its own, not the game's buttons.

## What would have caught it before the run
- Run 1: a verdict that fails when it can't read. Run 2: reading PartyMemberFrame.lua first (what UpdateArt touches).
- Run 3: reading the user's saved look before queueing. Run 4: the art export has both files (X.BLP and X2x.BLP) side by side.
- Run 6: reading FlareUI's saved profile and its ActionBarsOwn.lua first.

## Changes made because of it
- Dev/ThemeArtTest.lua: sets the reach itself and stops if the shape isn't the theme's; repeats only what the redraw changes to the look; clears every Edit Mode overlay for its shots.
- Style/ThemeGameArt.lua `ns.GameArt`: places worked out inside the box the client gives.
- Tools/offline/themegameart.lua: both sheet sizes and a missing piece. Tools/offline/partyredraw.lua: the redraw, with an "off" control.
- Tools/engine/rules/ui-frames.lua: `forever.atlas.two-sheet-sizes`, `forever.party.bars-protected-redrawn`. Tools/errors/known.lua: `themegameart-missing-piece`.
- .claude/skills/test/SKILL.md, "A menu change": a theme test sets the pages' reach.
- Dev/ActionBarStylePageTest.lua `LookOn`: a step first checks our look can show, and names the addon holding it if not.
- Tools/addon-kit/addons/FlareUI.md: its own bars, and to read its saved profile before a test.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
