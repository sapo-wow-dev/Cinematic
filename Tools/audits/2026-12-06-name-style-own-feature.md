# Plates: Name Style its own feature, not a Style page (fix card)
Fix: with Load Style off (Style left out) or Enable Style off, CineMode's names over heads were the game's plate text (white over friendly NPCs, engine rule forever.plate.npc-name-white), and the Name Style page was gone with Style left out. The user (2026-12-06): Name Style is its own feature, kept when Style is unloaded, reached from the Names page.
Found by: audit 2026-12-06 (session "Name Style default audit", run q9f35)
Code: Core.lua: ns.NameStyleOn (new), PAGE_SWITCH (plateNameStyle off styleGeneral, under handleNames); Plates/PlateParts.lua: ApplyPlate's `ours`, HoldClassNames; Plates/PlateGuild.lua: NameStyled, guildLine.styled; Effects.lua: ns.plates.FarWanted; Options.lua: HUBS (Name Style a tab of the Names icon, Interface hub), CreateNameStylePanel made with Style left out (its Name theme section and "Start from a theme" only with Style loaded); Profiles/ProfileModules.lua: Auto-Hide UI's "ui-pages-only" no longer turns plateNameStyle off
Clients: both
Base: HEAD

## Before / after
- Before: our names over heads (Name Style's look, green over friendly NPCs) only with Enable Style on and the Style part loaded; otherwise the game's plate text. Name Style was a Style hub page (Interface > Nameplates band), gone with Load Style off; Names' tabs showed only Show, with a Style palette to Name Style. Turning the Names icon off left Name Style's gates on. Auto-Hide UI turned Name Style off.
- After: Name Style goes by its own switch (default on) and the Names icon's switch over it (the layout is the tree; the user picked "Under Names", 2026-12-06), whatever Enable Style or Load Style say. The page is the Names icon's second tab (Show | Name Style) in the Interface hub, made with Style left out too; its Name theme strip, theme note and "Start from a theme" button are Style's (name themes, NameThemes.lua) and only show with Style loaded. Style General's Pages tab keeps the Names row (its Theme tick: whether a theme pick changes the name theme). Auto-Hide UI leaves Name Style on.

## Who relies on the old behavior
(`python -I Tools/audit.py refs plateNameStyle "Name Style" CreateNameStylePanel FarWanted NameStyled`, every hit read.)
- Players: those with Enable Style off or Load Style off now get our names over heads in CineMode (their saved Name Style, on by default) instead of the game's text; Forever plates are held one size there too. Players with the Names icon off and Style on lose Name Style's look (the Names page off: CineMode doesn't keep names up anyway). Auto-Hide UI players picking it again keep Name Style on. Saved settings untouched.
- Other features: Nameplate Style's All names (PlateRowLook.lua ~53), the plate/name theme tiles (PlateThemes.lua ~305), the Style Studio's Names frame (Style/Studio/Frames/Names.lua): left in Style, as they are. Style's main font on the second line (PlateGuild.lua ~712, ns.StyleOn(nil, db)) stays Style's.
- Other addons: none (no Addon Conflicts row stands Name Style aside; ns.NameStyleOn keeps the check).
- Tests that encode it: Tools/offline/farnamesgatematrix.lua, guildlinestylematrix.lua (pins below), farnamesmatrix.lua, namescale.lua, platepool.lua (Name Style on there either way), Tools/offline/profile-settings-*.txt (Auto-Hide UI), Dev/LoadPartsTest.lua (Name Style among the pages gone with Style left out), Dev/NpcNamesTest.lua namestyle step (extended), the 2026-11-23 far-names style gate card (this reverses its "follow ns.StyleOn" half).

## States (the matrix)
Enable Style on/off, the Style part loaded/left out (LEFT_OUT_SWITCHES.styleGeneral), Name Style on/off/never set, the Names icon's switch on/off; CineMode on, every plate on; the client. Each cell: our text drawn on a friendly name-only plate, the class-color CVar held, plates held one size.
Test: Tools/offline/namestylegatematrix.lua forever
Test: Tools/offline/namestylegatematrix.lua retail
Test: Tools/offline/farnamesgatematrix.lua forever
Test: Tools/offline/guildlinestylematrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| name-style-gate | styleGeneral=off nameStyle=on names=on | text=game class=no far=no | text=ours class=held far=held |
| name-style-gate | styleGeneral=off nameStyle=unset names=on | text=game class=no far=no | text=ours class=held far=held |
| name-style-gate | styleGeneral=on module=out nameStyle=on names=on | text=game class=no far=no | text=ours class=held far=held |
| name-style-gate | styleGeneral=on module=out nameStyle=unset names=on | text=game class=no far=no | text=ours class=held far=held |
| name-style-gate | styleGeneral=on module=loaded nameStyle=on names=off | text=ours class=held far=held | text=game class=no far=no |
| name-style-gate | styleGeneral=on module=loaded nameStyle=unset names=off | text=ours class=held far=held | text=game class=no far=no |
| name-style-gate-retail | styleGeneral=off nameStyle=on names=on | text=game class=no far=no | text=ours class=held far=no |
| name-style-gate-retail | styleGeneral=off nameStyle=unset names=on | text=game class=no far=no | text=ours class=held far=no |
| name-style-gate-retail | styleGeneral=on module=out nameStyle=on names=on | text=game class=no far=no | text=ours class=held far=no |
| name-style-gate-retail | styleGeneral=on module=out nameStyle=unset names=on | text=game class=no far=no | text=ours class=held far=no |
| name-style-gate-retail | styleGeneral=on module=loaded nameStyle=on names=off | text=ours class=held far=no | text=game class=no far=no |
| name-style-gate-retail | styleGeneral=on module=loaded nameStyle=unset names=off | text=ours class=held far=no | text=game class=no far=no |
| far-names-gate | cine=on plates=on styleGeneral=off nameStyle=on testOff=no | held=false min=0.8 | held=true min=1 |
| far-names-gate | cine=on plates=on styleGeneral=off nameStyle=unset testOff=no | held=false min=0.8 | held=true min=1 |
| far-names-gate | cine=on plates=on styleGeneral=on module=out nameStyle=on testOff=no | held=false min=0.8 | held=true min=1 |
| far-names-gate | cine=on plates=on styleGeneral=on module=out nameStyle=unset testOff=no | held=false min=0.8 | held=true min=1 |
| guild-line-name-style | style=off page=on icons=off tab=on | line=Baker alpha=full size=usual kept=yes | line=<Baker> alpha=half size=big kept=yes |
| guild-line-name-style | style=off page=on icons=off tab=off | line=Baker alpha=full size=usual kept=no | line=<Baker> alpha=half size=big kept=no |
| guild-line-name-style | style=off page=on icons=on tab=on | line=Baker alpha=full size=usual kept=yes | line=icon alpha=half size=big kept=yes |
| guild-line-name-style | style=off page=on icons=on tab=off | line=Baker alpha=full size=usual kept=no | line=none alpha=- size=- kept=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/farnamesgatematrix.lua | pins `cine=on plates=on nameStyle=on/unset testOff=no` (was with `styleGeneral=on module=loaded`); the cell sets db.handleNames = true (a fresh install has it off till a profile's picked) | held only with Enable Style on and Style loaded | held whatever Enable Style / Load Style say | the user, 2026-12-06: "Yes, commit" |
| Tools/offline/guildlinestylematrix.lua | pins `page=on ...` (was `style=on page=on ...`) | second line in Name Style's look only with Enable Style on | with Name Style on alone | the user, 2026-12-06: "Yes, commit" |
| Tools/offline/profile-settings-*.txt | Auto-Hide UI: `plateNameStyle=false` | false | (its default, on) | the user, 2026-12-06: "Stop turning it off (Recommended)" for the change itself; snapshot update: "Yes, commit" 2026-12-06 |
| Dev/LoadPartsTest.lua | Name Style among the pages gone with Style left out | gone | made (the Names icon's tab) | the user, 2026-12-06: "Yes, commit" |
| Tools/offline/modules.lua | Style's pages gone while left out | Name Style among them | not among them; a new check that it stays (`stays`) | the user, 2026-12-06: "Yes, commit" |
| Tools/offline/stylebacklinks.lua | BACK: Name Style's gear to Nameplate Names | a Style page with a gear back | no Style page: the Names icon's tab (check dropped) | the user, 2026-12-06: "Yes, commit" |
| Tools/offline/farnamesmatrix.lua | its cells set db.handleNames = true | (unset: a fresh install's off) | on, as a player's; pins unchanged | the user, 2026-12-06: "Yes, commit" |

The user's calls, 2026-12-06: Name Style under the Names switch ("Under Names (Recommended)"); Auto-Hide UI stops turning it off ("Stop turning it off (Recommended)").

## Risk
low-medium: every player with Enable Style off or Load Style off sees our names over heads in CineMode (green over friendly NPCs, as Name Style's defaults) where they had the game's white text, and on Forever the game's plates stay one size there; Names icon off + Style on: the game's text. Pinned offline: 24 cells each client, only the 8 declared change; far-names-gate 96 cells, 6 change; guild-line 42 cells, 4 change. Not proven offline: Style really left out (NameThemes.lua not loaded: the matrix stands in with LEFT_OUT_SWITCHES; names then go by Name Style's own settings or the game's look, no name theme), the page built and reached from Names with Style left out, the text's color in game: the kit test (Dev/NpcNamesTest.lua namestyle step, Style left out).
