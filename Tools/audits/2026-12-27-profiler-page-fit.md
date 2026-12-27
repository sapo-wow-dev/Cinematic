# Profiler: the page scrolls to the end of a recording that ends while it's open (fix card)
Fix: the parts table grew as a recording ended with the page open, but the page's scroll height didn't
Found by: audit 2026-12-27 (by reading the code; not seen in game)
Code: ProfilerPage.lua: the page's once-a-second look
Clients: both
Base: ea4f7dc4

## Before / after
- Before: with Start now, or the page opened during a recording, the last rows could be out of reach until the page was opened again or a tab picked.
- After: the page's height is fitted when the recording ends, and again once the rows are laid out, as a tab pick does.

## Who relies on the old behavior
(`python -I Tools/audit.py refs lastProfile` and every kit.FitContentHeight call, read.)
- Players: no saved setting. Where you've scrolled to is not moved.
- Other features: none; the page's own look only.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
A recording starts, runs on, ends, or none; the tab open.
Test: Tools/offline/profilerfitmatrix.lua forever
Test: Tools/offline/profilerfitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| profiler-page-fit | event=ends | not fitted | fitted with its rows |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Profiler page only, one height fit and one a frame later per recording that ends with it open. The height itself needs the game's layout: not proven offline.
In game (Forever, run qa72e, 2026-12-27): the last row is in view at the page's end. But with the old height put back the page still scrolled far enough (577, needing 555): the game counts the rows by itself, so players could reach them before this fix too.
