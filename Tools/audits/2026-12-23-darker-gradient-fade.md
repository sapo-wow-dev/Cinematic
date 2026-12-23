# Gradients: the Darker layer fades with its bar (fix card)
Fix: a bar's Darker gradient stayed on the screen as a dark bar after the bar faded in CineMode (the player and target frames, the personal resource bars; a player's report, B139)
Found by: player case (B139, 2026-12-22), seen in game by /cine debug frameshadow (q27ed, q5ded, 2026-12-23)
Code: Style/UnitStyle.lua: Paint (the Darker layer: MOD to a black BLEND layer)
Clients: both
Base: HEAD

## Before / after
- Before: Darker drew a white-to-grey layer in the game's MOD blend, which ignores alpha: with the bar at alpha 0 it still darkened the screen (a hard-edged dark bar). Gradient Off and On were clean.
- After: a black layer, clear to 65% opaque, BLEND: the same darkening up, and it fades with its bar like On does.

## Who relies on the old behavior
(`python -I Tools/audit.py refs UnitStyleSetFade UnitStyleFadeOnly`: PersonalStyle, RaidStyle, TooltipStyle, UnitStyle; no Support/, Migrations, profiles, offline or Dev hits.)
- Players: anyone with a Darker gradient (unit frames, raid frames, personal resource bars, the tooltip's bar) sees the bar a little different if black over the fill reads weaker or stronger than the old multiply. No saved setting changes.
- Other features: the tooltip's health bar and raid frames take the same layer; they gain the fade (a tooltip fades with its frame).
- Other addons: none.
- Tests that encode it: Dev/GradientTest.lua (a shot per place, looks only); none checks the blend.

## States (the matrix)
Where the layer is drawn (unit frames, raid frames, personal bars, the tooltip), the way (Darker, On, Off), up or faded in CineMode. The blend mode is drawn only by the game, so no offline matrix can pin it.
Pinned in game, not offline: /cine debug frameshadow (steps prd, gradient) and /cine debug gradient, in game, shots compared with q5ded's up shots

## Meant to change
Only: Darker, faded in CineMode: a dark bar left, to nothing left. Darker up: the same look, to be checked in the shots.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| in game | way=shade when=faded | dark bar left | clean |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: every Darker gradient is touched; if black BLEND reads weaker than the multiply (an old note, 2026-11-19, found black too weak over the fill's art; this layer is flat black), Darker looks lighter. Pinned in game by the up shots against q5ded's. Retail untested until the run.
