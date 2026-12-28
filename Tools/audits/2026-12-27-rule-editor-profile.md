# Rule editor: open while the profile changes (fix card)
Fix: a row's rule left open in the editor went into the profile picked meanwhile, over that one's own rule
Found by: release review of v2.1.78, 2026-12-27; in v2.1.77 too
Code: Profiles/Profiles.lua: ns.SetProfile, ns.ResetProfile, ns.SetCharacterProfile; Options.lua: ResetPage
Clients: both
Base: 30a72cef

## Before / after
- Before: with a rule open, another profile picked (or this one, or its page, reset) and the editor closed after: the row's rule from before, or none, was put into the settings on now. A rule half typed was saved into the profile you left.
- After: the editor closes first, and saves or puts back its rule as closing always does. Then the profile changes.

## Who relies on the old behavior
- Players: none.
- Other features: every caller of ns.SetProfile, ns.ResetProfile and ns.SetCharacterProfile gets it; a switch refused in a fight, or the profile you're on picked again, leaves the editor open.
- Other addons: none.
- Tests that encode it: none (ruleopenmatrix, ruleendsmatrix, ruleeditor and resetoriginal run as before).

## States (the matrix)
How the profile changes, a rule on the row in the one you leave and in the one you get, what's typed. Not in the matrix: a page's own Reset, the same one call first.
Test: Tools/offline/ruleprofilematrix.lua forever
Test: Tools/offline/ruleprofilematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rule-profile | way=pick | * | * |
| rule-profile | way=account | * | * |
| rule-profile | way=reset | * | none |

(What each cell is now is pinned, one by one, in the matrix.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one check per profile switch or reset. Not run in game.
