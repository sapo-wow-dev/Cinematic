# Range Vision: whose nameplate it is, when the game hides it (fix card)
Fix: a nameplate look could error, or stay on the wrong plate, when the game keeps secret whose nameplate came or went
Found by: audit 2026-12-12 (checkup e6893d10.., Range Vision before its first release)
Code: Visions/RangeLooks.lua: the plate events' handler
Clients: both
Base: b09bb26c

## Before / after
- Before: the answer to "is this plate your target's?" was tested as it came: an error at every nameplate that came or went while the game hides it, or won't say.
- After: a hidden answer counts as "maybe": the mark is hung afresh. No answer: left as it is.

## Who relies on the old behavior
- Players: none yet (Range Vision hasn't been in a release).
- Other features: none. Other addons: none.
- Tests that encode it: none.

## States (the matrix)
A nameplate look on or only a trail (plates not heard), a plate coming or going, and the answer: your target's, another's, secret, an error.
Test: Tools/offline/rangeplatesecretmatrix.lua forever
Test: Tools/offline/rangeplatesecretmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-plate-secret | look=rangeLookBrackets answer=secret | tested a secret | fine, drawn again |
| range-plate-secret | look=rangeLookBrackets answer=error | errored, left | fine, left |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: nameplate looks only. Not proven offline: that the game does hide it (Lua here can't make testing a value fail, so the check sees the test itself).
Cost: one pcall for each nameplate that comes or goes, only with a nameplate look on; a hidden answer draws the mark once more. No garbage.
