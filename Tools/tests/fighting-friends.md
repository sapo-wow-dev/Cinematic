# Friendly players: Fighting: test ledger
Goal: a friendly player's nameplate or name shows while they fight, and 3 s more.
Plan: Tools/fighting-friends-plan.md
Code: Plates/PlateFighting.lua, Effects.lua (row FriendsFighting, ns.plates.FightingWants), UI/ShowHeads.lua (the line)
Offline: Tools/offline/platefighting.lua (64, both clients), platefightingkit.lua (the game step rehearsed)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | UnitAffectingCombat on a friendly player's plate: plain? | forever | YES, plain | q135d, q72e5 (simprobe platecombat) |
| Q2 | Is it true just while they fight (their target hostile, a player beside them false)? | forever | YES: 55 looks with a hostile target, 3 with none; 36 fighting and 53 not, 0 wrong | run 2 |
| Q3 | Does UNIT_FLAGS come for their plate as their fight starts and ends? | forever | not first in any of 4 changes; how often it came wasn't logged (it is now). No matter any more: the line looks itself, twice a second | run 2 |
| Q4 | The 3 s, then the fade, on a real player | forever | YES, 3.2 s | run 2 |
| Q5 | A city with Open world picked: no plates asked for? | forever | YES: bars false, plates false for this line in Stormwind | run 1 |
| Q6 | Cost of a pass with the line on and off | forever | 5 plates: 0.211 ms on, 0.205 off; 3 plates, fights near: 0.187 on, 0.149 off; a crowd open | runs 1, 2 |
| Q7 | A group member's plate | forever | open | a later run, if in a group with one fighting near |
| Q8 | Any of it on Retail | retail | open, not tested | a later run |

## Plan tree
- Q2 no (true for players who only stand there) -> the line can't be told apart this way: back to the user.
- Q3 no -> it works, up to 2 s late (the plates' own timed look). A faster look while the line is on: its cost first.
- Q4 other than ~3 s -> the timer, PlateFighting.lua's Tick.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | platerange fighting (q1836), Stormwind | Q5, Q6 with few plates; the page and /cine find unfolding its section | Q2-Q4, Q7: nobody fought there. Its 3 FAILs were that; the step now says skipped |
| 2 | 2026-12-27 | platerange fighting (q2f8a), Elwynn Forest, 7 PASS | Q2, Q4, the plate shot on a real player | Q3 half: the test read the plates 5 times a second and so asked for the line. The look added after it is proven offline only |
