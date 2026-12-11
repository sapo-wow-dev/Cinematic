# Controller Forever: its first skin opacity change of a session no longer snaps back (fix card)
Fix: Controller Forever's skins set a game frame's alpha (frame:SetAlpha, then Skins.windowAlphaSet); our post-hook started following the frame and let it go with RemoveFrame, which put it back to the alpha it had when CineMode picked it up, right after Controller Forever set it
Found by: checkup 2026-12-11 (commit e7e11971's Controller Forever support)
Code: Support/ControllerForever.lua: Follow; Frames.lua: LetGo, ns.FollowOwnAlpha (a keepAlpha argument passed to RemoveFrame)
Clients: both (Controller Forever is Forever only; the code runs on both)
Base: e619d939

## Before / after
- Before: with CineMode fading the chat window, minimap, damage meter or a unit frame, the first change of that frame's opacity in Controller Forever's skins each session (say 50%) went straight back to what it was (full); CineMode then faded it from full and, letting go, brought it back at full. The second change worked (the frame was followed by then).
- After: the frame is let go at the alpha Controller Forever just set; CineMode picks it up again following that alpha, fades on top of it and lets go back to it. Later changes unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FollowOwnAlpha LetGo frameYieldStamp AddFeatureYield`, read every hit.)
- Players: Controller Forever users with its Chat / Minimap / Meter / Frames skins and CineMode fading those frames. Nobody wants the snap-back.
- Other features: ns.FollowOwnAlpha's other callers (Support/ControllerForever.lua's bar, cast bar and Questie follows at load, Support/DaylightUI.lua, Conflicts.lua's clash rows with off true/false) pass no keepAlpha: unchanged. LetGo's callers ns.FadeWithRow and ns.LeaveAlone pass none: unchanged. SyncSwitches' RemoveFrame(frame, true) for yields: unchanged.
- Fights: RemoveFrame's ns.EntryClicksBack returns early in a fight, but nothing is lost: only bars and side bars (CLICK_GROUPS) ever have clicks taken off, and a fight's start gives every entry its clicks back (Frames.lua fightWatch, PLAYER_REGEN_DISABLED), so entry.clicksOff is nil in a fight; the frames its skins set aren't click groups. With keepAlpha nothing is set on a protected frame in a fight either.
- Other addons: Controller Forever only.
- Tests that encode it: Tools/offline/clashfollowmatrix.lua (the clash path, unchanged: run below), Tools/offline/controllerforever.lua check 3 (followed: unchanged), Dev/ControllerForeverSupportTest.lua skins step (followed: unchanged).

## States (the matrix)
CineMode following the frame's own alpha already (chat) or not (unit frames), its first write this session or a later one, CineMode's fade on it (shown, faded), in a fight or not, the alpha it sets (50%, full). Outcome: the frame's alpha right after its write, and after CineMode picks it up again and lets go.
Test: Tools/offline/cffollowkeepmatrix.lua forever
Test: Tools/offline/cffollowkeepmatrix.lua retail
Test: Tools/offline/clashfollowmatrix.lua forever
Test: Tools/offline/clashfollowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cf-follow-keeps-alpha | follow=first set=half | now=1.00 back=1.00 | now=0.50 back=0.50 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Controller Forever users changing a skin's opacity with CineMode fading that frame, once per frame per session. Cost: none added (one more argument; RemoveFrame skips one SetAlpha); runs once per frame per session. Read in its code (v3.9.68): SetAlpha comes just before windowAlphaSet at each site (Skins.lua:1618-1619, 2086-2087, 2415-2416, 2952-2953, 8098-8099). Not proven in game: the real skins with CineMode fading (the matrix's stand-in skin), and a protected unit frame let go in a fight.
