# Combat Text Style: your Thorns shows under My actions (fix card)
Fix: your own damage shield's hits (Thorns) never showed with the Combat Log on My actions, and took other hits' lines while they waited
Found by: audit 2026-12-01 (finding 1, whose-hit matching), proven by run q6dce
Code: Style/CombatTextStyle.lua: shield (Candidate, Resolve, physicalDue), DropUnclaimed, Claim (onYou; a candidate takes no line on landing), MatchLine (avoidShield), ResolveDeferred, Physical, FilterLists
Clients: both
Base: b0285c0^

## Before / after
- Before: My actions sends no DAMAGE_SHIELD line (the user's saved filter, 2026-12-01), so a Thorns hit (Nature, a druid's own school) waited 0.15 s for a line, found none and was left out (3 of 3 in run q6dce). While it waited it took the next spell's line (5.520 Thorns took a Moonfire tick's line), and the chain cost a swing too.
- After: only while the filter sends no shield lines: a non-physical hit of yours with no line, on a mob targeting you, waits up to 0.8 s for a physical hit on you (from 0.1 s before it to 0.8 s after; off.WINDOW's 0.8: run q02f0 had one at +0.50 s left out at a 0.5 s wait); one there: yours, drawn in its school's look. Run q6dce: Thorns 0.2-0.33 s before each hit on you. None: as before (your pet's, your totem's, or left out), 0.5 s later. With a filter that sends shield lines (MSBT's): unchanged. A line goes to the hit landed in its own instant first (the swing-line card), and a possible shield hit takes a line only after its frame's physical hits have had theirs (those are claimed a frame later): run q0add, Thorns in Rake's instant took Rake's line (9.779) and another an extra swing's on landing (15.738), both left out; fixed before commit.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeLine OnLine CombatTextLines MELEE_HOLD`, read every hit.)
- Players: nothing saved.
- Other features: off-class shields (a groupmate's Thorns on you: ResolveOff) unchanged; your pet's and totem's no-line hits now reach Unclaimed up to 0.5 s later when their mob targets you.
- Other addons: none.
- Tests that encode it: linekinds.lua, combattextabilitymatrix.lua, linecolors.lua, totemhit.lua: their HEAD versions pass on the new code, both clients.

## States (the matrix)
Hit with or without a line, the mob targeting you or not, a hit on you after it or not, the filter (My actions: no shield lines), the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=thorns | mine=0 out=1 drawn=none | mine=1 out=0 drawn=s |
| combat-text-pair | seq=thornsTickSwingFrame | mine=2 out=1 drawn=s,w | mine=3 out=0 drawn=s,s,w |
| combat-text-pair | seq=thornsInPhysicalInstant | mine=1 out=1 drawn=s | mine=2 out=0 drawn=w,s |
| combat-text-pair | seq=thornsAfterLineInInstant | mine=1 out=1 drawn=s | mine=2 out=0 drawn=w,s |
| combat-text-pair | seq=thornsSlowHitOnYou | mine=0 out=1 drawn=none | mine=1 out=0 drawn=s |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: a stranger's spell (no line) on a mob that targets you, with the mob's swing landing on you within 0.8 s, shows as yours (pinned only the safe sides: seq=thornsNoHitOnYou, thornsMobNotOnYou left out). Only under a filter without shield lines, only your own schools. Your pet's no-line hits on a mob targeting you show up to 0.8 s later. A spell of yours on a mob targeting you (a Moonfire tick) gets its line a frame later (it may be a shield's): it still shows, pinned (thornsTickSwingFrame). thornsTickSwingFrame needs the swing-line card too (the line in its hit's instant, PLAYER_SWING). Also checked by Tools/offline/combattextreplay.lua (14 Thorns hits in four recorded fights, all yours). Not proven offline: other damage shields (Retribution Aura, Lightning Shield) and their timing.
