# Quest marks: the flash no longer takes 512 of the plate (fix card)
Fix: a drawn mark's flash (Medal, Gold !, Beacon, Icon) had no size till its first flash, so it was its file's, 512 across, see-through and showing, on every marked plate
Found by: the user, 2026-12-26 ("only happens with quest vision on", plates far over their mobs); in since 56f5c69f, not released
Code: Visions/QuestMarks.lua: Art, DrawQuestMark
Clients: both
Base: b2692556

## Before / after
- Before: the see-through flash is part of every quest mob's plate. The game keeps plates apart by what's on them, so a plate near another goes far up (proven, run q3bfd: 272 px with it, 50 without).
- After: the flash is 1 across and hidden, shows at 1.7 of the mark for its half second as an objective goes up, and is hidden again. What you see is the same.

## Who relies on the old behavior
(`python -I Tools/audit.py refs QuestMarkArt art.flash`.)
- Players: nothing saved, nothing seen changes.
- Other features: none reads the flash. Quest Sense's answer has its own (Shine).
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
look (the four drawn), icon (kill, loot, talk), state (new, an objective up, after it, gray), client.
Test: Tools/offline/questmarkflashmatrix.lua forever
Test: Tools/offline/questmarkflashmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-mark-flash | state=new | 1 at its file's size, flash up | sized |
| quest-mark-flash | state=gray | 1 at its file's size, flash up | sized |
| quest-mark-flash | look=bang | 1 at its file's size, flash up | sized |
| quest-mark-flash | look=beacon | 1 at its file's size, flash up | sized |
| quest-mark-flash | look=icon | 1 at its file's size, flash up | sized |
| quest-mark-flash | look=medal state=after | sized, flash up | sized |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one texture hidden while it draws nothing. Proven in game (Tools/tests/plate-stacking.md, Q11). Not in this fix: Quest Sense's light lifts them for its few seconds too (Q12).
