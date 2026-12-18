# Post-mortem: Emote vision card redesign
Date: 2026-12-18. Runs: 5 (budget 3; the register above lists 4: q6d4d, 12 pass, is in the queue under this session but not in it, not known why), 0 wasted. Ledger: Tools/tests/emote-card-redesign.md

## Runs (from the queue's history)
  run 1 qa20d emotefit lootgold lootsilver recipe scroll lootwin cosmetic | why first | answers: Do the six new game-art emote looks (loot toast, item received, recipe, scroll, loot window, cosmetic) lay out without errors, with every emote button inside the card and not covering another, at text 100% and 150%, with 3 short and 6 long emotes; shots show where the art, face and text land | forever DONE pass=24 fail=0 skip=0
  run 2 q9dcd emotefit scroll lootwin cosmetic | why missed-state | answers: Do the scroll's frame show round the face, does the cosmetic name stay off the crystal, do the loot window rows clear the timer bar and the name fit its pill at 100%; are the new checks green | forever DONE pass=7 fail=5 skip=0
  run 3 q6936 emotefit classic parchment lootgold lootwin cosmetic | why new-question | answers: Q2: the game's width and height of each card text per look, to calibrate the offline Emote Vision lab | forever DONE pass=20 fail=0 skip=0
  run 4 q7d41 emotefit lootgold scroll lootwin cosmetic | why missed-state | answers: whether the three 150% defects (loot toast line on the border, loot window line wrapped onto the rows, cosmetic line on the border) are gone in the game's real text widths | forever DONE pass=16 fail=0 skip=0

## What went wrong
- Run 1 (qa20d): 24 pass, but the shots held three defects the checks passed (the scroll's face frame cropped wrong, the cosmetic name into the right crystal, the loot window's last row on the timer bar). The checks only knew buttons and text boxes, not the art.
- Run 2 (q9dcd): 5 fail, all real: loot window and cosmetic names cut at 100%, the cosmetic heading over the name at 150%. Found by checks added after run 1, so needed, but a name as long as the test's worst one ("Someone Longername") could have been measured offline against each look's room before run 1.
- q6d4d (12 pass): verified run 2's fixes; its shots showed 150% line tight on borders that no check covered.
- Run 3 (q6936): a new question, not a miss: the game's real text widths and heights, to calibrate the offline lab. Needed once the lab existed; its shots then showed three 150% defects (loot toast line on the art's border, loot window line wrapped onto the rows, cosmetic line on the border) that all 20 verdicts passed.
- Run 4 (q7d41): verified the fix, 16 pass, all 16 shots clean.
- Common cause: the game-art looks have a border inside the art, and the checks asked only "inside the art's box". The border rows are in the art's pixels (found by reading them, which took minutes); I did that only after the shots showed it. Also my first lab used a guessed width factor (0.76 on everything) that would have hidden real name cuts; the game's own `texts:` numbers showed it wrong (names within -14%..+9% with no factor).

## What would have caught it before the run
- The offline Emote Vision lab (built after run 2) with the art's real pixels: it shows each card and its findings without the game. Had it existed before run 1, runs 1 and 2 would each have found most of what they found.
- Reading each sheet's pixel rows for the art's inner border before writing the looks (the textBottom numbers), instead of copying a box from the mock-up.
- A check, from the first game-art look, that every text stays inside the art's inner area, not only its box; and logging each text's width, height, room and font in the first run (the `texts:` line) so the lab is calibrated from run 1, not run 3.

## Changes made because of it
- Dev/EmoteCardChecks.lua:65 `ArtChecks` (shared by the in-game test and the lab): a text on the art's lower border (:107), a line of three lines or more (:113), a line under 2 px from the first emote (:117); and :198 the `texts:` line per card (width, height, room, font), so the next run calibrates the lab.
- Visions/EmoteVision.lua:786 `ns.EmoteFitText`, called at :1998 and :2007, with `textBottom` per look read from each sheet's pixels: the 150% defects are fixed in the look, not only detected.
- Tools/style-lab/emote_dump.lua and build.py `--emote` (the Emote Vision lab, README section): every look in seven cases with the in-game checks; `F.fontFit` and `F.fontHeight` (frames.lua:79, :231) calibrated from run q6936's `texts:` lines, off for every other lab. Baselines Tools/style-lab/emote-baseline-<client>.txt.
- Memory note emote-vision-lab.md: any card look change goes through the lab before a game run.
- Not changed, and why: a queue rule forcing the lab before an emotefit run needs a hook in testqueue.py; not built, the memory note says it.

## Runs 6 to 8 (the Classic restyle: rounded corners, a tray, rounded buttons)
- Run 6 (q2d9e): all checks passed, but the shots showed the new Classic flat, its edges dim and thin. The checks measured place and size only, and the lab drew a bolder line than the game, so neither could see it. Needed: a lab that draws the game's edge art as the game does, and a measure of how visible a line is.
- Run 7 (q6afe): after the lab was rebuilt (edge ink measure) and the border switched to the game's gold dialog edge, 4 pass; the shots showed a clear frame but square stud corners (the art's own corners), so "rounded" was half met. The lab could not have shown it: its stand-in was the game's edge, which has studs.
- Run 8 (q0bd0): the addon's round art (ns.RoundBox) for panel, tray and buttons: 4 pass, all shots clean, round corners and a bright line.
- Common cause: I judged "rounded" and "visible" from checks that did not measure them. Each was found only by opening the shots.
- Changes: the lab draws game edge art per pixel and has an edge-ink finding (dim line); Dev/EmoteCardChecks.lua Shape (square corners, hanging emotes, touching the tray edge) now reads the round art too (frame.emoteRound); ns.EmoteRounded in Visions/EmoteVision.lua; the lab draws a "round" item for it.
- Not changed: the lab's round box is a stand-in, so the real art is only checked in the game.

## Runs 9 to 18 (the other eleven looks restyled, then zoomed review and the user's notes)
- Run 9 passed 44 of 44 at a 1x review and still missed overlaps the user saw (text on a vine ornament, a face on a roller, text on art borders). Runs 13 to 16 opened every shot zoomed and found them: the loot window's row word at 150% (fixed), the cosmetic face on the left roller, the scroll text on the vine. Run 14 failed 15 of 30 because a wrap change was queued without running every art look (names wrapped at their full 150% size).
- Runs 17 and 18 (the user's ten lab notes): placing icons and text from measured sheet slots passed; the zoomed review found "Someone Longername-Ta..." cut at 150% on four art looks, which the check only noted. Run 18 confirmed the fix.
- Common cause: judged at 1x and from guessed art constants, and the shared checks compared text with the card, not with each art's own slots (the toast name sat on the slot's top border and passed).
- Changes: the cut-name check now fails on the art looks at every size; every shot is read zoomed; the lab has a note box per card (Tools/style-lab/emote_template.html) so the user's findings come back as a list instead of screenshots.
- Not changed: a check comparing text with each art look's own slots (offered, not taken up); Retail was not run in the game.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: missed-state
