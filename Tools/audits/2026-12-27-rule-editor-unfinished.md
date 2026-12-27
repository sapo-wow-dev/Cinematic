# Rule editor: an unfinished rule is never what's saved (fix card)
Fix: a rule not finished yet was saved by a /reload (a row's), or by closing the editor (a trigger's Only if, a combat sound's)
Found by: release review of v2.1.77, 2026-12-27 (B233 and B234); in v2.1.76 too
Code: UI/RuleEditor.lua: PLAYER_LOGOUT; Camera/TriggersPage.lua and Visions/CombatSoundRules.lua: their Close
Clients: both
Base: 1c419994

## Before / after
- Before: the editor says closing puts back the rule it had; these saved the unfinished one, which then never read.
- After: one that isn't finished leaves the rule it had, everywhere. A /reload or logout counts as closing the editor, so a finished one is saved there too.

## Who relies on the old behavior
- Players: a trigger or sound rule typed and then left by a /reload is kept now; it was lost.
- Other features: none reads an unfinished rule.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Whose rule, what's typed (whole, unfinished, nothing), how it ends (closed, a /reload). One card for both bugs: a /reload closes the editor, so it's only right once closing is.
Test: Tools/offline/ruleendsmatrix.lua forever
Test: Tools/offline/ruleendsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rule-ends | whose=row typed=half ends=reload | combat and | combat and calm |
| rule-ends | whose=trigger typed=half ends=closed | combat and | combat and calm |
| rule-ends | whose=sound typed=half ends=closed | combat and | combat and calm |
| rule-ends | whose=trigger typed=whole ends=reload | combat and calm | combat and rain |
| rule-ends | whose=sound typed=whole ends=reload | combat and calm | combat and rain |
| rule-ends | whose=trigger typed=nothing ends=reload | combat and calm | none |
| rule-ends | whose=sound typed=nothing ends=reload | combat and calm | none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: runs as the editor closes. Not run in game: the save after a real /reload (settings are written after PLAYER_LOGOUT, as ours elsewhere rely on).
