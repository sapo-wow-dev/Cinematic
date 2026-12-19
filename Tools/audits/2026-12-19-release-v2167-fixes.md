# v2.1.67 release review: the Emote card with its Style page off (fix card)
Fix: with the Emote Style page off, an existing player's card turned into the Quest window.
Found by: release review 2026-12-19
Code: Visions/EmoteVision.lua (ns.EmoteOpt), Migrations.lua (emoteLookKeptV1 step)
Clients: both
Base: HEAD

## Before / after
- Before: a player with the Emote Style page off got the new Quest window card.
- After: that player keeps the Classic card.

## Who relies on the old behavior
- A new install and a Reset with no flag get the Quest window. The flag is account wide, written once by the unreleased update step.

## States (the matrix)
Test: Tools/offline/emotepagematrix.lua forever
Test: Tools/offline/emotepagematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| emote-look-page | page=off player=old | * | classic |
## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one account wide flag; only players with the Style page off are affected.
