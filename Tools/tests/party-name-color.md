# Party name color: test ledger
Goal: a party member's name is the same color far (the game's head name) and near (our plate name). Bug B121.
Code: Plates/NameRowLook.lua (AllyRow :365, KindRow :375), Plates/PlateParts.lua (:586, :653), Dev/PartyNameColorTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | UnitSelectionType / Color (extended or not) for a party member: 16 (recent ally) and light blue? | forever | open | run 1 step reads |
| Q2 | Is a party member also IsRecentAlly? | forever | open | run 1 step reads |
| Q3 | What color do we paint on their plate (CineMode on), and the game's own (off)? | forever | open | run 1 steps reads, near |
| Q4 | The far head name's color (shot, pixels of the letters) | forever | open | run 1 step far |

## Plan tree
Q1 16 / light blue -> group members take the game's selection color (UnitSelectionColor(unit, true)) instead of Friends blue; need: does it hold for non-recent-ally party members (a stranger in a dungeon group)?
Q1 plain blue and Q4 light blue -> the engine colors group members itself: match the shot's color (a fixed constant), need: its value from the shot.
Q2 no, Q1 16 -> the game types a party member 16 by group alone.

## Seen before run 1 (user's two-client shots, 2026-12-22, trial client with Cinematic OFF)
The game's own head names: a grouped member (Shinnu, large text) ~ 0.71, 0.67, 0.95 (brightest pixels 182,178,241), pale lavender;
non-grouped players ~ 103,95,190 (small text, outline-dimmed: blue-violet). The group color is NOT the recent-ally cyan
(0.325, 0.788, 1): the recent-ally guess looks wrong. Q5 added: is the lavender in C_UIColor.GetColors.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qa08b/q2ff1) | 2026-12-22 | partycolor | Q1: selType 6, color 0.667,0.667,1 (ext) for a party member, 5 and 0.376,0.376,1 for others. Q2: not a recent ally. Q4: far shot showed OUR name 102,102,255 (your own settings: Always names for all) | Q3 near never reached: the wait needed a plate, plates off (test bug) |
| 2 (q9eb1) | 2026-12-22 | partycolor | CineMode-off shots: game head names party 169,169,255, others 96,96,255 (= Q1 exactly) | Q3: the test turned nameAlwaysAllNames off, so with CineMode on no name of ours drew at any distance (0 pure-blue pixels in 3 shots, hasPlate false at 9 yd); its verdicts passed anyway (test bug) |

Settled without more runs: the fix target is UnitSelectionColor(unit, true). Q3 (a plate name of ours near a member) is seen in run 1's far shot and
follows from PlateParts.lua:586-592 and :675; a fix run proves it in game.
| 3 (qdfd7) | 2026-12-22 | partycolor | THE FIX WORKS IN GAME: CineMode on, near (6 yd) our name on the party member is 169,169,255 = the game's lavender exactly; mid (23 yd) the same color dimmed (145,140,206); far (57 yd) no name of ours (the game's head names are off in CineMode, not ours to draw) | the test's own verdict read none (3 FAIL, test bug): it found our name through GetNamePlateForUnit("party1"), which gives none; lookup by the plates' units now, unverified |
