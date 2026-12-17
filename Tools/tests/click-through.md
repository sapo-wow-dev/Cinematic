# Click-through for hidden frames

Hidden (alpha 0) or fading-in frames take no clicks, every group (Frames.lua UpdateEntryClicks). Offline twin: Tools/offline/clickthrough.lua. Kit test: clickthrough. Measure: perf clickswalk.

## Reevaluation before run 4
- Broke: q7b19/q5a59: FindClicks hit a frame with no GetChildren (Frames.lua:2586, "attempt to call a nil value"); its wreckage threw at 18212 and failed every verdict. Offline stand-ins all had GetChildren, so the offline test could not see it.
- Unknown: which frame has no GetChildren (type, name, parent); whether hidden groups' clicks are all off in game; whether a fade-up takes none until it arrives; cost of one walk over every faded group.
- Covers: run 3 (clickthrough) names the frame and answers the first three; this run (perf clickswalk) answers the cost, and needs the walk to finish, which the skip gives it.

## Reevaluation before run 7
- Broke: q7b19/q5a59 threw at Frames.lua:2586 (GetChildren called on a Texture entry, e.g. CompactPartyFrameMember1AggroHighlight); qa5e7 and qa540 passed on checks too loose (3 and 18 of 58 hidden frames walked, the unwalked subtracted from the total); q5e10 named the 12 unwalked frames: 4 regions, 8 not reached (2 walks a pass, slow passes at rest: 46 of 58 in 15 s).
- Unknown: do all hidden frames (not regions) lose their clicks within 12 s with 6 walks a pass; is the nil-GetChildren error gone; does the fade-up still take none till it arrives; the cost of a pass walking 6 frames (perf clickswalk bench skips the cap).
- Covers: step hidden answers the first two (fails unless every non-region hidden frame was walked, names any that was not); step fadingin the third. The cost of 6 walks a pass is not measured by either: the bench calls each entry directly. Not covered, by design: fights (offline only), Edit Mode (offline only).
