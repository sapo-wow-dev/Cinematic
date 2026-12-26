# Profiles: retail's menus and bags stay down in fights again (fix card)
Fix: on a new install or Reset on retail, fights and an enemy target brought up the micro menu, bags and XP bars
Found by: the user, 2026-12-26 (screenshot, new install on retail)
Code: Profiles/ProfileChoices.lua: bars "standard"; Profiles/Profiles.lua: Snapshot; Migrations.lua: ns.BarMenusKeep
Clients: retail (Snapshot: both)
Base: HEAD (703e3e22)

## Before / after
- Before: Balanced, Auto-Hide UI and Subtle on retail showed the micro menu, bags and XP bars in fights and with an enemy
  targeted. Retail Default had "micro-off-in-fights"; the merged profiles' retail choice lost it (67b9164a, 1b73bd68).
- After: just the action bars. Pointing at the menus still brings them up. Classic group still brings all of them.
- Before: a profile whose list was emptied (Classic group) took the built-in's list back on a switch. After: stays empty.

## Who relies on the old behavior
- Players: retail ones from before keep theirs (barMenusKeepV1); Reset with no reset point gives the new start.
- Other features: the Profiles page's Customize: a player from before on Retail group reads Custom there.
- Other addons: none.
- Tests that encode it: barsmatchmatrix's retail pin, below.

## States (the matrix)
Test: Tools/offline/barsmatchmatrix.lua forever
Test: Tools/offline/barsmatchmatrix.lua retail
Also: Tools/offline/barmenuskeep.lua (new install, Reset, Classic group, players from before)

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bars-match | client=retail groups=default-copy put=retail asked=classic | match | no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| barsmatchmatrix.lua | client=retail groups=default-copy put=retail asked=classic | match | no | the user, 2026-12-26: "OK, declare it" (keeps the test change) |

## Risk
low: a new retail start only; the saved copies are pinned offline, the look in game isn't.
