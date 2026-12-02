# Combat Text Style: only your own damage shield's hits count (fix card)
Fix: a damage shield on you that someone else cast (another druid's Thorns on a druid) showed its hits as yours under My actions
Found by: the user's question 2026-12-01 ("does thorns still count on the person getting hit?"), probe run q2b30
Code: Style/CombatTextStyle.lua: shield.Candidate (shield.mine), shield.Names, shield.Look, shield.OnCast, shield.OnAura, the shieldWatch frame
Clients: both
Base: 4a415d9^

## Before / after
- Before (since b0285c0): a non-physical hit with no line on a mob targeting you, its hit on you within 0.8 s, counted as your damage shield's whoever cast the shield: same school, the game never says whose Thorns hit.
- After: only while a damage shield of yours (Thorns, Retribution Aura, Lightning Shield, or your pet's Fire Shield) is on you. Who cast each buff on you reads plain out of a fight and still in PLAYER_REGEN_DISABLED, not once the fight is locked down (q2b30): the last look before a fight holds through it. One of your damage shields cast in the fight that changes your buffs in its cast's instant (on you) is yours from then on (q02f0 recast Thorns mid-fight). No damage shield of yours: as before b0285c0 (left out, your pet's or your totem's).

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeLine OnLine CombatTextLines MELEE_HOLD`, read every hit; shield.Candidate's callers: Claim, MatchLine, DropUnclaimed.)
- Players: nothing saved.
- Other features: off-class shields (ResolveOff) unchanged.
- Other addons: none.
- Tests that encode it: combattextpairmatrix.lua's Thorns cells (your own Thorns on you: unchanged), combattextreplay.lua (five fights, your own Thorns: unchanged), linekinds, combattextabilitymatrix, linecolors, totemhit (HEAD versions hold).

## States (the matrix)
Whose damage shield is on you (yours, someone else's, none), cast before the fight or in it, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=thornsNotYours | mine=1 out=0 drawn=s | mine=0 out=1 drawn=none |
| combat-text-pair | seq=thornsNoShieldOnYou | mine=1 out=0 drawn=s | mine=0 out=1 drawn=none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/combattextreplay.lua | each fight's setup | no buffs set (the old code never read them) | your own Thorns on you as each fight starts (all five fights solo: yours); 82 of 82 either way | the user, 2026-12-01: "Yes, add it" |

## Risk
low: someone else's damage shield put on you during a fight, over yours, still counts as yours till the fight ends (no buff can be read in a fight). Your own shield cast on you mid-fight counts only if your buffs change in its cast's instant (UNIT_SPELLCAST_SUCCEEDED then UNIT_AURA in one instant: memory forever-fight-aura-apis). The page turned on mid-fight reads your buffs at the next fight's start. Names are read from the spells' IDs in your game's language. Not proven in game: Retribution Aura, Lightning Shield, Fire Shield.
