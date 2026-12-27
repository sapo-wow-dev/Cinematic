# Rule editor: Undo gives back what typing replaced (fix card)
Fix: Undo after typing did nothing the first time, and couldn't bring back the rule from before; the chips had no Redo
Found by: release review of v2.1.77, 2026-12-27 (B235); in v2.1.76 too
Code: UI/RuleEditor.lua: Push, SetText, OnTextChanged, Open, BuildMenu
Clients: both
Base: 1c419994

## Before / after
- Before: typing was put in the history after the box had changed, so the first Undo gave the same text.
- After: Undo gives what was there before the typing. Redo is a line of the "..." menu while there's something to redo.

## Who relies on the old behavior
- Players: none.
- Other features: none.
- Other addons: none.
- Tests that encode it: ruleeditor.lua's Undo and Redo of a click, unchanged.

## States (the matrix)
Typed or clicked, one change or two, Undo, Undo to the end, Undo then Redo. The clicked cells change only in the new Redo line.
Test: Tools/offline/ruleundomatrix.lua forever
Test: Tools/offline/ruleundomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rule-undo | how=typed changes=1 back=undo | * | combat, redo=yes |
| rule-undo | how=typed changes=1 back=undo-all | * | combat, redo=yes |
| rule-undo | how=typed changes=2 back=undo | * | combat and rain, redo=yes |
| rule-undo | how=typed changes=2 back=undo-all | * | combat, redo=yes |
| rule-undo | how=clicked back=undo | * | * |
| rule-undo | how=clicked back=undo-all | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one small table per change typed or clicked, only with the editor open.
