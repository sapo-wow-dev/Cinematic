# Frames: a fight's start gives back the clicks even with the lockdown already on (fix card)
Fix: 7d5d761e turned clicks off on every hidden frame (unit frames, chat, buffs too) and gives them back at PLAYER_REGEN_DISABLED, which is "just before the lockdown" (proven for the action bars only). With the lockdown already on when the event runs, EntryClicksBack gave up for every frame: the frames stayed unclickable for the whole fight.
Found by: audit 2026-12-17 (checkup review)
Code: Frames.lua: ns.EntryClicksBack (callers: UpdateEntryClicks, the unmanage path ~1541, the fightWatch event)
Clients: both
Base: v2.1.63

## Before / after
- Before: the lockdown on when the event ran: no frame got its clicks back; a hidden player, target or party frame stayed unclickable for the fight.
- After: a frame the game lets us change gets its clicks back even then. A protected frame can't be changed in a fight: it stays off, in its kept list (given back after the fight by the next pass), and the miss is written once to the log (clicks category, ns.clicksStuckSeen) so the in-game run can tell. The lockdown after the event (what the game does, as tested): unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs EntryClicksBack`: Frames.lua x3, Dev/PerfTest.lua clickswalk, Tools/offline/clickthrough.lua, clickswalkmatrix.lua, the 2026-12-17-click-through card.)
- Players: nobody relied on stuck frames. Unmanaging a frame in a fight (Frames.lua ~1541, one more caller) now also gives its unprotected frames their clicks back (it did nothing in a fight before); protected ones stay as they were.
- Other features: none; UpdateEntryClicks returns early in a fight, so only the event and the unmanage path reach the new branch.
- Other addons: addon frames in "addon:" rows are unprotected normally: restored in a fight now.
- Tests that encode it: clickthrough.lua "fight: clicks back as it starts" (the event before the lockdown: still passes).

## States (the matrix)
Dimensions: group (bars, player, chat, quests), frames protected or not, the lockdown on before the event or only after it.
Test: Tools/offline/clicksfightmatrix.lua forever
Test: Tools/offline/clicksfightmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| clicksfight | protected=no lock=already | clicks=off logged=no | clicks=on logged=no |
| clicksfight | group=bars protected=yes lock=already | clicks=off logged=no | clicks=off logged=yes |
| clicksfight | group=chat protected=yes lock=already | clicks=on logged=no | clicks=off logged=yes |
| clicksfight | group=player protected=yes lock=already | clicks=on logged=no | clicks=off logged=yes |
| clicksfight | group=quests protected=yes lock=already | clicks=on logged=no | clicks=off logged=yes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low-medium: runs only at a fight's start (and an unmanage in a fight); IsProtected is asked only with the lockdown on, per frame in the kept lists. Not proven offline: whether the real game's event comes before or after the lockdown for the secure unit frames (the stand-in raises when a protected frame is asked in a fight: the fix never asks). Left for the in-game run: the log line "fight began with the lockdown already on" shows if it ever happens. If it shows for the unit frames, excluding them from the click-off is the next step (the user's call).
