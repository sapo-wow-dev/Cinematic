# Buff running out: in fights (plan)

Status: BUILT 2026-12-29 (the user: "Build both", with the weapon hands in battlegrounds), proven offline, passed in game on Forever (qcc55, qff76, qc76b)
(Tools/tests/buff-ending.md Q23 to Q33), committed 2026-12-29. A friend's recast takes it off by itself (Q31, Q32). On top of Tools/buff-own-times-plan.md and
Tools/buff-groups-plan.md. Mock: Tools/buff-fights-mock.src.html (+ Tools/buff-own-times-mock-build.py).
The user, 2026-12-29: "the buff reminder only shows out of combat. is that by design, bug, limitation?", then OK'd to plan:
running out in fights, off to start; When missing stays out of fights (a wrong gray icon is worse than none).

## What the player gets

One switch under Lasting at least: **In fights** ("Shows them in fights too."), off. On: a buff that runs low in a fight comes
up in the buff row's first place, picture and time, and goes when you cast it again or it ends. Same times, Always, Never
and groups as out of fights. Forever only: Retail doesn't get the line (no such frame found there).

- When missing: out of fights only, as now. The gray icons go as a fight starts and are back after it.
- Buffs already up in fights (Buffs and debuffs, In combat): nothing changes, they're all there anyway.
- The tip's last words become "Not in battlegrounds." while it's on, and stay as they are while it's off.

## What the game allows

| Fact | Known from |
|---|---|
| In a fight no addon can read a buff, its time or its name | rule forever.auras.fight-apis-error, tested |
| Our own AuraContainer draws the buffs we name by spell ID in a fight, picture and timer, and its groups can be changed then | rule forever.auracontainer.own-in-fights, tested (q3c2e, q511f) |
| Buffs are readable one last time as a fight starts | UI/FightBuffs.lua does it, tested |
| Your own cast's spell ID is plain in a fight, just before the buff changes | tested 2026-11-11 |
| The same frame can draw a weapon's enchant (AddItemEnchantment) | read in Blizzard's code only |
| Its timer text can take a color by time left, alpha included | read in Blizzard's code only |

## How

1. As a fight starts, UI/BuffEnding.lua already holds every long buff with its end. It keeps them (it doesn't go stale for
   this part) and wakes at the next one due, as it does now.
2. Due: UI/FightBuffs.lua gets a fourth group, "ending", first in the row, and is asked for that buff's spell ID. The game
   draws it. Several at once stand side by side with no gaps. The "newest" group leaves these out, so none shows twice.
3. You cast it again: your cast's spell ID and a change of your buffs within half a second (so not one cast on a friend). It
   goes, and its new end is now + its full time. A cast of another in its group counts too.
4. Its old end comes: the group lets it go, whatever is on you.
5. The fight ends: read again as now; the row's own icons take over.
6. Weapons (Main hand, Off hand): the container's own enchant frame, switched on at the known end. If Q4 is no: out of
   fights only. (An enchant reads plain while a match's rules hide your buffs, qb5be. Read in a fight too, in this run: if
   it's plain there, a weapon needs no container, only its picture and time drawn by us.)

## What can't be right

- **A friend casts it on you again:** no addon can tell. The icon stays up until the old end, with the new time on it, so
  what it says is true, but it's in the way for up to your When under (2 min to start). Way B below could cure it.
- **It's dispelled or ends early:** the game draws nothing. Right by itself, no gray icon.
- **A buff you didn't have as the fight began**, from someone else: not known, no reminder till the fight is over.
- **Battlegrounds:** the same rules hide buffs there between fights as well. Not in this build. Its probe is in the run
  (Q6); if it works, the same switch could cover them.

**Way B, probed in the same run (Q5):** the picture written into the timer's text, and the text invisible while more than
your When under is left. The game would then hide it by itself when anyone refreshes it. Nobody has tried it here.

## Build

1. `buffEndingInFights = false` (Core.lua). A new key: nothing changes for existing players.
2. UI/BuffEnding.lua: entries kept through a fight, own casts, the due list handed over. UI/FightBuffs.lua: the group
   "ending", and the container made when either feature wants it. Frames.lua: the row held up in a fight for it alone.
3. UI/ShowPages.lua: the switch, only where the container exists. UI/ShowScenes.lua: the preview with In combat picked.
   UI/Why.lua: "A buff is running out".
4. Offline: buffending.lua (due in a fight, cast again, cast on a friend, a group's other, the old end, a fight over, off:
   as today), fightbuffs.lua (beside a new buff, never twice), showpagesmatrix.lua.

**Performance:** off, one check as a fight starts. On, nothing per frame: one wake when a buff is due, and about 0.1 to 0.3 ms
and 4 to 14 KB each time one comes up or goes (measured for New buff, 2026-12-13).

## Questions for ONE game run (Forever)

| # | Question | If no |
|---|----------|-------|
| Q1 | A buff due in a fight comes up at its moment, alone, in the row's first place? | the plan falls: stays out of fights |
| Q2 | Cast again in the fight: it goes at once? | it goes at the old end |
| Q3 | Beside a new buff's own peek: side by side, neither twice? | New buff waits for it |
| Q4 | A weapon's enchant drawn by the container in a fight? | weapons stay out of fights |
| Q5 | Way B: is a picture in the timer's text invisible above a time? | way A, with the friend's case above |
| Q6 | With a match's rules forced on: the same frame draws it, and your cast is seen? | battlegrounds stay out |

One fight of about 30 seconds on a weak mob: a long buff counted as nearly over (as the tests do now), then cast again once.
