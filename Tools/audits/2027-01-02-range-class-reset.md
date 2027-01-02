# Range Vision: a hunter's Reset page leaves the Demon Hunter's alone (fix card)
Fix: Reset page on a hunter also put back the Demon Hunter's own spells, presses and ranges
Found by: release review 2027-01-02, v2.1.86 (spells: old; the distance's ranges: ab07b267)
Code: Visions/RangePage.lua: the page's own settings (RecordKey)
Clients: both
Base: 7a97f7b9

## Before / after
- Before: DEMONHUNTER ends in HUNTER, so both classes' settings were the hunter's page's.
- After: each class's page has its own.

## Who relies on the old behavior
- Players: none could want it; a hunter's other settings reset as before.
- Other features: the profiles' lists go by the same keys: a hunter's no longer name the Demon Hunter's.
- Other addons: none.
- Tests that encode it: rangeresetmatrix.lua, rangepage.lua: kept.

## States (the matrix)
Your class, whose setting, which of the four kinds.
Test: Tools/offline/rangeclassresetmatrix.lua forever
Test: Tools/offline/rangeclassresetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| range-class-reset | you=HUNTER whose=DEMONHUNTER what=spell | reset | kept |
| range-class-reset | you=HUNTER whose=DEMONHUNTER what=place | reset | kept |
| range-class-reset | you=HUNTER whose=DEMONHUNTER what=press | reset | kept |
| range-class-reset | you=HUNTER whose=DEMONHUNTER what=ranges | * | kept |
| range-class-reset | you=HUNTER whose=HUNTER what=ranges | no such setting | reset |
| range-class-reset | you=HUNTER whose=MAGE what=ranges | no such setting | kept |
| range-class-reset | you=DEMONHUNTER whose=HUNTER what=ranges | no such setting | kept |
| range-class-reset | you=DEMONHUNTER whose=DEMONHUNTER what=ranges | no such setting | reset |
| range-class-reset | you=DEMONHUNTER whose=MAGE what=ranges | no such setting | kept |
| range-class-reset | you=MAGE whose=HUNTER what=ranges | no such setting | kept |
| range-class-reset | you=MAGE whose=DEMONHUNTER what=ranges | no such setting | kept |
| range-class-reset | you=MAGE whose=MAGE what=ranges | no such setting | reset |

("no such setting": only against v2.1.85, before the distance's ranges. Against the Base those cells stay as they were.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Reset page on a hunter. Cost: none (as the page is made).
