# Shoulder Cam: Head Sway's tab says the notice comes first, and catches up when it's accepted (fix card)
Fix: with the Shoulder Cam's notice not yet accepted, Head Sway writes nothing, but its tab said "Changes here apply after a reload", never true then; accepting the notice didn't repaint the tab's line
Found by: checkup 2026-12-11 (landed after the read point, 9145f3a5)
Code: Camera/ShoulderCam.lua: ShowHeadSwayOwed, Answered, ns.ShoulderCamAgree
Clients: forever
Base: 94162220

## Before / after
- Before: Head Sway's tab on, the Shoulder Cam's notice never accepted (it gave way to another camera addon, or the notice was put off): the tab read "Changes here apply after a reload or your next login." Accepting the notice left that line as it was till the tab was next painted.
- After: the tab reads "Head Sway starts once you accept the Shoulder Cam's notice."; accepting it says at once "Head Sway turns on after a reload or your next login." (its reload owed, in Cinematic's one Reload box).

## Who relies on the old behavior
- Players: Head Sway is unreleased.
- Other features: ns.CheckHeadSwayReload (NoteReload "headsway") now also runs when the notice is answered: a reload owed for Head Sway is filed then, as it would be at the settings' close.
- Other addons: none.
- Tests that encode it: Tools/offline/headsway.lua (notice accepted throughout): unchanged.

## States (the matrix)
The notice accepted or not at load, the Head Sway tab on or off; the line before and after accepting. Forever only.
Test: Tools/offline/headswaynoticematrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| head-sway-notice | noticed=no tab=on | changes apply after a reload; accepted: changes apply after a reload | notice first; accepted: turns on after a reload |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one line's words and a repaint on the notice's answer. New English string (translated at release).
