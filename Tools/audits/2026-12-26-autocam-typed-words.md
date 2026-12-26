# Auto Cams: words typed for a trigger of yours are saved for that trigger (fix card)
Fix: typing an emote for your own trigger, then clicking another camera, lost the words or put them on the other camera's trigger
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Camera/AutoCamsPage.lua: OwnLine's box
Clients: both
Base: 58cff1b6646ce1a7f34f31ee6209319a42b3a0f2

## Before / after
- Before: the box saved into whichever trigger its line held as you left it.
- After: it saves into the one you typed for.

## Who relies on the old behavior
- Players, other features: none.
- Tests that encode it: autocamspage: unchanged.

## States (the matrix)
Enter, Escape, another camera picked or the trigger removed; new words or the same; a trigger on the other camera or none.
Test: Tools/offline/autocamtypematrix.lua forever
Test: Tools/offline/autocamtypematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| autocam-type-forever | leave=camera | * | * |
| autocam-type-retail | leave=camera | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one box.
