# Quest Vision menu: test ledger
Goal: the redesigned Quest Vision page (Tools/quest-vision-menu-plan.md): the medal, Quest Sense, one simple page.
Code: Visions/QuestPage.lua (the page), QuestMarks.lua, QuestSense.lua, QuestMobs.lua, QuestGlow.lua, Plates/PlateParts.lua,
Migrations.lua questPageV1. Test: Dev/QuestPageTest.lua `questpage`; offline questpage, questpagematrix, questmarks, questpagekit. Probe: Dev/QuestMedalTest.lua
`questmedal`, offline Tools/offline/questmedalkit.lua, art Tools/quest-medal-textures.py.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can a ring fill part way and stand still on a plate? (a paused cooldown, or a very long one) | forever | PAUSED: yes. Very long: draws nothing, though its verdict passed (IsShown proves nothing) | run 1 shots |
| Q2 | Does it fade with the medal, and look right at 28 px? | forever | Reads well at 28 px, and the ring fades with its medal at 35% | run 2 shot |
| Q3 | Is the bag bright enough: plain, a second one added at half, at full? | forever | FULL is brightest and keeps its shape; plain is muddy, as in the mock's first try | run 1 shots |
| Q4 | Are a mob's quest lines plain in an open-world fight? | forever | YES, 36 reads, 0 secret; GetQuestObjectives too (dungeon enemies NO: rule forever.tooltip.lines-secret-in-instance) | run 1 |
| Q5 | Is a mob on several quests read as separate titled lines? | forever | YES out of a fight (Defias Smuggler, two quests) | q6cb0; run 1 fight if met |
| Q6 | Can a medal be made and its ring set in a fight, nothing blocked? | forever | YES | run 1 |
| Q7 | When a count moves, in what order: the event, the log's number, the tooltip's? (the burst, no stale ring) | forever | Event and log together, in the fight. The tooltip's: not seen, not needed (count from the log) | run 1 |
| Q8 | Does a dim under the plates leave them and the medals bright? | forever | names YES (rule forever.plate.draw-order); medals YES at 30, 50, 70%. The mobs darken with the world: 70% nearly hides them | run 1 shots |
| Q9 | Cost of a medal and of setting its ring; garbage | forever | made 0.082 ms, set 0.0005 ms, no garbage | run 1 |
| Q10 | Stray icons or plates with Quest objects on by default | forever | None: no mark on anyone who isn't a quest mob, six looks | run 2 |
| Q12 | The page in real letters: anything cut or covered, five rows on once it's turned on? | forever | Nothing cut or covered, five rows on. The Key box was blank (its words never set) and the crate showed behind the dialogue: both fixed, checked offline | run 2 |
| Q13 | Every look drawn right by real plates and at 35%; the lights | forever | All drawn, on a plate and at game size; the three lights too | run 2 shots |
| Q14 | Quest Sense with CineMode on: marks only then, the dark, its end | forever | Lights, darkens 40%, ends. FAIL: "Marks show only then" left the mark up: the plates' own Quest Icon row (starts ticked) held it, the Marks switch off too. Fixed: under that switch and Sense (ns.QuestIconRowOn) | run 2; run 3: PASS, none before, 2 lit, none after |
| Q15 | A killed mob's burst: can one hung on its gone mark be seen, or only one over you? | forever | Only one over you can be seen; one hung on the gone mark draws nothing | run 2 shot |
| Q16 | Cost in the game: the picture, a mark, the light, the burst | forever | picture 0.025 ms a frame, light 0.007, burst 0.020; a mark set again 0.009 | runs 2, 3 |
| Q17 | Quest Sense at a Fishing Trap nothing knows (the user, 2026-12-25: nothing lit beside one): lit, and where does its light sit, near and far? | forever | YES (qf245): guessed and lit; the beam ends just above the trap beside you and a few yards off (shots) | run 5 |
| Q18 | With SoftTargetInteractRange 40 and Arc 2, from how far is a trap picked, behind you and in front? | forever | 10 yards in front, 0 behind, with 40 / arc 2 asked on every line; rule forever.softtarget.object-reach. The tooltip says so now | run 5 |
| Q19 | Does looting one teach its kind (questObjectKinds)? | forever | YES (q4053, qf245): kind 694772 for quest 99127: A Net Disaster (the fish went 4 to 5, the junk stayed 0; 99143 is the other one) | run 4, 5 |
| Q20 | ClosestGameObjectPosition(kind): a place and distance, plain, from how far? (it could point to every known kind) | forever | NO (q4053): nothing at every yard; rule forever.object.closest-position-nil | run 4 |
| Q21 | Quest Sense's stronger animation (the user's pick from Tools/quest-sense-mock.src.html): does it read in the game, as in the mock? | forever | YES: gather, burst, wave, soft ring and the mark lighting up all show as in the mock (shots) | run 7 (qc6a6) |
| Q22 | Does the wave start at your feet, over the shoulder, at zoom 5, yours and 16? (x: ns.ShoulderYouShift; y: an estimate from the zoom) | forever | YES by eye in the shots at zoom 5, 9 and 16, over the shoulder; the height is still an estimate | run 7 (qc6a6) |
| Q23 | Do real nameplate marks scale, flash and go back, with no blocked action or measuring error? | forever | YES for one mark (a Gray Forest Wolf): answered, stayed at 1.25, back to 1, no errors or blocked actions | run 7 (qc6a6) |
| Q24 | What a frame costs, the wave running and between | forever | 0.0233 ms with the wave running, 0.0038 ms between rings, no garbage (one mark at most) | run 7 (qc6a6) |
| Q11 | All of it on retail | retail | open: after the build | later |
| Q25 | Dialogue on one parchment sheet (Visions/QuestTalk.lua SHEET): torn on all sides with no seam, bronze ring round the face, a legible heading, in the real dialogue and the picture? | both | forever YES; retail open | run 8 |
| Q26 | Its page turned keeps its size; card beside / apart get their own sheets; Chat bubble, Dark, None as before | both | forever: size and sheets YES; the other looks NO, see Q28; retail open | run 8 |
| Q27 | Does BlueMenuRing exist on retail? (the picture shows no ring if not) | retail | not tested: the user, 2026-12-25, "we can just test forever" | - |
| Q28 | After parchment, do the other looks get their own text color and shadow back? (SetFontObject leaves both: rule forever.fontstring.own-color-shadow-outlive-font-object) | both | YES, fixed (SHEET.Font); forever in game, retail offline | run 9 |
| Q29 | The rewards' numbers (coins, experience) on Parchment in dark ink, no outline (the user, 2026-12-25), still white and outlined on the other looks? | both | YES; forever in game, retail offline | run 9 |
| Q30 | Dialogue and Quest item button off and hidden for a new player (the user, 2026-12-25: "i dont see a lot of value"): Marks alone, the picture's shorter story right, their rows back for who has them on? | forever | YES: in game on Forever; offline on both clients (questpage, questpagematrix) | run 10 |
| Q31 | The coin and rim at 64 px with no hairline, the bag's second copy at 0.6 on the coin (the user, 2026-12-26: today's look low res): smooth at game size, and how soft twice as big? | forever | YES: no dots, no steps, still clean twice as big; the bubble's three dots come out uneven at game size (its own 128 px art, not touched) | run 11 |
| Q32 | A mob with two objectives open: the rim in two halves (the user, 2026-12-26). Does the right one, a swipe NOT reversed, draw from the bottom up standing still, and do the halves read at 28 px? | forever | YES: bottom up on both sides at 0, 2, 10, 30, 50, 90 and 100%, still, legible at game size | run 12 (q9bd2) shot |
| Q33 | On a real mob of two quests: both read from its tooltip, each half at its own count? | forever | YES (Southsea Freebooter: hats 0/20, kills 3/10) | run 12 (q9bd2) |

## Plan tree
- Q25 a seam or a doubled blotch: a wider middle piece. Q27 no: the ring from Forever's frame corner, or our own art.
- Q1 both work: the long one (no pause to undo). One works: that one. Neither: a set of drawn rings, as CdmRing's textures.
- Q2 the ring doesn't fade: drawn rings instead. Q3 none bright enough: a bag of our own drawing.
- Q4 secret in fights: the ring keeps its last count, set again as the fight ends; the kill's number from the quest log if
  that is plain (logged in the same step).
- Q6 blocked: medals made before fights, a new plate's after it.
- Q7 the tooltip later than the log: read again SETTLE seconds after, as QuestMobs.lua does for its yes or no.
- Q8 medals dimmed too: no dim in Quest Sense. The shots at 30, 50, 70% pick the start value.

- Q32 the right half blank or from the top: SetReverse(true) with a mirrored start (it fills from the top down), the left one as it is.
- Q15 it can be seen: the burst goes on the dead mob's mark, ended if its plate comes back. Not seen: stays over you.
- Q13 a ring that doesn't fade: drawn rings. Q12 cut or covered: that line fixed, only step 1 again.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | questmedal (qe2c1, Forever, druid 43, Tanaris) | Q1, Q3, Q4, Q6 to Q9 | Q2's fade (the plate was off the screen, the test's fault: fixed); a mob on two quests in a fight not met |
| 2 | 2026-12-25 | questpage (q3967, Forever, druid 43, Tanaris): 31 pass, 2 fail, 1 skip | Q2, Q10, Q12, Q13, Q15, Q16 | Q14 (a real bug, fixed); the count after a kill: no second marked mob was near, the test now waits for one |
| 3 | 2026-12-25 | questpage page world kill back (q42b6, Forever, Tanaris): 18 pass, 0 fail | Q14; the Key box's words, no crate behind the dialogue; after a kill 2 marks at the log's count | Q11 (retail) only |
| 4 | 2026-12-25 | questpage objects (q4053, Forever, Elwynn, Crystal Lake): 5 pass, 2 fail | Q19, Q20; the page's picture with its beam over the crate; guessed at the trap | Q17, Q18: our light errored under the nameplate and Cinematic stopped itself; the stand-in let GetPoint through (now refused) |
| 5 | 2026-12-25 | questpage objects (qf245, Forever, Crystal Lake): 6 pass, 1 fail (behind you: the game's limit) | Q17, Q18, Q19 | Q11 (retail) only |
| 6 | 2026-12-25 | questpage answer (q1487, Forever, druid, Stormwind): 1 pass, stopped | the page's picture plays it (shot) | Q21 to Q24: the step waited for a quest mob before anything else (the test's fault: the wave runs anywhere now, the mob last) |
| 7 | 2026-12-25 | questpage answer (qc6a6, Forever, rogue, Elwynn Forest): 6 pass, 0 fail, 0 errors | Q21 to Q24 | a quest object's own flash (offline only), several marks near and far at once, retail: not in this run |
| 8 | 2026-12-25 | questpage sheet talk (q4d46, Forever, rogue, Goldshire): 21 pass, 0 fail, 0 errors | Q25, Q26 on Forever | Q28, seen only in the shots (no check looked at text colors: now one does); the talk list (Marshal Dughan opened straight on his quest); Q27 waits for retail |
| 9 | 2026-12-25 | questpage talk (q9283, Forever, rogue, Goldshire): 16 pass, 0 fail, 0 errors | Q28, Q29 | Q27: retail not run, the user's decision; the talk list, a campaign page and a reward choice only offline |
| 10 | 2026-12-25 | questpage page (qc62a, Forever, rogue, Goldshire): 9 pass, 0 fail, 0 errors | Q30 | Q11, Q27 (retail) only: not run, the user's decision |
| 11 | 2026-12-26 | questpage looks (q6572, Forever, hunter, Teldrassil): the shot, 0 errors | Q31 | on a real nameplate, retail: not in this run |
| 12 | 2026-12-26 | questpage two back (q9bd2, Forever, druid 43, Tanaris): 3 pass, 0 fail, 0 errors | Q32, Q33 | an objective finishing on a real mob (the rim whole again, its burst on that mark): offline only; retail |

## Reevaluation before run 4
- Broke: runs 1 to 3 proved Quest Sense on mobs only. Its object half rested on QuestGlow.lua, whose ledger (questglow-lock.md, Q6) already
  said a Fishing Trap counts only while the game's tooltip is up. No run stood at an object.
- Unknown: whether an unknown object lights (Q17), where the light sits near and far (Q17), the real reach behind and in front (Q18), the
  kind learned from loot (Q19), whether ClosestGameObjectPosition reads for our kind (Q20), the page's picture with the light moved.
- Covers: one step, objects: beside the trap (Q17), one walk 30 yards out and back (Q18, Q20 at each yard, the far shot), looting it (Q19), the
  page shot. Not covered: a second trap lit from memory without Sense (offline only), the gamepad UI (the game lays its own range and arc), retail.

## Reevaluation before run 7
- Broke: the step asked for a quest mob first, though only the marks need one; it was run in Stormwind and showed nothing.
- Unknown: how the wave reads in the game and where it starts at three zooms (Q21, Q22), real marks scaling and going back (Q23), ms a frame (Q24).
- Covers: step answer: the wave's shots, the zooms and the cost wherever you are (Q21, Q22, Q24), then the marks by a quest mob (Q23), skipped with
  Can't do it. Not covered: a quest object's own flash (offline only), the gamepad UI, retail.

## Reevaluation before run 8
- Broke: nothing from runs 1 to 7: a new part (the dialogue's look, session "Dialogue window improvements").
- Unknown: Q25 to Q27.
- Covers: step sheet (the picture, four looks), step talk (one quest left open: the list if there is one, one sheet, a page turned, beside,
  apart, the other looks). Not covered: a campaign quest's page with a picture on it (offline only), over the head, the turn-in's reward choice.
