# Soft target set to 0 reads back 1: test ledger
Goal: say why soft targeting written 0 reads back 1 (the user, 2026-12-05), and whether Cinematic has any part in it
Code: Dev/SoftTargetTest.lua (softtarget: gamepad UI on; softtargetkbm: off). Cinematic writers checked: Camera/ShoulderCam.lua (aim.soft), Visions/QuestGlow.lua, Camera/MultiQuestFix.lua, Camera/Camera.lua (fishing reel)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game itself set soft targeting while the gamepad UI is on? | forever | YES (code): Blizzard_Gamepad/Core.lua SetupCVarsForInputMode sets TEMP values on gamepad init (SoftTargetEnemy 1, Friend 0, Interact 1, + arcs, ranges, icons), RemoveTempCVar on leaving; Blizzard_GamepadTargeting/TargetLogic.lua:99 sets Interact's temp again (0 in a fight with an enemy target, else 1) on every target change and fight start / end. Both [loads] on Forever | game source export |
| Q2 | With a temp value on, does SetCVar(x, "0") read back 0? | forever | NO: Enemy and Interact written 0 read 1 at once and 1 s later; the write goes through (CVAR_UPDATE, console echo) but the temp value shows. Rule forever.gamepad.softtarget-temp | run 1 (qde0c) |
| Q3 | Gamepad UI off: does a written 0 stay 0? | forever | YES: all three 0 at once and 1 s later, and at the end of 20 s | run 2 (q56ce) |
| Q4 | Does Cinematic write any of the three while standing still? | forever | NO, either way: 0 writes in 20 s standing still, nothing held, saved or kept by Shoulder Cam. Not covered: Quest glow, fishing, Shoulder Cam's glide when they trigger | run 1 (qde0c), run 2 (q56ce) |
| Q5 | Where did the Interact 3 the user saw come from? A written 3 over a temp value: shown or hidden? | forever | A written 3 is hidden with the UI on (reads 1) and shows with it off (reads 3). Who wrote the 3 the user saw: NOT KNOWN (no writer seen in either 20 s watch) | runs 1, 2 |
| Q6 | Is the 0 the player wrote kept under the temp value, so it comes back when the gamepad UI goes off? | forever | PARTLY: after the switch Interact (account-stored) read 0, Enemy (character-stored) read 1, its default. Why they differ: NOT KNOWN | run 2 (q56ce) fields line |
| Q7 | Does the game take an addon's temporary value on SoftTargetIconGameObject, keep it, and give its own back (Hide object icons with the gamepad UI on)? | forever | YES: 0 at once and 5 s later, the game's 1 back after, the stored value unchanged | run 3 (q1fb5) |
| Q8 | With the gamepad UI on, does holding the quest glow's settings leave the player's own alone in the real game? | forever | YES: none of the gamepad UI's saved or changed, taken and let go out of a fight | run 3 (q1fb5) |

## Plan tree (step 3)
Q2 NO + Q4 none -> not Cinematic: the game's gamepad UI holds soft targeting while it's on. Answer the player: untick Enable Gamepad UI, or live with its values; a /console 0 can't win over it. Engine rule forever.gamepad.softtarget-temp added.
Q2 YES -> the temp doesn't hide a write; then the revert came from a write: Q4's caller lines name it.
Q4 Cinematic -> its caller file:line names the part; fix there (with the user's OK).
Q6: softtargetkbm runs right after softtarget; its first fields line (before its own write) shows what the gamepad UI left: 0 = yours kept under the temp.
Q7 refused -> Hide object icons does nothing there (tried once, logged): hide the plate icon itself, as the glow does. Q7 YES -> done.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-05 | testqueue qde0c: /cine debug softtarget (gamepad UI on) | Q1 (code), Q2 NO, Q4 none with the pad UI on | Q3, Q5, Q6: softtargetkbm (q56ce) needs the gamepad UI off, still queued |
| 2 | 2026-12-05 | testqueue q56ce: /cine debug softtargetkbm (gamepad UI off) | Q3 YES, Q4 none, Q5 3 shows with UI off, Q6 partly | why Enemy's 0 didn't survive the switch; who wrote the earlier 3: no writer while watched |
| 3 | 2026-12-12 | testqueue q1fb5: /cine debug softtarget held | Q7, Q8 YES, 6 PASS, 0 errors, 0 blocked | In a fight, and the icons on a real object: not looked at |
