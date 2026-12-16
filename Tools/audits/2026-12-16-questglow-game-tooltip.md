# Quest glow: an object only the game's own tooltip calls a quest object (fix card)
Fix: the glow never came for an object like the Fishing Trap of A Net Disaster on Forever: no quest cursor (UnableInteract), UnitIsRelatedToActiveQuest false, the name not in the objective text, no unit tooltip data. The game's tooltip for it lists the quest objective.
Found by: player case, run qcd40 (2026-12-16), Tools/tests/questglow-lock.md
Code: Visions/QuestGlow.lua: TipNames, QuestInGameTooltip, QuestReason, IsQuestObject
Clients: both (reads the game's own GameTooltip lines; only seen on Forever)
Base: HEAD before this commit

## Before / after
- Before: no glow on such an object, whatever the switch.
- After: while the game's tooltip is up for the soft-targeted object (first line its name) and one of its other lines (up to line 6) equals an open objective, it counts as a quest object, so the glow comes.

## Who relies on the old behavior
- Players: Quest glow on (Quest Vision, on by default there not known). Objects that already counted still do, same checks first; a "no" is asked again only while the tooltip names that unit.
- Other features: ns.GameOwnsObjectPlate and IsObject unchanged; the lock step in Dev/SoftTargetTest.lua.
- Tests that encode it: questglowrestmatrix, softtargetfight, softtargetheldkit, questglowunitof, questglowlockkit pass.

## States (the matrix)
Dimensions: tooltip shown / not / another name / no matching line, per client. Test: Tools/offline/questglowtooltip.lua forever|retail. Before: only the shown-and-matching cell FAILs (no glow); after: PASS in all.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| questglowtooltip | tooltip shown, its first line the name, a line equals an open objective | no glow | glow |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium-low: a tooltip that names the unit and lists your open objective text exactly, only; every other cell unchanged. Not seen working in game yet (queued next). A plain-text equality with an objective could in theory match a tooltip line of another object with the same objective line: not known.
