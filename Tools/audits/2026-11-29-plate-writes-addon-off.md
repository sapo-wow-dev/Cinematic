# Nameplates with other plate addons: what the addon itself switched off is put back (fix card, written after the fact)
Fix: 1bfd22f (before this kit's card): when EllesmereUI, Platynator, Threat Plates or Plater changed the plate settings, Cinematic switched every kind ticked on its Nameplates page back on; now it puts back only a kind that addon switched from on to off
Found by: a player report (plate options switched off in the game's settings came back); card written at the release review 2026-11-29 (v2.1.37), so the release check sees its cells declared
Code: AddonSupport.lua: ns.FollowOthersPlateWrites
Clients: both
Base: 1bfd22f^

## Before / after
- Before: the plate addon's write made Cinematic turn on every plate kind its rows tick, also ones the player had off in the game's settings; in the matrix (no rows ticked), the addon's off write was left.
- After: a kind the addon switched from on to off is put back on (the Nameplates rows need it); one that was already off stays off.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FollowOthersPlateWrites EnsurePlateRows`)
- Players: with one of those plate addons and Cinematic's plate handling on.
- Other features: ns.EnsurePlateRows (Effects.lua).
- Tests that encode it: Tools/tests/plate-options-login.md (Q1-Q3 settled); card 2026-11-29-plate-writes-known.md (the later fix to the value read at load).

## States (the matrix)
As in 2026-11-29-plate-writes-known.md: the setting at the addon's load, the game's stored value, the addon's write.
Test: Tools/offline/platewritesmatrix.lua forever
Test: Tools/offline/platewritesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-writes | atLoad=on stored=on addon=off | left | back on |
| plate-writes | atLoad=on stored=off addon=off | left | back on |
| plate-writes | atLoad=on stored=same addon=off | left | back on |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: written after the fact for an already-committed fix; its in-game proof is the plate-options-login ledger. Not proven offline: the old code's "every ticked kind back on" with rows ticked (the matrix ticks none).
