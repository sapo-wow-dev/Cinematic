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
| Q11 | All of it on retail | retail | open: after the build | later |

## Plan tree
- Q1 both work: the long one (no pause to undo). One works: that one. Neither: a set of drawn rings, as CdmRing's textures.
- Q2 the ring doesn't fade: drawn rings instead. Q3 none bright enough: a bag of our own drawing.
- Q4 secret in fights: the ring keeps its last count, set again as the fight ends; the kill's number from the quest log if
  that is plain (logged in the same step).
- Q6 blocked: medals made before fights, a new plate's after it.
- Q7 the tooltip later than the log: read again SETTLE seconds after, as QuestMobs.lua does for its yes or no.
- Q8 medals dimmed too: no dim in Quest Sense. The shots at 30, 50, 70% pick the start value.

- Q15 it can be seen: the burst goes on the dead mob's mark, ended if its plate comes back. Not seen: stays over you.
- Q13 a ring that doesn't fade: drawn rings. Q12 cut or covered: that line fixed, only step 1 again.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | questmedal (qe2c1, Forever, druid 43, Tanaris) | Q1, Q3, Q4, Q6 to Q9 | Q2's fade (the plate was off the screen, the test's fault: fixed); a mob on two quests in a fight not met |
| 2 | 2026-12-25 | questpage (q3967, Forever, druid 43, Tanaris): 31 pass, 2 fail, 1 skip | Q2, Q10, Q12, Q13, Q15, Q16 | Q14 (a real bug, fixed); the count after a kill: no second marked mob was near, the test now waits for one |
| 3 | 2026-12-25 | questpage page world kill back (q42b6, Forever, Tanaris): 18 pass, 0 fail | Q14; the Key box's words, no crate behind the dialogue; after a kill 2 marks at the log's count | Q11 (retail) only |
