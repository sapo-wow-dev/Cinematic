# Mouse aim (a gamepad-style mode with the mouse): test ledger
Goal: while Mouse Look turns the camera, point at things and click to talk, use, loot and attack, as the gamepad UI does (the user, 2026-12-22)
Code: Camera/MouseLook.lua (Mouse Look, exists). Test: Dev/CursorDriverTest.lua steps aimhover, aimclick, aimfight of `/cine debug freelook`

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Mouselook stays on from our key, out of a fight and in one? | forever | YES | free-look.md Q1, Q2 |
| Q2 | Can a button's job while turning be set? | forever | out of a fight yes; in one blocked | free-look.md Q3 |
| Q3 | How does the gamepad do it? | forever | code: a priority list, C_PlayerInteractionManager.InteractUnit("softinteract"/"target"), then attack target, mouseover, softenemy (Blizzard_GamepadActionBars/MainActionBarFrame.lua:195-319); hover under free look switched with C_GamePad.SetAllowHoverEventsWithFreeLook (FrameControlsManager.lua:900). InteractUnit is restricted: an addon can't call it; the game's bindings INTERACTMOUSEOVER / INTERACTTARGET do (Bindings_Camelot.xml:1135) | game source |
| Q4 | While turning, is there a mouseover unit, and where is its point? | forever | YES with CursorFreelookCentering 1: the point is CursorCenteredYPos (middle across, 58% up), mouseover and tooltip there, the hover call not needed. At 0: no mouseover in 4 windows | q6714 log and shots |
| Q5 | Does a left click bound to INTERACTMOUSEOVER talk, use an object, loot? | forever | open: no click was made out of a fight (no friendly NPC or mailbox where the run was) | aimclick, aimloot |
| Q6 | Does a right click bound to INTERACTTARGET use the soft interact? Does Mouse Look go on? | forever | open: no click made | aimclick |
| Q7 | Objects: is there a tooltip for what's pointed at? | forever | open | aimclick |
| Q8 | In a fight: do the overrides set beforehand still work, anything blocked? | forever | LIKELY yes: two left clicks each followed by PLAYER_ENTER_COMBAT within 0.15 s, nothing blocked. Switching to another enemy by clicking: open | q6714 aimfight; aimloot "swap" |
| Q9 | Do we need a dot of our own? | forever | NO: centered, the game draws its own pointer there, changing over an enemy (sword) | q6714 shots |
| Q10 | Retail | retail | not probed | |

## Plan tree
Q4 a point exists -> a small dot there; no point anywhere -> fall back to the soft targets (softmark.md): mark what the soft target picks, click acts on it.
Q5/Q6 yes -> Mouse Look gets two boxes: left click uses what you point at, right click uses the soft pick. Set out of a fight, kept through it (Q8).
Q5 no -> only INTERACTTARGET on the soft pick.
Q8 attack no -> fights keep the game's buttons; the overrides can't be changed in a fight, so both ways must be decided before it.

## Reevaluation before run 4
(The session's runs 1 and 2 were softmark.md's; this is the second for this feature.)
- Broke: that fixed 12 s windows would get clicks. The run was in the wild, with no friendly NPC or mailbox, and no click was made; aimclick's PASS only said the buttons were set.
- Unknown: a left click on an NPC, a mailbox, a corpse; a right click on the soft interact; switching enemies by a click; whether Mouse Look goes on after each.
- Covers: aimclick (town: NPC, mailbox, soft right click) and aimloot (corpse, switching). Each click is asked only once the thing is under the pointer, 60 s to get there, and passes only if something opened or changed. Retail is not covered.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-22 | q6714, Forever 71542: aimhover, aimclick, aimfight | Q4, Q9, Q8 in part | Q5-Q7: no click made (test-bug: timed windows, no check of what was pointed at) |
| 2 | 2026-12-22 | qd095, Forever 71542: aimclick, aimloot | Q5 in part: a left click targeted a friendly NPC and opened a mailbox (MAIL_SHOW) | Q6 never ready (no soft pick with nothing pointed at); corpse and swap skipped (60 s is no time to travel from town to mobs); a talking NPC not clicked. The "object" ready read a fading tooltip, and the mail may have opened by the binding's fallback to the soft pick (softinteract Mailbox, no mouseover) |

Built 2026-12-22 (the user: "Build it"): the box Left-click what you point at (mouseLookClick, off) in Camera/MouseLook.lua; offline Tools/offline/mouselook.lua. Confirm run: steps mlmenu, mlclick, mlloot of `/cine debug freelook`.

| 3 | 2026-12-22 | q5643, Forever: mlmenu, mlclick, mlloot | The built box: page clear (shot), pointer setting on and back, left click opened a vendor and looted a body | Switching enemies: the click started an attack and the target did not change, but what was pointed at as you clicked was not logged (test-bug) |

| 4 | 2026-12-22 | qa058, Forever: mlloot swap | A left click on a second enemy (mouseover Forest Spider, target Kobold Tunneler) started the attack and did NOT change the target | Why (range, or InteractUnit never picks a new enemy and the binding falls to the current target): not known. A live enemy clicked with no target: not tried. The game's own right click there: not tried |

## Changed 2026-12-22 (the user: "Yes, try it")
BUTTON1 while turning is now TURNORACTION (the right button's action), not INTERACTMOUSEOVER. No fallback to the soft pick any more. Talk and loot lost their proof with the change.

## Reevaluation before run 7
(Runs of the session, softmark.md's two included: six so far.)
- Broke: that "interact with mouseover" covers attacking and switching enemies. It kept the old target (qa058).
- Unknown: with TURNORACTION: switching to a far and a close enemy by clicking; whether Mouse Look goes on after the click (the game ends it as the button comes up); loot; talk. A click with no target is implied by a switch passing. Retail: not probed.
- Covers: mlloot (far switch, close switch, body, each with the distance logged) and mlclick (talk). Each has a Ready button with no time limit and can be skipped.

## Run 5 (session run 7): q9ca8, Forever 71619, cut off by a reload
Far switch, TURNORACTION: several clicks. The one with the pointer on a Cow (11-28 yd, Stonetusk Boar targeted) was followed by no PLAYER_TARGET_CHANGED. The step SKIPped itself because the last click was on nothing (test-bug, fixed: the first click on the thing is judged, each line timed). Close switch, body, talk: not reached. No errors. Why the reload: not known.

## Run 6 (session run 8): q435a, Forever 71619
TURNORACTION on BUTTON1 did nothing: clicks with the pointer on a second enemy (far and close), a body and a vendor were followed by no PLAYER_TARGET_CHANGED, loot or gossip event. Mouse Look stayed on. No errors. Put back to INTERACTMOUSEOVER the same day. Why it does nothing there: not known.

## Built 2026-12-23 (the user: "Add Shift + click")
SHIFT-BUTTON1 while turning is TARGETMOUSEOVER (Bindings_Camelot.xml:1161). Step mltarget asks one Shift + left click; only if it fails, a middle click with the same action, to tell a Shift binding not taken from an action that does nothing. In a fight: not asked (overrides set beforehand worked there, q6714).

## Run 7 (session run 9): qc24b, Forever 71619: PASS
One Shift + left click with Willie targeted and the pointer on Passiv (11-28 yd) gave PLAYER_TARGET_CHANGED to Passiv; Mouse Look still turning. No errors. Out of a fight; in one, not tried with this binding. Q8's switching: answered by SHIFT-BUTTON1 = TARGETMOUSEOVER. The middle-click fallback was not needed.

## What the build can go on
Left click = INTERACTMOUSEOVER covers both: what you point at, else the game's soft pick (the binding's fallback, Bindings_Camelot.xml:1135), so a right-click override isn't needed and right click keeps its job. To confirm in the built feature's run: talk, loot, switch target.

## Built 2026-12-23 (the user: "Build all of it")
Three things, in Camera/MouseLook.lua: the left button does nothing while Mouse Look is on with the click box off (its own job walks you: the user's report); "Mark what you point at" (mouseLookMark, off): a mark by the pointer on a unit that isn't your target, a body or an object; the Mouse tab redrawn (mock Tools/mouse-page-mock.html). Offline: Tools/offline/mouselook.lua, freelookkit.lua; Menu Lab clean.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q11 | Does a held left click walk you, box off and on? | forever | NO, both (speed 0.0): the CLICK binding holds | qfe6c mlstill |
| Q12 | Does C_TooltipInfo.GetWorldCursor name a mailbox or herb under the centered pointer, with an event? | forever | YES, a mailbox: type 4, one line, no unit | qfe6c object, shot |
| Q13 | Does it clear as you look away? | forever | YES, data nil; the mark goes 0.22 s after it | qfe6c log |
| Q14 | Readable in a fight? | forever | YES: mark "enemy" on a second mob, red ring in the shot | qfe6c fight |
| Q15 | Does a quest object's data carry quest lines? | forever | open (skipped: none there) | mlmark quest |

Run 8 (session run 10): qfe6c, Forever 71619, Tanaris: 20 PASS, 2 FAIL, 1 SKIP, no errors. Both FAILs the test's: the verdict was read after the shot (~3 s later); the line logged before it and the shots show the right mark (your target: none; the fight: enemy). Fixed: judged on the logged reading. A target's mark was not judged in a PASS, so `target` and `fight` stay unproven, with `quest`.

Not covered: a dungeon or PvP match (a secret answer shows no mark), retail.

## Reevaluation before run 10
- Broke: that the earlier clicks runs covered the left button: they ran with its box on, so nobody saw that with the box off (the user's saved setting) the game's own job walks you. Runs 1-9 also asked nothing about objects under the pointer.
- Unknown: does a held left click walk you with the box off (Q11a), and on (Q11b)? Does the CLICK binding on a button of ours take? Does C_TooltipInfo.GetWorldCursor name an object under the centered pointer, with WORLD_CURSOR_TOOLTIP_UPDATE (Q12)? Does it clear on looking away (Q13)? Is it all readable in a fight (Q14)? Does a quest object carry quest lines (Q15)? Does the redrawn tab lay out clear, and does a row's click turn its switch? Where does the mark sit beside the game's pointer (the shots)?
- Covers: mlstill: Q11a, Q11b and the binding. mlmark: enemy, target, body, fight (Q14), friend, object (Q12, Q13, each logged with the data and the event count), quest (Q15); each with a shot. mlmenu: the tab and the row click. Not covered: a dungeon or PvP match (a secret answer shows no mark, safe either way), retail.
