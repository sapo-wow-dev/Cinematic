# Style pages: a held preview keeps the page's new length (fix card)
Fix: with a Style page's preview held at the top as you scroll, a change in the page's length (a part card picked, a Smart drawer opened) was undone at the next scroll
Found by: checkup 2026-12-11 (release review of 02a0071f)
Code: Style/StylePages.lua: SetRoom, Drop
Clients: both
Base: 3ace1151609f3c05f34efef849839b7ef582c904

## Before / after
- Before: scrolled down a Style page (Nameplate Style's tabs, any Studio page) with the preview held, picking a longer part or opening a Smart drawer: the next scroll set the page back to its length at the lift, the bottom rows out of reach; a shorter one left empty space at the bottom; dropping the preview put the old length back too, till the page was shown again.
- After: the page keeps the length its content gives it, less the held preview's room; back in its spot, all its room again.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SetRoom childBase`, every hit read.)
- Players: nothing they'd want: the length at the lift.
- Other features: every Style page's preview pin (StylePages.lua UpdateSticky / Place / Drop), Heal Vision's preview, Nameplate Style's tabs; keepRoom spots return before any of it (unchanged).
- Other addons: none.
- Tests that encode it: Dev/StyleStudioTest.lua's sticky steps (q1ed2 176/176) and HealAurasTest's hvpreview scroll: they hold and scroll without a length change while held, where nothing changes (the length the same within a pixel).

## States (the matrix)
The page's length changing while held (none, longer, shorter), then a scroll step or the drop.
Test: Tools/offline/heldroommatrix.lua forever
Test: Tools/offline/heldroommatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| held-room | change=longer next=scroll | 816 | 1116 |
| held-room | change=longer next=drop | 1000 | 1300 |
| held-room | change=shorter next=scroll | 816 | 616 |
| held-room | change=shorter next=drop | 1000 | 800 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only when the page's length moves by more than 1.5 px between two of our own writes while held; otherwise the same write as before (02a0071f's no-drift length kept: a pixel's rounding isn't taken as a change). Not proven offline: the Studio's refit while held in game (stand-in frames here), and the game's rounding of the read-back height staying under 1.5 px (q7102 saw a pixel or three lost over a whole hold's many steps, under one a read).
