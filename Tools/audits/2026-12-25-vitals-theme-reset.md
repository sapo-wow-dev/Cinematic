# Vitals Style: a theme put back as it comes takes its own look (fix card)
Fix: putting back your version of a theme made before the redraw kept the old look's numbers under the new art (B160).
Found by: release review v2.1.74
Code: Atmosphere/LowHealth.lua: ns.ResetVitalsTheme
Clients: both
Base: 993c4223

## Before / after
- Before: Reset on an edited theme from before v2.1.74: the new art, with the old look's reach, darkness and pulse.
- After: the theme's own look, whole. A setting you changed yourself stays.

## Who relies on the old behavior
- Players: what they set themselves on the page is kept (pinned).
- Other features: the theme's Reset button is the only caller.
- Other addons: none.
- Tests that encode it: vitalsredrawmatrix.lua covers the update and Reset page, not this button: unchanged.

## States (the matrix)
Every theme with a look of ours; your version from before the redraw or after; one setting of yours or none; that theme worn or another.
Test: Tools/offline/vitalsthemeresetmatrix.lua forever
Test: Tools/offline/vitalsthemeresetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vitals-theme-reset | version=old wearing=it | the old look's numbers | the look as it comes |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: runs on that button only.
