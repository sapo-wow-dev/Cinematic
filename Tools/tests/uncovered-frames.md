# Uncovered frames finder (/cine debug uncovered)

Dev copy only: `Dev/Uncovered.lua`, its kit test `Dev/UncoveredTest.lua` (`/cine debug uncoveredcheck`),
offline `Tools/offline/uncovered.lua`; the game-code half `Tools/uncovered.py` (`Tools/uncovered-forever.txt`,
`Tools/uncovered-ok.txt`). Asked for 2026-12-14 after a player's LB prompt on the raid-style party frames
(RaidTargetingFreeSelection.raidTargetingFooter.inputLegend on CompactPartyFrame), which no tool listed.

## Questions

- Does it list what draws with nothing fading it, and parts ignoring a faded frame's alpha, in the real game? (open)
- Does it leave out ours, windows, tooltips, empty boxes? Ours: yes (qe287, q82c4).
- Is it cheap enough over frames? Yes: 653 frames, 163 ms over 34 frames, max 10.6 ms one frame (q82c4).
- Are its kept-list keys stable? Yes: a second look finds nothing new (qe287, q82c4).
- The LB prompt itself: needs a group with raid-style frames (not yet run in one).

## Runs

- qe287 (run 1): 9 pass, 1 fail. The stand-in ignoring the Personal Resource Display's fade not listed.
  Read as: the PRD isn't under UIParent. Wrong.
- qcb4a (run 2, test-bug): the step now picked a frame under UIParent: the PRD again, still missed; the new
  "looked at" check failed: the walk never reached the stand-ins.
- q82c4 (run 3, test-bug): walk made to go on inside a listed frame (a real gap, kept, pinned offline), and the
  step logs each frame down to the stand-in: PRD (faded) then the stand-in, nothing stopping the walk. Still not
  reached.

## Reevaluation before run 4

Broke: the finder's Call helper kept 4 answers of a pcall, so GetChildren/GetRegions gave at most 4: a frame's
5th child or part on was never looked at (the PRD has more than 4 children; the stand-ins were made last). Not a
test bug: every real look missed them too. Runs 1-2 blamed the test's place; the "looked at" check (run 2) and
the path lines (run 3) are what found it. The offline stand-in had frames with 4 or fewer children, so it never
showed. Fixed with List(); offline now has a faded frame with 6 children (the 6th ignoring its fade) and a frame
drawing only with its 5th part.
Unknown: how many more the real screen lists now that every child is looked at (the 4 found so far were from a
partial walk), and whether it stays under 50 ms a frame.
Covers: run 4 = decoys, real, again: the stand-in listed, the full walk's cost and list, keys stable.

- q9b1e (run 4, next-build): 11 pass, 0 fail. The stand-in ignoring the PRD's fade listed; the full walk looked
  at 1206 frames (653 before), 245 ms over 36 frames, max 17.5 ms one frame; the same 4 real ones listed
  (BackpackTokenFrame.Border, MainStatusTrackingBarContainer, MinimapCluster.Tracking.Background and
  .ZoneTextButton.StateTexture ignoring their faded frames); nothing new a second time. Open: the LB prompt in a
  group with raid-style frames (step lbprompt).
