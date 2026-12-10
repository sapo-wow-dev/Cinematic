# Plates: Name Style a Style page again (fix card)
Fix: Name Style left Style on 2026-12-06 (14157717, the Names icon's tab under Interface); the user couldn't find it under Style ("how do i get to names?" then "names should be in style", 2026-12-10). Full revert of its place and gate, the Names switch kept over it.
Found by: the user, 2026-12-10
Code: Core.lua: ns.NameStyleOn (Enable Style + Style loaded again, the Names switch read there), PAGE_SWITCH (plateNameStyle back under styleGeneral, off handleNames); Options.lua: HUBS (Name Style back in the Style hub, Interface > Nameplates, after Cast Bar Style; off the Interface hub's Names icon), CreateNameStylePanel made only with Style loaded again
Clients: both
Base: HEAD

## Before / after
- Before: CineMode's names over heads in Name Style's look by Name Style's own switch under the Names icon, whatever Enable Style or Load Style said. Its page the Names icon's second tab (Interface > Nameplates > Names > Name Style), kept with Style left out; not in the Style > Interface dropdown or the Style overview.
- After: as before 2026-12-06: Name Style needs Enable Style on and Style loaded (else the game's plate text, white over friendly NPCs), its own switch, and the Names icon's switch (kept from 12-06, the user: "Yes, full revert" to the plan that kept it). Its page is in Style again: the Style > Interface dropdown's Names (after Nameplates), the Style overview's Nameplates section's Names row, gone with Style left out.

## Who relies on the old behavior
(`python -I Tools/audit.py refs NameStyleOn plateNameStyle CreateNameStylePanel "Name Style"`, the gate and page hits read.)
- Players: those with Enable Style off (or Load Style off) and Name Style on lose our names over heads (the game's text again), and on Forever plates scale with distance again there. Most such players already had Name Style turned off by the 2026-12-06 update (Migrations.lua ns.NameStyleKeepOff, released in v2.1.45): turning Enable Style on later keeps their names the game's until they turn the Names row on in Style (as the other Interface pages start Off since 952d39f4). Not undone: that step was the player's own old look.
- Other features: PlateParts (our text, HoldClassNames), PlateGuild (NameStyled, guildLine.styled), Effects' FarWanted all read ns.NameStyleOn, unchanged callers. Style General's Names row (Theme tick) unchanged. Auto-Hide UI ("ui-pages-only") turns Enable Style off, so names go the game's with it again (its own plateNameStyle stays untouched: no profile snapshot change).
- Other addons: none.
- Tests that encode it: namestylegatematrix.lua, farnamesgatematrix.lua, guildlinestylematrix.lua (pins), modules.lua (stays), stylebacklinks.lua (BACK), Dev/LoadPartsTest.lua (pages), Dev/NpcNamesTest.lua namestyle step (Style left out).

## States (the matrix)
Enable Style on/off, the Style part loaded/left out, Name Style on/off/unset, the Names icon's switch on/off; CineMode on, every plate on; the client.
Test: Tools/offline/namestylegatematrix.lua forever
Test: Tools/offline/namestylegatematrix.lua retail
Test: Tools/offline/farnamesgatematrix.lua forever
Test: Tools/offline/guildlinestylematrix.lua forever
Test: Tools/offline/guildlinestylematrix.lua retail
Test: Tools/offline/farnamesgatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| name-style-gate | styleGeneral=off nameStyle=on names=on | text=ours class=held far=held | text=game class=no far=no |
| name-style-gate | styleGeneral=off nameStyle=unset names=on | text=ours class=held far=held | text=game class=no far=no |
| name-style-gate | styleGeneral=on module=out nameStyle=on names=on | text=ours class=held far=held | text=game class=no far=no |
| name-style-gate | styleGeneral=on module=out nameStyle=unset names=on | text=ours class=held far=held | text=game class=no far=no |
| name-style-gate-retail | styleGeneral=off nameStyle=on names=on | text=ours class=held far=no | text=game class=no far=no |
| name-style-gate-retail | styleGeneral=off nameStyle=unset names=on | text=ours class=held far=no | text=game class=no far=no |
| name-style-gate-retail | styleGeneral=on module=out nameStyle=on names=on | text=ours class=held far=no | text=game class=no far=no |
| name-style-gate-retail | styleGeneral=on module=out nameStyle=unset names=on | text=ours class=held far=no | text=game class=no far=no |
| far-names-gate | cine=on plates=on styleGeneral=off nameStyle=on testOff=no | held=true min=1 | held=false min=0.8 |
| far-names-gate | cine=on plates=on styleGeneral=off nameStyle=unset testOff=no | held=true min=1 | held=false min=0.8 |
| far-names-gate | cine=on plates=on styleGeneral=on module=out nameStyle=on testOff=no | held=true min=1 | held=false min=0.8 |
| far-names-gate | cine=on plates=on styleGeneral=on module=out nameStyle=unset testOff=no | held=true min=1 | held=false min=0.8 |
| guild-line-name-style | style=off page=on icons=off tab=on | line=<Baker> alpha=half size=big kept=yes | line=Baker alpha=full size=usual kept=yes |
| guild-line-name-style | style=off page=on icons=off tab=off | line=<Baker> alpha=half size=big kept=no | line=Baker alpha=full size=usual kept=no |
| guild-line-name-style | style=off page=on icons=on tab=on | line=icon alpha=half size=big kept=yes | line=Baker alpha=full size=usual kept=yes |
| guild-line-name-style | style=off page=on icons=on tab=off | line=none alpha=- size=- kept=no | line=Baker alpha=full size=usual kept=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/namestylegatematrix.lua | pins | ours with Name Style + Names on, whatever Style | ours only with Enable Style on and Style loaded too | the user, 2026-12-10: "Yes, OK all six" |
| Tools/offline/farnamesgatematrix.lua | pins | held whatever Enable Style / Load Style | held only with styleGeneral=on module=loaded (as before 2026-12-06) | the user, 2026-12-10: "Yes, OK all six" |
| Tools/offline/guildlinestylematrix.lua | pins | page=on alone | style=on page=on (as before 2026-12-06) | the user, 2026-12-10: "Yes, OK all six" |
| Tools/offline/modules.lua | Style's pages while left out | Name Style stays | Name Style among the pages gone (as before) | the user, 2026-12-10: "Yes, OK all six" |
| Tools/offline/stylebacklinks.lua | BACK | no Name Style entry | Name Style's gear back to Nameplate Names (as before) | the user, 2026-12-10: "Yes, OK all six" |
| Dev/LoadPartsTest.lua | Style's pages gone while left out | Name Style kept | Name Style gone (as before) | the user, 2026-12-10: "Yes, OK all six" |

## Risk
low: players with Enable Style or Load Style off and Name Style on (few: the 12-06 update turned it off for them) see the game's names over heads again in CineMode, white over friendly NPCs, and on Forever plates scale with distance there. Pinned offline: name-style-gate 24 cells each client, 8 change; far-names-gate, guild-line. Not proven offline: the menus as drawn (Menu Lab shots), the Names icon's tab strip with Name Style in another hub, the page gone in game with Style left out (Dev/LoadPartsTest.lua).
