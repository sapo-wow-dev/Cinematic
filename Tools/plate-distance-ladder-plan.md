# Nameplate distances: exact steps for everyone (built 2026-12-25, not committed; passed in game on both clients, q55c4)

Asked: Shamus (Discord, 2026-12-18), friendly NPC nameplates only when near. The user, 2026-12-25: a better distance
system than ~30 yards: closer steps (melee) and the render distance. Follows Tools/plate-distance-plan.md (built
2026-11-25). Facts and runs: Tools/tests/plate-distance.md, Q16 to Q22.

## What the game allows (Forever, run q38a9; target runs q05f4, q84a9)

| Who | Out of a fight | In a fight |
|---|---|---|
| Friendly players and NPCs | 5, 10, 15, 20, 30 yd | not asked (the game may block it): the last answer kept |
| Enemies | 5 to 40 yd in fives on a target; on plates 5 and 30 seen | the same, plain, nothing blocked |

- Items you don't own do the measuring, so it's the same for every class. 0.005 ms a question.
- Two item lists: one for enemies (rangeItemsProbe), one for friends (plateItemsProbe). Their data is asked for once.
- A few NPCs answer no item (Greatfather Winter, event props). Way round: the interact distances, ~10 and ~28 yd.
- Render distance is TWO game settings: nameplateMaxDistance (NPCs and mobs) and nameplatePlayerMaxDistance (players).
  Both locked in fights, both per character. 40 plates at most, whatever the distance.
- Past plate range nothing shows in CineMode: it holds the game's own names off (run q0075).

## What you get

1. **Show within**, one pick on the Friendly and the Friendly NPCs tab: Any (to start with), Melee, 10, 15, 20, 30. Past it the plate and its name fade out, and in again as you come near.
   In the menu it runs near to far, "Show within (yd)": Melee, 10, 15, 20, 30, Any last (the user, 2026-12-25).
   Your target, mouseover, pet and group rows are left out of it: they show as their rows say.
2. **Enemies in** (was Enemies in ~30 yd) keeps its row and ticks; its distance is a pick after its name, Melee to 40,
   30 to start with. The Enemy tab has no Show within.
3. **Smart rows**: Within and Past take the same steps, besides ~30. Old rows keep their ids.
4. **Render distance** on the Nameplates page: two sliders, NPCs and Players. They set the game's own settings; while Graphics Boost
   holds the first, its slider is what moves.

## How

- `ns.UnitWithinYards` (Frames.lua) gets item rings ahead of the spell rings. Everything that measures goes through it.
- Only a pick or row that's on asks: one question a plate, 5 times a second, answers kept 0.2 s. 40 plates = 200 a
  second = ~1 ms a second. Nothing on Any. Show within fades in Plates/PlateWithin.lua: a look every 0.2 s,
  every frame only while something fades.
- A friend's plate that comes up in a fight has no last answer: hidden till the fight ends.
- No answer from anything: shown, never lost.

## Existing players

- Show within starts on Any, render distance untouched: nothing changes.
- ~30 rows go from "your spell nearest 30" to exactly 30. A class whose nearest spell was 35 or 25 sees them move by that
  much. OK'd by the user 2026-12-25.

## Tests

- Offline: Tools/offline/platewithin.lua: the ring order (items, spells, interact), each step in and out for each kind, a fight starting and ending,
  an item with no answer yet, Any = no question asked (counted), old ids and shared profiles the same.
- In game, one run on `platerange ladder`: a small town with a mob, walk from far to a friendly NPC. Closes what's still open:
  an NPC and a mob crossing each step, 15 to 40 on enemy plates, the two sliders. Then the same on retail.

Size: medium, one session. Files: Frames.lua, Effects.lua, Core.lua, Options.lua, Plates/PlateParts.lua, Graphics.lua.

## Decided (the user, 2026-12-25)

- The mock as drawn; only Enemies in on the Enemy tab.
- ~30 becomes exactly 30 for everyone.
