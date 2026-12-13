# Group changes: a /reload with your invite out, and the why line (fix card)
Fix: after a /reload while your invite was still out, the friend coming in counted as joining a group you were in, and a declined invite brought your party frames up; /cine why said group changes were off with the Party and Raid pages off, though they still come up
Found by: checkup 2026-12-13
Code: Frames.lua: ns.GroupSizeNow's start values; UI/Why.lua: TriggerSwitchOff, TriggerSetting, TriggerWaits
Clients: both
Base: 93d1517c

## Before / after
- Before: alone in a group as the addon loads, the code took it for a group with people in it. The why line asked whether the pages are on, while the reveal itself asks its own switch only.
- After: a group of one at load is your own, waiting. The why line asks what the reveal asks.

## Who relies on the old behavior
- Players: nobody. Other features: TriggerSetting gives the why window's link (the setting's page): with the pages off it now links the tick, not the switch.
- Tests that encode it: grouprevealkit, grouprevealmatrix (loaded with no group): unchanged.

## States (the matrix)
The group's size at load x its next size; the event's switch x the Party page x the Raid page.
Test: Tools/offline/groupchangesmatrix.lua forever
Test: Tools/offline/groupchangesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| group-reload | atload=1 next=0 | groupRevealLeaves | nil |
| group-reload | atload=1 next=2 | groupRevealJoins | groupRevealYouStart |
| group-reload | atload=1 next=4 | groupRevealJoins | groupRevealYouStart |
| group-why | event=on party=off raid=off | says off, comes up | says on, comes up |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one start value, one line of text. Not proven offline: that the game gives your group's size as the addon loads (it did 0 or the right one so far; 0 is today's behavior).
