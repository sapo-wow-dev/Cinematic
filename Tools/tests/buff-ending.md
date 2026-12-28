# Buff running out: test ledger
Goal: a long buff comes back alone when it's about to end, until it ends or is cast again (Buffs & Debuffs page, off by default).
Code: UI/BuffEnding.lua, Frames.lua (ns.buffEnding, justNew), UI/ShowPages.lua, UI/ShowScenes.lua, UI/Why.lua. Test: Dev/BuffEndingTest.lua.
Offline: Tools/offline/buffending.lua [forever|retail] [kit].
Asked by: Papyrus, Discord, 2026-12-27 ("Long term buffs expiring").

## Rules
Counts: longer than a minute, and at least twice the time picked (10 s to 5 min, 2 min to start). Not: the Except list,
debuffs, no timer. Hidden in a fight, on a flight and out of CineMode; read again 0.5 s after a fight.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A buff's time and picture readable out of a fight? | forever | YES | rules forever.auras.caster-readable-at-fight-start, ns.ShortAuraLeft in use |
| Q2 | Readable in a fight? | forever | NO, every call errors: hidden then | rule forever.auras.fight-apis-error |
| Q3 | Does the pass wake by itself when one is due, with nothing else going on? | forever | YES, 0.05 s after it was due, fully up at 1.16 s | q7ee8 step 3 |
| Q4 | Only that icon drawn, right place, picture and timer? | forever | YES (Well-Rested, 3 long buffs on; DaylightUI's Buffs part not loaded) | q7ee8 step 3 and shot 083939 |
| Q5 | Does the game name a recast (updated, or removed + added) so it goes at once? | forever | YES, let go at once, faded out 1.45 s after the cast | q5b24 |
| Q6 | After a real fight; weapon enchants | forever | offline only | buffending.lua |
| Q7 | Retail in game | retail | offline only | buffending.lua retail |

## Plan tree
Q3 no -> a timer of our own for the next one due. Q4 more than one -> the log's drawn list says which picture. Q5 no ->
the log says what is kept; read all your buffs again on each change that names one that's up.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q7ee8 | 2026-12-28 | buffending | Q3, Q4; off = nothing (6 pass, 1 skip, 0 errors) | Q5: the test picked Well-Rested, an hour's cooldown. It now takes Thorns, or a spell you know |
| 2 q543b | 2026-12-28 | buffending buff recast | none (1 pass, 1 skip, 0 errors) | Q5: the test's fault. A 10 s pause left "Cast Thorns" on screen; the user's cast in it counted before the ask, so the real one was missed. Now hands off, the buff read again after every wait; rehearsed with early casts (BE_EARLY=2, 5, 11) |
| 3 q5b24 | 2026-12-28 | buffending buff recast | Q5 (4 pass, 0 errors) | nothing; Q6 and Q7 stay offline only |
