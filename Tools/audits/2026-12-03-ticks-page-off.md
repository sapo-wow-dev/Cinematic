# Cooldown Manager Ticks: nothing of it runs with the page off (fix card)
Fix: with the Cooldown Manager page turned off and a Ticks row still set, your casts were still heard and a DoT cast started the 10-a-second pass, the combat log's lines and the hits listened to, till a reload or a loading screen
Found by: release review 2026-12-03 (v2.1.40)
Code: UI/CooldownTicks.lua: the cast handler, Update, the SETTINGS_CHANGED listener (ns.ApplyCooldownTicks)
Clients: forever
Base: 58237c7a

## Before / after
- Before: page off (or a profile without Ticks loaded) out of a loading screen: your DoT and HoT casts still heard; one with Ticks on started its clock and the pass (10 a second), turned the combat log's lines on and listened to every hit, and only hid the pips each pass: all fight, every fight.
- After: the page or a row changed, the casts are listened to or let go at once (as the ring and stacks); a cast with the page off starts nothing; a pass that finds the page off stops the clock's timer, lines and hits.

## Who relies on the old behavior
- Players: none (Ticks is new in this release, Forever only).
- Other features: ns.ApplyCooldownTicks now also runs on each settings bump (its row walk, and out of a fight an icon walk when a row is on).
- Other addons: none.
- Tests that encode it: Tools/offline/cdmticks.lua (unchanged, 56 PASS).

## States (the matrix)
The page on or off, turned off before your cast or while its clock runs.
Test: Tools/offline/cdmticksmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ticks-page | page=off when=before | pass=off casts=heard | pass=off casts=not |
| ticks-page | page=off when=running | pass=on casts=heard | pass=off casts=not |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Forever, Ticks rows only. Performance: one row walk per settings bump (and an icon walk out of a fight when a row is on); nothing per frame.
