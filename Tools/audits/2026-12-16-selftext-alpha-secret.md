# Text on You: the game's CombatText alpha stored while secret (fix card, Group D hit)
Fix: HideGame stored frame:GetAlpha() of the game's CombatText with no secret check (found by Tools/offline/secretlint.py); a secret alpha is now not stored
Found by: secretlint.py 2026-12-16 (baseline entry "Style/SelfTextStyle.lua store 1")
Code: Style/SelfTextStyle.lua: HideGame
Clients: both
Base: dc55cc86

## Before / after
- Before: a secret alpha was kept in hidden.was and handed back to SetAlpha when the page let the frame go. Nothing compared it, and `hidden.was or 1` boolean-tests it (what the game does with that on a secret is NOT KNOWN).
- After: a secret alpha is not kept (hidden.was = nil), one 'safety' line "Text on You game alpha", and the frame goes back at 1, as the old code did for no copy. A plain alpha is kept and put back as it was, same as before.
- DROPPED STATE (one, named): a secret original alpha comes back as 1, not as the secret value. That CombatText's alpha is ever secret is NOT KNOWN (rule forever.alpha.secret-sticks says it can after a secret SetAlpha; nothing in our code sets it so).

## Who relies on the old behavior
- Players: none; settings and profiles untouched. Plain alpha path unchanged.
- Other features: HideGame is called from Refresh only. Tests that encode it: selftextstyle.lua (still ALL PASS both clients).

## States (the matrix)
Original alpha of the game's frame (plain 0.6, secret), both clients.
Test: Tools/offline/selftextalphasecret.lua forever
Test: Tools/offline/selftextalphasecret.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| selftextalphasecret | case=secret | used | skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one issecretvalue call when the page starts hiding the game's frame (once per hide, not per frame); a secret alpha only.
