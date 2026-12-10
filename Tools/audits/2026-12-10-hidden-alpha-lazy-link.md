# CineMode: Opacity while hidden under the CineMode tab's Settings switch from login (fix card)
Fix: the CineMode page is made on first open and its build puts Opacity while hidden (hiddenAlpha) under its Settings tab's switch, but LazyPageDefaults.lua's links didn't have it, so before the page was opened the switch tree didn't (Tools/offline/lazyaudit.lua: "hiddenAlpha ... (missing)", both clients)
Found by: checkup 2026-12-10 (3495379e)
Code: LazyPageDefaults.lua: ns.LAZY_PAGE_SWITCHES (forever and retail), one line each, put in by hand
Clients: both
Base: 1c4de394

## Before / after
- Before: with the CineMode tab's Settings switch off, ns.Setting("hiddenAlpha") gave the slider's value and ns.MasterOff said no until the CineMode page was opened that session; then off.
- After: the same from login: off under the switch, as once the page is opened.

## Who relies on the old behavior
(`python -I Tools/audit.py refs hiddenAlpha LAZY_PAGE_SWITCHES`, read every hit.)
- Players: nothing reads hiddenAlpha through ns.Setting today (Frames.lua reads db.hiddenAlpha), so what's drawn doesn't change; the switch tree's readers (Options greying, ns.MasterOff, profiles' tree walks, Dev/GatingTest.lua) now see it at login as after the page opens.
- Other features: none rely on the link being missing.
- Other addons: none.
- Tests that encode it: lazyaudit.lua's "missing" line (now gone; every other line of it the same before and after, both clients).

## States (the matrix)
This is a data link: one line per client, no code. The matrix only pins what the link gives at login with the page unopened: the tab's switch on or off, the slider at 0% or 30%.
Test: Tools/offline/hiddenalphalinkmatrix.lua forever
Test: Tools/offline/hiddenalphalinkmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hidden-alpha-lazy-link | tab=off | * | setting=false masterOff=true |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

(lazyaudit.lua's hiddenAlpha FAIL now passes, as it asks. Not run with --write: it would also drop frameKeysReset, styleThemeReach* and tabOn:Style General/pages:1-2 from the links, an open finding; those lines and the tabOn defaults lines it lists stay as they were.)

## Risk
low: only the switch tree before the CineMode page is opened, with its Settings tab switched off. Not proven offline: nothing; the drawn floor (Frames.lua) doesn't read ns.Setting, so the tab's switch doesn't gate the faint level either way (as before the fix, page opened or not).
Performance: one more table entry, set once at load (ns.SetPageMaster); nothing per frame.
