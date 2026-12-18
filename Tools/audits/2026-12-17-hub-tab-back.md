# Cinematic page: the way back from Style lands on the Overview (fix card)
Fix: the path's "Cinematic" crumb and /cine, with a Style page open in the Cinematic page, picked the Style hub's own tab, hidden since 325e8c4b: the player saw the hub's old card list with no tab lit.
Found by: audit 2026-12-17 (checkup review of v2.1.63..HEAD)
Code: Options.lua: ns.ShowHubTab (callers: the crumb, Options.lua ~4702; ns.OpenOptions with no page, ~26643)
Clients: both
Base: v2.1.63

## Before / after
- Before: from a Style page, the Cinematic crumb or /cine showed Style's old card list, no tab lit, no way to tell where you are.
- After: the Overview tab, the one visible tab, lit and shown (what the FavStars test's "Style tab's overview" already says).

## Who relies on the old behavior
(`python -I Tools/audit.py refs ShowHubTab ShowHubIn`, read.)
- Players: nobody wants the hidden tab; the old list was only reachable this way.
- Other features: only the two callers above; ShowHubInPage / ShowHubIn (a Style page opened) untouched, pinned.
- Other addons: none.
- Tests that encode it: Dev/FavStarsTest.lua 1484 checks the crumb lands with no hub in the page and page "CineMode": still true. No offline test, ledger or engine rule names ShowHubTab.

## States (the matrix)
Dimensions: the way back (crumb, /cine, a Style page opened again), whether a Style page is in the Cinematic page first, client.
Test: Tools/offline/hubtabbackmatrix.lua forever
Test: Tools/offline/hubtabbackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| hubtabback | path=crumb hub=in | in-page=nil drawn=hub5 | in-page=nil drawn=overview |
| hubtabback | path=cine hub=in | in-page=nil drawn=hub5 | in-page=nil drawn=overview |
| hubtabback | path=hubpage | in-page=Style drawn=hub5 | in-page=Style drawn=hub6 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a player who has a Style page open and goes back; the lit tab itself (tabs hidden) isn't pinned offline, the drawn list is; in game the Overview should show with its tab lit (FavStars test shot).
