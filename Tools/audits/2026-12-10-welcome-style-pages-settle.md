# Welcome: the layout's Style pages keep their mark while they can't be turned off (fix card)
Fix: turning the welcome window's Cinematic layout off with Enable Style off (or Style left out) dropped the window's mark on the Unit Frames (and, WoW Forever, Nameplates) page it had turned on, but couldn't turn the page off; the page then stayed On for good, even after the next layout off
Found by: checkup 2026-12-10 (952d39f4)
Code: Profiles/Welcome.lua: LayoutPagesOff
Clients: both
Base: 996c4c7e

## Before / after
- Before: layout on (Unit Frames, Nameplates on Forever: On, marked as the window's), Enable Style off, layout off: the mark went, the pages stayed On (ns.SettleStyleToGame does nothing with Enable Style off). Enable Style on again, the layout on and off: the pages still On, no longer the window's.
- After: with Enable Style off (or Style left out, or a fight) the marks stay as they are and nothing is turned off; the next layout off with Enable Style on turns them off as usual (while still at the game's look).

## Who relies on the old behavior
(`python -I Tools/audit.py refs LayoutPagesOff welcomeStyleOn SettleStyleToGame`, every hit read.)
- Players: the new welcome window (unreleased since 952d39f4), Enable Style off while flipping the layout. Rare.
- Other features: welcomeStyleOn is read only by LayoutPagesOff (not in ns.DEFAULTS: no profile key, no shared code). SettleStyleToGame's other callers (update, profile load/reset, The game's theme, page Default) untouched.
- Other addons: none.
- Tests that encode it: Dev/StyleGameOffTest.lua's welcome step (Enable Style on: unchanged); Tools/offline/welcomeforever.lua, welcomeframesmatrix.lua, welcomeselftextmatrix.lua, welcomeaftermatrix.lua, stylegameoffmatrix.lua (Enable Style on: unchanged, pass).

## States (the matrix)
Enable Style as the layout goes on x as it goes off, then Enable Style on and the layout on and off again; the client (Nameplates only on Forever). The fight isn't a dimension: the window's switches refuse in a fight (Welcome.lua's Change). Outcome also pins that after the pages go on a settings bump and (Forever) a plate refresh followed: the checkup's other finding on this code (no refresh after the pages flip) doesn't hold, and stays pinned.
Test: Tools/offline/welcomestylepagesmatrix.lua forever
Test: Tools/offline/welcomestylepagesmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-style-pages | client=forever styleoff=off | on: uf=1 plates=1 bump=y plates refreshed=y > off: uf=1 plates=1 mark=n > again: uf=1 plates=1 | on: uf=1 plates=1 bump=y plates refreshed=y > off: uf=1 plates=1 mark=y > again: uf=0 plates=0 |
| welcome-style-pages | client=retail styleoff=off | on: uf=1 plates=0 bump=y plates refreshed=n/a > off: uf=1 plates=0 mark=n > again: uf=1 plates=0 | on: uf=1 plates=0 bump=y plates refreshed=n/a > off: uf=1 plates=0 mark=y > again: uf=0 plates=0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with Enable Style off (or Style left out) as the layout goes off. A kept mark is only read at the next layout off, which settles only pages still at the game's look (one you dressed stays); a profile load settles every page anyway. Cost: per layout-off click, one ns.StyleOn read; no garbage, nothing per frame. Not proven offline: the window in game with Enable Style off (Dev/StyleGameOffTest.lua's welcome step runs with it on).
