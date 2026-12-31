# EllesmereUI's aura bars under the mouse: test ledger
Goal: in CineMode, the mouse on EllesmereUI's hidden buff or debuff bar brings it up.
Code: Support/EllesmereUI.lua, Frames.lua (ns.IsEntryHovered, IsNearIcon), Dev/EuiAuraHoverTest.lua

A player's report (Discord, 2026-12-31, version and client not given): hovering them in CineMode shows only the tooltip.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the mouse on a buff in EllesmereUI's bar bring it up in CineMode? | forever | NO: hovered false with its tooltip up (the run's PASS is false, see run 1) | qcfad, shot 113304 |
| Q2 | If not, which read fails: are its icons children we can list, are they visible, do they take motion, does IsMouseOver answer? | forever | Listed, motion true, but IsVisible is SECRET even out of a fight, so ns.Flag reads it as false and IsNearIcon skips every icon. IsMouseOver said false on all of them too. The bar's own IsMouseOver: true | qcfad; rule forever.aurabutton.forbidden-in-fights has the secret IsShown |
| Q3 | Does counting the bar by its rect (as FlareUI's) bring it up? | forever | YES: gone, then alpha 0.94, hovered true, kind rect | qda5f, shot 114403 |
| Q5 | With the fix: no copy over its bar, and the copy still drawn on the game's own row? | forever | YES, both | q5455, shots 115115, 115123 |
| Q4 | What is the extra icon with a stale "3 m" behind its bar? | forever | By the code: our copy of the game's buff (ns.MirrorBuffs, Close the gaps). Its holder is on UIParent and follows BuffFrame's alpha, not whether it's shown, and EllesmereUI hides BuffFrame. Its timer is stale: a hidden icon's OnUpdate doesn't run | the user's screenshot, shot 113304 |

## Plan tree
Q1 yes -> not reproduced: ask the player for /cine log and /cine why. Q1 no -> Q2 says why, Q3 says whether FlareUI's
way (ns.HOVER_BY_RECT with ns.HOVER_ICONS) fixes it, for the buff, debuff and custom bars alike (same container code).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 qcfad | 2026-12-31 | euiaurahover | Q1, Q2; Q4 seen | Q3: the test's fault. Buff running out (on in the user's settings, 2 min) brought the row up as a buff got to 2 min, so A passed with hovered false and B was never tried; the same kept the bar up at "Move the mouse off" (reported: stuck). Next: buffEnding and buffPeek off for the hover step, the verdict asks hovered too, and a step with them on for Q4 |
| 2 qda5f | 2026-12-31 | euiaurahover | Q3 | Q5: the test's fault. The step had the mouse setting off, and a new buff brings its row up through its Hover Group, which that setting switches off too (Frames.lua hoverGroups, PageOn("mouseover")). It explains run 1 as well: the bar came up as the test put the setting back on, not as the buff got to 2 min. Fixed: setting on, the mouse away first |
| 3 q5455 | 2026-12-31 | euiaurahover copy | Q5 (2 pass, 0 errors) | nothing. A wait already true as it asked held the run 39 s: now only asked when needed |

Built 2026-12-31, both fixes (card Tools/audits/2026-12-31-eui-aura-hover.md). Run 2: step hover (one action) answers Q3, step copy (hands off) Q5.
Not covered: a fight with its bars (its icons can't be reached there; the rect still can), debuff and custom bars (same code, offline), Retail.
