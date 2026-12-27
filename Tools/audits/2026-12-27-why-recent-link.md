# /cine why: a Recent line with no page (fix card)
Fix: a Recent line about something with no settings page had a Settings link that opened Standard Frames.
Found by: release review 2026-12-26
Code: UI/WhyList.lua: FillDetail
Clients: both
Base: b890eac7

## Before / after
- Before: Settings > opened a page that has nothing to do with it. After: no link there. A line with a page keeps its link.

## Who relies on the old behavior
- Nobody.

## States (the matrix)
A Recent line with a page or without.
Test: Tools/offline/whyrecentmatrix.lua forever
Test: Tools/offline/whyrecentmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| why-recent | page=no | Settings > Standard Frames | no link |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one link in the /cine why window.
