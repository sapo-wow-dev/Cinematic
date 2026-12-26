# Addons page: a suite's module with modules of its own stays in the suite (fix card)
Fix: Polestar took three rows: its Nav and Guides folders have modules too, so each counted as a suite
Found by: audit 2026-12-26
Code: UI/AddonsPage.lua: AP.FindSuites
Clients: both
Base: 04e22a1d

## Before / after
- Before: Polestar, Polestar_Nav and Polestar_Guides each a row; a module's single module a row of its own.
- After: one Polestar row; every folder under it is on its page. A known suite (AP.SUITES: ElvUI_Forever) stays its own.

## Who relies on the old behavior
- Players: no saved setting changes; nothing is saved by suite.
- Other features: a suite's page gathers its modules' frames, conflicts and links by the same list.
- Other addons: names only.
- Tests that encode it: supportlab.lua's "the longest suite name wins" and "a suite is never a module" are about ElvUI_Forever, a known suite: both unchanged.

## States (the matrix)
Whether the root and the middle folder are known names, how many modules each has, what a leaf's TOC names.
Test: Tools/offline/addonssuitesmatrix.lua forever
Test: Tools/offline/addonssuitesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addons-suites | root=plain mid=plain others=1 leaves=1 | * | * |
| addons-suites | root=plain mid=plain others=1 leaves=2 | * | * |
| addons-suites | root=plain mid=plain others=2 leaves=1 | * | * |
| addons-suites | root=plain mid=plain others=2 leaves=2 | * | * |
| addons-suites | root=known mid=plain others=0 leaves=1 | * | * |
| addons-suites | root=known mid=plain others=0 leaves=2 | * | * |
| addons-suites | root=known mid=plain others=1 leaves=1 | * | * |
| addons-suites | root=known mid=plain others=1 leaves=2 | * | * |
| addons-suites | root=known mid=plain others=2 leaves=1 | * | * |
| addons-suites | root=known mid=plain others=2 leaves=2 | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: grouping on one page.
