# Why window upgrades (whytest upgrades), 2026-12-16

## Runs
- q2594 (Forever, run 1): chips overlapped Sort by 9 (fixed), no Comes back lines (step now ticks BGs & arenas on the row), a refused call read as "A fight over" (reworded), "LIKELY CAUSE ?" in the report (view or windowView). 4 Blizzard_PrivateAurasUI errors, not ours.
- qdadd (Forever, run 2): 7/7 parts. Shot: right after Show it the row still said HIDDEN under "Always is ticked".
- q5e09 (Forever, run 3): everything passed but `status`: the row was still hidden 1.5 s after the click, with ns.BumpSettings() in Show it. BumpSettings is not the cause.
- (run 4, q4c41, queued) probe: ns.WhyNote wrapped from the click on, logging each note for the row (target, row, follows, followsUp, alpha, cinematic, hovered, triggered, fightingShown).

## Reevaluation before run 4
Broke: the `status` check (the row HIDDEN 1.5 s after Show it). Not the settings stamp, not the fight cache (out of combat, CineMode on).
Not known: what the frames pass decides for the Pet frame after the tick (target 0 from which part), whether the pass runs at all in that second, whether the Pet frame having no pet matters.
Covers: the probe lines of one run answer all three; no code besides the Dev step changed.
- q2cda (Forever, run 5): the row picked now had its frame on screen (Action bar 1, mainbar). The pass was right: target 1 at 0.0 s, alpha 1 by 1.3 s. The list still read the row HIDDEN 1.5 s later, so the lag is in the list's status, not in the frames pass. Also `back` failed: the test wanted exactly "BGs & arenas", the row said "BGs & arenas, In combat, Tar enemy" (test too strict, fixed).
- (run 6, not queued) the probe logs every entry on the row (name, picked or not) and the check logs which entry the list used and whether it is the picked one.

## Reevaluation before run 6
Broke: `status` (list says HIDDEN while the picked entry's note says target 1); `back` (test bug).
Not known: whether the list reads another entry of the row (Action bar 1 has several) whose note says 0, or reads the picked one.
Covers: the per-entry probe lines and the entry line at the check settle it in one run.

# Why links (whylinks, B203), 2026-12-26
- q7ce2 (Forever, run 1): 8/8, 0 errors, all 15 shots opened. The card's Open settings on six rows, a card line and the window's button each land on the row, on screen. The first landing's shot (Player frame) has no glow on the row; the other seven have it. Settled: the links land in the real menu. Not run in game on retail (offline matrix only).
