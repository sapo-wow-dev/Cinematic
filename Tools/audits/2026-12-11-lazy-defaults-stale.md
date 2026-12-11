# Settings pages made on first open: LazyPageDefaults.lua's stale entries, and --write that emptied it (fix card)
Fix: `lazyaudit.lua --write` had seen no page's defaults since 2026-12-04, so LazyPageDefaults.lua was edited by hand and kept entries no page makes any more; one set hung Style's Theme ticks under a tab switch gone since 2026-12-06
Found by: release review (v2.1.51 prerelease: lazyaudit FAIL, both clients)
Code: Tools/offline/lazyaudit.lua; LazyPageDefaults.lua (regenerated); Style/StyleThemes.lua (THEME_PARTS defaults)
Clients: both
Base: HEAD

## Why the check failed (root cause)
- Modules.lua's RunModules (168eed35, 2026-12-04) puts its own watcher on DEFAULTS for each part and then sets
  its metatable to nil, taking lazyaudit's watcher off: lazyaudit saw 0 defaults made by the pages, so every
  default in the list read as stale (103 FAILs on HEAD, not 4: prerelease showed the first lines) and
  `--write` emptied the list. Hand edits since (a07ecee8, 6f72f48d) kept it going.
- Pages that a page's build adds (Keybinds' body, inside its tab) were never made by the tool.
- The stand-in started as a new install, leaving Quality of Life out (OFF_FOR_NEW): Keybinds' Wheels tab
  (`tabOn:Keybinds:2`) read as stale though every player with QoL has it.
- lazyaudit now puts its watcher back before making the pages (FAIL if it can't, FAIL if no default is seen),
  makes pages added by other pages' builds till none waits, loads every part, keeps the file's CRLF, and says
  where a stale link's key sits without the list.

## Before / after
- Before: LazyPageDefaults.lua listed (both clients) 35/34 Card Vision switches under "cards" (Core.lua does the
  same: no effect), Style General's old Pages tab switches `tabOn:Style General/pages:1/2` as defaults (written
  into profiles, sharing codes and Reset) and under Style's General switch, the 7 Theme ticks
  (`styleThemeReach<Part>`) under those old tab switches, and on Forever `tabOn:Shoulder Cam/page:4` (a tab
  gone with the Shoulder Cam page's simplification). A player whose saved settings have the old Pages tab 1
  switched off (only possible v2.1.40-v2.1.44) had the Theme ticks held under an off switch with no switch
  left on screen to turn it back on.
- After: those 92 lines gone; the Theme ticks hang straight under Style's General switch from login (as they
  have since v2.1.40, through the old tab), so Style off still holds them and nothing else does.
- What a player sees from the hold: `ns.MasterOff` is read by the settings pages (greyed, held controls) and
  `ns.Setting`; the theme's reach itself reads `db.styleThemeReach<Part>` directly (StyleThemes.lua:1179), so a
  pick's reach is unchanged. How the Theme ticks looked for an affected player in game: not known (not run).

## Who relies on the old behavior
- Players: profiles/sharing codes carried `tabOn:Style General/pages:1/2` and `tabOn:Shoulder Cam/page:4` = true;
  no code reads them (grep). Imports with them keep them as unread keys.
- Other features: none read the old tab keys; Core.lua sets the card links itself.
- Other addons: none.
- Tests that encode it: lazyaudit.lua (its own expectations: see below); no Dev test reads the old keys.

## States (the matrix)
old: the saved old Pages tab 1 switch (unset/on/off); style: Style's General switch; cards: Card Vision's switch.
Test: Tools/offline/lazylinksmatrix.lua forever
Test: Tools/offline/lazylinksmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| lazy-links | old=off style=on cards=on | reach-held rested-free old-default | reach-free rested-free no-old-default |
| lazy-links | old=off style=on cards=off | reach-held rested-held old-default | reach-free rested-held no-old-default |
| lazy-links | old=on style=on cards=on | reach-free rested-free old-default | reach-free rested-free no-old-default |
| lazy-links | old=unset style=on cards=on | reach-free rested-free old-default | reach-free rested-free no-old-default |
| lazy-links | old=on style=on cards=off | reach-free rested-held old-default | reach-free rested-held no-old-default |
| lazy-links | old=unset style=on cards=off | reach-free rested-held old-default | reach-free rested-held no-old-default |
| lazy-links | style=off cards=on | reach-held rested-free old-default | reach-held rested-free no-old-default |
| lazy-links | style=off cards=off | reach-held rested-held old-default | reach-held rested-held no-old-default |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/lazyaudit.lua | settings pages made on first open (prerelease, both clients) | stand-in as a new install (QoL left out), pages added by a build not made, 0 defaults seen: FAIL 103/~100 | every part loaded, every page made, defaults seen: PASS 0 problems (104/101 pages) | the user, 2026-12-11: "Yes, change them" |

## Risk
low: only players with Style General's old Pages tab 1 saved off (v2.1.40-v2.1.44, then never shown again) see
a change: the Theme ticks no longer held. Everyone else: no change (the matrix: Style off still holds them;
card links as before). Profiles written after it carry 2-3 unread keys fewer. Not proven offline: how the
held ticks looked in game.
