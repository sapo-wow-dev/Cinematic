# Emote Vision card looks (Visions/EmoteVision.lua, Dev/EmoteFitTest.lua, Dev/EmoteCardChecks.lua)

Kit test: `emotefit`. Offline: `Tools/offline/emotelooks.lua`, the Emote Vision lab (`build.py forever --emote`).

## Open questions
- Q1: do the six new game-art looks (lootgold, lootsilver, recipe, scroll, lootwin, cosmetic) fit in game at text 100% and 150%?
- Q2: how wide and tall does the game draw each card text (heading, name, line) in each look's font, against the offline lab's guess?

## Runs
- qa20d (Forever, 6 new looks): 24 pass, 0 errors; the shots showed 3 defects the checks missed (scroll frame crop, cosmetic name into the crystal, loot window last row on the timer bar). Fixed; checks added for a row on the bar and a name cut at 100%.
- q9dcd (Forever, scroll/lootwin/cosmetic): 7 pass, 5 fail: loot window and cosmetic names cut at 100%, the cosmetic heading over the name at 150%. Fixed (nameSize, name under the heading's height).
- q6d4d (Forever, scroll/lootwin/cosmetic): 12 pass, 0 errors, all 12 shots opened and clean; "thanks you." tight on the cosmetic's lower border at 150%.
- q6936 (Forever, classic parchment lootgold lootwin cosmetic; queue id qc85b): 20 pass, 0 errors. The `texts:` lines gave the game's text sizes. Q2 answered: names and lines in the main font are within -14% to +9% of the offline lab's width and a line is as high as its font (10 -> 10.0, 18 -> 18.3); the narrow button font runs wide in the lab (99 vs 72). Lab changed to match (F.fontFit, F.fontHeight); its 150% loot-toast and cosmetic long-line findings were height errors and are gone. Still lab-only: lootwin's name reads 101 against room 100 (game 96.7, uncut).
- Fix (offline, 2026-12-18, after q6936's shots): at text 150% the art looks' name and line now shrink a point at a time till they fit (ns.EmoteFitText, Visions/EmoteVision.lua): the name to its room, the line to its room and above the art's lower border (style.textBottom, measured from each sheet's pixels: lootgold 60, lootsilver 76, recipe 69, scroll 63, lootwin 83, cosmetic 75). New checks in Dev/EmoteCardChecks.lua: a text on the art's lower border, a line wrapped to 3+ lines, a line under 2 px from the first emote. Lab: loot toast, loot window and cosmetic 150% clean; left: loot window pill can't hold a realm name (7 pt, ends with ...). NOT yet run in game.
- q7d41 (Forever, lootgold scroll lootwin cosmetic; run 5): 16 pass, 0 errors, all 16 shots opened. The three 150% defects are gone: loot toast name whole (19 pt) and line inside the pill; loot window line on one line (17 pt) with a gap above the rows; cosmetic line (15 pt) inside the panel. Scroll unchanged and clean. The texts: lines match the lab's sizes.

## Reevaluation before run 4
- Broke: three runs each found layout defects only after a game run. The offline lab (new) now finds layout problems without the game, but its text widths are calibrated on the button font only (q6d4d: You're welcome 72, Congratulate 61, High five 42) and it has no game text heights, so its name and line findings (realm name cut in lootwin and cosmetic; a long line past the art; lootgold 150% line below the art, which the in-game test passed) cannot be believed yet.
- Unknown: Q2, the game's width and height of each card text per font. Not this run's: whether real realm names reach the card, and a long line in game.
- Covers: the test now logs a `texts:` line per card (width x height, room, font for heading, name, line). Steps classic, parchment, lootgold, lootwin, cosmetic cover the name fonts the looks use and the lootgold 150% case; the log answers Q2 for them and calibrates the lab. It does not answer the realm-name or long-line questions (the test uses one name and line).

## Reevaluation before run 5
- Broke: run q6936's shots showed three 150% defects (loot toast line on the art's border, loot window line wrapped onto the rows, cosmetic line on the border) that its checks passed; the checks had no test for the art's lower border, a wrapped line or a line touching the first emote.
- Unknown: whether the shrink-to-fit (ns.EmoteFitText, textBottom per look) clears all three in the game's real text widths, not only in the offline lab (calibrated within -14%..+9%); and whether the new checks pass on the fixed looks and are quiet on lootsilver, recipe and scroll, which have a textBottom but no shot of the new layout yet. Not this run's: realm names, a long line (the test uses one name and line).
- Covers: steps lootgold, lootwin, cosmetic (the three defects, four cards each, 150% included) plus scroll (a look given a textBottom, unchanged at 100%). The log's texts: lines show the shrunk sizes; the shots show the border, the wrap and the gap to the first emote. lootsilver and recipe stay unrun (same code path, not shown); classic and parchment are unchanged.
