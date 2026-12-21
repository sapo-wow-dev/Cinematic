# Post-mortem: Menu redesign and camera defaults
Date: 2026-12-21. Runs: 14 (budget 3), 5 wasted. Ledger: Tools/tests/quick-cams.md

## Runs (from the queue's history)
  run 1 q8449 quickcams wheel layout spots page drag | why first | answers: Q16 new page draws, Q17 dragged icon lands on the bar, Q18 removed cam leaves a gap | forever DONE pass=12 fail=1 skip=0  WASTED (test-bug)
  run 2 qc2df quickcams spots page | why test-bug | answers: empty spots are rings, wheel circle smooth, page never scrolls, removed cam leaves 6 icons | forever DONE pass=14 fail=0 skip=0
  run 3 q42c3 quickcams flyby stop | why new-question | answers: Q19 Q20: does a fly-by from a sleeping camera turn, and does the new Stop work | forever DONE pass=6 fail=0 skip=0
  run 4 q7e99 quickcams portrait stop layout | why next-build | answers: Q21: Portrait shows your face and returns; the new Stop button and the 8th wheel tile draw right | forever DONE pass=7 fail=0 skip=0
  run 5 q0eae quickcams portrait | why next-build | answers: Q21: with the camera lowered, does Portrait show your face, and put the height back after | forever DONE pass=1 fail=0 skip=0
  run 6 q9012 quickcams moves over layout | why new-question | answers: does every cam end by itself with the zoom back; is Reveal never closer than its start; do other cams stay out and a scroll end one; do the new icons draw | forever DONE pass=10 fail=5 skip=0
  run 7 q0d6a quickcams moves zoom | why new-question | answers: does a zoom asked once at one speed land where asked where the steered one does not (30 yd and 2 yd, sent back and stopped mid-zoom); do all cams then come back to the zoom they started at | forever DONE pass=15 fail=0 skip=0
  run 8 qd722 quickcams moves run | why new-question | answers: is every cam over within 10 sec after shortening; do the one-ask zooms still land and return while the character auto-runs, as in q9012 | forever DONE pass=26 fail=2 skip=0  WASTED (user-redo)
  run 9 q1683 quickcams moves stop | why user-redo | answers: do Turnaround (quick times) and Hero shot (7 sec circle) end within 14 sec and feel alike; is the wheel's Stop a big centered red circle with no text | forever DONE pass=25 fail=0 skip=0  WASTED (user-redo)
  run 10 qab24 quickcams moves flyby stop | why user-redo | answers: Q22: Turnaround turning 1 s after the press; Stop icon red and grey; Spin, Turnaround, Hero end by themselves, zoom back | forever DONE pass=27 fail=1 skip=0  WASTED (test-bug)
  run 11 qddcd quickcams moves flyby stop | why test-bug | answers: Hero's circle is 12 s (over 12 s in all); Turnaround turning mid-turn; Stop icon shots reviewed | forever DONE pass=26 fail=3 skip=0  WASTED (test-bug)
  run 12 qaa1a quickcams moves zoom | why test-bug | answers: Does a running cam really zoom in one ask; do its zooms hold where asked and return; do all cams end in time and at their start zoom | forever DONE pass=27 fail=1 skip=0
  run 13 q2c07 quickcams moves flyby stop page emote greyed | why next-build | answers: Can a cam fire an emote on Forever, at the view, and do you stand up after Sit? Do the other cams grey on the wheel? Does the page's wheel art and its names look right? Do the drifting holds and the rebuilt Turnaround run clean? | forever DONE pass=46 fail=0 skip=0
  run 14 qb799 quickcams stop greyed smooth | why user-redo | answers: Stop halts at once; held key on Stop; only the running cam glows; no pause in Spin, turns back under 0.55 sec | forever DONE pass=12 fail=0 skip=0

  run 15 q4f29 quickcams pagehover | why new-question | answers: does the mouse on a page wheel slice highlight it and a click on the name pick it | forever DONE pass=2 fail=1 (test-bug: read the mouse 0.3 s after the click; its shot shows the dimming working. The check now watches while the mouse moves, Dev/QuickCamsTest.lua `pagehover`)

  run 16 qd145 quickcams smooth | why user-redo | Hero shot's ending was still odd: the sim had played hand copies and exempted zoom cams. It now plays all eight as built (Tools/camera-sim/sim.lua, `real`) | forever DONE pass=5 fail=0

  run 17 q7704 quickcams pagehover | why next-build | does a click on the page wheel play the cam, with glow, greys and a red Stop that stops it | forever DONE pass=6 fail=0

  run 18 qdde6 quickcams adjust | why new-question | does a drag end a cam and leave the zoom | forever DONE pass=2 (the walk check passed at 0.00 and 0.00: test-bug, now needs over 5 yards)

  run 19 qef7b quickcams cut | why missed-state | does a cut from code run the zoom on | forever DONE pass=6, not reproduced

  run 20 q06e3 quickcams dragback | why new-question | who asks the zoom during a real drag | forever DONE pass=1, not reproduced (the drag landed before the way back: the step should have waited for the first zoom-in ask before asking)

## What went wrong
- Run 16: the sim's copy of Hero shot passed while the real one stopped and then zoomed back standing still.
- Run 15: a check read the user's mouse at one instant it never asked them to hold.
- Run 14: Stop sent the cam back instead of stopping, and Spin paused then crept: both passed run 13, whose checks
  judged only that the cam ended.
- Runs 1, 10, 11: a check judged the wrong thing (the history marks them test-bug).
- Runs 8, 9: the timings ran as written, and the user wanted them different. Run to feel a number out, one at a time.
- Runs 7, 12: a one-ask zoom was tried twice; it cuts in one frame, and run 12's checks judged only the ends.
- Runs 3 to 5: one question each, where one wide run would have held them.

## What would have caught it before the run
- The one-ask zoom: a check over every frame's zoom (the zoom guard's own log line said it jumped).
- The timings: listing every cam's length for the user before building, not after a run.

## Changes made because of it
- Run 13 itself was one wide run for every open question (Tools/tests/quick-cams.md, "Reevaluation before run 13");
  its new steps are Dev/QuickCamsTest.lua's `emote` and `greyed`. 46 of 46.
- No kit change for "never still": the drift check reads only that the turn speed differs. It would need the moves
  step to hook the MoveView start and stop calls and time the gaps; not built, the simulator checks it
  (Tools/camera-sim/sim.lua, "quick cam never stops till it turns back").
- Built for run 14 after all: Dev/QuickCamsTest.lua's `smooth` step times every stop of the turn from the game's own
  MoveView calls, and Tools/camera-sim/sim.lua has "ends without a pause".

## Cause
cause: user-redo
