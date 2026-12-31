# Bar 1 loses its place in a fight (issue 9, B4, maybe B66): test ledger
Goal: the action bars never vanish as a fight begins.
Code: Dev/BarTaintCatch.lua (ns.barSnap), Dev/BarTaintTest.lua steps snaplayout, snapui, snaptoggles, snapfight; suspects Profiles/Layouts.lua SetActive and SyncBars, UI/HideUI.lua ns.ToggleUI

## Known before (the player's log + the game's Forever source, no run)
- Player: v2.1.82, Forever 71619, druid, layout of their own, 5x `MainActionBar:SetPointBase()` blocked as Cinematic's, no `MainActionBar:ClearAllPointsBase()` blocked.
- UpdateBottomActionBarPositions: bar 1's ClearAllPoints goes through, SetPoint doesn't, so bar 1 is left with no place; the bars hung on it go too.
- What's read between the two and not before them: `MainActionBar.snappedToFrame` (ClearFrameSnap). A tainted layout pass writes it, and each later pass reads it and writes it back tainted till a /reload.
- What starts it in a fight: PetActionBar:Update > Hide (a target change with no pet), StanceBar:UpdateState (a form's cooldown).
- Only with bar 1 in the game's default place. B66's runs had it at UIParent -141,42 (our layout), so they couldn't show it.
- rule forever.editmode.new-layout-needs-reload: SetActiveLayout applies every system at once, inside our call.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does our SetActiveLayout leave snappedToFrame ours? | forever | NO, stays the game's | run 1 snaplayout |
| Q2 | Does a login with no layout switch leave it the game's? | forever | YES (Quality of Life left out) | run 1 snapui |
| Q3 | Does our Hide UI key? (stance bar's OnShow: only with a stance bar shown) | forever | NO, stays the game's | run 1 snapui |
| Q4 | Does SetActionBarToggles? | forever | NO, stays the game's | run 1 snaptoggles |
| Q5 | With the field ours, does a target change in a fight take bar 1's place (the player's bug)? | forever | YES for the calls: the player's same 7, 30 times each, MainActionBar's clear never blocked. Whether the bar was gone on screen was not recorded | run 3 snapfight |
| Q6 | Does the spellbook reopened by our Reload.lua restore make it ours? | forever | NO: ShowUIPanel dispatches to the game's secure code (UIParentPanelManager.lua:896) | run 2 snapbook |
| Q7 | Do the restore's other windows, or the calculator's own window? | forever | NO, 13 windows and the calculator | run 2 snapbook (control) |
| Q8 | Does TalentLink's inspect talents (SetInspecting from our code, then the window's OnShow) make it ours? The player's log has "inspect opened" 96 s before | forever | YES: 41 fields, snappedToFrame among them (SetInspecting + ShowUIPanel; our button's real click runs the same through OpenToClassTalentsTab, not clicked in the run) | run 3 snapinspect |
| Q9 | Does TalentCalc's back button (PlayerSpellsUtil.OpenToClassTalentsTab from our code)? | forever | YES: 13 fields, stack through TalentCalc.lua:1003 | run 3 snaptalents |
| Q10 | Positive control: a bottom layout run by us for sure makes the field ours? | forever | Not needed: the field was ours already from Q9 | run 3 |
| Q11 | With TalentCalc's back button on a plain ShowUIPanel, does the field stay the game's, and which tab opens? | forever | YES, the game's: 0 fields ours; the Talents tab (fresh login) | run 4 snaptalents |
| Q12 | After it, does the game lay the bars out in a fight with nothing blocked? (its passes counted: none = nothing proven) | forever | YES: 7 passes in the fight, 0 blocked, bars on screen in the shot (warlock, no pet, no stance bar) | run 5 snapclean |
| Q13 | Does the portrait button's InspectUnit leave InspectFrame.unit ours, which the game's own Talents button reads? | forever | YES, ours (secure=false by CinematicDev), so the portrait button has to go too | run 5 snapback |
| Q14 | The calculator's way back reads the window's tab first (GetTab, B338): do the bars stay the game's, and does the Spellbook left last give the line in chat? | forever | YES to both: 0 fields ours with Talents or the Spellbook last; with the Spellbook last the line shows and no window opens | run 6 snaptalents, snapspell |

## Plan tree
Q1 yes: no switch from our code without a /reload after it, or one that runs in the game's own code; Q5 proves the effect. Q1 no: the recorder's stack names the writer (Q2 to Q4); none of them: ask the player what they did before, the recorder stays in the dev copy.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q21d4 | 2026-12-31 | snaplayout snapui snaptoggles snapfight | Q1 no, Q2 yes, Q3 no (stance bar shown, druid 45), Q4 no | Q5: nothing made the field ours. The run had loadQoL=false; the player has Quality of Life on (knowable from their log) |
| 2 qc57c | 2026-12-31 | snapload snapbook snapfight | Q6 no, Q7 no | Q5: nothing made it ours. Took the restore's open for the same as the calculator's back button (it isn't), and had no positive control |
| 3 q5919 | 2026-12-31 | snapload snapinspect snaptalents snapfight | Q5 yes, Q8 yes, Q9 yes | The fix. snapfight stuck: its wait was already true as the fight began, then `lost` latched before the kit saw it change, so no verdict and no shot of the bars; the box must be left for the confirm run to end by itself |
| 4 q34ce | 2026-12-31 | snapload snaptalents snapclean snapback | Q11 yes, clean | Q12: a level 16 warlock with a pet out, so a target change never lays the bars out (0 passes). The test should have asked for no pet: PetActionBar.lua's Update hides only without one. Its Abort also stopped snapback (Q13) |
| 5 qfce7 | 2026-12-31 | snapload snaptalents snapclean snapback | Q12 yes, Q13 ours | Nothing. Not run: Copy over changes' rank buying, and the fight on a druid with a stance bar |
| 6 q2415 | 2026-12-31 | snapload snaptalents snapspell | Q14 yes, clean (shaman 25) | Nothing. Not run: Copy over changes' rank buying |

## Reevaluation before run 4
- Broke: runs 1 and 2 tested openings that go through ShowUIPanel, taken for the same as the calculator's back button; it calls the window's SetTab from our code, which isn't. Run 3 found that, and reproduced the blocks, but its fight step got stuck on its own wait, so it has no verdict and no shot of the bars.
- Unknown: Q11 is the plain ShowUIPanel way back clean, and on which tab does it open? Q12 are the bars then laid out in a fight with nothing blocked, and still on screen? Q13 does the portrait button leave InspectFrame.unit ours? Also: does "Copy over changes" stay clean (it buys ranks first, then takes the same way back)? Which of the two ways the player used?
- Covers: Q11 snaptalents, Q12 snapclean (with the game's layout passes counted, and a shot), Q13 snapback. Not covered: Copy over changes (it needs unspent points and stages talents on the character; same way back, its rank buying untested), and the player's own way in (only they know; both are fixed).

## Before run 6
- Q14 yes (clean, a line, no window): done, B338 proven. Ours after snaptalents or snapspell: the tab read taints, so drop it and say the line never (back to a7cdd711's parent), as the scan names the fields.
- Left out: the fight again. Q5 showed blocks come only with the field ours, Q12 none with it the game's; this run asks only whether the field stays the game's.
- Not covered: Copy over changes' rank buying (stages talents on the character); its way back is this same code.
