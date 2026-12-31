# Support: EllesmereUI's aura bars under the mouse, and no copy over them (fix card)
Fix: the mouse on EllesmereUI's hidden buff or debuff bars brings them up; no copy of a buff drawn while an addon hides the game's buff frame
Found by: a player, 2026-12-31 (B333); the user's screenshot in run qcfad (B334)
Code: Support/EllesmereUI.lua (ns.HOVER_BY_RECT), Frames.lua (ns.BuffRowHidden, ns.MirrorBuffs, FollowBuffFrame), UI/FightBuffs.lua (OnUpdate)
Clients: both
Base: c49ba119

## Before / after
- Before: its icons' IsVisible is secret, so none counted as under the mouse: the bars stayed hidden. After: the mouse anywhere on a bar's rect counts, its empty places too.
- Before: Just the new one / Buff running out drew their copy, or the fight display, over an addon's bar. After: not while BuffFrame says plainly it isn't visible. Secret or refused: drawn as before.

## Who relies on the old behavior
- The game's own buffs: visible, so unchanged. A fight, where the answer may be secret: unchanged.
- FlareUI and others that hide BuffFrame: their bar comes up with the row, the copy over it goes.
- Retail with EllesmereUI: hovered by the rect alone, without the buffs' hover pad round it.

## States (the matrix)
Test: Tools/offline/euiaurahover.lua forever
Test: Tools/offline/euiaurahover.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-aura-hover | mouse=icon focus=world | not | hovered |
| buff-copies-hidden-row | row=hidden | copy | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none (bufftimercopy.lua's stand-in BuffFrame now says it's in view, as the game's) | | | | |

## Risk
low: the fight display's own line is by the code, not run in a fight with EllesmereUI's bars; Retail offline only.
