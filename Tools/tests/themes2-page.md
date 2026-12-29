# Themes 2.0 dev page: test ledger
Goal: a dev-only page to try each new theme (the game's frame, a crest behind your portrait) on your own player frame.
Code: Dev/ThemesTwo.lua, Dev/ThemesTwoHonor.lua (Honor: unit frames of its own, action bar 1), Dev/ThemesTwoPanels.lua (Honor: the game's other borders in steel), Dev/ThemesTwoWarrior.lua (Warrior: your own frame), Dev/ThemesTwoTest.lua, Tools/offline/themestwo.lua

## Parked 2026-12-26
Honor is built on the dev page and stays there; the live themes are unchanged. No next theme is picked.
- Liked: Honor (the game's own frame in steel), the old Death Knight frame (PLAYERFRAME/UI-PlayerFrame-Deathknight).
- Turned down: frames put together from art painted for other things (Old God, Dragon and Moonlit Glade pictures: "silly").
- To pick it up: start from a whole unit frame Blizzard painted. First show the ones there are, untouched; the user picks one; then small variations of it.
- Open: the feeling a theme should give (the user's own words, two or three screenshots they love). AI art was talked about, nothing decided.
- Before Honor can ship: a real fight, a group, a druid, quests in the tracker, retail; the party portrait's debuff ring back.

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
| Q23 | Your frame rebuilt on the game's own, gray and tinted (honor-guide.png, A): one piece, same place and size, band and bars in its boxes, lines whole? | forever | YES, exactly on the game's. The bars were thinner than the game's in their boxes (the fill's empty edge): made its size after the run, open | q601d shots |
| Q24 | Does SetIsFrameBuffer fade it as one picture, nothing cut off or blurred? | forever | NO: bars stay solid, the rest still fades piece by piece; off again it broke the world's drawing (rule forever.frame.framebuffer-bars-dont-fade) | q601d shots, the user's picture |
| Q25 | The game's frame with a third bar (druid): are its boxes where ours are? | forever | YES | q601d shot |
| Q26 | With the overlaps cut away (leaves by a mask, a bar's ground only where it's empty, one band): an even fade, nothing left at 0, the leaves cut clean at the ring? | forever | YES, all of it | q4162 shots |
| Q27 | Bars cut by the game's own mask (not a clipping frame): full color when solid, filling their boxes, still fading? | forever | YES, all (health 196,33,39 again) | q1770 shots |
| Q28 | Target, pet and party rebuilt on the game's own frames in steel: same shape as the game's beside them, the band in the name's cell, bars and level circle in place, an even half fade? | forever | Shape and party: YES. NO: the target's band lay a row low (its cell measured from the frame, hung on the picture); the pet's fill is green, not gray, so dark brown when tinted; the ring showed through the level circle at half fade; short names cut for a role icon that isn't there. All fixed, then YES, all of it | q1770, then q8349 shots |
| Q29 | Does an elite's dragon and a small mob's frame come along in steel? | forever | Dragon: YES. A small mob's picture is smaller than the bars Forever's code gives it: the full frame there now, without power: YES, bars in their boxes | q1770, then q8349 shots |
| Q30 | The real target, pet and party frames: ours exactly on the game's, and back on None? | forever | YES, all three (Edit Mode showed the real party frames too) but Q28's faults | q1770 shots |
| Q31 | A level circle's hole cut in what's under it (Textures/HonorHoleMask.tga, wrap CLAMP): nothing shows through at half fade, nothing else cut, yours too? | forever | YES, on yours, target, elite and small mob | q8349 shots |
| Q32 | Target of target and a party pet, on stand-ins beside the game's: same shape, bars in their boxes, the band in the name's cell, an even half fade? | forever | YES; the party pet's health bar began 1.3 points left of its box: moved, in its box now | q55d1, q8ab2 shots |
| Q33 | Focus: Honor exactly on the real frame in Edit Mode? The band fixes (Q28) on the real target, pet and party? | forever | YES, all four | q55d1 shots |
| Q34 | The game's own borders gray and tinted in place: do they read as the same steel as the frames, and is the red right on buttons, the zone strip, the quest header and the tooltip? | forever | YES by its shots; the calendar went flat gray: off the list. The quest header by its color only (no quests showing) | q8ab2 |
| Q35 | Do bags, their slots, a window and a tooltip have it as they open? | forever | YES: 60 of 60 slots; the character window's edge, its slots inside stay the game's bronze | q8ab2 |
| Q36 | None: is every color the game's again? | forever | YES, all 698 | q8ab2 |
| Q37 | Warrior (Dev/ThemesTwoWarrior.lua, art of our own from Media/make_warrior_art.py) on your frame: like the approved picture (Tools/style-lab/out/warrior4), sharp, your own face right in the ring? | forever | YES: sharp at 1 pixel a point (the small picture), your face right in the ring | run 13 |
| Q38 | Its name and numbers readable on the steel, a long name too? | forever | YES, in the game's font for the numbers and level, name 11; a long name is cut with ... | run 14 |
| Q39 | An even fade, nothing showing through; right at 10% and with no rage? | forever | YES: 50% and 20% even, nothing through; 55%, 10% and empty bars right | run 13 |
| Q40 | What of the game's meets the blade: pet frame, target, buffs, combo points, rest icon? | forever | Buffs, target and pet clear; the combo points' box by 1 point; rest icon sits on the guard; the handle reaches 28 points left of the ring, over the user's chat | run 13 |
| Q41 | Its tile: the small sword inside it, a click on, None off? | forever | YES | run 13 |
| Q42 | In a real fight: bars up and moving, nothing blocked, no errors? | forever | Nothing blocked, 0 errors, mana moved; health never dropped, so a falling health bar in a fight is unseen | run 13 |
| Q43 | What does an event cost? | forever | 0.005 ms a health or power event, 0.023 ms all anew | run 13 |
| Q44 | Warlock on your frame: as the approved picture, texts readable, fades even, low bars right? | forever | YES (its smallest picture, 1.2 screen pixels a point); a "p" in the name touches the line under it | q67ed |
| Q45 | Does its wing, horn or plate meet the pet frame, shards or totems under your frame, or your buffs? | forever | NO: the pet frame starts 5 points right of the wing (Edit Mode's pet frame), buffs far off. Open: a real warlock's shards and demon | q67ed |
| Q46 | Its tile: inside, a click on, None off? | forever | YES | q67ed |

## Plan tree
Q44 blurred -> another size in pictures (Dev/ThemesTwoWarrior.lua); a box off -> WARLOCK's numbers (Media/make_class_art.py prints them). Q45 meets -> a shorter wing on that side, or the user's call; under a shard bar the pet frame moves down, then measured there. Q46 -> WARLOCK.tile.
Q37 blurred or broken lines -> another size of the picture (Fit). A box off -> SWORD, FACE, HEALTH_BOX, POWER_BOX. Q38 no -> a darker strip in the art, or a bigger font. Q39 shows through -> WarriorHoles. Q40 meets -> the user's call: a shorter blade or guard, or leave it. Q42 blocked -> what touched it.
Q32 a box off -> SPECS.tot, SPECS.partypet. Q34 too dark or gaudy -> STEEL, RED in Dev/ThemesTwoPanels.lua; a picture gone flat (calendar, tracking) -> off the list. Q35 not dressed -> its hook in AsItOpens. Q36 one left -> what set it meanwhile.
Q28 a band off its cell -> SPECS.<kind>.name, from the shot; a bar off -> LIVE.<kind>. Q29 no -> the dragon keeps its gold, or goes. Q30 a game part seen -> its name into PARTS.
Q23 a box off -> SPECS.player.box, from the shot beside "honor off". Q24 no -> cut what overlaps (no laurel under the panel, no ring under the face) and keep each piece's own fade. Q25 off -> its numbers from the shot. Q26 the leaves' cut seen -> the mask's circle (Textures/HonorLeavesMask.tga); still uneven -> what's darker in the 50% shot.
Q19 off -> STEEL_SCALE, BUTTON_RIM. Q21 the bronze frame shows -> a pressed look of ours. Q22 a field touched -> what touched it goes.
Q1/Q2 yes -> build the page with that theme. No -> the theme is off the list on that client (falls back to the game's plain frame).
Q3 no -> a frame of ours one level under PlayerFrameContainer. Q4, Q5 -> numbers in ThemesTwo.lua, from the shots.
Q8 off -> its numbers at the top of ThemesTwoHonor.lua, from the shots. Q9 no -> the other of the three fills that is gray there. Q11 no -> what the game set back is held by a hook, as UnitStyle's SetClear does.

Q13 off -> the numbers in SPECS, from the shots. Q15 a game part seen -> its name into PARTS. Q16 no -> Aside or insets.

Not in Honor, on purpose: the quests' own panel and a band behind bag titles (in the picture; the game has no border or strip there, so it would be ours over theirs), a target of target's Dead text, the party frame's colored ring for a debuff you can take off, the red glow of a target attacking you, heals coming and shields on the health bar, damage numbers on the portrait, monk/evoker extra bars (retail).

## Reevaluation before run 4
- Broke: nothing; the session's runs 1 to 3 checked the crests, the page and Honor's art. This is a new build (Honor's player frame), its first run.
- Unknown: Q8 to Q12, and the Dev list's lines, never seen in game.
- Covers: step honor answers Q8 to Q11 (shots plus checks), step page Q12 and the Dev list. Not covered: the bars moving in a real fight (secret values into a StatusBar are proven by rule forever.secret-health.drives-visuals), a vehicle.

## Reevaluation before run 7
- Broke: nothing in runs 4 to 6: each checked a new build, and the broken lines only showed in game. This is the next build (action bar 1), its first run.
- Unknown: Q19 to Q22. Also a real fight, a vehicle's bar, a bar with several rows or standing up, icon sizes other than 100%, bar art hidden in Edit Mode.
- Covers: step bar answers Q19 to Q21 by its shots, Q22 by the fields of the bar and its buttons before and after. Not covered: a real fight and the other Edit Mode layouts (the panel follows the bar's own box, and the art's length is worked out again on a new size).

## Reevaluation before run 8
- Broke: the look itself. The user saw it in play: pieces showing through each other in a fade (no run faded it), a third wider than the game's frame (no run compared sizes), and joins that don't meet. The frame was made of parts of other frames.
- Unknown: Q23 to Q25; the ring's color out of a rest area; a real fight; retail (its frame has another shape, its boxes are from its code).
- Covers: step honor answers all three by shots beside the game's own, and checks the steel lies exactly on the game's. Not covered: retail, a fight, a real druid.

## Reevaluation before run 10
- Broke: no plan; the user's next step. Target, pet and party were the last frames made of parts of other frames. The bars' clipping frame (run 8) was a guess that only a shot could show wrong. In q1770 all 17 checks passed with the target's band on its health bar: no check compared the two. One does now.
- Unknown: Q28, Q29 and Q31 after q1770's fixes; a real fight; a real druid; retail.
- Covers: others Q28, Q29, Q31 beside the game's own art, honor Q31 on yours. The real frames (Q30) have the same places as the board's, so no Edit Mode again. Not covered: a fight, a druid, retail (its name cells are from its code).

## Reevaluation before run 13
- Broke: no plan. The panels step was new code no check had ever run, so a slip in it cost the run. Tools/offline/themestwo.lua runs it through now.
- Unknown: Q34 to Q36, and the party pet's bar (Q32).
- Covers: panels answers all three, by checks and by shots of the whole screen before, with and after, the cast bar, bags, tooltip and a window; small the pet's bar. Not covered: a fight, a group, quests in the tracker (none tracked now), retail.

## The violet (after run 15; the user, 2026-12-27: 'too metallic', then 'Violet iron')
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q47 | The violet iron on your frame reads well at game size, beside your buffs and bars? | forever | YES, by its shots | qca5d |
| Q48 | The pet frame's metal takes the violet, and None gives the game's back? | forever | YES, by its shots: 751 violet pixels on it, 5 with None | qca5d |
| Q49 | A real warlock: shards and a demon out clear of the art? (left from Q45) | forever | The demon's frame and the buffs: clear. No shards bar was up at level 16: open | qca5d |

## The Druid (the user, 2026-12-27: 'Add the greener one'; its art was replaced on 2026-12-28, see The seven new pictures)
A third bar isn't open for it: the game's code shows one for Astral Power only, and q67ed's druid with energy had none.
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q50 | On your frame: as the approved picture, the name clear of the vine and readable, a long name, even fades, low bars right? | forever | YES, its smallest picture at 1 pixel a point; a name of 26 letters is cut with ... | qa2ef shots |
| Q51 | Do the antlers (8 points over your frame), leaves or lower vine meet the pet frame, your buffs or the screen's edge? | forever | NO: buffs far off; the vine's end reaches 1.7 points into the pet frame's box, clear of its art in the shot. The game's resting Zzz lies over the vines beside the moon | qa2ef |
| Q52 | Its tile: inside, a click on, None off? | forever | YES | qa2ef |

Q50 name on the vine -> DRUID.name (Dev/ThemesTwoWarrior.lua); a box off -> DRUID's numbers. Q51 meets -> a shorter vine in the art, or the user's call. Q52 -> DRUID.tile.

## The Paladin (the user, 2026-12-27: 'Add the richer gold one'; its art was replaced on 2026-12-28, see Paladin, Priest and Mage redone)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q53 | On your frame: as the approved picture, the name readable, a long name, even fades, low bars right? | forever | YES. The name is gold on gray steel: readable, weaker than the game's gold on black, and its p touches the line under it (the Warlock's too) | qf625 shots |
| Q54 | Do the cloth's tails meet the pet frame's art (they reach the empty corner of its box), or anything your buffs? | forever | on qa2ef's shot, drawn over: clear by about 5 points; the real one: clear too, buffs far off | qf625 |
| Q55 | The swords, 17 points over the game's frame's top: clear of the screen's top? | forever | where the user's frame is: hundreds of points of room (qa2ef's log). In the game's Classic layout (Edit Mode's preset, 4 points from the top): by the numbers 13.8 points are cut off: both grips and pommels, from the guards up; the lion is whole. The user's call | qf625 |
| Q56 | Its tile: inside, a click on, None off? | forever | YES | qf625 |

Q53 off -> PALADIN's numbers (Dev/ThemesTwoWarrior.lua). Q54 meets -> shorter cloth on the right in the art. Q55 looks bad -> the user's call: shorter swords, or the whole picture lower at the top of the screen. Q56 -> PALADIN.tile.

## Reevaluation before run 4 (this session's, the Paladin; run 18 below)
- Broke: nothing. Runs 1 to 3 were one new class each or a new color (Warlock, violet, Druid); this is the next class, its first run.
- Unknown: Q53 to Q56; and for every class frame: a real fight, its own class's third bar, a vehicle, retail in game.
- Covers: step paladin answers Q53 and Q55 (with a stand-in at the Classic layout's spot, as the user's own frame is low on the screen), paladinpet Q54, paladintile Q56. Not covered: a fight, a real paladin's own bar, a vehicle, retail: the drawing code is the Warrior's, run in a fight there.

## The Mage (the user's own design, 2026-12-27: 'Add the richer one'; its art was replaced on 2026-12-28, see Paladin, Priest and Mage redone)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q57 | On your frame: as the approved picture, the name in its short strip (82 points), a long name, even fades, low bars, the numbers in the thinner bars (16 and 9.3 points) right? | forever | YES. The name takes 79 of 82 points; a gold tip in the strip's corner touched its first letter's foot: painted out after the run (art only, seen on the texture, not run again). A long name is cut after its first word | q6311 shots |
| Q58 | Do its claw or the hook under the bars meet the pet frame, or anything your buffs? (the forked end is 27 points wider than the Paladin's) | forever | by the numbers the claw is in the pet box's empty corner, outside the ring; on the shot: clear, buffs far off | q6311 |
| Q59 | The Classic layout's spot: what of the crystal is left (by the numbers about 23 points cut off)? | forever | 25.3 points are over the top, shadow and all: only the crystal's foot in its gold setting is left; claws, name and bars are whole. The user's call | q6311 |
| Q60 | Its tile: inside, a click on, None off? | forever | YES | q6311 |

Q57 off -> MAGE's numbers (Dev/ThemesTwoWarrior.lua); the numbers too big for the bars -> a taller slot in the art (mage-ai/fit.py). Q58 meets -> a shorter claw or hook in the art. Q59 -> the user's call: leave it, or a shorter crystal. Q60 -> MAGE.tile.

## The Hunter (the user's own design, 2026-12-28: 'Add the brighter one'; its art was replaced the same day, see The seven new pictures)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q61 | On your frame: as the approved picture, the name on its strip (99 points), a long name, even fades, low bars; the health bar full into the arrow's point and the shorter power bar right? | forever | YES. Your name 59 of 99 points wide, a long one is cut with dots; a full bar fills the point | q9e42 |
| Q62 | Does its lower horn meet the pet frame, or anything your buffs? (by the numbers inside where the Mage's claw was, which was clear) | forever | clear of both | q9e42 |
| Q63 | The Classic layout's spot: is it whole (by the numbers under 2 points over the top, shadow and all)? | forever | whole: 1.7 points over the top, only shadow | q9e42 |
| Q64 | Its tile: inside, a click on, None off? | forever | YES | q9e42 |

Q61 off -> HUNTER's numbers (Dev/ThemesTwoWarrior.lua). Q62 meets -> a shorter lower horn in the art. Q63 cut -> the user's call. Q64 -> HUNTER.tile.

## Shaman, Rogue, Warrior and Priest (the user's own designs, 2026-12-28: 'Add all four', the brighter ones, the axe in the sword's place; art: Media/make_class_art.py)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q65 | Each on your frame: as the approved picture, the name on its strip (Shaman 68 points, Rogue 95, Warrior 81, Priest 79), a long name, even fades, low bars, the Rogue's curved bar ends right? | forever | YES, all four. Your name 59 points wide fits each strip; a long one is cut with dots (the Shaman's after 9 letters) | q9c94 |
| Q66 | The Priest's spear is over the pet frame's top (by the numbers 46 x 9 points): which lies over the other, and does it look right? | forever | The pet frame, a level up (3 over 2): the spear passes behind it, and its texts and bars are whole | q9c94 |
| Q67 | The Classic layout's spot: what's cut (by the numbers about 14 points of the Shaman, 19 of the Rogue, 15 of the Warrior, 10 of the Priest, shadow and all)? | forever | Over the top, shadow and all: Shaman 14.5, Rogue 18.9, Warrior 15, Priest 9.7. Names and bars whole. The user's call | q9c94 |
| Q68 | Their tiles: inside, a click on, None off? | forever | YES | q9c94 |

Q65 off -> that class's numbers (Dev/ThemesTwoWarrior.lua). Q66 ours on top -> the pet frame a level up is protected, so a smaller spear in the art. Q67 -> the user's call. Q68 -> its tile.
Offline: where the game puts a class's bar under your frame (66 to 226, from 75 down) the Rogue's barbs reach 78, so 3 points; a real rogue's combo points aren't in this run.

## Paladin, Priest and Mage redone (the user, 2026-12-28: 'i dont feel like they capture the class emblem spirit well', then 'Use the calmer lion', 'insane how much better these look'; art: Media/make_class_art.py)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q69 | Each on your frame: as the approved picture, its emblem readable small, the name on its strip (Paladin 105 points right of the mane, Mage 70, Priest 64), a long name, even fades, low bars? | forever | YES: all three as their pictures, the lion, the blindfolded face and the eye readable at game size; "Sapo Druid" fits (59 points wide), a long name ends in dots; fades even | run 22 |
| Q70 | The Paladin's cloth reaches 119 points down, the Priest's right tassel 103, the Mage's book 80: do they meet the pet frame (it lies on top there), does it look right; or anything your buffs? | forever | NO clash: the pet frame lies clear or on an empty corner, the cloth, tassels and book look right beside it; buffs clear | run 22 |
| Q71 | The Classic layout's spot: what's cut (by the numbers about 11 points of the Paladin's swords, 18 of the Priest's halo and hair, 4 of the Mage's eye)? | forever | Cut: 12.5 points of the Paladin (sword hilts, the top of the lion), 19 of the Priest (halo, hood top), 5.2 of the Mage (cap tip); faces stay whole enough to read. The user's call | run 22 |
| Q72 | Their tiles: inside, a click on, None off? | forever | YES, all three | run 22 |

Q69 off -> that class's numbers (Dev/ThemesTwoWarrior.lua). Q70 looks bad -> shorter tails or tassels in the art. Q71 -> the user's call. Q72 -> its tile.

## The seven new pictures (the user, 2026-12-28: Shaman, Hunter, Evoker, Druid, Rogue, Monk, and the Priest with a longer name panel and no wing over its health bar: 'add them'; art: Media/make_class_art.py)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q73 | Each on your frame: as the approved picture, its emblem readable small, the name on its strip (Shaman 86 points, Hunter 111, Evoker 107, Druid 105, Rogue 92, Monk 61, Priest 88), a long name, even fades, low bars, your face whole under the shortened snouts? | forever | YES, all seven: emblems readable at game size, your face clear under every snout. "Sapo Druid" (59 points) fits everywhere, the Monk's 61 with 2 to spare; the Rogue's starts right at the poison drip; a long name ends in dots; fades even | run 23 |
| Q74 | What hangs under each (Hunter to 118 points down, Druid 113, Monk 109, Shaman 108, Rogue 104, Evoker 104): does it meet the pet frame (it lies on top there), does it look right; or anything your buffs? | forever | NO clash: the pet frame lies over the Rogue's lower blade and the Monk's staff foot, and touches the Shaman's blade; all look right. The rest and your buffs clear | run 23 |
| Q75 | The Classic layout's spot: what's cut (by the numbers about 25 points of the Hunter, 23 Shaman, 21 Druid, 19 Priest, 18 Evoker, 13 Rogue, 12 Monk, shadow and all)? | forever | Cut, shadow and all: Hunter 24.6, Shaman 23.1, Priest 19, Evoker 17.8, Rogue 13.4, Monk 11.7; the Druid 21 by the numbers only. Names and bars whole. The user's call | run 23 |
| Q76 | Their tiles, two of them new (Evoker, Monk): inside, a click on, None off? | forever | YES, all seven | run 23 |

Q73 off -> that class's numbers (Dev/ThemesTwoWarrior.lua). Q74 looks bad -> shorter pieces in the art. Q75 -> the user's call. Q76 -> its tile.

## Reevaluation before run 7 (this session's, the last four classes; run 21 below)
- Broke: nothing: runs 1 to 6 were one class each, as the user approved each picture on its own.
- Unknown: Q65 to Q68, all four classes at once. Known from the runs before: the drawing code, the fades, the cost, None, the buffs' place.
- Covers: steps warrior, shaman, rogue, priest answer Q65 and Q67, priestpet Q66, the four tile steps Q68. Not covered: a fight (run once with the old Warrior, the same code), a real rogue's combo points, a real shaman's totems, a priest's own pet, a vehicle, retail.

## All 13 classes: new name panels and the last four (the user, 2026-12-28: 'a lot of them dont leave a lot of space for the name like in mage or do something kind of boring like in hunter', then 'Add all ten'; art: Media/make_class_art.py)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q77 | Each on your frame: as the approved picture, the name on its new panel (Warrior 96, Warlock 74, Druid 91, Paladin 93, Mage 100, Hunter 91, Rogue 75, Monk 98, Death Knight 86, Demon Hunter 80 points), a long name, even fades, low bars; the Death Knight's face whole in its smaller ring? | forever | YES, all ten, the Death Knight's face whole in its ring. A real long name (Kaistiffana Olwynne, 105.8 points at size 11) is cut with dots on every one, where the game's own frame shows it whole: a smaller size for long names would fit most | run 24 |
| Q78 | Beside the pet frame: the Warlock's wings and chain, the Warrior's sword and chains, the Death Knight's spikes, the Demon Hunter's belt: does it look right; the Warlock's violet on the pet's metal beside its new gray iron; your buffs clear? | forever | Looks right: the pet frame lies over the tip of the Warlock's right wing, its hook and the red strap's edge by less than a point, clear of the other three; buffs clear. The violet pet frame beside the gray iron: the user's call | run 24 |
| Q79 | The Classic layout's spot: what's cut (by the numbers about 29 points of the Warrior's sword, 24 of the Demon Hunter's horns, 6 of the Death Knight's crown)? | forever | Cut, shadow and all: Warrior 29.1, Hunter 24.6, Demon Hunter 24.2, Rogue 13.4, Paladin 12.5, Monk 11.7, Death Knight 5.7, Mage 5.2; Warlock nothing and Druid 21 by the numbers only. Names and bars whole. The user's call | run 24 |
| Q80 | The ten tiles, two of them new (Death Knight, Demon Hunter): inside, a click on, None off? | forever | YES, all ten | run 24 |

Q77 off -> that class's numbers (Dev/ThemesTwoWarrior.lua). Q78 looks bad -> shorter pieces in the art, or no tint. Q79 -> the user's call. Q80 -> its tile.

## Reevaluation before run 10 (this session's, the ten new name panels; run 24 below)
- Broke: nothing in the code: runs 7 to 9 all passed. The user saw at game size that several name strips were short or plain, so eight pictures were changed and the last four classes came in.
- Unknown: Q77 to Q80, all ten at once. Known from the runs before: the drawing code, the cost, None, the buffs' place, what hangs under the six classes whose art only changed at the name (their pet steps stay proven).
- Covers: the ten frame steps answer Q77 and Q79, four pet steps Q78, ten tile steps Q80. Not covered: a fight (run once with the first Warrior, the same code), the classes themselves (combo points, runes, shards), a real pet, a vehicle, retail (the only client of the Evoker, Monk, Death Knight and Demon Hunter).

## The name sits better (the user, 2026-12-28: 'we will need to adjust some a bit more to make sure the name sits better')
In its panel's middle now, size 10 (11 filled the panels), a long one down to 8.5 before dots (FitName, Dev/ThemesTwoWarrior.lua).
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q81 | On all 13: a middling name in its panel's middle, nothing hanging over the edge; a long one (Kaistiffana Olwynne) smaller and still readable; which still cut it (by the numbers Warlock, Rogue, Demon Hunter)? | forever | YES, all 13 in the middle, readable. The long name whole on ten (size 10 Mage, Evoker, Monk; 9.5 Warrior, Paladin, Hunter, Priest, Death Knight; 8.5 Druid, Shaman), dots on Warlock, Rogue, Demon Hunter: the user makes their panels longer | run 25 |
| Q82 | The tiles with the new name place: as clean as before? | forever | YES | run 25 |

Q81 off -> that class's numbers; still cut -> a longer panel in the art, or dots are fine (the user's call). Q82 -> the tile's name.

## Longer name panels: Warlock, Rogue, Demon Hunter (the user, 2026-12-28; the Demon Hunter with a second top blade behind the bar)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q83 | The long name (Kaistiffana Olwynne) whole on all three (room 86.9, 88.2, 101.2 points; it is 85.8 at the smallest), in the panel's middle? | forever | YES: 85.8 of 86.9 (Warlock) and 88.2 (Rogue) at size 8.5, 97.5 of 101.2 at size 10 (Demon Hunter), in the middle | run 26 |
| Q84 | Each as the approved picture on your frame: fades, low bars, no line where the blade goes behind the bar; the Classic layout's spot? | forever | YES, no line at the blade. Cut in the Classic spot: Rogue 13.4, Demon Hunter 24.5 points, names and bars whole | run 26 |
| Q85 | The Demon Hunter's second blade: clear of your buffs, the pet frame and what else is over your frame? | forever | YES, clear of all of it | run 26 |
| Q86 | Their three tiles inside, a click on, None off? | forever | YES | run 26 |

Q83 cut -> a wider field in the art or a smaller edge. Q84 a line -> the cut (Tools/style-lab, blade3.py). Q85 a clash -> a shorter blade.

## The Warrior's fire moves (the user, 2026-12-28: 'warrior fire moving'; a preview approved, Tools/style-lab/out/fire)
Two flames (a FlipBook each, Media/make_warrior_fire.py) and four sparks over the art, the painted flames cut off it. Played by the game, no code of ours.
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q87 | On your frame at game size: do the flames turn their pictures, sit on the guard's gold with no seam, and go with the frame's fade (50%, 0%)? | forever | YES: five shots at five places in the loop, five shapes; no seam, fades along | runs 27, 28 |
| Q88 | Do sparks show, one at a time, rising and fading out (none stuck at the start or the end)? | forever | YES, round dots since the 4x4 picture (a 16x16 one drawn at 3 pixels came out as dashes) | runs 27, 28 |
| Q89 | Hidden, shown again, None: does it stop and start as it should? | forever | YES | run 27 |
| Q90 | What does a frame cost with it and without? | forever | Nothing to measure: 12.73 ms with, 12.75 without, no frame cap; a health event 0.003 ms | run 27 |
| Q91 | The Warrior's tile: its small fire in place, a click on, None off? | forever | YES | run 27 |

Q87 no turning -> pictures changed by a slow ticker (12 a second); a seam -> the cut (Cut). Q88 stuck -> one Alpha step in, one out, by order. Q90 over 0.05 ms -> fewer sparks, 16 pictures. Q91 a mess -> no fire on the tile.

## The Death Knight's frost moves (the user, 2026-12-28: 'dk frost coming off'; a preview approved, Tools/style-lab/out/frost)
Two curls off the horns (as the flames), eight scraps of mist and four flakes (as the sparks; mist also grows): one table a class, `moves` in Dev/ThemesTwoWarrior.lua. Art: Media/make_deathknight_frost.py.
The pet frame: settled by numbers, run 24's log. It starts 93, 75 from your frame's corner on level 3, ours is 2: mist that reaches it goes behind it.
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q92 | On your frame at game size: the curls turn and start at the horns with no seam; mist sinks off the ice and spreads as in the preview (does Scale stretch the way it drifts?); flakes round? | forever | YES, as the preview; the growth doesn't stretch the drift enough to see | run 29 |
| Q93 | It starts partway into its rounds (Play with an offset), goes with a fade, stops hidden, starts again, None? | forever | YES, mist and flakes at different places in their rounds from the first shot | run 29 |
| Q94 | What does a frame cost with it (14 animations) and without? | forever | Nothing to measure: 21.4 ms with, 21.7 without (the PC was slower than in run 27, the noise is about 0.3 ms); no code of ours a frame | run 29 |
| Q95 | The Death Knight's tile with it: in place, a click on, None off? | forever | YES | run 29 |
| Q96 | The Warrior's fire, its code now shared: as before? | forever | YES | run 29 |

Q92 the drift too long -> the way divided by the growth. Q93 an offset not taken -> a wait of its own at the start. Q94 over 0.05 ms -> fewer scraps.

The Rogue's poison (2026-12-28, the user's "build" on the moving preview): three painted drips cut off, one moving drip used three times, its drop in the drip's own animation group.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q97 | At game size: the drips hang from the goo with no seam, swell and let go; do the drops start at the drip's end, fall faster and faster, fade out below? | forever | YES, as the preview; the game's "IN" smoothing: .56 of the time is .36 of the way | run 30 |
| Q98 | One group moving two textures (SetTarget), three loops of their own (4 s, 6 s, 12 s), each partway in: do they play, stop hidden, start again, go with a fade, None? | forever | YES, 5 of 5 play; the drop stays with its drip | run 30 |
| Q99 | What does a frame cost with it (5 groups) and without? | forever | Nothing to measure: 15.86 ms with, 15.73 without (the noise is about 0.3 ms); a health event 0.003 ms | run 30 |
| Q100 | The Rogue's tile: drips in place, a drop not over other tiles' texts, a click on, None off? | forever | YES | run 30 |
| Q101 | The Death Knight's frost, its bits now made by a shared function: as before? | forever | YES | run 30 |

Q97 a drop beside its drip -> its place from the shot; not faster -> its fall in two steps. Q98 the drop doesn't move -> a group of its own, same round. Q99 over 0.05 ms -> no short drips' drops. Q100 a mess -> no drops on the tile.

## Reevaluation before run 16 (this session's, the dripping poison)
- Broke: nothing: run 15 passed. The next class's moving part, a wish of the user's.
- Unknown: Q97 to Q101. Known: FlipBook, Translation, Alpha, Play with an offset, stop and start, no cost with 14 animations (runs 13 to 15); the Rogue's frame, name, buffs and pet frame (run 12; its art's outline and holes are the same to the hundredth).
- Covers: step roguepoison answers Q97 to Q99 (drops held still at three moments, so a shot can't miss them), roguetile Q100, deathknightfrost Q101. Not covered: a fight, a rogue, a real pet under the drops, a vehicle, retail.

The Hunter's wind (2026-12-28, the user's OK on the second preview): four tufts bent (FlipBook), the arrow turned by the game (six Rotations in order), the eyes' glow (Alpha). The claws, the fur round the skull and by the name bar stay still, the user's wish.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q102 | At game size: the tufts bend with no seam at the ring, the level's ring, the claws and the bars' iron? | forever | YES | run 31 |
| Q103 | Six Rotations in order on one group: does the arrow turn about the ring it hangs from (SetOrigin over its top), first to the right, and is it whole at its join? | forever | NO: it flew about 158 points right; SetOrigin's offset isn't in points (rule forever.animation.origin-offset-far). Turned about its picture's middle: YES, right at 1.4 s, left at 2.8 s, whole at its join | run 31, run 32 |
| Q104 | The eyes: dim to bright and back, the glow soft, not a box? | forever | YES, a soft glow, no box | run 31 |
| Q105 | Plays, stops hidden, starts again, goes with a fade, None; what does a frame cost with it (6 groups) and without? | forever | YES; 22.81 ms with, 22.53 without, at the edge of the noise (0.3 ms); again: 34.07 with, 34.42 without: nothing to measure | run 31, run 32 |
| Q106 | The Hunter's tile: all in place, a click on, None off? | forever | YES | run 31, run 32 |

Q102 a seam -> the shares (make_hunter_wind.py). Q103 about its own middle -> the picture made taller, its middle on the ring; the wrong way -> the signs. Q104 a box -> the edge's fade. Q105 over 0.05 ms -> one sheet for the bottom tufts.

## Reevaluation before run 19 (this session's, what moves on the other nine classes)
- Broke: run 17's arrow (an origin with an offset). So every turned or stretched piece now has its turning point in its picture's middle, and the steps of a group wait their own time in one order.
- Unknown: Q107 to Q114. Known: FlipBook, Rotation about the middle, Alpha, Translation, one Scale, stop and start (runs 13 to 18); from the game's own files: a second Scale multiplies the first (Blizzard_AzeriteEssenceUI.xml), a mask stands still while what it cuts moves or turns (ActionButtonComponentTemplate.xml). Offline: the game's files drawn by the drawer's numbers against each approved preview (make_class_moves.py check: mean off by .0013 at most).
- Covers: steps <class>moves hold each class still at moments picked for what's new there; monktile the page with all thirteen moving. Not covered: a fight, the classes themselves, a real pet, a vehicle, retail.

The other nine (2026-12-28, the user approved each preview): Media/make_class_moves.py, its scripts in Media/moves.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q107 | Added light (ADD: halo, gems, moon, glints, lightning): soft, no box, also over a bright world and half faded? | forever | YES: soft, no box, over stone, at 50%; glints and lightning too | run 33; run 34 |
| Q108 | Pieces under the art (the Druid's vines, the Monk's feathers, the Warlock's eye, the Paladin's halo behind face and bars): in their place, no gap? | forever | YES | run 33 |
| Q109 | A sheet unseen until its time (glints, blink, gusts): only its own picture then, never the whole sheet? | forever | YES: blink, glints, shimmer each show their own picture only | run 33; run 34 |
| Q110 | Two groups on one picture (the Druid's leaf: 32 pictures and a turn; its vines: a stretch and a turn): both at once, about the stem? | forever | YES: leaf and vines as drawn at 5.03 and 9.81 s | run 34 |
| Q111 | The Monk's mist: does the still mask keep it off the level, face and name while it turns? | forever | YES, in the gust too | run 33; run 34 |
| Q112 | Lightning in steps of 0.04 s: seen, and gone after? | forever | YES: on the right blade at 1.77 s, the left at 6.06 s; between them the blades are plain | run 34 |
| Q113 | What a frame costs with each class's pieces and without; what putting one on costs? | forever | nothing to measure: from .10 ms less to .08 more of 11.1 to 11.3 ms; putting one on .2 to 1.7 ms, once | run 33 |
| Q114 | The page with every class moving, the Monk's tile (its picture is shorter now)? | forever | YES | run 33 |

Q107 a box -> its edge's fade; too strong -> its alpha. Q108 a gap -> the layer, the lap under the art. Q109 a whole sheet -> a picture of its own at rest. Q110 only one plays -> the turn baked in the pictures. Q111 the mask turns along -> the still parts drawn over it. Q113 over 0.3 ms -> fewer embers and rune slices first.

Your target and focus (2026-12-29, the user's OK on the plan): a player's own class frame, flipped and still; a creature keeps the game's. ns.ThemesTwoTargets in Dev/ThemesTwoWarrior.lua, pictures by make_class_art.py target.
Known: the target's places are yours flipped to a point (Honor's stand-ins); SetAlpha on the game's parts is taken (Honor, runs 1 to 3); UnitClass is secret only where a unit's identity is restricted (the game's API notes), then the game's frame stays.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q115 | You as target and focus: your class's frame on both, name, level, bars and face in their places, the game's see-through? | forever | YES, both, by the shots; name, level, bars and face in place | run 35 |
| Q116 | Every class flipped at game size: whole (no gap where yours moves), readable? | forever | YES, all 13 whole and readable, on the target and the smaller focus | run 35 |
| Q117 | With your buffs and a target of target up: what do the hanging parts and the crests meet? | forever | Buffs: clear, the fifth touches the Rogue's and Paladin's lowest parts. Target of target: OPEN, it wasn't up | run 35 |
| Q118 | A creature, None: the game's frame whole again; half faded: even? | forever | YES, all three | run 35 |
| Q119 | What putting it on, a class's first time and a change of target cost? | forever | 2.6 ms for yours, target and focus once; a class's first time 0.84 ms at most; a change 0.06 ms | run 35 |
| Q120 | The Warlock's blink and the Priest's calmer tassels at their new times? | forever | YES, the lower eye shut at 12.97 s, the tassels swung at 4.30 s | run 35 |
| Q121 | A player targeted in a fight, a battleground: is the class readable? (Not asked in run 35: secret keeps the game's frame) | forever | open | |

| Q122 | The plain target frames (the user, 2026-12-29: all the art was too much), all 13: whole, name, level, bars and face in place? | forever | YES, all 13, target and focus | run 36 |
| Q123 | The bars' dark edge, round corners and shading on yours and theirs, full and at 60%: as the game's? | forever | YES, full and part full; energy was olive, its tint is whole now (offline since) | run 36 |
| Q124 | A target of target's art in its place: does it touch the ring or the level? (Its own art drawn there: the game shows none while you're the target) | forever | NO, clear of both by a few points; its corner meets the fifth buff, as in the game's own places | run 36 |
| Q125 | A creature targeted: its rank's frame, name strip, face, bars and level in place, all five ranks (boss: the game's skull)? | forever | YES, all five. "0 / 0" on a creature with no power: written no more (offline since) | run 37 |
| Q126 | The strip's four colors: told apart, the gold name readable on each, a long name whole or cut before the dragon's head? | forever | YES: red, yellow, green, gray; a long name cut with dots before the head | run 37 |
| Q127 | The dragon's tail with the target's own buffs, and faded to 50%: anything showing through? | forever | half: faded even, but the face showed through the level's circle (its mask cut since); the yeti had no buffs, so tail and buffs not seen | run 37 |
| Q128 | Rank, reaction and tapped in a dungeon and a battleground: readable? (Secret keeps the game's frame) | forever | open | not in this run: needs one |
| Q129 | The small frames (pet, party, target of target, party pet): every class, each side, in their boxes; numbers and long names readable at 9 and 8? | forever | YES but two: names a pixel low, on the rail (raised since); the sides' strips near twice as bright as the big ones' (art made again): both right in run 39 | run 38, 39 |
| Q130 | The pet frame in the look beside your own frame and the buffs: emblem clear of both, back to the game's at None? | forever | YES: clear of the buffs, over the cloth and hook, the game's back at None | run 38 |
| Q131 | A target of target in its real place, by the dragon's tail and the buffs? | forever | YES: right under the dragon's tail; a stand-in with the player in it, no buffs on the target | run 38 |
| Q132 | What they cost: made, a health event, one brought up to date? | forever | 19 made in 6.4 ms (0.79 the slowest); 0.0038 ms a health event; 0.022 ms one brought up to date | run 38 |
| Q133 | A real party, its pets, a real target of target, secret classes, a vehicle in the pet frame, a fight? | forever | open | not in run 38: needs a group and a fight |
| Q134 | "0 / 0" on a creature with no power: gone with C_StringUtil's two calls on the secret number? | forever | YES, the bar is empty with no text (run 38: still there, the target's most power is secret out of a fight too) | run 39 |
| Q135 | The nine new target frames in their place: bars, name, level, face, nothing over the buffs' row? | forever | YES, all 13: bars, name, level and face in place; the Demon Hunter's blade tip and the Warlock's whip end at the buffs | run 40 |
| Q136 | The ring round the map, the zone's panel, the cast bar and the ends of bar 1, all 13, on the real ones? | forever | YES, all 13 drawn and in place | run 41 |
| Q137 | What they'd cover: the magnifier, the calendar, the coordinates, the page arrows beside them? | forever | YES: buttons and arrows beside the art, the coordinates readable inside the map; the Demon Hunter's gem touches them | run 41 |
| Q138 | The ends show and sit on the bar where the game's griffins are hidden in Edit Mode (this user's layout)? | forever | YES by the code: hung on the button holder, not on the griffins; this run's character shows griffins, and ours take their place | run 41 |
| Q139 | A real cast in the frame, the spell's name in its panel, the game's effects over it? | forever | YES: Hearthstone, name in the panel, yellow and red bars | run 41 |
| Q140 | Fades: half faded by the game's parts' alphas, and in CineMode; the zone's bar under the map; None puts every place and alpha back; cost? | forever | YES: half faded, gone in CineMode with the game's, the zone's bar under the map, None exact; 3.54 ms the slowest first time on | run 41 |
| Q141 | In a fight, on the default layout (bags beside bar 1), a gamepad, retail? | both | open | not in run 40 |
| Q142 | A normal creature on your target wears the look you picked, its side in its name's color, and you right after it have none of that left? | forever | YES: normal creature in the look, four name colors, the look changed while targeted, none left on you. Red is hard to read on the Druid's red bark | run 42 |
| Q144 | A colored name readable on every red and brown panel with the soft dark behind it, none behind your own gold one? | forever | YES: Druid, Monk, Warrior, Hunter, Paladin; nothing behind your own | run 43 |
| Q143 | A creature as a target's target in your look; a real tapped kill? | forever | open | not in run 42 |
| Q145 | On a square map (our Minimap page's), does each class's square frame sit on the map's edge, corners covered, clear of the zone's panel? | forever | YES, all 13. But its upper right corner lay on the addons' count (and would on the mail): moved, Q149 | q4bb4 |
| Q146 | A border color of yours kept; the zone inside the map and out; round again; None: all as they were? | forever | YES (q4bb4 left the game's own ring hidden: fixed) | q4bb4, qa206 |
| Q147 | A heal on its way: its piece after the health's end, on yours and your target's, cut where the bar ends, gone when it lands? | forever | YES (q4bb4 showed it through the target's face, dull green: fixed) | q4bb4, qa206 |
| Q148 | The same in a fight, on the pet's and party's small frames; another addon's square map; the square map turning? | both | open | not in this run |
| Q149 | On a square map: the mail in the map's corner, the addons' count at the row's left end, both seen, and back on a round one? | forever | YES | qa206 |
| Q150 | On each class's target frame: a long enemy name (Gordunni Battlemaster) whole, clear of the art, easy to read end to end? | forever | YES on 12. The Druid's cut it (95.8 points at its smallest, room 93): the vine trimmed off its panel on the target's frame (the user's OK), room 109, size 9.5; not seen yet | qf684 |
| Q151 | Bar 1's page arrows at the game's own place, over the left end: readable on all 13? | forever | open in game; YES on a picture (the user: outside the end they were too far off) | - |
| Q152 | The Druid's vines, moon and gem seen to move at the game's size (the user, 2026-12-29: only the leaf seemed to; they played, the vines swung under a pixel)? | forever | YES in two held moments: the moon blue at 5 s and plain at 9.8 s, the gem glowing at 9.8 s, the vines swung. How it feels in motion: the user's to say | q024a |
| Q153 | The Rogue's, Monk's, Mage's and Warrior's target frames dressed from their sheets (the user, 2026-12-29: some look really basic): drawn right, clear of the bars, the name and the buffs? | forever | YES: all four, nothing over the bars or the name, on a creature with no buffs up | q024a |
| Q154 | Bar 1's ends level with the bar's border at the bottom, with the bar off the screen's edge? | both | NO on the user's Retail shot (3 pixels low; on Forever's default place the screen's edge hid it): LOW 5 -> 2.5, open in game | - |
| Q155 | Q150's last: the Druid's trimmed target frame with that long name, in game? | forever | YES: whole, 105 of 109 points at size 9.5, easy to read | q024a |
| Q156 | The Demon Hunter's new end of bar 1 (a statue, no plank): over the bar's border, under the icons, the page arrows in its window? | forever | YES: the arrows in its middle, no icon covered; on Forever the icons start at the bar's edge, so the claws' tips go under them | qd650 |
| Q157 | Its mirror at the right end, past the bags, its window empty: does it look right? | forever | In place, but the empty window reads as a blank panel: the user's call | qd650 |
| Q160 | The game's "Replace My Frame Portrait": your class icon on your themed frame at once, and your face back? | forever | YES, at once both ways | q8cff |
| Q161 | The class icon round and centered in our hole, also in the smallest (Death Knight, Monk), and on the page's small pictures? | forever | YES: Druid, Death Knight, Monk and the page. (The dark sliver under the Druid's icon is the icon's own: the game's frame has it too) | q8cff |
| Q162 | Keep the shoulder on, you select yourself: the stand-in in your class's target look, in the real target frame's place and size, buffs and PvP icon over it? | forever | YES: 0.00 pixels off the real target frame's box; buffs and PvP icon over it | q8cff |
| Q163 | None while the stand-in is up: exactly the plain one again? | forever | YES | q8cff |
| Q164 | "Replace Player Frame Portraits" on another player: target, target of target, party? | both | offline YES; needs another player in game | - |
| Q165 | The plain stand-in (None, the released addon): your class icon with the option on, your face with it off, at once? | forever | YES, at once both ways | q8cff |
| Q166 | Q157's answer by the user: no window at either end (2026-12-29, "the real game doesnt even have a box"). The arrows easy to read on the plain leather, no trace of the window left or right? | forever | YES, both | q0d77 |
| Q167 | The Rogue's target frame: does the knife lie against the frame's left end, no gap, clear of a long name, the bars and the buffs (new art box)? | forever | YES, on the target and the focus, over the world too | q3d77 shots |

Q129 texts too big -> the two SetFont sizes in Draw; a box off -> Little() in ThemesTwoWarrior.lua. Q130 or Q131 emblem on something -> D's sizes in make_little_art.py. Q132 over 3 ms a frame -> made one a frame for a party.

Q125 off by a point -> the boxes make_creature_art.py prints. Q126 too dark or too bright -> SIDES in ThemesTwoWarrior.lua, no new art. Q127 -> the tail cut from the picture.

## The kits (the user, 2026-12-29: 'Write all 12', then 'Build all 13'; art: Media/make_class_kit.py, code: Dev/ThemesTwoKit.lua)
Q135 a box off -> the aim numbers make_class_kit.py prints. Q136 off -> LOOKS. Q137 -> Shift's numbers. Q138 none seen -> hang them on the bar's own strata. Q139 the name hidden -> OVERLAY under it. Q140 a part left behind -> its alpha's hook.

## Square maps, and the heal on its way (the user, 2026-12-29: 'we should also support square maps', 'also need to fix the HP preview that shows when you cast a heal on yourself')
The square frame is the ring laid along a square (square() in Media/make_class_kit.py). The game's heal preview went see-through with its frame: ours is a bar of its own hung on the health's end.
Q145 off the edge -> MAPHALF or BEND, made again. Q146 a part left -> Ring's holds. Q147 nothing drawn -> does a bar hung on a secret fill have a place? Then the same bar over the whole hole, health + heal as its value (a StatusBar can't add: the heal calculator's total). The color -> Coming.

## A creature wears your look (the user, 2026-12-29: 'themes arent working for target except when its myself')
Normal, trivial and minus creatures wear the look picked, not the silver rails (kept for a party member's pet); rares, elites and bosses keep their dragon. No strip on a class's frame: the name is red, yellow, green or gray.
Q142 the wrong frame -> LookOf's last line. A color left behind -> the end of Aim.

## Reevaluation before run 28 (this session's, run 40's missing art)
- Broke: that a part shown with a file set has a picture. The folder was written out as Cinematic; the dev copy is CinematicDev. The offline check compared the file's name only.
- Unknown: how all four parts look on the real ones (Q136, Q138, Q139, Q140's shots); the coordinates' text over the map (Q137).
- Covers: kits, all 13, with each picture's loading told apart from a missing file's. Not Q141.

## Reevaluation before run 25 (this session's, what q10c8's shots showed)
- Broke: that a target's most power is plain out of a fight; the offline stand-in gave it plain, so the check passed.
- Unknown: Q134; the small names a pixel higher, the strips' new brightness; Q133 stays open.
- Covers: creatures (Q134, on a creature with no power; its log says secret or not), littles (names, strips). Not Q133: it needs a group and a fight. The pet steps are proven.

## Reevaluation before run 22 (this session's, the plain target frames)
- Broke: nothing in the code; the user saw the full art on the target in run 35 and found it too much, and the bars flat beside the game's.
- Unknown: Q122 to Q124; how a bar looks part full; Q121 (fights, battlegrounds, other players) stays open.
- Covers: the step targets, each class on yours and the target at once (Q122, Q123), the target of target's art drawn in its place (Q124), 60% bars. Not Q121: it needs another player and a fight.

Q115 off by a point -> WIDE. Q117 the target of target unreadable -> the hanging parts cut off the flipped pictures while one is up. Q118 parts missing -> Honor.PARTS. Q119 over 3 ms the first time -> made at login for your party's classes.

## Reevaluation before run 13 (this session's, the moving fire)
- Broke: nothing: runs 10 to 12 passed. This is a new wish of the user's, a part that moves.
- Unknown: Q87 to Q91. Known: the game's own player frame plays a FlipBook (its resting mark, PlayerFrame.xml), DemoEye's plays on Forever; the drawing code, names, bars, buffs, the pet frame and the Classic spot (runs before; the art's outline only got smaller).
- Covers: step warriorfire answers Q87 to Q90, warriortile Q91. Not covered: a fight (the fire reads nothing of it), a warrior, a vehicle, retail; a frame cap can hide Q90's difference (the caps are logged).

## Reevaluation before run 31 (this session's, what q4bb4 showed)
- Broke: two owners of one alpha (the Minimap page's hold and the kit's veil each kept the other's 0); the offline stand-in had no hold of the page's, it has now. The holes' mask has the face's hole in it. No check asked what hangs under the square's corners.
- Unknown: Q146's last part, Q147's edge and color, Q149. Still not: Q148 (a fight, party and pet, another addon's square map).
- Covers: squaremap (two classes, the mail put up), healcoming (one heal, bars drawn at 45% and 97%).

## Reevaluation before run 32 (this session's, long names)
- Broke: the dark behind a name was a soft glow, clear at the ends, and was judged with a 17 letter name (Young Fleshripper); the name's room was typed the same for several classes, over the Druid's vine, the Demon Hunter's claw and the Paladin's blade.
- Unknown: Q150. Still not: Q148.
- Covers: longnames, all 13, one target. Not covered: the small frames' longest names in color (same dark, their room unchanged).

## Reevaluation before run 34 (this session's, the bar's end as a statue)
- Broke: our layout asked for a block cut straight where the bar begins, so every end looks sawn off beside the game's griffin (the user, 2026-12-29). No run asked how the end meets the bar, only where it is.
- Unknown: Q156, Q157, Q151 on this one. Still not: Q154 (Retail, the bar off the screen's edge).
- Covers: barend (the Demon Hunter's, then the Druid's as before: levels, reach, arrows, both ends in the shots). Not covered: Retail, a scaled bar, the other 11 (unchanged).

## Reevaluation before run 49 (the session "Themes 2.0: portrait options and selecting yourself", its first)
- Broke: the themes drew every face with SetPortraitTexture, never asking the game's two options; and nothing told them of the Shoulder Cam's stand-in (its own frame, CinematicShoulderSelfTarget, no TargetFrame), so it stayed plain.
- Unknown: Q160 to Q163, Q165.
- Covers: iconsself (one click). Not covered: Q164, a fight, Retail.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 51 (the Rogue's knife, that session's 1st) | 2026-12-29 | themestwo rogueknife, forever (q3d77, level 45 druid, 3440x1440) | 2 pass, 0 fail, errors +0, blocked +0, both shots looked at. Q167 | A real rogue as the target, retail |
| 50 (this session's 35) | 2026-12-29 | themestwo barend, forever (q0d77, level 44 druid, 3440x1440) | 3 pass, 0 fail, errors +0, both shots looked at. Q166 | Q154 (Retail) |
| 49 (the portrait options, that session's 1st) | 2026-12-29 | themestwo iconsself, forever (q8cff, level 44 druid in Cat Form, 3440x1440) | 14 pass, 0 fail, errors +0, all 10 shots looked at. Q160 to Q163, Q165 | Q164: needs another player; a fight; Retail |
| 48 (this session's 34) | 2026-12-29 | themestwo barend, forever (qd650, level 44 druid, 3440x1440) | 5 pass, 0 fail, errors +0, all 4 shots looked at. Q156, Q157, Q151 on this one | Retail; a bar off the screen's edge (here the screen cuts its foot, 8 points); a scaled bar |
| 47 (this session's 33) | 2026-12-29 | themestwo druidmoves longnames, forever (q024a, level 25 shaman) | 9 pass, 0 fail, errors +0, all 7 shots looked at. Q152, Q153, Q155 | Q154 (Retail, the bar off the screen's edge); a target's buffs beside the four new ends |
| 46 (this session's 32) | 2026-12-29 | themestwo longnames, forever (qf684, level 25 shaman) | 12 pass, 1 real fail (the Druid's), errors +0, all 13 shots looked at | The picture's letters were narrower than the game's (103 points for 111.7 at size 10): the game draws whole pixel sizes. Take a name's width from a log, not a picture |
| 45 (this session's 31) | 2026-12-29 | themestwo squaremap healcoming, forever (qa206, level 44 druid) | 15 pass, 1 fail, the test's own (the count and mail compared with None's places while a look's zone row moves them; asked after None now), errors +0, all 10 shots looked at. Q146, Q147, Q149 | Q148 |
| 44 (this session's 30) | 2026-12-29 | themestwo squaremap healcoming, forever (q4bb4, level 44 druid) | 23 pass, 1 real fail (the game's ring left hidden), errors +0, all 21 shots looked at. Q145, most of Q146 and Q147; a heal event 0.0017 ms | Two faults only the shots showed: the heal through the target's face, the count under the corner |
| 43 (this session's 29) | 2026-12-29 | themestwo mobs, forever (qae1e) | 7 pass, 0 fail, errors +0, all 10 shots looked at. Q144 | Q143 |
| 42 (this session's 28) | 2026-12-29 | themestwo mobs, forever (qc92c) | 3 pass, 0 fail, errors +0, all 7 shots looked at. Q142 | Q143; red names on the red panels |
| 41 (this session's 27) | 2026-12-29 | themestwo kits, forever (qe7f0) | 29 pass, 0 fail, errors +0, all 20 shots looked at. Q136 to Q140 | Q141: a fight, bags beside bar 1, a gamepad, retail; a real cast with hidden griffins |
| 40 (this session's 26) | 2026-12-29 | themestwo kits, forever (qd268) | 28 pass, 1 fail, the test's own (a place compared to 6 decimals; now 2). Q135, half of Q137 and Q140; all 21 shots looked at | None of the kit art was drawn: the wrong folder. The test passed it: shown is not drawn; it now tells a missing picture |
| 38 (the small frames, q10c8) | 2026-12-29 | themestwo warlockpet paladinpet creatures littles (forever, level 44 druid, 3440x1440) | Q129 to Q132, the rest of Q127 but buffs: 16 pass, 0 fail, errors +0, all 27 shots looked at; the Shaman's name is whole, the level's circle is clean at 50% | Q134: no verdict looked at the text, only the shots showed 0 / 0 |
| 39 (the fixes, qee46) | 2026-12-29 | themestwo creatures littles (forever, level 44 druid, 3440x1440) | Q134, Q129's two: 7 pass, 0 fail, errors +0, blocked +0, all 13 shots looked at; 19 small frames made in 5.4 ms, a health event 0.0035 ms, one brought up to date 0.022 ms | Q133: a group, a fight, a real target of target, a vehicle |
| 37 (the creature frames, q9458) | 2026-12-29 | themestwo creatures (forever, level 44 druid, a normal enemy yeti, 3440x1440) | Q125, Q126, half of Q127: 4 pass, 0 fail, errors +0, all 15 shots looked at; 3.12 ms a rank's first time at most, 0.037 ms a change after | No buffs on the target, a real rare or elite, focus. The Shaman's name was cut by its top rail: the rail is higher since, not seen in game |
| 36 (q02c4) | 2026-12-29 | themestwo targets | Q122 to Q124; 10 pass | Q121: needs another player and a fight |
| 35 (q58b9) | 2026-12-29 | themestwo warlockmoves priestmoves targets | Q115, Q116, Q118 to Q120, half of Q117; 16 pass | Q117's target of target: not up, and the step didn't make sure of it; Q121 not asked |
| 34 (their moments, q7509) | 2026-12-28 | themestwo <class>moves x9 (forever, level 7 mage, 3440x1440) | Q107, Q109 to Q112: 16 held shots, each beside its drawing at the logged time, all alike; errors +0 | 7 FAILs of the test's own: it allowed 0.03 s, a frame took up to 0.05 s. Still never tried: a fight, the classes themselves, a vehicle, retail |
| 33 (what moves on nine classes, qeaf1) | 2026-12-28 | themestwo <class>moves x9, monktile (forever, level 10 paladin, 3440x1440) | Q108, Q113, Q114; 50 pass, 0 fail, errors +0, every shot kind looked at | Q107, Q109 to Q112: the test's wait ended at once, so every held shot was the round's start |
| 32 (the arrow on its ring, qb762) | 2026-12-28 | themestwo hunterwind huntertile (forever, level 7 warrior, 3440x1440) | Q103, Q105, Q106: 16 pass, 0 fail, errors +0, all 14 shots looked at | A fight, a hunter with a pet, a vehicle, retail |
| 31 (the Hunter's wind, q4aa7) | 2026-12-28 | themestwo hunterwind huntertile (forever, level 7 warrior, 3440x1440) | Q102, Q104 to Q106: 16 pass, 0 fail, errors +0, all 14 shots looked at | Q103: the arrow flew off; no verdict can see it (a rect doesn't move with an animation), the shots did. A fight, a hunter with a pet, a vehicle, retail |
| 30 (the dripping poison, q2646) | 2026-12-28 | themestwo roguepoison roguetile deathknightfrost (forever, level 7 warrior, 3440x1440) | Q97 to Q101: 20 pass, 0 fail, errors +0, all 19 shots looked at | A fight, a rogue, a real pet under the drops, a vehicle, retail |
| 29 (the moving frost, qa4bc) | 2026-12-28 | themestwo warriorfire deathknightfrost deathknighttile (forever, level 7 warrior, 3440x1440) | Q92 to Q96: 19 pass, 0 fail, errors +0, all 16 shots looked at | A fight, a death knight, a real pet beside it, a vehicle, retail (its only client) |
| 28 (the moving fire again, qe64e) | 2026-12-28 | themestwo warriorfire (forever, level 7 warrior, 3440x1440) | Q87, Q88: 7 pass, 0 fail, errors +0, all 6 shots looked at | A fight, a vehicle, retail |
| 27 (the moving fire, q6dc3) | 2026-12-28 | themestwo warriorfire warriortile (forever, level 7 warrior, 3440x1440) | Q89 to Q91, half of Q87 and Q88: 12 pass, 0 fail, errors +0, all 10 shots looked at | Q87: the test's fault, shots spaced as the loop. Q88: the spark's picture. Both changed since. A fight, a vehicle, retail |
| 26 (the three longer panels, q473b) | 2026-12-28 | themestwo demonhunterpet, the frame and tile steps of warlock, rogue, demonhunter, names (forever, level 5 rogue, 3440x1440) | Q83 to Q86: 43 pass, 0 fail, errors +0, all 38 shots looked at; 0.003 ms a health or power event | A fight, the classes themselves, a real pet, a vehicle, retail |
| 25 (the names, q3351) | 2026-12-28 | themestwo evokertile names (forever, level 5 rogue, 3440x1440) | Q81, Q82: 57 pass, 0 fail, errors +0, all 27 shots looked at; fitting a name 0.001 to 0.002 ms, a new size 0.07 | The three longer panels, once drawn; a fight, a vehicle, retail |
| 24 (the ten new name panels, qb5f2) | 2026-12-28 | themestwo, the pet steps of warlock, warrior, deathknight, demonhunter, the frame and tile steps of all ten (forever, a level 1 character with a long name, 3440x1440) | Q77 to Q80: 96 pass, 0 fail, errors +0, all 110 shots looked at; 0.003 to 0.006 ms a health or power event | A fight, the classes themselves, a real pet, a vehicle, retail |
| 23 (the seven new pictures, qcf6c) | 2026-12-28 | themestwo, the pet, frame and tile steps of druid, hunter, shaman, rogue, priest, evoker, monk (forever, the level 44 druid, 3440x1440) | Q73 to Q76: 84 pass, 0 fail, errors +0, all 90 shots looked at; 0.003 to 0.005 ms a health or power event | A fight, the classes themselves (a real rogue's combo points, a shaman's totems), a real pet, a vehicle, retail (the Evoker's and the Monk's only client) |
| 22 (the three redone, q07b1) | 2026-12-28 | themestwo paladinpet magepet priestpet paladin paladintile mage magetile priest priesttile (q07b1, forever, a druid) | Q69 to Q72, 36 pass, 0 fail, errors +0, all 39 shots looked at | A fight, a real paladin, mage or priest, a real pet, a vehicle, retail |
| 21 (the last four, q9c94) | 2026-12-28 | themestwo priestpet and the frame and tile steps of warrior, shaman, rogue, priest, forever (level 44 druid in Cat Form, 3440x1440) | Q65 to Q68: 36 pass, 0 fail, errors +0, all 43 shots looked at; 0.003 ms a health or power event | A fight, a real rogue's combo points, a real shaman's totems, a priest's own pet, a vehicle, retail |
| 20 (Hunter's first, q9e42) | 2026-12-28 | themestwo hunterpet hunter huntertile, forever (level 44 druid, 3440x1440) | Q61 to Q64: 12 pass, 0 fail, errors +0, all 13 shots looked at; 0.0047 ms a health event, 0.0043 a power event | A fight, a real hunter's own pet, a vehicle, retail |
| 19 (Mage's first, q6311) | 2026-12-27 | themestwo magepet mage magetile, forever (level 7 mage) | Q57 to Q60: 12 pass, 0 fail, errors +0, all 13 shots looked at; 0.003 ms a health or power event | A fight, a vehicle, retail |
| 18 (Paladin's first, qf625) | 2026-12-27 | themestwo paladinpet paladin paladintile, forever (level 7 mage) | Q53 to Q56: 12 pass, 0 fail, errors +0, all 13 shots looked at; 0.003 ms a health or power event | A fight, a real paladin's own bar, a vehicle, retail |
| 17 (Druid's first, qa2ef) | 2026-12-27 | themestwo druid druidtile druidpet, forever (level 7 mage) | Q50 to Q52: 12 pass, 0 fail, errors +0, all 12 shots looked at; 0.004 ms a health event, 0.005 a power event | A real druid changing form, a fight, Astral Power's third bar, retail |
| 16 (the violet, qca5d) | 2026-12-27 | themestwo warlockpet, forever (level 16 warlock, demon out) | Q47, Q48, Q49 but shards: 2 pass, errors +0, all 3 shots looked at | Its 2 FAILs were the test's: it read the tint's color, secret once CineMode has faded the texture. It goes by gray or not now. Not covered: a shards bar, a fight, retail |
| 15 (Warlock's first, q67ed) | 2026-12-27 | themestwo warlock warlocktile warlockpet, forever (level 43 druid) | Q44, Q46, Q45 but a warlock's own: 10 pass, 0 fail, errors +0, all 12 shots looked at; 0.006 ms a health or power event | A real warlock with shards and a demon out (run on a druid), a fight, a druid's third bar, retail |
| 1 (q427f) | 2026-12-26 | themestwo | Q1 to Q5 | Q6: the page wasn't built yet (the user's order: art first). Its one FAIL was the test's: the frame art's alpha is secret |
| 2 (q30d7) | 2026-12-26 | themestwo (page) | Q6 | Its 4 FAILs were one real bug: the page kept its height from before the sliders showed, so they sat 22 px past its bottom (still seen at this window size). Fixed after the run (FitContentHeight on a pick), not run in game again |
| 3 (q5469) | 2026-12-26 | themestwo honor page, both clients | Q8 to Q10, Q12, Q11 but the click area | Its 2 FAILs per client were the test's: it compared the alpha of the game's two boxes, which couldn't be read as a plain number. The click area was in the same check: goes along with the next build's run |
| 4 (session's 5, qcbb5) | 2026-12-26 | themestwo honor others editmode, both clients | Q11, Q14, Q15 and Q16 for target and pet on Forever | Q13: thin lines broken up. Party's real frame: raid-style on both. Retail: Edit Mode showed none of the three (the step should have asked for a target first) |
| 5 (session's 6, q22f4) | 2026-12-26 | themestwo honor others target, forever (retail's half taken off, the user: no need for each client every time) | Q13, Q18; 10 pass, 0 fail, no errors | Not covered: a real party frame (needs raid-style party frames off and a group), retail's pet, a fight |
| 6 (session's 7, q0e6c) | 2026-12-26 | themestwo bar, forever | Q19 to Q22; 5 pass, no errors | Its one FAIL was the test's: it wanted the lower edge on the screen, where the game's own isn't. Not covered: a fight, several rows, a standing bar, retail |
| 7 (session's 8, q601d) | 2026-12-26 | themestwo honor page, forever | Q23 to Q25; 16 pass | Q24's check passed for nothing (IsFrameBuffer says it's set, not that it works): only the shots showed it |
| 8 (session's 9, q4162) | 2026-12-26 | themestwo honor, forever | Q26; 5 pass | The bars came out dark when solid: the clipping frame made for this run; only the shots show a color |
| 9 (session's 10, q1770) | 2026-12-26 | themestwo honor others editmode, forever | Q27, Q30, half of Q28 and Q29; 17 pass | Four faults only the shots showed: the first look at the three new frames |
| 10 (session's 11) | 2026-12-26 | themestwo honor others, forever (q8349) | Q28, Q29, Q31; 9 pass, errors +0, all 10 shots looked at | Nothing of this build. Not checked: a real fight, a druid, a real group, retail |
| 11 (session's 12) | 2026-12-26 | themestwo editmode small panels, forever (q55d1) | Q33, Q32 but the pet's bar; 18 pass | Q34 to Q36: step panels stopped on a slip in the test (tostring of a call that gives nothing). The offline check runs that step to its end now |
| 14 | 2026-12-26 | themestwo warrior, forever (level 6 warrior) | q9b97: 3 pass, 0 fail. Q38 | A health bar falling in a fight; a druid's third bar; a vehicle; retail |
| 13 (Warrior's first) | 2026-12-26 | themestwo warrior warriortile warriorfight, forever | qd4fc: 8 pass, 1 fail, the test's own (PlayerFrame's fade reads nil, rule forever.alpha.secret-sticks). Q37, Q39 to Q41, Q43 | A druid's third bar isn't on the sword yet; a vehicle, retail: not covered |
| 12 (session's 13) | 2026-12-26 | themestwo small panels, forever (q8ab2) | Q32, Q34 to Q36; 7 pass, all 8 shots looked at | Not checked: a fight, a group, quests in the tracker, the calendar left gold, retail. Errors +2, the test's: it opened the character window from code (known error); it doesn't now, and the queue refuses it |
