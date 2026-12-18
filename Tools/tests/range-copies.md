# Range Vision row copies (2026-12-18)

Plan: Tools/range-copies-plan.md. Step: `/cine debug rangehint copies` (Dev/RangeHintTest.lua).

| Run | Result | What it settled |
|---|---|---|
| q9775 | 9 pass, 5 fail | test bugs: fake answer keyed by the bar's spell id, no plate up |
| qb8e3 | 9 pass, 1 fail | test bug: a copy's Show for at least held 1.5 s |
| q0fce | 10 pass, 0 fail | each row asks its own spell, Whens per row, page rows, Remove and Duplicate row. Pictures NOT judged: target (far buzzard) had no nameplate |

Open: do brackets, arrows and beacon drawn together on one plate overlap or hide each other (needs a target with its plate up).

## Reevaluation before run 4

- Broke: runs 1 and 2 were test bugs (spell id keyed by the bar, a copy's keep time); run 3's picture checks were skipped because the targeted buzzard was far with no nameplate, and the step did not wait for one.
- Unknown: do the three looks (brackets, arrows, beacon) overlap or hide each other on one plate? Nothing else is open: rows, Whens, page, Remove and Duplicate passed in q0fce.
- Covers: yes, the same step now waits for a target with its plate up, so its three picture verdicts and two shots answer it.
| qb8e3 | 9 pass, 1 fail | (see above) |
| q6f8a | 14 pass, 0 fail | plate up: brackets, arrows and beacon drawn together do not overlap (shot WoWScrnShot_121826_094035); Nameplate 2 When and Remove change only its own look |
