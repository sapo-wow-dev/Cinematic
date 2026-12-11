# Nameplate Style holds: only the game's Settings window turns our pick to The game's (fix card)
Fix: any write to a held nameplate Style or Plate size not from Cinematic (another addon at login, a /run, the console, other game code) turned the player's saved pick to The game's for good
Found by: checkup 2026-12-11 (b5bb7995, c5331d43); the rule picked by the user: "only the game's own Settings panel in the stack resets the pick; any other writer only drops the hold for the session (as before b5bb7995)"
Code: Core.lua: CheckHeldCVar (the set's onPlayerChange)
Clients: both
Base: e619d939

## Before / after
- Before: holding a Nameplate style or Plate size (or aura scale, debuff padding), any outside write to it, from the game's Settings window or anyone else, let the hold go and turned our setting to The game's for good. An addon that writes nameplate settings at login wiped the player's pick every session.
- After: a change from the game's own Settings window (Blizzard_Settings_Shared or Blizzard_SettingsDefinitions_* in the stack) still does that. Any other writer only lets the hold go for this session (theirs stands, nothing written back); our pick stays, and the next login holds it again.

## Who relies on the old behavior
(`python -I Tools/audit.py refs onPlayerChange CheckHeldCVar TurnToGames`)
- Players: someone who set the style by /run or the console to get rid of ours now keeps our pick (theirs stands till the next login). The game's Options, the way the menus point to, still wins for good.
- Other features: only the Style pages' sets have onPlayerChange (PlateHealthStyle.lua's STYLE_SET and the three numbers). The tick settings are judged by PlateHealthStyle.lua's own CVAR_UPDATE check (Changed), not here: unchanged, any writer still turns a tick to The game's (no stack to read in an event).
- Other addons: Support/Platynator.lua's writes are ns.OTHERS_CVAR_ADDONS: written back before this point, unchanged.
- Tests that encode it: Tools/offline/platestyleyoursmatrix.lua (its writer's stack is Blizzard_Settings: unchanged, still turns to The game's); plategameholds.lua step 3 (a tick: unchanged); Dev/StyleStudioTest.lua plategameholds "hold" step (a tick changed outside: unchanged).

## States (the matrix)
Which setting (nameplate Style, Plate size); who wrote it (the game's Settings window, another addon, a /run); read at once, after a later settings change, after a logout and the next login.
Test: Tools/offline/platesettingsonlymatrix.lua forever
Test: Tools/offline/platesettingsonlymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-settings-only | writer=addon read=now | setting=game game=changed | setting=picked game=changed |
| plate-settings-only | writer=addon read=later | setting=game game=changed | setting=picked game=changed |
| plate-settings-only | writer=addon read=relogin | setting=game game=changed | setting=picked game=ours |
| plate-settings-only | writer=run read=now | setting=game game=changed | setting=picked game=changed |
| plate-settings-only | writer=run read=later | setting=game game=changed | setting=picked game=changed |
| plate-settings-only | writer=run read=relogin | setting=game game=changed | setting=picked game=ours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: the Settings window's change is told only by its code in the stack, and that is not proven in game. Cost: one debugstack (40 lines) and one find, only when a held setting with onPlayerChange is changed from outside (a handful a session at most); nothing per frame. Not proven offline (the stack is a stand-in): (1) that the stack seen by the SetCVar hook while the game's Settings window writes the setting holds "AddOns/Blizzard_Settings" (read from Forever's export: Blizzard_Settings_Shared/Blizzard_Setting.lua's SetValueDerived, through securecallfunction, calls CvarUtil's SetCVar); (2) whether CVAR_UPDATE is sent inside SetCVar, before our post-hook, and if so whether its handler's stack still shows the Settings code (if not, a Settings change would only let go for the session: the old b5bb7995 behavior); (3) debugstack read as a secret in a tainted hook (Check.Stack gives ""): then too it only lets go for the session. An addon calling the Settings API itself counts as the Settings window. Questions for the plate-game-holds ledger (not edited here: another session has it open).
