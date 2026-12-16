# Names page: a Respect Blizzard box on each tab, with the game's own state beside it (fix card)
Fix: the Names page had one box for everything and didn't say what the game's Names options have, so a dimmed row gave no hint why
Found by: the user, 2026-12-15 (plan: Tools/names-respect-blizzard-plan.md)
Code: Plates/FollowGame.lua (Names, KeepsName, HoldsName, Shows, SetBox, NameOff, NPCChoice, NAMES, LOOKS); Effects.lua (SyncNameRow, SyncNameRowAlone, EnsureNameRows, pending rows, NoRowWrites); Options.lua (RespectBox, NamesLine); Core.lua, Profiles.lua, LazyPageDefaults.lua (keys)
Clients: both
Base: 9b553fb8

## Before / after
- Before: one box over the Names tabs; Minions rows counted pets, guardians and totems; Guild names held back by an option the game's window doesn't have; unticking the box wrote nothing.
- After: a box on Enemy, Friendly and Friendly NPCs. Beside it the players' option, what else is off, and the NPC Names dropdown's choice. Minions rows go by the game's Minions box alone. Guild names by their row alone. Unticking writes that tab's ticked rows' options on, as Nameplates does; ticking gives them back.

## Who relies on the old behavior
- Players: none: followGameNames is in no release tag (git tag --contains 35d028d3: none).
- Other features: the target's name and a held bar's name (follow.Shows) now ask the kind's own Names box.
- Other addons: none.
- Tests that encode it: followgametable, followgametruth, followgameupdate; 12 tests that only switch the boxes off.

## States (the matrix)
The three boxes x the five NPC Names choices x rows ticked or not (namesboxwrites.lua); boxes together x the player's options x place x group (followgamematrix.lua).
Test: Tools/offline/followgamematrix.lua forever
Test: Tools/offline/followgamematrix.lua retail

## Meant to change
With the three boxes ticked together or not, nothing: 0 of 96 cells changed on Forever.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
The user was asked for "those three test changes" and said "Build it", 2026-12-15.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/followgameupdate.lua | one box each; every box ticked | one Names box | three | 2026-12-15 |
| Tools/offline/followgametruth.lua | Minions' name side | minion, pet, guardian or totem | the Minions box alone | 2026-12-15 |
| Tools/offline/followgametable.lua | Guild names | held by UnitNamePlayerGuild | never held | 2026-12-15 |

## Risk
low: a box unticked turns the game's names on outside CineMode too (asked, as Nameplates). Not proven offline: retail's five choices, and the game's own words for them.
followgamematrix has 12 failing cells a client on the base too (your target's name in CineMode): not this fix.
