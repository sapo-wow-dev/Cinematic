# Mouse Look like a gamepad: test ledger
Goal: with Mouse Look on, the mouse turns the camera and one right click does the right thing (talk, loot, use, attack), as A does on a gamepad; the pointer never sticks (the user, 2026-12-27)
Code: Camera/MouseLook.lua, Camera/ControlsPage.lua (the Mouse tab). Test: Dev/CursorDriverTest.lua steps padjump, padcursor, padeffect, padclick, mlmenu of `/cine debug freelook`; offline Tools/offline/mouselook.lua, controlspage.lua, mouselookclicks.lua, freelookkit.lua. Before it: mouse-aim.md, free-look.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the view jump as Mouse Look starts with the pointer centered, and how far? | forever | YES: 58.8 deg from the left edge (one start) | qbb88 padjump |
| Q2 | Does the turning speed at 0.1 for that frame stop it? | forever | YES: 0.2 deg | qbb88 padjump |
| Q3 | Which frames can catch the pointer in the middle (CineMode off and on)? | forever | NOTHING seen with only Cinematic loaded: the scan found 0, and the pointer was on the world all 90.2 s of play. The scan swallows its own errors, so its 0 alone proves little; the play reading backs it. With other addons or a window: not seen. The user's "stuck on weird things" is NOT explained yet | qbb88 padscan, padclick |
| Q4 | Does an override binding on BUTTON2 run while Mouse Look turns? | forever | YES | qbb88 padclick |
| Q5 | Does the secure macro button target and attack what's pointed at? | forever | YES: target and attack | qbb88 padclick |
| Q6 | Does a state driver switch the right button in a fight, nothing blocked? | forever | YES: 2 switches in the fight, none wrong, 0 blocked. A click made in a fight: not tried | qbb88 padclick |
| Q7 | Does a right click with a job of ours still end the turning? | forever | NO: 0 restarts after both clicks | qbb88 padclick |
| Q8 | Right click on a body: loot through INTERACTMOUSEOVER? | forever | YES: LOOT_OPENED 0.43 s after | qbb88 padclick |
| Q9 | Soft targets with the mouse (the gamepad's aim help)? | forever | YES, settings at 3; the flagged ones can't be written in a fight | rules forever.softtarget.*, softmark.md |
| Q10 | The pointer's height by CursorCenteredYPos? | forever | read YES (0.583); written: checked with the built slider | rule forever.mouselook.centered-mouseover |
| Q11 | Does a right click made IN a fight run the attack button? | forever | YES: attacked, and again in the fight, 0 blocked | qbc3c padclick |
| Q12 | Does the Mouse Look key, as a secure button, give the right button back and take it again in a fight? | forever | YES: TURNORACTION when off, ours when on, mid-fight | qbc3c padclick |
| Q13 | Does the cursor's height and size change live, while turning? | forever | YES, with the turning started again at a new height; size live | q95bd, qa810 padcursor |
| Q14 | Aim help: a right click off an NPC in front of you talks to them? | forever | YES at the player's own range: a shop opened | q95bd padclick |
| Q15 | The four screen effects, in and out with the key? | forever | YES, all four, shots reviewed | q95bd padeffect |
| Q16 | Does the built start hold the view still, your turning speed back after? | forever | YES: 0.2 deg, speed back to 180 | q95bd padcursor |
| Q17 | Does the screen effect stay up with an NPC's window open? (the user: "screen effect breaks when you open a panel with the npc") | forever | YES: the bars all the way in with a shop open and after | qb2a8 padwindow |
| Q18 | Can an addon's cursor picture stay up while turning (SetCursor each frame, or with a cover)? | forever | YES, plain SetCursor each frame, no cover | qb2a8 padicon |
| Q19 | Does the pointer find a nameplate's unit while turning, with SetAllowHoverEventsWithFreeLook on? | forever | NO: never a unit there, switch on or off. Clicks on a plate go by the soft enemy; it was nil with a target held | qb2a8 padplate |
| Q20 | With WithLocked 2 and MatchLocked 0, does the soft enemy go on with a target held, so another mob's plate can be clicked? | forever | YES: a boar picked while a spider was the target; the second plate's click changed target | q7c86 |
| Q21 | Does the built cursor follow the pick: the NPC's picture, a sword? | forever | YES, no flicker (the user: Yes, both). A shopkeeper gave the gear: the ask changed to QuestGlow's, what the game says logged once per picture ("aim help's cursor"), read it in the next saved log | q7c86 |
| Q22 | Does the left button's CLICK on a secure macro button target by the pick? | forever | YES | q7c86 |
| Q23 | After Mouse Look, does a click land where the cursor's tip is? (the user, 2026-12-28: "after using this mode my cursor gets offset, the cursor has to be higher to click where i want"; on things in the world) | forever | NO on the world: 14 right, 16 below the tip, till the size setting is written after the turning ends. On a frame: clean, all six endings (q8ba8) | q92fe, rule forever.mouselook.centered-end-offset |
| Q24 | Does the built cure (FreshCursor: another size for 0.1 s at each end) land clicks on the tip: key off, let go, your own right-drag while let go? And is the game's own centered turning alone enough to cause it (the control)? | forever | The cure: YES, all four ends within 3.3 of the first click. The control: NO, the plain centered turning was not off, so what starts the offset is NOT known; no run has the cure off and on side by side | q5e47 |
| Q25 | With an enemy soft targeted, why does the sword stay up over a friendly NPC? (the user, 2026-12-28, with a picture) No mouseover unit there, or ResetCursor leaving our SetCursor picture up? Which gives the cursor back: ResetCursor, SetCursor(nil) each frame, the NPC's own picture each frame? | forever | The unit is there and our pick lets go: not that. ResetCursor didn't clear it: the player saw the sword till the end, where the arrow was set each frame (the ways were not told apart one by one). Built: the unit's own picture or the arrow, set each frame. Built one: the player saw the sword gone, with the enemy soft targeted as the cursor reached the NPC. An NPC with a picture of their own (speech), a fight: offline only | q3800, qdb25 padfriend |

Built 2026-12-27 (the mock Tools/mouse-gamepad-mock.src.html): Clicks (Off, Left, Gamepad), cursor height and size, aim help, a screen effect; the mark gone (the user: "i just want one cursor").

## Plan tree
Q13 not live -> the slider applies with the turning restarted. Q12 no -> the key stays plain in a fight, the right button ours till it ends, said once. Q14 no -> aim help goes by INTERACTTARGET over a soft target. Q11 no -> the left button attacks in fights.
Q1 jumps + Q2 yes -> the start lowers the speed for one frame. Q1 jumps + Q2 no -> center only once, keep the turning on. Q1 no jump -> nothing.
Q3 ours -> their mouse off while Mouse Look is on. The game's or an addon's -> named; protected ones only out of a fight; the height slider moves the pointer off them.
Q4 + Q5 + Q6 yes -> one right button: attack or interact by itself. Q4 no -> the retry by the turning's own binding answers whether the button works: then right attacks, left interacts.
Q7 no -> no restart after a click, so no jump there. Yes -> keep the restart, with Q2's fix.
Q8 no -> loot stays on the left button.

Q25 no mouseover unit at the click -> go by what the log shows there (the world cursor's type). A unit, our pick let go, still a sword -> the way that showed none. A unit and no sword at the click -> the picture was the game's own or the cursor was just off the NPC: read the changes before the click.

Not covered: an NPC and an object by right click (the same binding as Q8, proven on the left button: q5643, qd095), a dungeon or PvP match, retail (the user brings it up).

Q23 clean with sticky off -> hold it at 0 with the other cursor settings. Clean only with the centering put back later -> put it back a moment after the turning ends. Both off, the let-go too -> the game's own centering leaves it: end by a start and stop with centering 0. Off only after the height moved -> write the height with the next start, not while let go. All clean -> not these: a right click in the mode, a fight, and aim help's picture come next.
The user, 2026-12-28: it was off on things in the WORLD, not on buttons. q92fe (padoffsetbig) clean too -> next is what the game picks under the tip on a mob, an NPC and a body (the mouseover at the head's and the feet's edge, before and after Mouse Look, Large and in a fight), as the click's own place is then right and the pick is what's off.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | qbb88, Forever 71619, warlock 16, only Cinematic loaded: padjump, padscan, padclick. 6 PASS, 0 errors | Q1, Q2, Q4-Q8 | Q3: the sticking did not happen in the run. A right click made in a fight: the asks had none. Both go in the built feature's run |
| 2 | 2026-12-27 | qbc3c, Forever 71619, paladin 10: mlmenu, mlkey, mlwindow, padcursor, padeffect, padclick. 41 PASS, 13 FAIL, 0 errors | Q11, Q12; the tab as shown, three shots | Q13, Q15, Q16: the test turned CineMode off and this player's cameras are held to it (Allow outside CineMode off), so Mouse Look refused to start: the test's fault. Every step now stops if it doesn't come on. Q14: our range |
| 3 | 2026-12-27 | q95bd, the same character: mlmenu, padcursor, padeffect, padclick. 40 PASS, 1 FAIL, 0 errors | Q14-Q16, the cursor's size | Q13's height: only the player's eyes can read the drawn cursor, and the build relied on it moving live |
| 4 | 2026-12-27 | qa810, the same character: padcursor. 6 PASS, 0 errors | Q13 | nothing open on Forever |
| 5 | 2026-12-27 | qb2a8, the same character: padwindow, padicon, padplate. 5 PASS, 2 FAIL (both the plate's), 0 errors | Q17-Q19 | Q20-Q22: raised by Q19's no |
| 6 | 2026-12-27 | q7c86, the same character: padplate. 5 PASS, 0 errors | Q20-Q22 | In a fight: the left click's change of target, the cursor (not tried) |
| 7 | 2026-12-28 | q8ba8, Forever 71619, druid 43, Tanaris: padoffset. 6 PASS, 0 errors | Q23 at Normal, on a frame | Large, the world: knowable before, the saved log had the user's own session with Large on; it was not read first |
| 8 | 2026-12-28 | q92fe, Forever, Hillsbrad: padoffsetbig. 3 PASS, 3 FAIL (the bug itself), 0 errors | Q23 | Q24: the cure is built from it |
| 9 | 2026-12-28 | q5e47, Forever: padoffsetfix. 5 PASS, 1 FAIL (the control, a wrong prediction), 0 errors | Q24 | What starts the offset (the sword picture by SetCursor, a right click, a size written while turning); in a fight: not tried |
| 10 | 2026-12-28 | q3800, Forever, The Hinterlands, druid 44: padfriend. 2 PASS, 1 SKIP, 0 errors | Q25's cause | The built fix; the test's own questions came after the ways, so nobody could tell them apart: the step now takes a left or right click as you see it |
| 11 | 2026-12-28 | qdb25, the same character: padfriend. 3 PASS, 0 errors | Q25 | nothing for the report |

## Plan for Q18, Q19
Q18 yes -> the cursor shows what a right click would do by aim help (sword, speech, loot). A cover needed: only if Q19's third way still finds units. No -> no cursor change; ask the user before any other mark (they want one cursor).
Q19 yes -> the switch on with Mouse Look and centered, the player's back after; then watch what else catches the pointer. No -> clicks on a plate go by aim help's soft enemy, before the target you have.

## Reevaluation before run 4
- Broke: that the drawn cursor follows CursorCenteredYPos as GetCursorPosition does.
- Unknown: whether a restart of the turning moves the drawn cursor (built), or only the key off and on, or neither (then the height row can't work live and goes).
- Covers: padcursor asks for all three in one watch: two live changes, then the key off and on. Nothing else is open on Forever; dungeons, PvP and retail stay untested (the user brings them up).
