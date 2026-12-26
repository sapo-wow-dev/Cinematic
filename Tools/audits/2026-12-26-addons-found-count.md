# Addons page: "3 found" only where the page lists them (fix card)
Fix: after a scan a row could say "3 found" and open a page that lists none
Found by: audit 2026-12-26
Code: UI/AddonsPage.lua: Scannable (new), the home list's rows, the detail view
Clients: both
Base: bdeb6f02

## Before / after
- Before: a supported addon's row, or one that is off, counts found frames its page has no list for.
- After: the count shows only on addons whose page lists them (loaded, no support of ours). The rest stay in Find by name, as before.

## Who relies on the old behavior
- Players: no saved setting changes; the found frames stay on file.
- Other features: Find frames and AP.ScanOf are untouched.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Which addon, loaded / on demand / off, what a scan found, scanned this session or not. The cell holds the row's
count and how many its page lists: they must agree.
Test: Tools/offline/addonsfoundmatrix.lua forever
Test: Tools/offline/addonsfoundmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| addons-found | who=supported state=loaded found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=supported state=ondemand found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=supported state=off found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=suite state=loaded found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=suite state=ondemand found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=suite state=off found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=unread state=ondemand found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=unread state=off found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=added state=ondemand found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=added state=off found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=unreadsuite state=ondemand found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |
| addons-found | who=unreadsuite state=off found=three scanned=yes | 3 count, 0 on its page | no count, 0 on its page |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a count goes from rows where it led nowhere.
