# Quest tracker: let go mid-reveal, all of it comes back (fix card)
Fix: with Just that quest on, a quest tracker Cinematic stopped managing during a quest's reveal kept the rest of itself (dungeon name, boss list, other quests, headers) faded out for good
Found by: player case B190 2026-12-26 (retail, normal dungeon); in game run q2687 step letgo
Code: Frames.lua: RemoveFrame, ns.QuestFocusLetGo (new)
Clients: both
Base: 76839a56

## Before / after
- Before: a quest moves on, the tracker shows just that quest; the tracker let go right then (its Show in switched off, its fading stopped, every frame let go): the tracker is back, but the dungeon name, bosses and other quests stay invisible, their tooltips still there.
- After: all of it is back as the tracker is let go.

## Who relies on the old behavior
- Players: nothing saved, no default changed.
- Other features: the Quest Log search's own list (UI/QuestSearch.lua) needs the game's quests faded under it: left as they are, its end puts them back as before. A tracker managed again with the reveal still on shows just that quest again, as before.
- Other addons: the trackers that do Just that quest their own way (ns.AddQuestFocusTracker: EllesmereUI, EnhanceQoL, OneMoreQuest, Questie) get the same "all back" call their tick gives them.
- Tests that encode it: none (questwalkskip, questfocusfadematrix, questsearch, queststandinrebuild, euifocusmatrix, omqfocusmatrix: unchanged).

## States (the matrix)
What has the parts faded (nothing, a quest, that reveal ending, the scenario, a timer, the search's list); Close the gaps on or off; the group, the one frame or another frame let go; nothing after, or managed again / the search over.
Test: Tools/offline/questletgomatrix.lua forever
Test: Tools/offline/questletgomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-letgo | fade=quest letgo=group after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | fade=quest letgo=one after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | fade=leaving letgo=group after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | fade=leaving letgo=one after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | fade=scenario letgo=group after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | fade=scenario letgo=one after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | client=retail fade=timer letgo=group after=nothing | * | boss=up quest=up other=up addon=up copies=no |
| quest-letgo | client=retail fade=timer letgo=one after=nothing | * | boss=up quest=up other=up addon=up copies=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only as the quest tracker is let go with parts faded. Cost: one walk of the tracker then, nothing per frame. Not shown to be the way the player got there. In game: dungeontracker step letgo failed before (q2687), passes after (q28b0), retail; Forever's real tracker offline only.
