# Addons page: an addon whose support is switched off says so (fix card)
Fix: the Addons page called an addon Working with its support switched off
Found by: audit 2026-12-26
Code: UI/AddonsPage.lua: AP.StateOf, AP.List (a suite's status)
Clients: both
Base: c00c92a4

## Before / after
- Before: green "Working", though none of our support for it runs.
- After: grey "Support off". A suite says it when that is so of every part we support. The frames stay listed.

## Who relies on the old behavior
- Players: only those who unticked an addon's Support box. No saved setting changes.
- Other features: the status chips: such an addon is in Any, no longer in Working. WhyFeatures reads the box itself.
- Other addons: none.
- Tests that encode it: supportlab.lua and addonspage.lua have every box on: unchanged.

## States (the matrix)
Which addon (single, suite, a suite with one part off, no support), the box at login and since, loaded or not.
The box counts from login (ns.AddonSupportOffAtLoad), so an untick shows after the reload it asks for.
Test: Tools/offline/addonssupportoffmatrix.lua forever
Test: Tools/offline/addonssupportoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addons-support-off | who=single box=off loaded=yes | ok, 1 row | supportoff, 1 row |
| addons-support-off | who=single box=reticked loaded=yes | ok, 1 row | supportoff, 1 row |
| addons-support-off | who=suite box=off loaded=yes | ok, Suite · 2 modules · 2 loaded | supportoff, Suite · 2 modules · 2 loaded |
| addons-support-off | who=suite box=reticked loaded=yes | ok, Suite · 2 modules · 2 loaded | supportoff, Suite · 2 modules · 2 loaded |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a word and a dot on one page. Not proven offline: how it looks in game.
