# Emote Vision: the Emote rows only for players, not pets or guardians, in instances (fix card)
Fix: ebf45d0's secret-GUID fallback let any player-controlled unit count as a player: your own pet everywhere, and guardians and totems on retail, could get the Emote rows in instances
Found by: release review 2026-11-29 (v2.1.37, commit ebf45d0)
Code: Visions/EmoteVision.lua: MenuPlayer (ns.EmoteMenuPlayer)
Clients: both (retail loses the UnitPlayerControlled stand-in; both reject your pet)
Base: b42b42a

## Before / after
- Before: in an instance (GUID secret), right-clicking your pet, or on retail a guardian or totem (through the target menu), added the Emote rows.
- After: with the GUID secret, a unit counts when UnitIsPlayer says so, or on Forever (where that can say false for players) when it's player controlled; never your pet or another player's pet. Players by readable GUID: unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs EmoteMenuPlayer MenuPlayer UnitPlayerControlled`)
- Players: anyone using the Emote rows on right-click menus in instances.
- Other features: none (only the menu hook and Dev/EmoteMenuTest.lua).
- Other addons: none.
- Tests that encode it: Dev/EmoteMenuTest.lua (probes UnitIsPlayer/UnitPlayerControlled on an NPC target: unchanged, both false); rule forever.unit.unitisplayer-false (why Forever keeps the stand-in). No offline check.

## States (the matrix)
The unit (a player, a player the game says isn't one, your pet, another's pet, a guardian/totem, an NPC) and its GUID (readable or secret), per client.
Test: Tools/offline/emotemenuwhomatrix.lua forever
Test: Tools/offline/emotemenuwhomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| emote-menu-who-forever | unit=ownPet guid=secret | rows | none (not a player (GUID secret)) |
| emote-menu-who-retail | unit=ownPet guid=secret | rows | none (not a player (GUID secret)) |
| emote-menu-who-retail | unit=guardian guid=secret | rows | none (not a player (GUID secret)) |
| emote-menu-who-retail | unit=playerNotSaid guid=secret | rows | none (not a player (GUID secret)) |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only menus opened on units in instances. Pinned offline: every unit kind and GUID state, both clients. Not proven offline: whether retail's UnitIsPlayer is ever secret or false for a real player in instances (then they lose the rows there: the user chose to leave that, 2026-11-29). Still open on Forever: a guardian or totem with a secret GUID is player controlled and can't be told apart (pinned as rows).
