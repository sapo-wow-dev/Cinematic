# Nearby Dots: Track Quest POIs given back after a cut-off search (fix card)
Fix: a search turns the Tracking menu's Track Quest POIs off and remembered only in memory that it must turn it back on.
Found by: player case 2026-12-21 (no quest area on the minimap; the box was off on that character)
Code: UI/NodeSweep.lua (cursor.Begin, cursor.QuestTrackingBack, the loot frame's PLAYER_ENTERING_WORLD), Profiles/Profiles.lua (ns.ResetAddon's keepChar)
Clients: forever
Base: HEAD

## Before / after
- Before: if the game didn't keep the box switched back on during a /reload or logout, Track Quest POIs stayed off for good, and with it the quest areas on the minimap.
- After: the character's saved settings note that it is owed; the next login turns it back on. A box you unticked yourself stays off.

## Who relies on the old behavior
(`python -I Tools/audit.py refs questOwed QuestTrackingBack minimapNodesByCursor`)
- Players: nobody relies on the box staying off after a cut-off search.
- Other features: the quest area reveal waits while the box is owed (questLook.Due); Reset Settings keeps the note.
- Other addons: none.
- Tests that encode it: Tools/offline/sweepparkmatrix.lua (tracking off during a search, back after).

## States (the matrix)
The box before the search; how the search ended (finished, finished then unticked by hand, cut by a logout the game keeps or not, the same during Reset Settings, a game crash); the tracking list readable at the next login or only later.
Test: Tools/offline/questtrackownedmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-track-owed | before=on ended=cut-unsaved | box off at your next login | box on at your next login |
| quest-track-owed | before=on ended=reset-unsaved | box off at your next login | box on at your next login |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Nearby Dots users on Forever. Not covered: a game crash (nothing of ours is saved), and a box already off before this fix (no note). Not proven in game: whether the game keeps a switch made during PLAYER_LOGOUT, and whether the list is ready 2 s after a login.
