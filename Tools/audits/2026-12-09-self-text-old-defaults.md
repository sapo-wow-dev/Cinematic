# Text on You: saved profiles from before keep Free side, Up and Merge repeats (fix card)
Fix: 53e3ccfd made Side, Motion and Merge repeats start as Over you, The game's and off; a saved profile keeps only what differed from its base, so one saved before (or a share code made before) loaded the new ones though its player had Free, Up and Merge on
Found by: audit 2026-12-09 (review of 53e3ccfd); the user chose "Keep old for existing" 2026-12-09
Code: Migrations.lua: ns.SelfTextOldForOld (step selfTextOldV1), ns.OldDefaultsForImport
Clients: both
Base: 5a15b2e0

## Before / after
- Before: a player from before switching to one of their saved profiles (their own or a built-in's copy), or importing a friend's code from before, got Text on You over them with the game's motion and no merging, not the Free side, Up and Merge repeats they had. Their live settings were already safe (every default is written at login).
- After: once, for a player from before (not a new install), the old values go where unset into their settings and every saved profile copy (a built-in's too, unless its base sets them otherwise: none does today); an old share code gets them where it has none. Reset points and backups untouched: a Reset or restore brings the new defaults, as for the Discovered and Zone cards and the Icons tab's rows (ns.DiscoverOnForNewOnly, ns.PlateIconsOnForOld). With Style left out it waits until Style is back. ns.DEFAULTS unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs selfTextSide selfTextMotion selfTextMerge OldDefaultsForImport`, every hit read.)
- Players: those with saved profiles from before (the fix is for them); new installs and Reset unchanged (new defaults).
- Other features: Style/SelfTextStyle.lua's DEFAULTS (read, not changed), Style/SelfTextPage.lua and the Style Studio's Floating Text (read the settings), Profiles/Welcome.lua (Text on You's switch only). No built-in profile's modules set these.
- Other addons: none.
- Tests that encode it: Tools/offline/selftextstyle.lua, selftextpage.lua, selftextmerge.lua, selftextcolormatrix.lua (set their own values: unchanged); shareolddefaultsmatrix.lua (extended: the selftext group and left=style).

## States (the matrix)
selftextoldmatrix: the player (from before, a new install); where the settings are kept (live, their own profile's copy, a built-in's copy, a reset point, a backup); that place leaving them out or holding a pick; Style loaded or left out (a stand-in: its three defaults taken away for a login, back for the next); both clients.
shareolddefaultsmatrix: as its first card, plus the selftext group (Side) and Style left out.
Test: Tools/offline/selftextoldmatrix.lua forever
Test: Tools/offline/selftextoldmatrix.lua retail
Test: Tools/offline/shareolddefaultsmatrix.lua forever
Test: Tools/offline/shareolddefaultsmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| self-text-old-defaults | player=before store=live saved=out | over/game/false | free/up/true |
| self-text-old-defaults | player=before store=own saved=out | over/game/false | free/up/true |
| self-text-old-defaults | player=before store=builtin saved=out | over/game/false | free/up/true |
| share-old-defaults | made=before group=selftext code=out left=none | not as made: selfTextSide=over | as made |
| share-old-defaults | made=before group=selftext code=out left=visions | not as made: selfTextSide=over | as made |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: once ever per player from before, a few keys per saved profile; a profile they saved since 53e3ccfd with Over/The game's/off by default gets the old ones (53e3ccfd unreleased: dev builds only). The live settings' cell (unset there) is a player whose Style was left out or from before Text on You: they get the old ones too. Not proven offline: Style left out for real (loadStyle false; a stand-in here), a real old share code pasted in game. Cost: once ever, one RawProfileBase per saved profile; per import, three table reads.
