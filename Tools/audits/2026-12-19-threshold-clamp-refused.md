# Keep up on health and mana: the clamp refused (fix card)
Fix: if the game refused the status bar that picks the higher of health's and mana's answers, the player frame got no answer at all and stayed faded.
Found by: release review 2026-12-19
Code: UI/PersonalResources.lua: Sample
Clients: both
Base: HEAD

## Before / after
- Before: clamp refused with both values hidden: the frame's alpha is never set.
- After: health's answer is used (as before ce8abc2f); power's is left out.

## Who relies on the old behavior
- Players: no setting.
- Other features: Sample is used by the plain and the eased path, both in this file.
- Other addons: none.
- Tests that encode it: Tools/offline/secretease.lua (clamp taken there).

## States (the matrix)
Clamp taken or refused, what the entry goes by, health and mana levels.
Test: Tools/offline/thresholdclampmatrix.lua forever
Test: Tools/offline/thresholdclampmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| threshold-clamp | clamp=refused spec=both | unset | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: no refusal has been seen in game (rule forever.statusbar.clamps-secrets; not probed in a fight). One pcall per sample while both are secret, no garbage.
