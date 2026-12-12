# Tooltips rule words in instances: test ledger
Goal: a Tooltips rule with tipenemy / tipfriendly works in dungeons, delves and raids as in the open world.
Code: Effects.lua (TooltipUnitIsEnemy, HidesByKind), Frames.lua (ns.HoverWords)
Tests: Tools/offline/hoverwords.lua, /cine debug mousewords instance (Dev/MouseWordsTest.lua);
/cine debug tooltipmap (same file; the full map, open world against dungeon), Tools/offline/tooltipmap.lua
Case: support, 2026-12-12 (Discord, Kiddo): rule "nocombat or combat and not hoverdead and not tipenemy and not
tipfriendly or calm and ..." shows every tooltip in instances. Client and version not said.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is GameTooltip:GetUnit()'s unit unreadable on a mob in an instance? | forever | YES, out of a fight too: unit and guid secret, the kinds read tipother only | run 3, rule forever.tooltip.unit-secret-in-instance |
| Q2 | Does UnitCanAttack("player", "mouseover") answer plain there? | forever | YES (true on the mob), out of a fight | run 3 |
| Q3 | Does "nocombat or not hover" hide it there (the workaround)? | forever | YES, worked out from the real reads as if in a fight; not yet seen hiding a tooltip in a real fight | run 3 |
| Q4 | The same in a real fight in a dungeon? On retail (delves)? | both | Forever: YES, the same in a fight. Retail: open, not tested and no export of its code here | q930a |
| Q5 | With secret names, is a tooltip the game reuses for the next unit decided again (SameName counts secret as same)? | forever | NO: a brazier's, then a mob's within the ~2 s it lingers kept the brazier's decision, and your own pet after a mob read tipother. Any pair with a secret name on either side | q930a |
| Q6 | The addon*RestrictionsForced CVars: can an addon set them, do they act live or after a reload, which reads does each turn secret? | forever | YES, live, all six. Map hides NPCs' identity; the other five alone don't | q7c8a, rule forever.secrets.forced-restriction-cvars |
| Q7 | In a dungeon, are a tooltip's data, line kinds (line.type), line texts and colors secret, or only the unit and its guid? | forever | texts, colors, unit, guid secret; data.type, line.type, line count, owner, size plain | q930a, rule forever.tooltip.lines-secret-in-instance |
| Q8 | Do you, your pet and party members read plain there? | forever | you and your pet: YES, in a fight too. Party members: from the docs only, none met | q930a |
| Q9 | Is "mouseover" always the tooltip's unit: which comes first, the event or the fill, and what reads while the tooltip fades or on a unit frame? | forever | In the world: yes at the fill. On a unit frame: not yet set at the first fill, use the frame's unit. Lingering: mouseover and GetUnit both nil | q930a, rule forever.tooltip.world-fill-order |
| Q10 | Does an object's, item's or spell's tooltip read plain in a dungeon? | forever | object and item YES; a spell's words were secret in a fight | q930a |
| Q11 | Is Map forced on the same as a real dungeon, read for read? | forever | YES: 69 reads the same, 0 differ (a hover itself not compared: GetUnit was nil for a SetUnit tooltip, secret for a hover) | q7c8a |
| Q12 | Do fixes A and B hold on the game's own hover, Map forced: known, decided again moving straight on, hidden by the player's kind of rule, its name colored? | forever | YES: known, decided again, hidden. The border shows the unit's color (shot); the name's color reads secret, and a neutral mob's yellow on the shot could be the game's own | run 6 (q5914) |

## The map (Forever, game 71346; Hall of Thanes q930a, Ironforge with Map forced q7c8a)
p plain, S secret, - nil, ? not tested. Outside every cell below is p.

| Read | Dungeon mob | same, in a fight | NPC outside, Map forced | Object | You, your pet | Item | Spell (bar) |
|------|---|---|---|---|---|---|---|
| tooltip GetUnit unit, name | S | S | - (set by token, not hovered) | - | p | - | - |
| tooltip guid (GetUnit, data.guid) | S | S | S | - | p | p | - |
| data.type, line count, size, owner, shown, alpha | p | p | p | p | p | p | p |
| line kinds (line.type) | p | p | p | p | p | ? | ? |
| line texts, colors | S | S | S | p | p | p | S in a dungeon fight, p with Map + Combat forced |
| UnitExists, UnitCanAttack, UnitReaction, UnitIsPlayer, UnitIsDead, UnitIsFriend, UnitPlayerControlled, UnitInParty, UnitLevel, UnitClassification, UnitIsUnit (player, pet, target), UnitIsRelatedToActiveQuest, by token | p | p | p | no unit | p | | |
| UnitName, UnitGUID, UnitClass, UnitCreatureType, by token | S | S | S | no unit | p | | |
| C_TooltipInfo.GetUnit(token), GetWorldCursor: type / guid / texts | p / S / S | p / S / S | p / S / S | p / - / p | p | | |

Not met in a dungeon: quest mobs, party members, other players, friendly NPCs, corpses. Retail: nothing tested.
Spell tooltips in an open-world fight: not tested.

## What it breaks in Cinematic (Forever dungeons)
Seen = seen failing in the run. Follows = the code needs a read measured secret; the feature itself wasn't on.

| Feature | In a dungeon | Where | Fix (A and B built 2026-12-12, C not) |
|---------|--------------|-------|------------------------------|
| tipenemy, tipfriendly | BREAKS, seen: always tipother | Effects.lua:6845 | A: one helper for "the tooltip's unit" |
| The decision when the tooltip moves on within ~2 s | BREAKS, seen: first decision kept if either name is secret | Effects.lua:7002, :6716 | B: forget it at WORLD_CURSOR_TOOLTIP_UPDATE |
| Border and name in the unit's color | BREAKS, follows: gray border, the game's name color | Style/TooltipStyle.lua:102, :394, :407 | A |
| Hide lines: Level, Guild, Type, Faction, Title... | BREAKS, follows: stay shown | UI/TooltipParts.lua:398, :956 | none: the words can't be read. Say so in the option's tip |
| Hide lines: Quest, Threat | BREAKS, follows: matched by text | UI/TooltipParts.lua:128 | C: match by the line's number and kind |
| A dungeon mob taken for a world object | BREAKS, follows | UI/TooltipParts.lua:1148 (1227, 1269) | A |
| Hover-long-enough countdown | unknown: every refill of a secret name counts as a new unit (from the code) | UI/TooltipParts.lua:1559, :62 | B's stamp in place of the name |
| Filtered tooltips list | mobs BREAKS, follows; objects and items work | Effects.lua:6915 | none: the name can't be read. Say so |
| tipgather | Skinnable mobs BREAKS, follows; herbs and ore should work (an object's words are plain) | Effects.lua:6823 | none found |
| NPC titles under nameplates | BREAKS, follows: no title | Plates/PlateGuild.lua:113 | none: a title can't be told from the level line |
| tipquest | should work: line kinds are plain; no quest mob met | Effects.lua:6768 | - |
| Quest mob marks, No wait for quest mobs | should work (kinds and UnitIsRelatedToActiveQuest plain); kill lists by name can't | Visions/QuestMobs.lua:210, UI/TooltipParts.lua:1411 | - |
| Quest Glow | should work, line kinds plain | Visions/QuestGlow.lua:246 | - |
| Mouse over words (hoverenemy...) | WORKS, seen | Frames.lua:4580 | - |
| Cursor hiding | WORKS: UnitExists("mouseover") plain, a secret unit still counts as one | UI/CursorHide.lua:260 | - |
| Camera seats, campfire and tent names | should work: an object's words are plain | Camera/Camera.lua:1443, :1493, QoL/Campfire.lua:123 | - |
| Show hidden tooltips key | should work: SetUnit on a secret unit's token gave no error | Effects.lua:7135 | - |

### The fixes, and their cost
(A and B built 2026-12-12 on the user's yes: Effects.lua ns.TooltipUnitToken and ns.HearTooltipMoves, Style/TooltipStyle.lua.
In TooltipParts only a dungeon mob no longer passes for an object; its lines can't be hidden by words either way. Offline:
Tools/offline/tooltipmap.lua, seven checks fail on the old Effects.lua and pass now. The countdown row stays open.)
- A. One ns function gives the tooltip's unit as a token: GetUnit's when it's plain; else the frame's own
  (ns.TooltipFrameUnit); else "mouseover", only for a tooltip owned by UIParent or the world. Used by Effects, TooltipParts
  and TooltipStyle. Not mouseover everywhere: on a unit frame it isn't set yet at the first fill, and another addon's
  tooltip can be a different unit. Cost: outside, nothing new (GetUnit is already asked); in a dungeon two or three cheap
  calls a tooltip fill, no garbage.
- B. WORLD_CURSOR_TOOLTIP_UPDATE (1) forgets the kept decision and decides there: it comes in the same frame as the fill, so
  nothing flashes. Registered only while the Tooltips page is on. Cost: one decision per thing hovered (the same one a fresh
  tooltip pays today), nothing per frame. A alone isn't enough: without B the report comes back when sweeping the mouse.
- C. Kinds by line number instead of by text. Cost: one small kept table in place of today's. Only a line at the bottom can
  go safely: moving secret lines up a row needs checking first.
- Test for A and B: /cine debug mousewords' instance step with addonMapRestrictionsForced on, outside, no trip; the three
  BREAK lines in Tools/offline/tooltipmap.lua turn round.
  (Built: /cine debug tooltipforced fix.)

## Plan tree
Fix confirm (Q12: do A and B hold on the game's own hover, Map forced?): all pass -> done. A hover's unit plain under Map
forced -> the step skips and says so; confirm in a dungeon. Event before the fill -> decide a frame later.
Q1 yes + Q2 plain -> fix: ask "mouseover" when the tooltip's unit can't be read; workaround Q3 meanwhile.
Q1 yes + Q2 secret -> no fix by kind; Q3's hover (UnitExists) still works: say so.
Q1 no out of a fight -> the step asks again in a fight in the same run. No there too -> the player's /cine log.

Q6 live -> later dungeon tests turn Map on themselves (undo first), no trip. Only by reload -> a reload box each side.
Never -> real dungeons only. Q7 kinds plain -> tipquest and the line cuts by kind can work there; texts secret -> anything
that matches words can't. Q9 mouseover right at every fill -> the fix may ask it; wrong while fading or on a frame -> the
fix must check the tooltip was filled by the world cursor (or use the frame's unit). Q11 differs -> list what it can't stand in for.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | queue q1567 (Forever, The Hall of Thanes) | nothing: the user held the mouse on a unit, the wait never ended | the test's fault: it wanted the mouse on the world and a decision no older than the hover, dropped any error, and logged none of it. Which one it was isn't known. Now any living unit does, the decision is asked for, every condition and error is logged, 3 s at most |
| 2 | 2026-12-12 | queue q0690 (Forever, The Hall of Thanes) | in an instance UnitExists("mouseover") reads plain, true over a mob, and the tooltip stays up ~2 s after the mouse leaves | not the player's question: the reload at 10:49 caught Effects.lua half-saved by another session (error at line 210), so ns.OnTooltipShow wasn't there and the check errored. The kit now refuses to run on a half-loaded addon (Kit.LoadGate) |
| 3 | 2026-12-12 | queue q9f5b (Forever, The Hall of Thanes, Tormented Soul) | Q1, Q2, Q3: the reported case reproduced | Q4: the cause showed out of a fight, so none was asked for; Q5 came from reading the code after |
| 4 | 2026-12-12 | queue q930a, tooltipmap (The Hall of Thanes, then outside) | Q4 (Forever), Q5, Q7-Q10 | Q6, Q11: outside there was no mob near and the user asked for that half as its own test. Its first reads came before the game was ready ("player" not there yet): Controls now waits for it |
| 5 | 2026-12-12 | queue q7c8a, tooltipforced (Ironforge, outside, hands off) | Q6, Q11 | - |
| 6 | 2026-12-12 | queue q5914, tooltipforced fix (Riverglades, outside, Map forced) | Q12: 5 pass, 0 fail, errors 0 | only neutral mobs, out of a fight: a friendly NPC and the fight part of the player's rule are proven offline only |

## Not known
- The fixes in a real dungeon and in a real fight (proven under the game's own Map switch outside, and offline).
- Seen in run 6, not ours to fix here: the minimap sweep fails while Map is on (Core.lua:33, ns.NameKey compares a secret
  name with "" before asking whether it's secret). In a real dungeon: not seen yet. Fixed 2026-12-12 in Core.lua (secret asked first), offline check in forevernames.lua.
- Retail, all of it. A quest mob, a party member, another player and a friendly NPC in a real dungeon.
- What each broken setting looks like there with it switched on: only the reported words were seen failing; the rest is the
  measured reads put against the code.

## For later dungeon tests
Set addonMapRestrictionsForced to 1 (r:Keep the old value first, put it back in putBack) and any NPC outside reads as a
dungeon mob. A real dungeon only for a final check, and a real fight for anything about spells.
