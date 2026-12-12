# ActionBar Auras support: test ledger
Goal: ActionBar Auras' colored squares (with their timer and stack text) fade with the action bars when Cinematic hides them.
Code: Support/ActionBarAuras.lua, its two calls in Frames.lua (ns.EntryDrawn); Dev/ActionBarAurasSupportTest.lua (`/cine debug abasupport`); offline: Tools/offline/actionbaraurassupport.lua (the support on the real fades), Tools/offline/actionbaraurasprobe.lua (the test itself). Forever first (the user, 2026-12-12: "lets do forever"; the player's client is unknown, the addon runs on both).
Notes on the addon: Tools/addon-kit/addons/ActionBarAuras.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can its two holders be found at our load, before it makes its slots? What do they say they are, what does the walk cost? | forever | YES: 2 holders, GetObjectType says "Frame" (find them by their methods); the walk 19.6 ms for 15,207 frames. Who made them: not told by their fields | run 1 found |
| Q2 | Is each slot's key its action button's name, seen as it's made? | forever | YES: 215 slots each, every key a button name, seen as made | run 1 found |
| Q3 | Do the squares stay up with their bars faded (the player's report)? | forever | YES: both green squares left floating with bars 2 and 3 at alpha 0 (shot 081928) | run 1 bug, the shots |
| Q4 | Does a holder take our SetAlpha, out of a fight, in one, after one? | forever | YES in all three, and on screen (shots 081931, 081952) | run 1 calm, fight, after |
| Q5 | Does one slot switch off and on, the others left alone, in a fight too? | forever | YES in all three; only that square goes (shots 081934, 081955) | run 1 calm, fight, after |
| Q6 | Do the addon's own updates go through a replaced SetAuraSlotEnabled? | forever | YES: 430 calls since the target change, B held off twice | run 1 found, fight |
| Q7 | Are a square and its glow reachable on their own? | forever | out of a fight yes; in a fight NO, forbidden | run 1 calm, fight |
| Q8 | What does switching 12 slots cost, ms and KB? | forever | 12 slots: about 1.4 ms, about 116 KB | run 1 cost |
| Q9 | Are auras secret there (C_Secrets.ShouldAurasBeSecret)? | forever | false out of a fight, true in one | run 1, each step |
| Q10 | The same inside a dungeon or a delve, where auras are secret in fights | retail | not tested | the user, 2026-12-12: "we dont need retail" |
| Q11 | The same answers on retail? | retail | not tested | the user, 2026-12-12: "we dont need retail" |
| Q12 | Two bars hidden: their squares go and come back? | forever | YES (shots 083524, 083527) | run 2 hidden |
| Q13 | Every bar hidden: the holders fade with them to 0, no slot switched? | forever | YES: 22 looks during the fade, 0.00 off the bars, 62 slots on before and after (083532) | run 2 together |
| Q14 | In CineMode, as the player has it: no square without its button? | forever | YES (083539), both bars hidden there | run 2 cine |
| Q15 | The same in a fight, squares asked for while hidden staying off? | forever | YES (083600, 083603) | run 2 follow |

## Plan tree (step 3)
Taken after run 1: the first branch (Q4 and Q5 yes in a fight).
- Q4 and Q5 yes in a fight: the holders' alpha follows the bars with squares; bars faded apart switch their slots.
- Q4 no in a fight: the holders back to 1 as a fight starts, slots switched instead.
- Q5 no in a fight: holders' alpha only (all its squares together).
- Both no: stop and report.
- Q1 no: ask for the holders another way before anything is built. Q6 no: the addon brings hidden squares back, so look again after each target change.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | abasupport (qbc5f, Forever 71346, shaman 25, Darnassus) | Q1-Q9 (22 pass, 0 errors; 11 shots opened) | Q10, Q11: retail, once the support is built |
| 2 | 2026-12-12 | abasupport (q825d, Forever 71346, druid 38, Riverglades) | Q12-Q15 on Forever (41 pass, 0 errors; 7 shots opened; real squares with timers went and came back too) | none; retail left out (the user: "we dont need retail") |
