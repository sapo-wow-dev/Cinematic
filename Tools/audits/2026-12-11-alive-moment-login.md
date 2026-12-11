# Cameras: the "You come back to life" moment only after a death (fix card)
Fix: a scene of yours started by the moment "You come back to life" played at every fresh login on WoW Forever, alive, as the game sends PLAYER_ALIVE then (rule forever.events.player-alive-at-login); PLAYER_UNGHOST started it with no death seen too
Found by: audit 2026-12-11 (the PRD login bug's siblings, 492e605c)
Code: Camera/CustomTriggers.lua: MOMENT_EVENTS.alive, Watch, MomentMatches, the watcher's OnEvent, ns.SyncCustomTriggers' off branch
Clients: both
Base: fcbaade0

## Before / after
- Before: with a scene of yours on the moment "You come back to life", logging in (not a /reload) on WoW Forever played its camera, though you never died. A death and coming back while your Triggers page was off left nothing behind either way (the old code kept no memory).
- After: the moment plays only when you come back after a death it saw: PLAYER_DEAD, or dead or a ghost as you enter the world (a login or /reload while dead). Releasing to a ghost still plays nothing; back at the corpse or a spirit healer, or brought back, plays it, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs MomentMatches PLAYER_ALIVE PLAYER_UNGHOST moment:alive`, every hit read.)
- Players: saved scenes with the alive moment (db.cameraRows, the trigger library). No setting changes; no built-in profile uses it (0 hits). A player who liked a camera at login had it by accident: Forever only, never on a /reload.
- Other features: none read the moment's state. The other PLAYER_ALIVE users (Frames.lua resurrect watcher, Cards' revived, Emote Vision's res, Director, Core wake list, event facts, Heal/Low Health/Mana Vision) have their own handlers and are untouched. Camera scripts' "Wait until you're back to life" reads ns.IsDead(), not this.
- Other addons: none (0 Support/ hits).
- Tests that encode it: none of the alive moment before this card. camerarestmatrix.lua fires PLAYER_ALIVE for the Director, not triggers.

## States (the matrix)
What came before the back event (a fresh login alive, a death, a load dead or a ghost, a death and coming back with your triggers off), which back event (PLAYER_ALIVE, PLAYER_UNGHOST), the dead read at it (alive, dead), one scene or two with the moment (the flag is set once per event, for every scene); client.
Test: Tools/offline/alivemomentmatrix.lua forever
Test: Tools/offline/alivemomentmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| alive-moment | before=login back=PLAYER_ALIVE read=alive scenes=1 | fired 1 | fired 0 |
| alive-moment | before=login back=PLAYER_ALIVE read=alive scenes=2 | fired 2 | fired 0 |
| alive-moment | before=login back=PLAYER_UNGHOST scenes=1 | fired 1 | fired 0 |
| alive-moment | before=login back=PLAYER_UNGHOST scenes=2 | fired 2 | fired 0 |
| alive-moment | before=diedOff back=PLAYER_ALIVE read=alive scenes=1 | fired 1 | fired 0 |
| alive-moment | before=diedOff back=PLAYER_ALIVE read=alive scenes=2 | fired 2 | fired 0 |
| alive-moment | before=diedOff back=PLAYER_UNGHOST scenes=1 | fired 1 | fired 0 |
| alive-moment | before=diedOff back=PLAYER_UNGHOST scenes=2 | fired 2 | fired 0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with a scene on "You come back to life". Cost: two more events registered while such a scene exists (PLAYER_DEAD, PLAYER_ENTERING_WORLD: a few a session), one dead read at those and at each sync; no garbage.
Not proven offline (in game only): (1) that the game reads dead or a ghost at PLAYER_ENTERING_WORLD when you log in or /reload as a ghost (the same read Frames.lua's resurrect watcher relies on since 492e605c; not tested in game); (2) that PLAYER_UNGHOST never comes without a death (the old code fired on it unconditionally; the new needs a death seen). Not known: whether PLAYER_UNGHOST fires on a login as a ghost before PLAYER_ENTERING_WORLD.
