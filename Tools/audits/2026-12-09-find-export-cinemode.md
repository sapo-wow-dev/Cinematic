# Find: "export", "profiles", "import" and the Keybinds queries land on the Cinematic page's tabs (fix card)
Fix: none in code: Profiles became a tab of the Cinematic page's Settings (497c657f, 2026-12-08), and Keybinds one too, so /cine find's top hits for "export", "profiles", "import" and the Keybinds queries are those tabs' rows, under CineMode, not the old Profiles and Keybinds pages.
Found by: release review (prerelease 2026-12-09, audit matrices vs v2.1.48)
Code: Options.lua (the Profiles tab), UI/Find.lua: ns.SearchRank
Clients: both
Base: v2.1.48

## Before / after
- Before: /cine find export: Export [Profiles] (the Profiles page in the left list).
- After: /cine find export: Export [CineMode] (the Cinematic page's Settings > Profiles tab), the same button. Likewise profiles -> Profiles [CineMode], import -> Import [CineMode], and key_bind, key_binds -> Keybinds [CineMode] (were Profiles [Profiles] (page), Import [Profiles], and Quest Item Style's "Its key binding in the corner"). keybinds, keybind, hotkey, hotkeys, binding, bindings gave Keybinds [CineMode] at v2.1.48 already: their pins (Keybinds [Keybinds] (page)) were stale.

## Who relies on the old behavior
- Players: none beyond where the result opens; the Profiles page moved on purpose (497c657f).
- Tests that encode it: Tools/offline/findrankmatrix.lua's export, profiles, import and Keybinds pins.

## States (the matrix)
Test: Tools/offline/findrankmatrix.lua forever
Test: Tools/offline/findrankmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=export | Export [Profiles] | Export [CineMode] |
| findrank-top | query=profiles | Profiles [Profiles] (page) | Profiles [CineMode] |
| findrank-top | query=import | Import [Profiles] | Import [CineMode] |
| findrank-top | query=key_bind | Its key binding in the corner [Quest Item Style] | Keybinds [CineMode] |
| findrank-top | query=key_binds | Its key binding in the corner [Quest Item Style] | Keybinds [CineMode] |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/findrankmatrix.lua | query=export pin | Export [Profiles] | Export [CineMode] | the user 2026-12-09: "OK all as proposed" |
| Tools/offline/findrankmatrix.lua | query=profiles, import pins | Profiles [Profiles] (page), Import [Profiles] | Profiles [CineMode], Import [CineMode] | the user 2026-12-10: "Yes, OK them all" |
| Tools/offline/findrankmatrix.lua | the 8 Keybinds query pins | Keybinds [Keybinds] (page) (6 stale since v2.1.48; key_bind, key_binds the Quest Item Style row there) | Keybinds [CineMode] | the user 2026-12-10: "Yes, OK them all" |

## Risk
low: where one search result says it lives. Every moved query declared and OK'd; "cinematic bars" ranking Player Cast Style's Cinematic theme over Letterbox is a player bug left for the next release.
