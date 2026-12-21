# Hover groups with an Edit Mode layout: test ledger
Goal: leaving the Cinematic layout in Edit Mode takes Retail group off; coming back puts it on.
Code: Profiles/Layouts.lua (HoverGroupsWithLayout, AdoptLayout)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | AdoptLayout runs as Edit Mode closes | forever | yes (long-standing hook; its chat line in the report's shot) | user's screenshot |
| Q2 | The restore's logic, 20 states | offline | PASS | Tools/offline/layoutgroupsmatrix.lua |
| Q3 | In game: leave -> Classic group, back -> Retail group, your own groups stay | forever | YES, 6 PASS, no errors | run 1 (qdfa4) |

## Plan tree
Q3 yes -> done. Q3 no -> the step's state line says which of the layout, groups or mark differed.
The test calls ns.AdoptLayout after SetActiveLayout instead of opening Edit Mode (no clicks, no taint).

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 | 2026-12-21 | /cine debug layoutgroups | Q3 (qdfa4: 6 pass, 0 fail) | none |
