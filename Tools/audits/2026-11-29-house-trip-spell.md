# Teleport Vision: a house trip's spell counts only once it took you away (fix card)
Fix: a house trip the game refused, then any spell started within 1.5 s (a mount), made that spell a Hearthstone for the whole session; a hearthstone toy the game can't load was asked for again on every answer (a loop)
Found by: release review 2026-11-29 (v2.1.37, commit 2eccf80)
Code: Camera/Camera.lua: LearnHearthItem, the item watcher, the house trip hooks, DepartEvent, ns.HouseSpells
Clients: both (C_Housing is on retail and Forever's API; the item list on all)
Base: a93d787

## Before / after
- Before: ask for a house trip (Teleport Home, a friend's house), have it refused, mount up within 1.5 s: the mount counts as a Hearthstone, and every mount after that in the session plays Teleport Vision and the tele camera. A toy the client doesn't have: each failed load answer asked the game again.
- After: the cast right after the ask still counts as a Hearthstone (that cast only). Its spell counts from then on only when a loading screen came within 3 s of its end (the trip happened). A toy the game says it can't load is dropped; loads are asked at login and at a cast's start, never from the game's answer.

## Who relies on the old behavior
(`python -I Tools/audit.py refs HouseSpells houseSpells LearnHearthItem GET_ITEM_INFO_RECEIVED`)
- Players: nothing saved; the house spell is learned per session as before, now after the trip.
- Other features: Teleport Vision and the tele camera (DepartEvent) only.
- Other addons: none.
- Tests that encode it: Dev/HearthToysTest.lua step "house" waits on ns.HouseSpells() mid-cast: it now also returns this trip's cast, so the wait still wakes. No offline check, ledger or engine rule.

## States (the matrix)
A trip asked or not; the next cast the trip's spell or another; it starts within the 1.5 s window or after; a loading screen soon after the cast, much later, or none. Outcome: what that cast counts as, and a later cast of the same spell with no trip. Items: one that loads, one the game says can't.
Test: Tools/offline/housetripmatrix.lua forever
Test: Tools/offline/housetripmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| house-trip | trip=asked start=within loading=late | first=Hearth later=Hearth | first=Hearth later=none |
| house-trip | trip=asked start=within loading=none | first=Hearth later=Hearth | first=Hearth later=none |
| hearth-item-load | item=fails | asked=1 spell=none | asked=0 spell=none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players who use house trips (retail housing) or have a hearthstone toy the client can't load. Pinned offline: every trip/cast/window/loading cell, both clients. Not proven offline: the real order of the game's cast end and loading screen events on a house trip (3 s window), and a secret spell ID in a fight (now never stored or compared outside the pcall). Ledger question for the hearthtoys test's next run: a real Teleport Home still counts on a second trip.
