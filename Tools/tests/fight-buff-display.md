# New buffs in a fight, drawn by the game: test ledger
Goal: on WoW Forever a buff you gain in a fight comes up alone, every time (Just the new one).
Code: UI/FightBuffs.lua, Frames.lua (auraWatcher, ns.CheckNewBuffIcons, ns.ShowOnlyNewBuffs). Test: Dev/FightBuffsTest.lua.
Offline: Tools/offline/fightbuffs.lua (`old`: the way before it, which fails on the user's case).

The user, 2026-12-13: Rejuvenation cast at the start of a fight, no buff shown. Replayed offline: cast from cat form,
the form, Leader of the Pack and the new buff change in ONE aura change, 4 buffs -> 3. The old way told new buffs by
their count going up, so it took it for one that ended. Six sessions before (2026-11-11 to 13) each mended that guess.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Our own AuraContainer, made out of fights, draws in one? | forever | YES, picture and timer | q3c2e shots |
| Q2 | Its slot's spell ID filter changed in a fight shows the buff just cast? | forever | YES, within half a second (Cat Form by its ID; Prowl by its ID out of a fight) | q3c2e |
| Q3 | Sorted by aura ID, reversed, is the newest buff first? | forever | YES, IDs go up; the list's own order is another | q3c2e step 1 and shots |
| Q4 | Same place, size and timer as the game's icon? | forever | Timer and place right by the shots | q3c2e |
| Q5 | Cost of a change (ms, KB)? | forever | 0.07 ms out of a fight, 0.1-0.3 ms and 4-10 KB in one | q3c2e |
| Q6 | Is the cast's spell ID the buff's? | forever | Rejuvenation 3627: yes by the log's picture; learned per spell out of fights | offline, run 1 step 1 |
| Q7 | IsSpellHelpful / IsSpellHarmful plain, and right for forms and attacks? | forever | YES: heals and forms helpful, Moonfire and Claw harmful | q3c2e step 1 |
| Q8 | Retail? | retail | no export of its container: old way kept, nothing changed | offline |
| Q9 | A short buff not seen since the reload stays till it ends, back in cat form too? | forever | YES (both, after run 3's fix). Run 2: YES for Rejuvenation (alone at 2 s left). NO for Regrowth cast right before cat form: gone after 3 s, only the last cast was kept | qeaa8, q511f shots |
| Q10 | Several at once: side by side, in order, no gap, none jumping, two casts in one moment? | forever | YES: Regrowth, Cat Form, Leader of the Pack in a fight; Regrowth alone then, to 2 s left, its place unmoved. Two SHORT ones together: asked for and the display up by the log (17:47:29), no shot | q511f |
| Q11 | A short buff cast before the pull goes on in the fight? | forever | YES by the log: Rejuvenation and Regrowth both carried over, the display fully up; no shot of that moment | q511f |

## Plan tree
Q1 no -> the old way with the cast's spell as the answer to "which one". Q2 no -> one container slot per known buff,
switched on and off (that works: forever.auracontainer.slot-switch-in-fights). Q3 no, oldest first -> sortDirection
Normal; no order at all -> SetAuraSlotSortMethod by ExpirationOnly is no help, so procs keep the old way and only casts
use the display. Q4 off -> PlaceButton. Q5 over 1 ms -> one slot set per frame. Q7 wrong -> MayBuff by what was seen.
All yes -> the old way's Forever parts (WhichBuffAdded, SettleAddedBuff...) can go, in a commit of their own.

## Known gaps (as before it)
- A proc coming in the same change as another buff ends isn't told (the count stays the same).
- With Close the gaps off, a fight's new buff still comes at the row's start: its own place isn't known.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-13 (q3c2e) | fightbuffs | Q1-Q5, Q7 | Q9: a cast not seen as a buff yet only got the newest's 3 s, and Cat Form's Leader of the Pack could take its place. Now asked for by the cast's ID as well (offline case added). The test's own verdicts missed it: the shot showed it; it now fails by itself |
| 2 | 2026-12-13 (qeaa8) | fightbuffs | Q9 in part | Q10, Q11: the test cast one buff; the player's own Regrowth beside it showed the fault (19 s left in the 5 s shot, missing in the next). The user asked for several buffs and the run-out setting to be checked |
| 3 | 2026-12-13 (q511f) | fightbuffs, all steps | Q9, Q10, Q11 | Nothing open. Regrowth was cast 15 s after Rejuvenation, so no shot has the two side by side, and "Rejuvenation still up near its end" passed though it was over: now logged as not checked |
