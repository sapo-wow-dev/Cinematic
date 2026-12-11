# /cine find: no reopening a window the player shut, no scrolling the game's lists (fix card)
Fix: after /cine find opened a page it looked again every 0.1 s for ~3 s and opened the settings again if its page wasn't shown, so a player who shut the window in those 3 s had it pop back; and its walk up from the control to scroll the lists it's in stopped only at the page's scroll, so a control outside it walked on into the Settings window's own frames and could scroll a ScrollFrame of the game's
Found by: checkup 2026-12-10
Code: Options.lua: ShowMatch: Shown (seen, new), PlaceInner (the walk stops at the canvas too)
Clients: both
Base: a918ded0

## Before / after
- Before: Shown() reopened the settings once whenever the page wasn't visible at a look, including after the page had been shown and the player shut it (up to 3 s after the find). PlaceInner's walk went past the page's canvas when the control wasn't under canvas.scroll.
- After: once a look has seen the page shown, it never opens it again; a page never seen (Forever's gamepad UI bouncing to its first line before ours, the 2026-12-10 fix) is still opened again once, never in a fight. The walk stops at canvas.scroll or the canvas, whichever comes first.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ShowMatch ShowSearchMatch PlaceInner`, read every hit.)
- Players: /cine find users (and the results window, UI/Find.lua): the window they shut stays shut.
- Other features: the pageSwitch branch calls Shown() once at 0.1 s: unchanged unless shown at that look (then nothing to do anyway). PickHost's own walk already stopped at the canvas.
- Other addons: none.
- Tests that encode it: Tools/offline/findcheck.lua (@pad: the bounce, the page never seen: still reopened), /cine debug findtabs.

## States (the matrix)
The window left open / shut by the player after the first look / hidden before the first look (the gamepad's bounce) x in a fight or not x the control in the page's scroll or outside it (under a game ScrollFrame stand-in over the page).
Test: Tools/offline/findshowmatrix.lua forever
Test: Tools/offline/findshowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| find-show | close=shut combat=no place=scroll | open, game list kept | shut, game list kept |
| find-show | close=shut combat=no place=outside | open, game list scrolled | shut, game list kept |
| find-show | close=none place=outside | open, game list scrolled | open, game list kept |
| find-show | close=bounce combat=no place=outside | open, game list scrolled | open, game list kept |
| find-show | close=bounce combat=yes place=outside | shut, game list scrolled | shut, game list kept |
| find-show | close=shut combat=yes place=outside | shut, game list scrolled | shut, game list kept |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Shown() only changes after the page has been seen shown. Not proven offline: the real gamepad bounce's timing; if the game hid our page only after the first look (0.1 s) had seen it, the find would no longer bring it back (the 2026-12-10 @pad fix assumed the bounce comes at once, findcheck.lua's stand-in does it within OpenToCategory). Which real controls sit outside canvas.scroll is not listed: the stand-in builds one.
Performance: per /cine find only: one boolean; the walk is shorter or the same.
