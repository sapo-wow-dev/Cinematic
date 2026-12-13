# Range Vision: which attack it goes by, a least range in a fight, and another enemy targeted (fix card)
Fix: Range Vision showed nothing with every attack in a macro or only melee attacks; showed nothing in a fight for a spell with a least range (Charge); and played coming in or going out when you only switched enemies
Found by: audit 2026-12-12 (Range Vision, before its first release)
Code: Visions/RangeHint.lua: Scan, MacroBook, Near, AskReach, Evaluate, NewTarget; Visions/RangeLooks.lua: ns.RangeLooksNewTarget
Clients: both
Base: 5baa509c

## Before / after
- Before: Auto read attack buttons only, and only ranged ones: none, and nothing ever showed, with no word why. After: the attacks your macros cast count too, and with no ranged attack it goes by your melee's.
- Before: too far for Charge in a fight gave no answer when another feature had had the bars read, so nothing showed; when none had, standing in melee read as out of range (retail) or "too close" with every look up (Forever). After: too far shows, in a fight or not; too close counts as in range, the same for everyone. On Forever the words "Too far / Too close", if picked, still say "Too close".
- Before: straight from an enemy in range to one out of it fired "going out", and the other way "coming in". After: another enemy's first answer is never a crossing.

## Who relies on the old behavior
- Players: none yet (dev copy only). The author's own Auto can change if a macro holds a longer attack.
- Other features: Frames.lua's ns.SpellReachesUnit untouched (nameplates, aggro). The Too far / Goes off list keeps its order (rangepress.lua): fromMacro.
- Other addons: none.
- Tests that encode it: rangehintstyle.lua's retail "no Too close": its stand-in now has the game's interact distance blocked, as its label says; the check itself is unchanged.

## States (the matrix)
What's on the bars (7 kinds); for a least range: another feature read the bars or not, the words picked, button or macro, a melee attack on the bars, in a fight, the distance; for a switch: When, the side each enemy is on.
Test: Tools/offline/rangespellmatrix.lua forever
Test: Tools/offline/rangespellmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-auto | bars=melee | quiet nil | shown Sinister Strike |
| range-auto | bars=meleemacro | quiet nil | shown Sinister Strike |
| range-auto | bars=rangedmacro | quiet nil | shown Frostbolt |
| range-auto | bars=mixed | shown Fire Blast | shown Frostbolt |
| range-least | at=melee | * | * |
| range-least | at=far | quiet: no answer | shown: out of range |
| range-switch | when=arrive from=out to=in | shown | quiet |
| range-switch | when=leave from=in to=out | shown | quiet |
| range-too-close | client=forever fight=no | out of range | quiet |
| range-too-close | client=forever game=own fight=yes | out of range, asked in a fight | quiet, asked in a fight |
| range-too-close | client=forever game=otherclassic fight=yes | out of range, asked in a fight | out of range |
| range-too-close | client=forever game=otherclassic fight=yes yards=3 melee=yes | out of range, asked in a fight | quiet |
| range-too-close | client=retail game=own | out of range | quiet |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: dev copy only. Not proven offline: the real distances. On retail in a fight, between your melee and the least range (5 to 8 yards), it reads out of range; with no other attack on the bars at all, melee does too.
