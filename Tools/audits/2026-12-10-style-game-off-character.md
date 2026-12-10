# Profiles: a character's own profile settles its Style pages too (fix card)
Fix: a character with its own profile, or one going back to the account's, loaded a profile without turning off its Interface pages left at the game's look, as every other profile load does
Found by: checkup 2026-12-10
Code: Profiles/Profiles.lua: ns.SetCharacterProfile, ns.InitProfiles; Migrations.lua: ns.StyleGameOffOnce
Clients: both
Base: 9559bf63^

## Before / after
- Before: picking, resetting or restoring a profile turns off its Style Interface pages left at the game's look (ns.SettleProfileStyle, 952d39f4). Logging in on a second character that has its own profile, or unticking Character profile to go back to the account's, loaded that profile without it: a copy saved before the update (pinned On by it) kept Unit Frames, Action Bars, Tooltips and the rest On while they drew only the game's look.
- After: both settle as a profile pick does. Unticking: right after the load. The login: at PLAYER_LOGIN (the profile is loaded at ADDON_LOADED, before the pages' own checks can run; the same place as the update's own login step). A page you dressed stays On.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SetCharacterProfile InitProfiles SettleProfileStyle`, read.)
- Players: those with more than one character and a character profile, or who untick Character profile. Nothing drawn changes: only pages drawing the game's look go Off.
- Other features: Core.lua PLAYER_LOGIN calls ns.StyleGameOffOnce (unchanged call); every other profile load already settles (SetProfile, ResetProfile, AddSharedProfile).
- Other addons: none.
- Tests that encode it: Tools/offline/stylegameoffmatrix.lua (earlier paths unchanged), profile tests that call SetCharacterProfile/InitProfiles (oldtests run).

## States (the matrix)
The ten pages, their look, every earlier path, plus: a character's own copy from before loaded at login (InitProfiles, then the login step, the update already done), and the account's copy from before loaded on unticking Character profile.
Test: Tools/offline/stylegameoffmatrix.lua forever
Test: Tools/offline/stylegameoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off | look=game path=character | switch=on dressed=no | switch=off dressed=no |
| style-game-off | look=game path=account | switch=on dressed=no | switch=off dressed=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a character with its own profile sees pages at the game's look read Off after its next login, as on the first character. Cost: a login that loaded another profile, or an untick, runs the pages' own checks once (as any profile pick). Pinned offline: 280 cells, both clients.
Not proven offline: the real login order (InitProfiles at ADDON_LOADED, the settle at PLAYER_LOGIN with the frames up). A login straight into a fight skips that login's settle (no retry until the next profile load).
