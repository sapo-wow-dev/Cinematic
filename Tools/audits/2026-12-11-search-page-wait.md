# Settings search: pages made while something waits on them (fix card)
Fix: a search left behind kept the heavy page loading going, its Enter could fire on other words, and a page asked for from its own guarded draw would freeze the game
Found by: checkup 2026-12-11
Code: Options.lua: lazyPages.Add's Make, soon.Step, ns.MakeLazyPagesSoon, the search box (enterWhenDone)
Clients: both
Base: 0efff1d7

## Before / after
- Before: the settings closed mid-search, the pages left went on at 12 ms a frame while playing. Enter pressed while pages loaded, then the box typed in or clicked into again: the results window opened by itself once they were made. A page asked for (Make) from a guarded draw in its own build (ns.GuardBuild) was resumed over and over, never ending; no page is known to do it.
- After: the settings closed, the rest at the usual 3 ms a frame. New words or a click in the box drop the Enter. Asked from anywhere inside its own build, the page just carries on being made.

## Who relies on the old behavior
- Players: typing a search and waiting for it, the settings open: the same pace, the same matches.
- Other features: Style Studio and the CPU recordings call ns.MakeLazyPagesSoon with no rush: unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/lazysearch.lua (pace, matches, scroll): its search ran with the stand-in's settings window shut; a setup line opens it, every check and limit as before. lazypagefailmatrix.lua: not edited.

## States (the matrix)
The settings open or closed, Enter pressed or not and what's done in the box after, and where the page is asked from.
A fight mid-search (each page made whole, as before) isn't a case here: unchanged code.
Test: Tools/offline/searchwaitmatrix.lua forever
Test: Tools/offline/searchwaitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| search-page-wait | case=pace-closed | fast | slow |
| search-page-wait | case=self-draw | loop | made 1x |
| search-page-wait | case=enter-pressed-clicked | opens | stays shut |
| search-page-wait | case=enter-pressed-typed | opens | stays shut |
| search-page-wait | case=enter-pressed-both | opens | stays shut |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a search left or changed while its pages load. Not run in game; the settings window is a stand-in offline.
