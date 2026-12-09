# Profiles: Customize names the Cinematic layout's frames (fix card)
Fix: after the welcome window's Cinematic layout switch, the Profiles tab's Customize read the UI Auto Fade card as Custom: the switch's two frames choices are hidden, and without showWhenOn a hidden choice isn't listed even while your settings have it
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38), a nit
Code: Profiles/ProfileChoices.lua: the frames slot's cinelayout and cinelayoutprd
Clients: both
Base: 40a673eb

## Before / after
- Before: Cinematic layout on in the welcome window, then Profiles > Customize: UI Auto Fade says Custom, though nothing was changed by hand.
- After: it names "Cinematic layout's" (or "Cinematic layout's, resources in fights" with the Shoulder Cam), as the Shoulder Cam profile's hidden choice already did; neither is offered to pick otherwise.

## Who relies on the old behavior
(`python -I Tools/audit.py refs showWhenOn SlotChoices cinelayout`, every hit read.)
- Players: those who used the welcome window's Cinematic layout; only the card's label changes.
- Other features: ns.SlotChoices (showWhenOn: Profiles/ProfileModules.lua), the welcome window's FramesCine (reads SlotPartMatches, not the list).
- Other addons: none.
- Tests that encode it: none of the list's contents for these two.

## States (the matrix)
UI Auto Fade's frames as written by each choice (the layout's two, Cinema's Almost always, Between fights); both clients.
Test: Tools/offline/cinelayoutchoicematrix.lua forever
Test: Tools/offline/cinelayoutchoicematrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cinelayout-choice | frames=cinelayout | none | cinelayout |
| cinelayout-choice | frames=cinelayoutprd | none | cinelayoutprd |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a label on Customize. Cost: SlotChoices already walks the frames slot's settings for showWhenOn choices (one more pair, when Customize is drawn). Not proven offline: the card drawn (Menu Lab can show it).
