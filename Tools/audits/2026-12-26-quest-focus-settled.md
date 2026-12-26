# Quest tracker: the other quests fade back at the fade's pace with nothing else fading (fix card)
Fix: as Just that quest's reveal ended with the tracker staying up, and no other frame fading, the other quests came back in a few jumps over about 3.4 s instead of 1.5 s
Found by: offline Tools/offline/questfocuspace.lua retail, 2026-12-26 (failing on the last commit too)
Code: Frames.lua: ns.UpdateFrames (its settled, ns.framesFadeOnly)
Clients: both
Base: 76839a56

## Before / after
- Before: the frames pass read ns.questFocusFading before its loop, where the focus's tick sets it: never set yet, so the pass counted as settled and the tick idled about a second between steps. Fine only while some other frame faded too.
- After: read after the loop. The steps in between (ns.UpdateFadingFrames) carry the fade, as they do beside other frames.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: Core.lua's pace (framesSettled, framesFadeOnly): the same path as any fade that can go on alone. The profiler's "frames not settled: quest tracker focus fading" count moved with it.
- Other addons: their quest trackers get the same fade, in even steps.
- Tests that encode it: none (questfocusfadematrix pins the focus's flag, questfocuspace this very pace).

## States (the matrix)
The others fading back or held faded; the action bars fading beside them or nothing; in a fight or not. The outcome: back in time or late, and the whole frames passes run in the first second.
Test: Tools/offline/questfocuspacematrix.lua forever
Test: Tools/offline/questfocuspacematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-focus-pace | focus=ending beside=no fight=no | * | in time, few |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Just that quest's fade back only. Cost: ns.UpdateFadingFrames each tick for that one fade (about 1.5 s), no more whole passes (first second: few, as before). The matrix uses its own settings, not the player's saved ones (questfocuspace.lua still does: it needs a profile with the interface fading on). In game, retail: questfocus alone (qfbbb, 1.23 s, nothing else fading) and pace (q303f, 1.21 s) pass; Forever offline only.
