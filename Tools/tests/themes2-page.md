# Themes 2.0 dev page: test ledger
Goal: a dev-only page to try each new theme (the game's frame, a crest behind your portrait) on your own player frame.
Code: Dev/ThemesTwo.lua, Dev/ThemesTwoHonor.lua (Honor: player, target, pet and party frames of its own), Dev/ThemesTwoTest.lua, Tools/offline/themestwo.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can an addon draw the Glues\CREDITS crests in play? | both | YES | q427f, board shots |
| Q2 | Do the UNITPOWERBARALT, ExtraButton, Runecarving and UIUnitFrameBoss2x files draw by path? | both | YES, all of them | q427f, board shots |
| Q3 | Does BACKGROUND -8..-2 on PlayerFrameContainer sit behind the portrait and ring? | both | YES (its XML has them at BACKGROUND 1 and 2) | q427f, frame shots |
| Q4 | Are the crests centered on the portrait and big enough at 100%? | both | YES | q427f, frame shots |
| Q5 | Does the name strip need the dark panel, and does it fit? | both | Fits; nothing of the crest through it | q427f, frame shots |
| Q6 | Does the page open, pick, tune, reset and clear on the real frame? | both | YES | q30d7 |
| Q7 | Does the picked theme come back after a /reload? | both | open: offline only (PLAYER_LOGIN) | seen by the user, no step |
| Q8 | Honor: does your frame look like honor-1.png, bars from the laurel's end, the ring over the rim, the game's icons over it all? | both | YES: laurel, band, rim, face, level, rest icon on top. (The fill's ends are rounder on Forever, squarer on retail: each client's own art) | q5469 shots |
| Q9 | Is the bar fill (atlas ...Bar-Health-Status) plain gray on both, so red and blue come out right? | both | YES, all three tried are | q5469, "fills" shot |
| Q10 | At 10% health, is what's left still seen beside the laurel? | both | YES | q5469 shots |
| Q11 | Does None give the game's frame, its look and click area back? | both | YES | q5469 shot, qcbb5 |
| Q12 | Does Honor's small frame fit its tile, and does the Dev list's line open the page? | both | YES | q5469 |
| Q13 | Honor's target, pet and party: do they look like honor-screen-2.png, the face over the steel ring's gray glass, bars from the ring? | both | Layout YES. The ring's and rim's thin lines broke up into dots, dark dashes under the band: fixed (Q18) | qcbb5, q22f4 shots |
| Q14 | Red, green and gray bands: right for the target, and told apart? | both | Told apart: YES; you as target: green. Red and gray on a real mob: offline only | qcbb5 |
| Q15 | On the game's real three frames: is all of the game's look see-through, its icons, buffs and debuffs clear of ours? | forever | Target and pet: YES. Party: open, both clients use raid-style party frames, which Honor leaves alone | qcbb5 |
| Q16 | None: are the game's three frames and their click areas back? | forever | Target and pet: YES | qcbb5 |
| Q17 | The same on retail's real target frame? | retail | left open, the user's call: Forever is enough for now. Forever: YES | q22f4 |
| Q18 | Do shifted copies make the lines whole, on your frame too? | forever | YES: ring, rim and band are whole on all four frames, enlarged 4 times | q22f4 shots |
| Q19 | Steel on action bar 1: does it look like honor-bar.png, corners round, lines whole, clear of the XP line and menu buttons? | forever | YES. Its lower edge runs 3 points off the screen, as the game's own border does (the bar sits 2 points up) | q0e6c shots |
| Q20 | Are the game's border, dividers, griffins and button frames gone, and back on None? | forever | YES | q0e6c shots |
| Q21 | Does a held button look right (the game's own pressed frame shows then)? | forever | YES: the game's gold frame, clean over the red rim | q0e6c shot |
| Q22 | Could it get a button blocked in a fight? | forever | No sign of it: our panel isn't the bar's child, and no field of the bar or its 12 buttons was touched. No real fight yet | q0e6c |

## Plan tree
Q19 off -> STEEL_SCALE, BUTTON_RIM. Q21 the bronze frame shows -> a pressed look of ours. Q22 a field touched -> what touched it goes.
Q1/Q2 yes -> build the page with that theme. No -> the theme is off the list on that client (falls back to the game's plain frame).
Q3 no -> a frame of ours one level under PlayerFrameContainer. Q4, Q5 -> numbers in ThemesTwo.lua, from the shots.
Q8 off -> its numbers at the top of ThemesTwoHonor.lua, from the shots. Q9 no -> the other of the three fills that is gray there. Q11 no -> what the game set back is held by a hook, as UnitStyle's SetClear does.

Q13 off -> the numbers in SPECS, from the shots. Q15 a game part seen -> its name into PARTS. Q16 no -> Aside or insets.

Not in Honor yet, on purpose: focus, target of target, party pets, the red glow of a target attacking you, heals coming and shields on the health bar, damage numbers on the portrait, monk/evoker extra bars (retail).

## Reevaluation before run 4
- Broke: nothing; the session's runs 1 to 3 checked the crests, the page and Honor's art. This is a new build (Honor's player frame), its first run.
- Unknown: Q8 to Q12, and the Dev list's lines, never seen in game.
- Covers: step honor answers Q8 to Q11 (shots plus checks), step page Q12 and the Dev list. Not covered: the bars moving in a real fight (secret values into a StatusBar are proven by rule forever.secret-health.drives-visuals), a vehicle.

## Reevaluation before run 7
- Broke: nothing in runs 4 to 6: each checked a new build, and the broken lines only showed in game. This is the next build (action bar 1), its first run.
- Unknown: Q19 to Q22. Also a real fight, a vehicle's bar, a bar with several rows or standing up, icon sizes other than 100%, bar art hidden in Edit Mode.
- Covers: step bar answers Q19 to Q21 by its shots, Q22 by the fields of the bar and its buttons before and after. Not covered: a real fight and the other Edit Mode layouts (the panel follows the bar's own box, and the art's length is worked out again on a new size).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q427f) | 2026-12-26 | themestwo | Q1 to Q5 | Q6: the page wasn't built yet (the user's order: art first). Its one FAIL was the test's: the frame art's alpha is secret |
| 2 (q30d7) | 2026-12-26 | themestwo (page) | Q6 | Its 4 FAILs were one real bug: the page kept its height from before the sliders showed, so they sat 22 px past its bottom (still seen at this window size). Fixed after the run (FitContentHeight on a pick), not run in game again |
| 3 (q5469) | 2026-12-26 | themestwo honor page, both clients | Q8 to Q10, Q12, Q11 but the click area | Its 2 FAILs per client were the test's: it compared the alpha of the game's two boxes, which couldn't be read as a plain number. The click area was in the same check: goes along with the next build's run |
| 4 (session's 5, qcbb5) | 2026-12-26 | themestwo honor others editmode, both clients | Q11, Q14, Q15 and Q16 for target and pet on Forever | Q13: thin lines broken up. Party's real frame: raid-style on both. Retail: Edit Mode showed none of the three (the step should have asked for a target first) |
| 5 (session's 6, q22f4) | 2026-12-26 | themestwo honor others target, forever (retail's half taken off, the user: no need for each client every time) | Q13, Q18; 10 pass, 0 fail, no errors | Not covered: a real party frame (needs raid-style party frames off and a group), retail's pet, a fight |
| 6 (session's 7, q0e6c) | 2026-12-26 | themestwo bar, forever | Q19 to Q22; 5 pass, no errors | Its one FAIL was the test's: it wanted the lower edge on the screen, where the game's own isn't. Not covered: a fight, several rows, a standing bar, retail |
