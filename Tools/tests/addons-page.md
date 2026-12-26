# Addons page, On demand and scrolling: test ledger
Goal: an addon that loads when needed isn't called Off; a page opens at its top and back returns to your place.
Code: UI/AddonsPage.lua (bdeb6f02, b908e4fd). Test: /cine debug addonspage (Dev/SupportLabTest.lua).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is GetAddOnInfo's reason DEMAND_LOADED for an addon ticked on that loads on demand? | forever | YES (loadable false) | run 1, rule forever.addons.demand-loaded-reason |
| Q2 | Does an unticked one still say Off? | forever | YES, DISABLED | run 1 |
| Q3 | Does a module opened from far down show its top on the real scroll frame? | forever | YES, 0 at once | run 1 |
| Q4 | Does back return to the place, though the range is the last page's for a frame? | forever | YES: 38 at once (the short page's range), 300 a moment later | run 1 |
| Q5 | All of it on retail | retail | open, left unproven (the user, 2026-12-26) | |

## Plan tree
Q1 another reason -> the log has every ticked one's reason and a count of all: read that word too. Q1 yes -> done.
Q4 lands short -> the log has the offset at once, a moment later and settled, and the range: restore later. Q4 yes -> done.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q0e0a) | 2026-12-26 | addonspage | Q1-Q4: 13 pass, 0 fail, errors +0 | Q5 retail, by choice; DEP_DEMAND_LOADED not seen live |

Shots opened (110221, 110223, 110227, 110230): On demand row and page read cleanly, the module at its top, the list back mid-way.
Test fix: the last shot's backing followed the whole list, taller than the window; now the settings window.
