# Top right dots: test ledger
Goal: every settings page has one button at its top right, three quiet dots (2026-12-26, the user: "dots only"). Search this page, Favorites, Reset page and a part's Unload are in their menu; "Reset..." on the Cinematic page is the dots too, at the same spot as elsewhere, its search box always open.
Code: Options.lua (menu.MakePageBar, ns.LoadWords, ns.FlipLoadPart, the Cinematic page's strip over its scroll bar), Style/CooldownPage.lua (Open CDM beside the dots). Mock: Tools/top-right-mock.src.html. Tests: Tools/offline/pagebar.lua, modules.lua; in game `/cine debug favorites cinepage`.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each entry does what its button did (search, favorite, reset, Unload and Undo unload on all five parts, one reload ask)? | both | YES offline (pagebar.lua, modulesall.py --quick on forever) | 2026-12-26 |
| Q2 | Layout clean, the dots at one spot on every page? | both | YES offline, Menu Lab 0 new on both, Cinematic, Atmosphere and Cooldown Manager looked at on forever | 2026-12-26 |
| Q3 | In game: the dots drawn round and lit on hover, the same spot on Cinematic and Atmosphere, clear of the scroll bar, the real menu open with its divider, the search box left of them? | both | YES, qe96f: 9 pass, 0 errors on each, 0.0 px apart, all 14 shots looked at. The clicks came from code, so the menu's place under a real mouse wasn't seen | 2026-12-26 |
| Q4 | Controller on the dots (a plain button now, not the game's panel button)? | forever | offline only (padmenu.lua); in game NOT RUN (`padclose drop`) | |
