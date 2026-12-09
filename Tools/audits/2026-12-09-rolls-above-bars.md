# Windows: the game's loot roll frames lifted above moved action bars (fix card)
Fix: with the action bars moved in Edit Mode (Cinematic's Retail Inspired / Shoulder Cam layouts, or the player's own), Forever put the loot roll frames (need / greed / pass) over the bars
Found by: player case (the user, 2026-12-09, Shoulder Cam profile, Forever)
Code: QoL/CenterPanels.lua: PlaceRolls (the Drag windows off branch), BottomBarsTop, RollsBottom, HookRollsPoint (hooked at load)
Clients: both
Base: 1179a40b

## Before / after
- Before: Drag windows off (the default: the Quality of life page switch is off), bars moved: a loot roll came up over the action bars, covering bars 2 and 3.
- After: the same roll comes up just above the bars (its holder's bottom 15 over the highest bottom bar, centred). Bars in the game's own spots, or the roll already above them: the game's spot, as before. Drag windows on: unchanged (a dropped spot, else Cinematic's own left of the middle).

## Why
Forever's FramePositionDelegate:ManageBottomFrameContainer (UIParentPanelManager.lua:807) stacks its bottom frames above EditModeUtil:GetBottomActionBarHeight(), which counts only bars whose IsInDefaultPosition() is true (Shared/EditModeUtil.lua GetBarsLayoutSize). Every bar a layout moves says false: the height is 0, the holder at 0 + 20 (CustomActionbarOverlayHeightOffset) + 15 = 35, the bars reach 134 (runs q7da5, q058b, qd4b7; Tools/tests/roll-spot.md). A layout change can't fix it (run qd736: bar 2 re-pinned to the screen, still 35), so the roll holder is moved after the game places it.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PlaceRolls GroupLootContainer`, read every hit.)
- Players: anyone with moved bars saw rolls over the bars; nobody relies on that. Players with the bars where the game has them: no change.
- Other features: Visions/RollWindow.lua places Cinematic's roll window by the game's roll frames (rollPlace "down": under them, "right"/"left": beside) and reads GroupLootContainer's top: it follows the lifted frames. With "down" its window sits under the rolls, so over the bars, as it already did with the bars in the game's spots. ns.DragRolls / HookRolls (Drag windows): unchanged, HookRolls now calls HookRollsPoint (one hook, not two).
- Other addons: Support/DaylightUI.lua expects GroupLootFrame_ alpha 0 under its own roll window: unchanged (we move the holder, not the frames' alpha). ElvUI's loot roll replaces the frames: the holder stays hidden, nothing moves.
- Tests that encode it: Dev/RollSpotTest.lua step 2 (proven: "Drag windows off: the game's spot, Cinematic left it be"): with the bars moved that's now the lifted spot; its proven mark comes off and step 2 checks the new rule. Dev/PadRollTest.lua: the gamepad list, not this holder.

## States (the matrix)
Drag windows on / off (with Quality of life loaded), a spot dropped or not, the bars moved (the game's spot at 35, under the bars' top) or in their spots (its spot above them), in a fight or not (the holder isn't protected: the same). The game shows the holder, then places it on its holder; the outcome is where it ends up.
Test: Tools/offline/rollliftmatrix.lua forever
Test: Tools/offline/rollliftmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-lift | drag=off bars=moved | game's spot | BOTTOM UIParent BOTTOM 0 149 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players whose game spot for rolls is under the top of their bottom bars, only when a roll shows or goes. Pinned: Drag windows on unchanged in every state; bars in place unchanged. Not proven offline: that the game's rect (GetBottom) is current inside the SetPoint hook in game, and that a real roll stacks from the lifted holder (/cine debug rollspot).
Performance: per placing of the holder (a roll shown or gone), four bars' GetTop and one GetBottom, no tables, no strings; nothing per frame.
