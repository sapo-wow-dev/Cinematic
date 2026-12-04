# Buffs/debuffs: a named ignored or long debuff never brings the debuffs up again (fix card)
Fix: d72e5e8e's count check also ran on aura changes that named their debuffs, so an ignored or long debuff named by the game, gained beside one that counts, brought the debuffs up
Found by: audit 2026-12-04 (of d72e5e8e, the user asked)
Code: Frames.lua: the UNIT_AURA (peeks) watcher, out-of-fight branch
Clients: both
Base: HEAD

## Before / after
- Before (d72e5e8e): out of a fight, any aura change that raised your debuff count and started no debuff peek
  started one if a counting debuff was on you, even when the change named the new debuff and it was on your ignore
  list or long.
- After: only changes that named nothing (a full refresh, no update info) do; a named debuff goes by the ignore list
  and the long-debuff check alone, as before d72e5e8e.

## Who relies on the old behavior
Nothing: d72e5e8e is a day old and unpushed (no player has it). Tests: Tools/offline/debuffpeek.lua (no named
ignored case beside a counting one; still passes), Tools/offline/debuffpeekmatrix.lua (pins the named cells no).
Card Tools/audits/2026-12-04-debuff-peek-unnamed.md declares these cells changing in d72e5e8e.

## States (the matrix)
As Tools/audits/2026-12-04-debuff-peek-unnamed.md (576 cells).
Test: Tools/offline/debuffpeekmatrix.lua forever
Test: Tools/offline/debuffpeekmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| debuffpeek-change | how=named kind=ignored other=counting change=gain fight=out taxi=off after=off gone=on | peek=yes held=yes | peek=no held=no |
| debuffpeek-change | how=named kind=ignored other=counting change=gain fight=out taxi=off after=off gone=off | peek=yes held=no | peek=no held=no |
| debuffpeek-change | how=named kind=long other=counting change=gain fight=out taxi=off after=off gone=on | peek=yes held=yes | peek=no held=no |
| debuffpeek-change | how=named kind=long other=counting change=gain fight=out taxi=off after=off gone=off | peek=yes held=no | peek=no held=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: back to the pre-d72e5e8e behavior for named debuffs, which no player has run without. Pinned: 576 cells, both
clients; every other cell unchanged from d72e5e8e.
