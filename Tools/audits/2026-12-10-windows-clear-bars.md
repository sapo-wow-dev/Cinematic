# Windows: one rule keeps every self-placed window clear of the bottom action bars (fix card)
Fix: windows Cinematic places itself near the bottom (Roll Vision's panels at every Popup location, the game's roll holder's lift, the speech-from-behind box and its sinking lines, Quest Talk's bubble and list) each had their own bar check or none, and kept landing on the action bars; now one shared rule decides, and an offline sweep checks every window against every bar layout
Found by: the plan Tools/features/windows-clear-bars.md (after 427c61f3, 86c21d91, e9aeb66d: three one-off fixes for the same bug, a player's Discord shot, v2.1.49)
Code: AddonSupport.lua: ns.BARS_GAP, ns.BottomBarsTop, ns.BarsLift, ns.KeepAboveBars (new); QoL/CenterPanels.lua: PlaceRolls (the shared bar math, Roll Vision's panels' span, the screen's bottom as the floor with no bars under), BottomBarsTop/Across/BOTTOM_BARS (moved out); Visions/RollWindow.lua: ns.RollPanelBottom (Right, Left, Separate never dropped; returns left and right too), Place and Layout (Quality of life left out: the panels keep themselves clear); UI/Speech.lua: PlaceSpot (box lifted, sink floor), ns.SpeechBehindSpot (5th return: the floor); Visions/QuestTalk.lua: KeepClear (new), Place, PlacePanel, FinishPanel
Clients: both
Base: e9aeb66d

## Before / after
- Before: only the game's roll holder knew where the bars are (CenterPanels' own list of four bars), and counted Roll Vision's panels only with Popup location Down. Right / Left (272 tall, tops level with the game's frames) and Separate never dropped hung over the bars; with bars at the top or up a side the game put its rolls at 35 and our panels hung off the screen's bottom (clamped: onto the game's rolls). The speech box's lines sank to 10 over the screen's bottom, over the bars beside the chat. Quest Talk's list (0.46 of the height, as tall as its words) and its bubble with the card under it had no check.
- After: ns.BottomBarsTop(left, right): the highest top of the bottom bars shown, bottom in the lower half, across from the window: the game's rows, stance, pet, possess and vehicle bars, FlareUI's rows and every addon's stand-ins for the Main and Bottom rows. ns.KeepAboveBars(frame, gap, lowest) moves a window that placed itself up till its bottom (or the bottom of the frame hanging from it) is 15 over them, or onto the screen's bottom with none under it; never past the screen's top. Callers: the roll lift (Down, Right, Left, Separate never dropped), Roll Vision on its own with Quality of life left out, the speech box (and its sink floor: the bars' top + 15), Quest Talk's bubble with its card and its list. Never a spot the player dropped, never over an NPC's head.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PlaceRolls RollPanelBottom SpeechBehindSpot SINK_FLOOR questTalkListY`, read every hit.)
- Players: Drag windows on with a spot dropped: unchanged. Roll Vision Separate dropped: unchanged. Speech box dropped (speechBehindX/Y): unchanged. Quest Talk dragged or over a head: unchanged. Players with Bartender4 / ElvUI / FlareUI bars (row stand-ins): the lift now sees their bars (before: none, rolls left where the game put them).
- Other features: Emote Vision's card sits above the speech box: it goes up with it. The welcome window's roll demo (ns.rollDemoSpot): not counted. Shoulder Cam keeps its own floor (drive.tilt.BarsTop): not merged (follow-up).
- Other addons: unchanged (the game's holder moves or not, as before).
- Tests that encode it: Tools/offline/rollliftmatrix.lua (pins: bars at the top or a side with Roll Vision's panels under the rolls now lift onto the screen); Tools/offline/windowsclearbars.lua (new sweep); Dev/RollSpotTest.lua: new steps beside, speech, bars.

## States (the matrix)
Windows (roll holder, Roll Vision down / right / left / separate, speech box beside chat and without, Quest Talk list and bubble + card) x bars (default, moved, top, side, three rows, stance + pet) x Drag windows off / on, with Quality of life loaded and left out. The roll-lift matrix's old dims too.
Test: Tools/offline/windowsclearbars.lua forever qol
Test: Tools/offline/windowsclearbars.lua forever noqol
Test: Tools/offline/windowsclearbars.lua retail qol
Test: Tools/offline/windowsclearbars.lua retail noqol
Test: Tools/offline/rollliftmatrix.lua forever
Test: Tools/offline/rollliftmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| windows-clear-bars | window=rolls-holder bars=stance | * | clear |
| windows-clear-bars | window=rolls-down | * | clear |
| windows-clear-bars | window=rolls-right | * | clear |
| windows-clear-bars | window=rolls-left | * | clear |
| windows-clear-bars | window=rolls-separate | * | clear |
| windows-clear-bars | window=speech-chat | * | clear |
| windows-clear-bars | window=speech-none | * | clear |
| windows-clear-bars | window=quest-list | * | clear |
| windows-clear-bars | window=quest-card | * | clear |
| windows-clear-bars | window=card-subtitle | * | clear |

(The card-subtitle rows came later, fix card 2026-12-10-subtitle-cards-clear-bars.md; its 768 rows can't run on this card's base, no F.SetUISize there: that card covers them.)
| roll-lift | drag=off bars=top panel=down | game's spot | BOTTOM UIParent BOTTOM 0 120 |
| roll-lift | drag=off bars=side panel=down | game's spot | BOTTOM UIParent BOTTOM 0 120 |
| roll-lift | drag=off bars=top panel=huge | game's spot | BOTTOM UIParent BOTTOM 0 1100 |
| roll-lift | drag=off bars=side panel=huge | game's spot | BOTTOM UIParent BOTTOM 0 1100 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/rollliftmatrix.lua | pins drag=off bars=top/side panel=down, panel=huge | game's spot | BOTTOM UIParent BOTTOM 0 120 / 0 1100 (lifted onto the screen) | the user, 2026-12-10 |

## Risk
medium: touches every self-placed bottom window, but only where it overlapped the bars or the screen's edge (the sweep: no cell that was clear moved). Not proven offline: the real bars' edges (stance/pet bars' real rects; a Classic Era PetActionBarFrame wider than its buttons would lift more than needed), Quest Talk's own code path (the sweep runs the rule on stand-ins of its spots: it needs a quest window), GetBottom on a hidden Quest Talk card (KeepClear only reads a shown one). The kit test rollspot steps beside, speech, bars measure the rest in game (Forever).
Performance: the rule runs per placing (a window shown, laid out or its holder placed by the game), never per frame: up to 13 named bars plus the stand-ins, a visibility read and four edges each, no tables, strings or closures. Speech's sink floor is worked out in PlaceSpot and read per frame as one number (as SINK_FLOOR was). Roll Vision's Layout (ten times a second during a roll) is unchanged: PlaceRolls only on a new height.
