# Post-mortem: Addon support pathlab
Date: 2026-12-21. Runs: 7 (budget 3), 1 wasted. Ledger: Tools/tests/addon-pathlab.md

## Runs (from the queue's history)
  run 1 q6b52 addonkit Pathlab | why first | answers: Do the three row matchers find the services bar, status box and free arrow (GetVertexColor on color textures, GetTexture path), does the ready recipe (setupForm, arrowPlace free, pin) bring all three up, does each hide/stay hidden/come back | forever STOPPED pass=9 fail=1 skip=0  WASTED (stopped)
  run 2 q0de8 addonkit Pathlab | why test-bug | answers: Does the services bar / status box / free arrow lookup run without the forbidden-frame error, are all three found, and does each hide, stay hidden and come back | forever DONE pass=11 fail=0 skip=21
  run 3 qb8be addonkit Pathlab | why missed-state | answers: Are the bar, status box and free arrow found by their new shape matchers, does the pin 0.06 east with eta on give the status box text, and does each hide, stay hidden and come back | forever DONE pass=11 fail=0 skip=20
  run 4 qfc11 addonkit Pathlab | why missed-state | answers: Which group each of the bar, status box and arrow is in, and do their rows now find, hide and return them | forever DONE pass=11 fail=0 skip=20
  run 5 qa8c9 addonkit Pathlab | why new-question | answers: Do the camera-hook differences go away with a fresh baseline (so they are stage noise), and does the free arrow draw on screen (rect, alpha, art logged) | forever DONE pass=11 fail=0 skip=20
  run 6 q5609 addonkit Pathlab | why new-question | answers: does the free arrow draw on screen; shots of every frame on a backing | forever DONE pass=12 fail=0 skip=20
  run 7 q802b pathlab  | why missed-state | answers: is the free arrow drawn on screen (backing shot) | forever DONE pass=16 fail=0 skip=0

## What went wrong
- Run 1 (wasted): the recipe's lookup called GetName on a forbidden UIParent child and errored; the user saw it stuck.
- Run 2: matchers read colors and texture paths that this client gives as 1 1 1 1 and a number; found nothing.
- Run 3: the recipe worked but the rows found no frame: a saved "unnamed frames of an addon" group took the bar before its row (a bug that would have reached players).
- Runs 4-5: rows passed; the arrow question stayed open because no shot was aimed at it.
- Run 6: I assumed the addon kit ran the addon's own test; it runs only the generic rows test, so my new shots weren't taken. The kit's own shots had the test's box over the arrow's spot.
- Run 7: the pathlab test's shots showed the arrow draws.

## What would have caught it before the run
- Runs 1-2: a stand-in for the engine's reads (forbidden frames, GetVertexColor and GetTexture on a color and a file texture) in the offline lupa checks.
- Run 3: an offline case with a saved extra group and a supported row for the same frame.
- Run 6: reading what the addon kit stages run before writing shots into a test.

## Changes made because of it
- FrameGuess.lua:943: ScanUnnamed leaves a frame a supported row's match or Covered takes (the saved-group bug).
- Dev/PathlabSupportTest.lua:212, 227, 241: shots of all three frames up, hidden and back; Support/Pathlab.lua matchers by shape, Reachable before GetName.
- Not made, would need: the addon kit running the addon's own Define test as a stage with its shots, and a misses/ case for the group-versus-row bug (Tools/addon-kit/misses/).

## Cause
cause: test-bug
