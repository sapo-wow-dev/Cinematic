# Minimap: Track Quest POIs in Your game options, turned back on once (fix card)
Fix: WoW Forever's tracking menu leaves Track Quest POIs out, so a player left with it off (by an older Nearby Dots search) could not turn it back on.
Found by: player case 2026-12-21
Code: UI/NodeSweep.lua: cursor.QuestRepair, ns.QuestPOIs, ns.SetQuestPOIs; Options.lua: ns.QuestPOIFrame; Profiles/Profiles.lua: ns.ResetAddon
Clients: forever
Base: HEAD

## Before / after
- Before: with it off, the minimap showed no quest areas and no menu offered it back.
- After: turned back on once per character; the Minimap page's Show tab has it as a tick under the rows.

## Who relies on the old behavior
- Players: one who turned it off with a macro or another addon gets it back once; unticking it after that stays. Not done for a game set to list every tracking option (minimapTrackingShowAll).
- Other features: Nearby Dots turns it off for each search and gives it back (the repair waits for a search to end); quest area reveals read the areas the game only answers with it on.
- Other addons: none found that hold it off.
- Tests that encode it: questtrackownedmatrix.lua (its cells now start with the once-only repair done; outcomes unchanged), Dev/QuestTrackOwedTest.lua.

## States (the matrix)
Test: Tools/offline/questpoismatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-pois | then=box | * | * |
| quest-pois | before=off showall=no | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/questtrackownedmatrix.lua | setup of every cell (the once-only repair marked done) | no flag | flag set, same outcomes | 2026-12-21, "Commit the working tree changes" in answer to the question naming this test change |

## Risk
low: Forever only. Pinned offline: every cell of questpoismatrix. In game only: the box's look and place, the game keeping what it writes, and whether the setting is saved per character.
