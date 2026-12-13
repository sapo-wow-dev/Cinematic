# Skyriding Cam: each tab shows only its own slider names (fix card)
Fix: every tab's slider names showed on every tab, on top of each other
Found by: the in-game prerelease sweep, 2026-12-13 ("text over text", retail)
Code: Camera/SkyrideCam.lua: ns.CreateSkyrideCamPanel's Put
Clients: retail
Base: 4ef05204

## Before / after
- Before: each tab had its sliders, under all 34 names of every tab. In v2.1.46 and every release since that was checked.
- After: each tab has its own names only.

## Who relies on the old behavior
- Players, other features, other addons: nobody; a drawing fault.
- Tests that encode it: none.

## States (the matrix)
Each of the 12 tabs, opened.
Test: Tools/offline/skyridetabsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| skyride-tabs | client=retail | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the page's build order only. Not changed: the tabs a little past the page's right edge, in the Menu Lab's baseline since 2026-12-08.
