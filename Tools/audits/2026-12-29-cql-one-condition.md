# Show in rules: each word one condition (fix card)
Fix: rule words said more than their name: combat had the Calm Timer in it on frames' rows, boss a boss only targeted, hostile only live enemies, moving/fast/city/inn/controlled went off on a flight path, autorun had RP walk in it.
Found by: audit 2026-12-29 (the user: "they should each just be one condition"), all five picked by the user
Code: Frames.lua: ns.RuleFacts, ns.SetKindAtoms, ns.CompileRule ((...)[secs:n]), tickTables.UpdateHeld, ns.TicksText, FactsLookDue; Effects.lua: ns.TargetNameRow; Migrations.lua: ns.OneConditionKept, oneConditionV1; UI/GridRows.lua: ns.GridRule, ns.ReadGridRule; UI/CooldownRules.lua; Plates/PlateParts.lua: WhenFits; UI/RuleEditor.lua; UI/RuleCatalog.lua; Profiles/Share.lua; Camera/Shots.lua
Clients: both
Base: d74c3a2a

## Before / after
- Before: combat in a rule was the fight on some rows and the fight and its Calm Timer on others; boss was true for a boss targeted out of a fight; a dead enemy was not hostile; five words were false on a flight path; autorun was true in RP walk.
- After: each word is its one condition, everywhere. Saved rules are rewritten once to say what they did ("combat" on a frame's row: "(combat or calm)"), so nothing a player set changes. The dropdowns' ticks do what they did.

## Who relies on the old behavior
- Players: every saved rule with one of the words: rewritten (settings, profiles, reset points, backups, shared codes and camera triggers from before). Start rules (Revived, Tracking, both camera turns, An enemy stalks you, the General and place channels, yells, Heal Vision's nameplates): written out the same way.
- Other features: the In combat, Enemy targeted, Friend targeted, Cities and Inns ticks (kept, tested apart from the words); Cooldown Manager scenes; combat and card sounds; pvpfight (the Calm Timer still in it, now said in its tip).
- Other addons: none read rules.
- Tests that encode it: below.

## States (the matrix)
Who reads the rule (a frame's row, or one that goes by the fight alone), the fight (none, on, Calm Timer), the target (none, hostile, neutral, friend, enemy player, one not attackable yet, corpse, dead friend, boss), the place (world, city, inn), how you move (still, run, auto-run, RP walk, flight path), and what's asked (each of 19 words, or 43 saved rules at once: "saved" may never change).
Test: Tools/offline/onewordmatrix.lua forever
Test: Tools/offline/onewordmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| oneword | ask=combat fight=calm reader=frame | true | false |
| oneword | ask=boss target=boss fight=quiet | true | false |
| oneword | ask=boss target=boss fight=calm | true | false |
| oneword | ask=hostile target=corpse | false | true |
| oneword | ask=city place=city travel=flight | false | true |
| oneword | ask=inn place=inn travel=flight | false | true |
| oneword | ask=moving travel=flight | false | true |
| oneword | ask=fast travel=flight | false | true |
| oneword | ask=controlled travel=flight | false | true |
| oneword | ask=autorun travel=rpwalk | true | false |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/targetwords.lua | combat in the Calm Timer on a frame's row; the ticks' text; hostile on a dead mob | true; "(enemy and not combat)"; false | false; "(enemy and nocombat)"; true | 2026-12-29 |
| Tools/offline/unitwords.lua, hoverwords.lua | a corpse | not hostile | hostile | 2026-12-29 |
| Tools/offline/heldwords.lua | combat[secs:5] in the Calm Timer | true | false | 2026-12-29 |
| Tools/offline/statewords.lua | controlled on a flight path | false | true | 2026-12-29 |
| Tools/offline/rulewords.lua, Dev/RuleWordsTest.lua | moving on a flight path; autorun in RP walk | off; on | on; off | 2026-12-29 |
| Tools/offline/revealrow.lua, revivedruledefault.lua, shoulderdefaultrule.lua, controlspage.lua, emoteallrow.lua | start rules and saved rules' text | "not combat", "(combat or world)...", "combat" | "nocombat", "(combat or calm or world)...", "combat or calm" | 2026-12-29 |
| Tools/offline/healtworules.lua, atmospherestart.lua | the plates' start rule; old codes' rules | "not city...", "inn and indoors", "city" | "not (city and not taxi)...", "inn and not taxi and indoors", "city and not taxi" | 2026-12-29 |
| Tools/offline/cooldowngrid.lua | a scene's own name | its rule's text | the same without the flight path part | 2026-12-29 |
| Tools/offline/ruleeditor.lua | letters in the editor's box | 255 | 500 | 2026-12-29 |

## Risk
medium: every saved rule with one of the words is rewritten. Pinned by the matrix (43 rules, old code against new) and Tools/offline/onecondition.lua (5000 random rules in 756 states, every store, 510 tick mixes).
Not proven offline: whether the game says you move, and which unit is attackable once dead (a corpse the game calls not attackable is asked by its reaction).
Known small differences: out of a fight, a rule's old boss is now targetboss, which also counts the game's own boss mobs and not a scenario's. The old kind words (hostilenpc..., out of the editor) still mean alive.
