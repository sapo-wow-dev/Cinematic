# Node tooltip in a fight: test ledger
Goal: the Tooltips page's "quest objective" check answers right for an ore or herb node in a fight on WoW Forever (today it says "no" because the lines are secret).
Code: Effects.lua (ShowsQuestObjective), Dev/NodeTipTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A node's tooltip text lines in a fight: secret? | forever | YES, secret (first line) | user report 2026-12-17, safety line fired |
| Q2 | In a fight, are `GetTooltipData().lines[i].type` readable while the text is secret? | forever | YES: 2 lines, typePlain=2, text SECRET (non-quest node, Stranglethorn, game 71427) | run q95cf |
| Q3 | Does a quest node's data carry QuestObjective-typed lines then? | forever | open: the node hovered was not a quest node (objectiveLines=0) | run q95cf |

## Plan tree
Q2 yes -> ShowsQuestObjective's first branch already answers from types: nothing to build; the safety line was the only change. Q2 no -> "no" stays the answer in a fight (a limit of the game); note it as a rule.

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 | 2026-12-17 | nodetip (q95cf) | Q2 yes | Q3: no quest node hovered. Not needed to ship: ShowsQuestObjective's first branch reads the types already |
