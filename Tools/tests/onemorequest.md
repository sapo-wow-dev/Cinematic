# OneMoreQuest support (Support/OneMoreQuest.lua, from 02f68438)

## Questions
| # | Question | Client | Answer | From |
| --- | --- | --- | --- | --- |
| Q1 | "Show just that quest" ends after OneMoreQuest hid a faded row (a quest done meanwhile): reused for a quest, the row shows at full, not dim? (Fix card Tools/audits/2026-12-09-omq-hidden-rows.md) | forever | YES in game: a faded row (alpha 0) hidden mid-focus showed at 1 after it (the row hidden by the test, not OneMoreQuest's pool) | offline omqfocusmatrix.lua; run q7182 (onemorequest 1 2 4 7) |
