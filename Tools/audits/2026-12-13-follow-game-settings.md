# Nameplates and Names: Respect Blizzard setting (fix card)
Fix: CineMode's default rows put nameplates on for everyone, off in the game's options or not.
Found by: the user, 2026-12-12 (plan: Tools/plate-own-settings-plan.md)
Code: Plates/FollowGame.lua (the table, the boxes, the keys); Core.lua: CineHoldChanged; Effects.lua: SyncNameRow, GiveBackRows, NameKeptHere, KeptHere, ShownInFights, AlwaysShownTarget, TickedPlateRows, EnablePlateRow; Migrations.lua: ns.FollowGameForOld; Options.lua: CreatePlatesPanel
Clients: both
Base: 5d75b374

## Before / after
- Before: a new player with every nameplate off in the game got enemy bars in CineMode (your target, near enemies, fights).
- After: a box "Respect Blizzard setting" on the Enemy tab, the Friendly tab and the Names page, with the game's own
  state beside the first two. Ticked: the game's option says whether its rows can show at all, the rows when. Off in
  the game: no bars, the enemy's name alone in fights, the rows dimmed. Unticked: the rows alone, as before. Your
  target goes by the side it's on.
- The game's nameplate keys in CineMode (Core.lua since 893bec7a: they turn the player's own setting over and the message says
  which way): with a box ticked, Plates/FollowGame.lua handles the key for its ticked sides (an All nameplates press changes
  only those); a key covering no ticked side stays Core.lua's, as it was.

## Who relies on the old behavior
- Players: everyone has it ON, players from before too (the user, 2026-12-15: it is a bug fix when on). The three keys are new, so every account, profile, built-in and older shared code reads the default. Declared in Tools/upgrade-declared.txt (NEW ON x3). Changed from the first build, which kept it off for old accounts (followGameNew, ns.FollowGameForOld): removed.
- Other features: Duel Vision and Emote Vision hold their own plates, unchanged (duelplateholdmatrix.lua). Style pages and parts follow the plates.
- Other addons: plates another addon switches off are put back as the player's own (ns.plates.PutBackOn).
- Tests that encode it: eight offline tests load as a new player on a stand-in with every option off: they now untick the boxes first. No expected result in them changed.

## States (the matrix)
Boxes all / none / enemy / friendly, six sets of own settings, world / dungeon, alone / grouped; each in and out of CineMode, in a fight, CineMode left in the fight, after.
Test: Tools/offline/followgamematrix.lua forever
Test: Tools/offline/followgamematrix.lua retail
Test: Tools/offline/friendretakematrix.lua forever
The keys: friendretakematrix.lua's plates-keys-respect (each key, 1 to 3 presses, every own value, every box, Always
show on or off, dungeon, fight). heldcvarwho.lua: who pressed, and a fight that locks the settings.
Also: followgametable.lua (no gap in the table, each row by its own box), followgameupdate.lua (update, codes, the pages).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-game-settings | boxes=all | * | * |
| follow-game-settings | boxes=enemy | * | * |
| follow-game-settings | boxes=friendly | * | * |
| plates-keys-respect | boxes=enemy | * | * |
| plates-keys-respect | boxes=friendly | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/check.lua | nameplates: a pass after 0.5 s | asked of the event-driven pass (never reached before: the stand-in's plates never settled) | asked of the timer it describes (ns.perfOld.restEvent) | not yet |

## Risk
Medium: new players only. Every cell with the boxes unticked matches 2dc6692b. Not proven: in game at all (clicks through held back plates, names on them in a fight): /cine debug namesalone, step follow.
