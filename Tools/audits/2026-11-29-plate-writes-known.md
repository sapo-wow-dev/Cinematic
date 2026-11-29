# Nameplates with other plate addons: the plate settings read again once the game set its stored ones (fix card)
Fix: 1bfd22f put a plate setting back on only when the addon switched it from on to off, by the value Cinematic last saw; that value was read once, at the addon's load, before the game sets its stored settings (no SetCVar seen), so it could be stale
Found by: release review 2026-11-29 (v2.1.37, commit 1bfd22f)
Code: AddonSupport.lua: ns.FollowOthersPlateWrites (known)
Clients: both
Base: 0b75283

## Before / after
- Before: a plate kind the game stored as on, read as off at the addon's load: the addon switching it off went unnoticed, and the plates a Nameplates row shows stayed hidden. One stored as off, read as on: the addon's off write turned it back on (the player's original complaint).
- After: the plate settings are read again when the game has loaded its stored settings and at login, so "was it on just before the addon's write" is the real value.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FollowOthersPlateWrites EnsurePlateRows`)
- Players: with EllesmereUI, Platynator, Threat Plates or Plater and Cinematic's plate handling on.
- Other features: ns.EnsurePlateRows (Effects.lua) gets the same "only" set.
- Other addons: Support/Plater.lua, EllesmereUI, Platynator, Threat Plates support call FollowOthersPlateWrites.
- Tests that encode it: Tools/tests/plate-options-login.md (Q1-Q3 settled, the addon's own off write -> back on: unchanged). No offline check or engine rule.

## States (the matrix)
The setting at the addon's load (on/off), the game's stored value set without a SetCVar seen (on/off/same), the addon's write (on/off).
Test: Tools/offline/platewritesmatrix.lua forever
Test: Tools/offline/platewritesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-writes | atLoad=off stored=on addon=off | left | back on |
| plate-writes | atLoad=on stored=off addon=off | back on | left |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only when the game's stored plate setting differs from its value at the plate addon's load. Pinned offline: every load/stored/write cell, both clients. Not proven offline: whether the game really sets stored plate settings between ADDON_LOADED and VARIABLES_LOADED (the refresh is harmless if not), and an addon writing before VARIABLES_LOADED.
