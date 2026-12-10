# Profiles: an import's row Opacity while hidden only as numbers (fix card)
Fix: an imported or restored rowHiddenAlpha list was taken whatever its entries held; a row's value that isn't a number errored at every fade of that row
Found by: audit 2026-12-09 (checkup, 3495379e)
Code: Profiles/Profiles.lua: ns.ProfileTableShaped (through ns.KnownProfileSetting)
Clients: both
Base: 3aafa93e

## Before / after
- Before: a shared string (or a backup) whose rowHiddenAlpha had a word, a table or true for a row was taken; that row's fade then errored every time (ns.RowHiddenAlpha compares it as a number).
- After: such a list is refused, as a list of the wrong shape is for the other lists; the rest of the import goes on, the row keeps its own setting.

## Who relies on the old behavior
(`python -I Tools/audit.py refs rowHiddenAlpha ProfileTableShaped`.)
- Players: profiles shared before: written by the Rule editor's slider, numbers only, so taken as before.
- Other features: KnownProfileSetting's callers (import, backup restore, shared profile preview); ROW_RULE_LISTS in ProfileModules.lua, unchanged.
- Other addons: none.
- Tests that encode it: hiddenalpha*.lua (set numbers directly, not through import): kept.

## States (the matrix)
The list (rowHiddenAlpha, and frameRules, rowFollow as controls) x its entries: none, numbers, a word, a table, true, numbers with one word.
Test: Tools/offline/importrowalphamatrix.lua forever
Test: Tools/offline/importrowalphamatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| import-row-alpha | key=rowHiddenAlpha entries=string | taken | refused |
| import-row-alpha | key=rowHiddenAlpha entries=table | taken | refused |
| import-row-alpha | key=rowHiddenAlpha entries=boolean | taken | refused |
| import-row-alpha | key=rowHiddenAlpha entries=mixed | taken | refused |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a shared string or backup with a hand-edited or broken rowHiddenAlpha; one with numbers (all the Rule editor writes) is taken as before.
