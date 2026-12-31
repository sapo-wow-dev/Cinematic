# The talent calculator's way back never opens the Spellbook (fix card)
Fix: Your talents and Copy over changes opened the Spellbook when that was the window's last tab
Found by: release review (v2.1.83's, 2026-12-31)
Code: QoL/TalentCalc.lua: BackToTalents
Clients: forever
Base: 1d4309b4

## Before / after
- Before: the calculator closed and the game's window opened on its last tab: the Spellbook, for who had that open last.
- After: with another tab last, the calculator closes and a line in chat says to open your talents with the game's own button.

## Who relies on the old behavior
- Players: who came from the talents window sees no change.
- Other features: SetTab and PlayerSpellsUtil stay out (6eef6523's taint, bartaint q5919): the tab is only read.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
The window's last tab (talents, spellbook, specializations, none yet, one that can't be read), in a fight or not.
Test: Tools/offline/talentbackmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| talent-way-back | last=spellbook fight=no | closes, opens it | closes, a line in chat |
| talent-way-back | last=specs fight=no | closes, opens it | closes, a line in chat |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: GetTab only returns a field (the game's TabSystemOwner.lua:114). Not proven in game: that reading it leaves the action bars clean (Tools/tests/bar-snap-taint.md, Q14). The line is in English till the next release's translations.
Cost: one read a click.
