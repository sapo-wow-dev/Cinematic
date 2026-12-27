# Rule editor: its row clicked again while it's open (fix card)
Fix: clicking a row's rule again with its editor open, a rule half typed, lost the saved rule
Found by: release review of v2.1.77, 2026-12-27 (B232); in v2.1.76 too
Code: UI/RuleEditor.lua: ns.CloseRuleEditor (new); UI/ShowKit.lua: EditRule; UI/GridRows.lua: Target, the pen; Style/CooldownPage.lua: RuleOf, the Show in rule; UI/CooldownGrid.lua: OpenRule; Options.lua: ns.PlateRowEditRule
Clients: both
Base: 1c419994

## Before / after
- Before: the second click read the half typed text as the row's rule, so closing dropped the rule it had. The pen's "Back to the ticks" with the editor open came undone as the editor closed.
- After: the open editor closes first, and saves or puts back its rule as closing always does. Then the click reads the row.

## Who relies on the old behavior
- Players: none.
- Other features: ns.OpenRuleEditor closed the old editor itself already, only later; Camera/TriggersPage.lua and Visions/CombatSoundRules.lua read their rule after that, so they need no change.
- Other addons: none.
- Tests that encode it: none (hiddenalphaeditormatrix, minimapruleedit, cooldownpage and rulewords run as before).

## States (the matrix)
Which row (a grid's, one without dropdowns, an Interface page's line), a rule of its own or none, what's typed, what's clicked. Not in the matrix: the cooldown pages and the nameplate rows, the same one call first.
Test: Tools/offline/ruleopenmatrix.lua forever
Test: Tools/offline/ruleopenmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rule-reopened | typed=half had=rule click=rule | none | combat and calm |
| rule-reopened | row=ticks click=pen typed=whole | combat and rain | none |
| rule-reopened | row=ticks click=pen typed=half had=rule | combat and calm | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one check per click, nothing else runs. The in-game click isn't run.
