# Respect Blizzard setting: plate on shows the plate, plate off and name on shows the name, both off nothing (fix card)
Fix: with the game's name options on and a kind's plate option off, a held back kind showed no name out of a fight (enemies: only in a fight; friendly players and NPCs: never), and the Names page's Target tab "Names" row was dimmed with no way to undo it (it went by UnitNameFocused, 0 by default, which has no checkbox in the game's Options and is the FOCUS unit's name, not the target's)
Found by: player case (the user, 2026-12-15, the Names page's Target tab dimmed with the game's name options on); in game run qce15 (Forever)
Code: Plates/FollowGame.lua: follow.Shows (new), NameForBar, TargetNameHeld (new), RowOff, PLATES lines (a name side for friendly players, minions and NPCs), NAMES.YourTarget, LOOKS; Effects.lua: PlateAlphasOnce (the target's name by its kind)
Clients: both
Base: 700ac4f8

## Before / after
- Before: only enemy kinds showed their name in place of a held back bar, and only in a fight; the Target Names row went by UnitNameFocused (0 by default): dimmed, its name never shown with the row ticked.
- After: per kind, boxes ticked: the game's plate option on shows the plate (its rows as before); plate off and name on shows the name alone (no bar), the row's own ticks deciding when (in a fight the name stands in for the bar, enemies and friendly kinds alike); both off shows nothing. Your target goes by its kind's two options. The Names box unticked counts a kind's name side as on. The Target Names row dims only when every kind of target shows nothing. UnitNameFocused is not read at all.

## Who relies on the old behavior
(`python -I Tools/audit.py refs HoldsName NameForBar UnitNameFocused`, every hit read.)
- Players: no saved setting is read or written differently (no new key; Tools/upgrade-check.py v2.1.59 checked). Behavior only: with the boxes ticked (on for everyone since a900ff14), a held back friendly player or friendly NPC whose game name option is on now shows its name alone in a fight where it showed nothing, and a target whose kind's name option is on shows its name with the Target Names row ticked. The Target Names row no longer dims on UnitNameFocused.
- Other features: NamesOnPlates and the held names fade (Effects.lua) call NameForBar: now any kind. Options.lua's two page rows go by RowOff. Dev/NamesAloneTest.lua (step follow) logs follow.heads.
- Other addons: none.
- Tests that encode it: Tools/offline/followgamematrix.lua (its expectation for friendly kinds in a fight and CineMode left in a fight changes: the "n" for a held friendly kind with its name on; every other cell is as before); followgametable.lua, followgameupdate.lua (extended), followgametruth.lua (new, the user's three lines as named cells), namesalonekit.lua.

## States (the matrix)
The tab boxes (all, none, enemy, friendly), the player's own game options (all off, names off, enemies, fights only, friends, all), place (world, dungeon), group (no, yes), both clients.
Test: Tools/offline/followgamematrix.lua forever
Test: Tools/offline/followgamematrix.lua retail

## Meant to change
Only these cells may change: a held back friendly kind (stranger, group member, vendor) with its game name option on shows "n" (its name) where it showed "-", in a fight and/or with CineMode left in a fight.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-game-settings | client=forever boxes=all own=enemies place=world group=no | * | * |
| follow-game-settings | client=forever boxes=friendly own=enemies place=world group=no | * | * |
| follow-game-settings | client=forever boxes=all own=enemies place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=friendly own=enemies place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=all own=fights place=world group=no | * | * |
| follow-game-settings | client=forever boxes=all own=fights place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=all own=friends place=world group=no | * | * |
| follow-game-settings | client=forever boxes=all own=friends place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=all own=namesoff place=world group=no | * | * |
| follow-game-settings | client=forever boxes=all own=namesoff place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=all own=off place=world group=no | * | * |
| follow-game-settings | client=forever boxes=all own=off place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=friendly own=fights place=world group=no | * | * |
| follow-game-settings | client=forever boxes=friendly own=off place=world group=no | * | * |
| follow-game-settings | client=forever boxes=friendly own=fights place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=friendly own=off place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=friendly own=friends place=world group=no | * | * |
| follow-game-settings | client=forever boxes=friendly own=friends place=world group=yes | * | * |
| follow-game-settings | client=forever boxes=friendly own=namesoff place=world group=no | * | * |
| follow-game-settings | client=forever boxes=friendly own=namesoff place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=all own=enemies place=world group=no | * | * |
| follow-game-settings | client=retail boxes=friendly own=enemies place=world group=no | * | * |
| follow-game-settings | client=retail boxes=all own=enemies place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=friendly own=enemies place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=all own=fights place=world group=no | * | * |
| follow-game-settings | client=retail boxes=all own=fights place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=all own=friends place=world group=no | * | * |
| follow-game-settings | client=retail boxes=all own=friends place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=all own=namesoff place=world group=no | * | * |
| follow-game-settings | client=retail boxes=all own=namesoff place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=all own=off place=world group=no | * | * |
| follow-game-settings | client=retail boxes=all own=off place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=friendly own=fights place=world group=no | * | * |
| follow-game-settings | client=retail boxes=friendly own=off place=world group=no | * | * |
| follow-game-settings | client=retail boxes=friendly own=fights place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=friendly own=off place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=friendly own=friends place=world group=no | * | * |
| follow-game-settings | client=retail boxes=friendly own=friends place=world group=yes | * | * |
| follow-game-settings | client=retail boxes=friendly own=namesoff place=world group=no | * | * |
| follow-game-settings | client=retail boxes=friendly own=namesoff place=world group=yes | * | * |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/followgamematrix.lua | expect(): friendly kinds held back, in a fight and CineMode left in a fight | "-" | "n" when the kind's game name option is on | the user, 2026-12-15 (the rule: plate off and name on shows the name alone, "approved with its DRAFTED defaults") |
| Tools/offline/namesalonekit.lua | verdict count | 65 | 66 (the new read-only step truth) | n/a (test growth) |
| Dev/NamesAloneTest.lua | Target Names row follows UnitNameFocused | yes | no (the focus unit's, run qce15) | the user, 2026-12-15: "Yes, ignore it" |

## Risk
low-medium: enemies' names in fights are as before; friendly players and NPCs held back by the game's own options now show a name alone in a fight (the user's rule). Pinned by followgametruth (214 cells, both clients, told when Shows is broken), followgamematrix, followgameupdate. In game: step truth rerun on the built code (Forever, a hostile mob); friendly kinds need a second player and are not read in game.
