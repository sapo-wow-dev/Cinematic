# Checkup guards: PRD find holders, luacheck scratch folder (fix card)
Fix: Personal Resources' find holders called ns.ShowHubPage unguarded (an error if the Style hub isn't there to pick from); the prerelease's luacheck failed on untracked scratch probes in Tools/offline/_scratch/
Found by: checkup 2026-12-10
Code: UI/PersonalResources.lua: unitGrid.openSection, prdGrid.openSection, the PRD parts' openSection (`if ns.ShowHubPage then ... end`); .luacheckrc: exclude_files gets Tools/offline/_scratch/
Clients: both
Base: a918ded0

## Before / after
- Before: /cine find on a Personal Resources row with ns.ShowHubPage missing: a Lua error in the find's Open. luacheck . listed warnings in throwaway scratch files nobody ships.
- After: the same with ns.ShowHubPage there (every normal load); missing, the holder does nothing and the find goes on. luacheck skips Tools/offline/_scratch/ (the files stay).

## Who relies on the old behavior
- Players: none (ns.ShowHubPage is there in every normal load: no change).
- Other features: Options.lua's ShowMatch calls openSection: unchanged.
- Tests that encode it: Tools/offline/findcheck.lua (unchanged: ShowHubPage there).

## States (the matrix)
ns.ShowHubPage there / missing x the holder (the unit grid, the PRD's grid). The lint line has no state.
Test: Tools/offline/prdholdermatrix.lua forever
Test: Tools/offline/prdholdermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| prd-holder | showHubPage=missing | error | nothing |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: no player-visible change.
Performance: one nil check per /cine find that opens a PRD holder; luacheck lints fewer files.
