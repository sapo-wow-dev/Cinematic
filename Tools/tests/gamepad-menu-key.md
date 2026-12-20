# Gamepad menu on a key, gamepad UI off: test ledger
Goal: a key that opens the game's gamepad menu (or a wheel built from its parts) with mouse and keyboard.
Code: QoL/MenuWheel.lua ("Gamepad menu look", menuWheelPad), QoL/WheelsPage.lua, Dev/MenuWheelPadTest.lua,
Tools/offline/menuwheelpad.lua; Dev/RadialProbeTest.lua (probe)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game's opener work with the gamepad UI off? | forever | NO: OpenRadial returns unless InputUtil.IsGamepadUIEnabled() | source HoldBindings.lua:206; run 1 confirms |
| Q2 | Do its segments take the mouse? | forever | NO: no mouse scripts, aim is GAMEPAD_STICK_RIGHT only | source GamepadRadial.xml / .lua |
| Q3 | Does GamepadRadial exist, unprotected, gamepad UI off? | forever | YES, not protected, not forbidden | q9221 |
| Q4 | Does Show() from addon code bring it up, with its entries? | forever | YES: whole menu, all entries (shot 094250) | q9221 |
| Q5 | Can ProcessInput fed from the cursor aim it? | forever | YES (the user: the highlight follows) | q9221 |
| Q6 | Do its own picks (character, map, spellbook) open, or block? | forever | open: character, map, spellbook all open | q9221 |
| Q7 | What stays tainted, and do keys / casting / fights block after? | forever | BAD: CharacterFrame tainted (TextStatusBar errors), bar calls blocked in the next fight, SmartNavigation "action failed" lines; /reload clears | q9221 |
| Q8 | Does Show() work in a fight? | forever | YES, it shows; see Q7 | q9221 |
| Q9 | Can its template, atlases and page data be used for our own wheel? | forever | YES: template, atlases, pages, looks the same (shot 094248) | q9221 |
| Q10 | Bags, calendar, clock, friends, tracking by a secure click? | forever | bags, calendar, clock, friends YES; tracking NO (type click) | q9221 |
| Q11 | Built: does our look draw, turn pages with the mouse wheel, aim right? | forever | YES (the user); the header's band covered the top names and the click edge was inside the art: both moved | qd632 |
| Q12 | Does a place's /click work from the wheel's slot (macrotext-p2s1)? | forever | YES: Bags opened | qd632 |
| Q13 | Pages turn and Social opens in a fight, nothing blocked? | forever | YES: page turned and Friends opened with the fight on, 0 blocked (header clear too, shot 105033) | qd632, q4a41 |
| Q14 | Do our icons and names sit where the game's do (icon pull scaled by the icon's fit)? | forever | YES: 0.0000 off on 14 of 16 spots, at most 0.0003 (page 1 place 2); shots 171308 / 171429 | qe3c7 |
| Q15 | Does Chat open the chat box from the wheel? | forever | NO for a bare /s macro (the user: nothing opened). Now /run ChatFrame_OpenChat('') | qe3c7; run 6 |
| Q16 | Do PvP's art and place draw (Crosshair_PVP_128)? PvP is never clicked (it flags you) | forever | YES: 17 of 17 places laid out | qe3c7 |
| Q17 | Does the Talents highlight look like the game's? | forever | YES: grey and the same place (shots 171316 / 171431) | qe3c7 |

## Reevaluation before run 4
- Broke: run 2 assumed Quality of Life was loaded; run 3 assumed one mob would outlive the walk through the prompt.
- Unknown: Social picked while in a fight (Q13); the header's new place on screen.
- Covers: step header (a shot) the header; step fight the pick, and it only ends once Social is up with the fight
  still on, asking again if the mob died. Everything else is proven (qd632) and left out.

Left out on purpose: View Buffs (focuses the gamepad cursor), Minimap Settings (Q10: its menu doesn't open from a
secure click), the LB/RB glyphs and the Emotes / Sit-Stand bar (controller legends; the user: not needed off gamepad).

## Reevaluation before run 5
- Broke: runs 1-4 matched the art from screenshots; the user compared them to the game's: icons and names sat about
  25 px (a fifth) too far in, and Chat, PvP were missing. The game scales the icon's pull (SetIcon's fit).
- Unknown: the exact spots against the game's own wheel (Q14), Chat's /s (Q15), PvP's art (Q16), the highlight (Q17).
- Covers: step layout (Q16 and the macros), pages (spots kept per page, Talents lit, shots), chat (Q15), compare (the
  game's wheel forced up last, the same spots measured over the art's width, verdict at 0.008, shots of each page and
  Talents lit). Bags, header and Social in a fight stay proven (their code did not change).

## Plan tree
Q4-Q7 all clean -> force the game's menu, mouse aim; then need: Q8 (in the run).
Any block or taint that reaches keys/casting -> rebuild: our secure wheel with the game's art (Q9) and secure picks
(micro buttons already proven by the Menu wheel; the rest Q10).
An entry that fails Q10 -> left out of the rebuild, said to the player.

## Answer
Forcing the game's menu is out (Q7). Rebuild: our secure wheel with the game's art; Friends in a fight and the
new entries' picks from our wheel are still untested (the confirm run).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-20 | radialprobe (q9221) | Q3-Q10 (11 pass, 2 fail, 1 skip: the user's keys are not C/P/M) | nothing needed: forcing is out (Q7). Not rerun. |
| 2 | 2026-12-20 | wheelpad (q0aa2) | nothing: stopped, the test's fault | Q11-Q13: Quality of Life was off (loadQoL=false, wheelMenuOn=false), so no Menu wheel; the test now loads it (step 1) |
| 3 | 2026-12-20 | wheelpad (qd632) | Q11, Q12 (6 pass, 1 fail, 0 errors, 4 shots) | Q13's Social in a fight: the mob died first |
| 4 | 2026-12-20 | wheelpad (q4a41) | Q13, the header's place (2 pass, 0 errors, 2 shots) | nothing; all answered |
| 5 | 2026-12-20 | wheelpad (qe3c7) | Q14, Q16, Q17 (8 pass, 0 fail, 1 skip, 3 errors from hiding the game wheel) | Q15: a bare /s opened nothing (the user); the Hide error: no longer hidden from our code (known.lua radial-hide-interact-target-forbidden) |
