# Windows: bottom bars faded out don't count for the bar rule (fix card)
Fix: the shared bar rule counted a bottom bar while it was shown, even faded out to alpha 0 (CineMode's fade), so in CineMode Roll Vision's panels, the game's lifted rolls, Quest Talk's bubble and list, the speech-from-behind box and subtitle cards sat over bars nobody could see: a gap at the bottom of the screen
Found by: checkup 2026-12-10
Code: AddonSupport.lua: BarTop (BAR_SEEN, new), so ns.BottomBarsTop, ns.BarsLift, ns.KeepAboveBars
Clients: both
Base: a918ded0

## Before / after
- Before: a bar counted while IsVisible(), whatever its alpha. CineMode on (bars faded, still shown): every self-placed window kept 15 over the faded bars.
- After: a bar whose effective alpha (its own times its parents') is under 0.05 doesn't count: the window sits where its own spot puts it (or on the screen's bottom), as with no bars. Seen bars (even half faded) count as before. A secret alpha can't be read: it counts, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs BottomBarsTop BarsLift KeepAboveBars`, read every hit.)
- Players: players with CineMode on, or an addon that fades its bars to 0 (Bartender4 / ElvUI fade-out, stand-ins in ns.rowStandIns): windows placed while the bars are faded now sit lower, on the bars' spot.
- Other features (each caller, and whether it places again when the bars fade back in):
  - QoL/CenterPanels.lua PlaceRolls (the game's roll holder's lift, Roll Vision's panels with it): runs when the game places the holder (its SetPoint hook) and on Roll Vision's Layout (ns.LiftRolls, new height only). Not on a bar fading in: a roll up while the bars come back stays where it was placed till the game places the holder again (the next roll).
  - Visions/RollWindow.lua Place (Quality of life left out: ns.KeepAboveBars(window)): only when its spot (x/top) changes. Not on a bar fading in.
  - Visions/QuestTalk.lua KeepClear (bubble + card, list): per Place / PlacePanel / FinishPanel (a quest window shown or laid out). Not on a bar fading in: an open Quest Talk stays till its next placing.
  - UI/Speech.lua PlaceSpot (the speech-from-behind box and the lines' sink floor): runs once, when the holder is first made (the first line from behind, or the Move box), and on the Move box's drag / right-click. Never again: if the first line of the session comes while the bars are faded, the box and the sink floor stay low (on the bars' spot) for the whole session, even with CineMode off. The worst of the callers.
  - Visions/CombatVision.lua (subtitle cards, ns.BarsLift): per card shown. A card shown while the bars are faded sits on their spot if they fade back in during it (a few seconds).
  - Camera/ShoulderCam.lua keeps its own floor (drive.tilt.BarTop): not touched.
- Other addons: none hook these.
- Tests that encode it: Tools/offline/windowsclearbars.lua and Tools/offline/rollliftmatrix.lua (bars at alpha 1: unchanged, run below). Dev/RollSpotTest.lua: its own BarsTopUnder counts a bar by IsVisible only, so its verdicts (steps rolls-<place> and speech: "our panels' bottom ... the bars' top under them", "the box's bottom ...", "the lines sink no lower than ...") would FAIL on a run with the bars faded out (CineMode on): an in-game expectation for the user to settle, not edited here.

## States (the matrix)
The bars' alpha (full, half, a fade's last frames 0.03, faded 0, their parent faded, hidden, a secret alpha) x the window (the rule's answer, Quest Talk's list and bubble + card through ns.KeepAboveBars, the game's roll holder through CenterPanels' lift, a subtitle card on a 768-tall UI). The existing sweep's layouts at alpha 1 by its own tests.
Test: Tools/offline/barsfadedmatrix.lua forever
Test: Tools/offline/barsfadedmatrix.lua retail
Test: Tools/offline/windowsclearbars.lua forever qol
Test: Tools/offline/windowsclearbars.lua retail qol
Test: Tools/offline/rollliftmatrix.lua forever
Test: Tools/offline/rollliftmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bars-faded | alpha=low window=top | top 104 | none |
| bars-faded | alpha=faded window=top | top 104 | none |
| bars-faded | alpha=parent window=top | top 104 | none |
| bars-faded | alpha=low window=quest-list | bottom 119 | bottom 0 |
| bars-faded | alpha=faded window=quest-list | bottom 119 | bottom 0 |
| bars-faded | alpha=parent window=quest-list | bottom 119 | bottom 0 |
| bars-faded | alpha=low window=quest-card | bottom 119 | bottom 0 |
| bars-faded | alpha=faded window=quest-card | bottom 119 | bottom 0 |
| bars-faded | alpha=parent window=quest-card | bottom 119 | bottom 0 |
| bars-faded | alpha=low window=rolls | lifted | stays |
| bars-faded | alpha=faded window=rolls | lifted | stays |
| bars-faded | alpha=parent window=rolls | lifted | stays |
| bars-faded | alpha=low window=subtitle | lifted | stays |
| bars-faded | alpha=faded window=subtitle | lifted | stays |
| bars-faded | alpha=parent window=subtitle | lifted | stays |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: every player with CineMode on (bars faded) sees the windows lower, which is the point; but no caller places again when the bars fade back in (hover, a fight, CineMode off), so a window placed while they were faded sits over them till its next placing. The speech-from-behind box is placed once a session: placed while faded, it stays low all session. The game's own roll holder spot (bars at their default spot) already counts shown bars itself (the game's layout, alpha ignored): there the rolls still sit over the faded bars, nothing this rule can lower. Not proven offline: the real bars' effective alpha under CineMode's fade (the matrix stands in with SetAlpha on the bars and on a parent), whether any bar's alpha is secret in a fight on Forever (then it counts, as before).
Performance: per placing only (a window shown or laid out, a card shown, the game placing its roll holder), never per frame: one GetEffectiveAlpha per shown bar (up to 13 named plus the stand-ins), no tables, strings or closures.
