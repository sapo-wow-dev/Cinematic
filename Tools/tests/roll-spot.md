# Roll frame spot: test ledger
Goal: know why the game's roll frame (need / greed / pass, GroupLootFrame1) came up low over the action bars (Forever, 2026-12-09, gamepad UI off), and fix it
Code: QoL/CenterPanels.lua (PlaceRolls, HookRolls, ROLLS_X/ROLLS_TOP), Visions/RollWindow.lua, Dev/RollSpotTest.lua
(The first two runs, Tools/tests/loot-spot.md, tested the loot window by mistake: the user meant this frame.)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Where does the game put its roll frames? | forever | each CENTER on GroupLootContainer's BOTTOM, stacked up; the container is a BottomManagedFrameTemplate, laid out with the bottom frames above the action bars | source: Blizzard_UIPanels_Game/Mainline/GroupLootFrame.lua:125, GroupLootFrame.xml:632 [loads] |
| Q2 | What should Cinematic do? | forever | Drag windows on (default true): back to the dropped spot each time the game lays it out, else left of the middle a third down; off: leave it | QoL/CenterPanels.lua:747-777 |
| Q3 | Where does it go on your setup, and who moved it last? | forever | the game's spot: Drag windows off, savedContainer nil; BottomManagedFrameContainer BOTTOM UIParent BOTTOM 0 35, the container TOP on it (LayoutFrame.lua:351); action bars' top 134, so the rolls sit over the bars | run 1 q7da5 |
| Q5 | Why 35? | forever | Forever's ManageBottomFrameContainer: first of OverrideActionBar, MultiBarBottomLeft, MicroMenuContainer that's visible + initialized + IsInDefaultPosition, |y| + height + 15; 35 fits the micro menu alone (20), so MultiBarBottomLeft was hidden or moved off its default spot. Answer (run 2 q058b): Cinematic's Shoulder Cam Edit Mode layout (active, layout 5) anchors MultiBarBottomLeft TOPRIGHT to MultiBarBottomRight TOPLEFT -2, 0 (Profiles/Layouts.lua DESIGN, bar 2); it's visible and first in the list, and the game reads its y offset (0) as if from UIParent: 0 + 45 tall, not its real top 134. (35 rather than 45 + 15: maybe the CustomActionbarOverlayHeightOffset game rule, not checked.) | source Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua:807, Blizzard_EditMode/Camelot/EditModeUtil.lua:26; run 2 |
| Q4 | Is GroupLootContainer protected (Cinematic skips it in a fight)? | forever | no (out of a fight) | run 1 q7da5 |

| Q6 | With bar 2 from the screen's bottom, do the roll frames clear the bars? | forever | NO: bar 2 at BOTTOM UIParent BOTTOM -141 89 (Edit Mode took it at once, no reload), the holder still at 35; overlay rule = 20, so 35 = 0 + 20 + 15: the game counted no bar at all. Q5's answer was wrong; fix reverted | run 3 qd736 |
| Q7 | Why does the game count no bar? Guess: IsInDefaultPosition() false for every bar our layouts move (run 2's "n/a" was a probe bug: `x and y() or "n/a"` hides false) | forever | YES: IsInDefaultPosition() false for MultiBarBottomLeft and MicroMenuContainer (and bars 1, 3); EditModeUtil:GetBottomActionBarHeight() = 0, overlay rule 20: 0 + 20 + 15 = 35. Any layout that moves the bars does it, the player's own too | run 4 qd4b7 |
| Q8 | Fix (card 2026-12-09-rolls-above-bars): the holder lifted above the bars when the game's spot is under them; does the hook see the game's rect at once, and do the rolls clear the bars? | forever | YES: the hook saw the game's rect at once (CenterPanels.lua:808 moved it to BOTTOM UIParent BOTTOM 0 149 right after LayoutFrame.lua:351); first roll frame's bottom 165.5 over the bars' top 134 | run 5 qc96a |
| Q9 | Fix (card 2026-12-10-rolls-lift-bars-under): a bar moved to the top or up a side no longer counts; do the real bars' GetBottom/GetLeft/GetRight say so in game (bars low: still lifted; bar 2 moved to the top: game's spot)? | forever | open | |
| Q10 | With the rolls lifted, do they cover the extra action button, the encounter/alt power bar or the talking head (stacked above the holder's old spot in BottomManagedFrameContainer)? | forever | open | |
| Q11 | On retail, with bars moved in Edit Mode: is the game's spot under the bars too, and does the lift place the rolls right? | retail | open | |
| Q12 | Fix (card 2026-12-10-rolls-lift-roll-vision): with Popup location Down, Roll Vision's panels hung under the game's roll frames over the bars (a player's shot, bars unmoved). With the lift counting ns.RollPanelBottom, does our panel's bottom clear the bars' top in game, and does the holder's GetBottom answer at once after our SetPoint? | forever | YES: the game put the holder TOP on its spot, CenterPanels lifted it to 149 (the game's frames alone), then to 420 as our 272-tall panel showed; our panel's bottom 149 = the bars' top 134 + 15. GetBottom answered at once (one move each). Not checked: a real roll's GroupLootFrame (made-up holder only); the shot shows the lifted panels over the middle resource bars, not the action bars | run 6 q3f1d |

## Plan tree
Q3 the game's spot with Drag windows on -> Cinematic's hook missed the game's layout (HookRolls only runs from Placed); fix: hook at load. Q3 a saved spot low down -> a leftover drop; Put windows back clears it, and no spot over the action bars. Q3 Cinematic's spot -> the screenshot's came in a fight (Q4) or before the hook; check the fight case next.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 6 | 2026-12-10 | rollspot vision (queue q3f1d) | Q12 | a real roll's frames (RollFramesBox path); Q9-Q11 not asked |
| 5 | 2026-12-09 | /cine debug rollspot (steps 1, 2: the lift) | Q8 | not checked: a real roll (made-up holder only), a stance/pet bar wider than the gap left of the rolls |
| 4 | 2026-12-09 | /cine debug rollspot (step 1: IsInDefaultPosition printed as is, EditModeUtil:GetBottomActionBarHeight() asked directly) | Q7 | none |
| 3 | 2026-12-09 | /cine debug rollspot (steps 1, 3-5: the bar 2 fix) | Q6 NO | the probe's false-as-n/a bug misled Q5; fixed |
| 2 | 2026-12-09 | /cine debug rollspot (step 1 only: the three bars the game counts, the Edit Mode layout) | Q5: bar 2 anchored to bar 3 in Cinematic's Shoulder Cam layout | the exact 35 (game rule offset) |
| 1 | 2026-12-09 | /cine debug rollspot (gamepad UI off, hands off) | Q3, Q4 | Q5: step 1 didn't log the bars the game counts (not known then) |
