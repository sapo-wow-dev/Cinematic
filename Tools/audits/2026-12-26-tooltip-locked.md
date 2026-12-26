# Tooltip Style: a tooltip the game has locked is left alone (fix card)
Fix: Tooltip Style dressed any tooltip that showed, without asking whether the game lets an addon touch it.
Found by: a look at how other skinning addons guard themselves, 2026-12-26; the user: "build all four, including the masque change"
Code: Style/TooltipStyle.lua: Apply, ColorName
Clients: both
Base: b39bd657

## Before / after
- Before: a locked tooltip could stop Tooltip Style with an error; no player has reported it.
- After: it keeps the game's look.

## Who relies on the old behavior
- Players: nobody: a tooltip we may touch is dressed as before
- Other features: none reads it
- Other addons: none
- Tests that encode it: none

## States (the matrix)
The lock (none, forbidden, its answer secret), the page (on, off, off after dressing it), names (class color, game's).
Test: Tools/offline/tooltiplockedmatrix.lua forever
Test: Tools/offline/tooltiplockedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tooltip-locked | lock=forbidden page=on | * | dressed=0 name=0 |
| tooltip-locked | lock=forbidden page=onThenOff | * | dressed=0 name=0 |
| tooltip-locked | lock=secret page=on | * | dressed=0 name=0 |
| tooltip-locked | lock=secret page=onThenOff | * | dressed=0 name=0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only locked tooltips. Not proven offline: which tooltips the game locks in play.
