# EllesmereUI quest tracker under the mouse (Support/EllesmereUI.lua, Dev/EuiQuestHoverTest.lua)

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | Does EUI's click overlay (a button on an unnamed UIParent layer, shown as the mouse enters a quest, with the quest card) take the mouse so our hover for the tracker drops and it fades? | forever | YES in game: overlay under the mouse, card up, hovered false, tracker alpha 0.40; then back to hovered true, alpha 1.00 | run qeb8c (euiquesthover; q4571 and q2313 stopped on setup: the base EllesmereUI addon was off, then the tracker not yet picked up after the reload) |
| Q2 | With the item layer standing in for the tracker (ns.hoverStandIn), does the tracker stay hovered and up while the overlay has the mouse? | forever | YES in game: overlay under the mouse and its card up for all 24 samples, hovered true from the first, tracker alpha 0.47 to 1.00 in 1 s, then 1.00 (qb312, with the layer found late by its children: hovered false for 4 s and the tracker went to 0.00) | run q1b4b (layer from EllesmereUIQuestTracker.CustomItemLayer at once) |

## Reevaluation before run 4
- Broke: nothing in the plan; runs 1 and 2 stopped on setup (the base EllesmereUI addon was off; the tracker not yet picked up right after the reload), run 3 reproduced the bug.
- Unknown: Q2 only (does the stand-in keep the tracker up under the overlay?). Not known: whether the layer is found by the scan before the first hover.
- Covers: one step, euiquesthover hover, answers Q2 (verdict 2) and logs every sample's focus chain.

## Reevaluation before run 7
- Broke: nothing in the fix plan. qb312 showed the stand-in works but was found 4 s late (fixed: the layer comes from EllesmereUIQuestTracker.CustomItemLayer). q2269 and qad16 timed out: nobody had the mouse on a quest title within 90 s (the mouse was on the 3D world), the user was not at the game when the queue started.
- Unknown: Q2 only. Not known: whether the hover holds from the first sample with the layer known at once.
- Covers: one step, euiquesthover hover, verdict 2 answers Q2; the user starts the queue at the game this time.
