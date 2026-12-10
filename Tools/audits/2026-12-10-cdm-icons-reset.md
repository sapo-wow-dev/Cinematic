# Cooldown Manager: the icons' Reset resets the icon settings (fix card)
Fix: the Settings tab's Reset beside Smart set reset nothing, for every player who clicked it and said Yes
Found by: checkup 2026-12-10 (b459d96a..476a363a)
Code: Options.lua: CreateCooldownPanel's iconsReset OnClick (StaticPopupDialogs.CINEMATIC_RESET_PART reads data.content)
Clients: both
Base: 1d700304

## Before / after
- Before: Cooldown Manager > Settings > Reset (beside Smart set), Yes: every spell's mode, Smart set, the grid's cells and the rows' looks stayed as you had them. The popup was handed { icons, keys, after } and called ResetPage(nil, keys): no page, no keys.
- After: those icon settings go back to the active profile's (its reset point's if saved); the Flash style and the page's switches stay, as the button's tip says ("Resets every icon setting to the active profile's").

## Who relies on the old behavior
- Players: none can rely on it; the button did nothing but redraw the list.
- Other features: CINEMATIC_RESET_PART has this one caller (Options.lua). Reset page (CINEMATIC_RESET_PAGE) unchanged.
- Other addons: none.
- Tests that encode it: none (Dev/SimEvents.lua lists the popup's name only).

## States (the matrix)
Which Reset (the icons' or Reset page), and one setting of yours: a spell's mode, Smart set, a row's look,
the Flash color (the page's, not an icon setting), the page's switch.
Test: Tools/offline/cdmiconsresetmatrix.lua forever
Test: Tools/offline/cdmiconsresetmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cdm-icons-reset-forever | reset=icons yours=mode | kept | reset |
| cdm-icons-reset-forever | reset=icons yours=smart | kept | reset |
| cdm-icons-reset-forever | reset=icons yours=rowlook | kept | reset |
| cdm-icons-reset-retail | reset=icons yours=mode | kept | reset |
| cdm-icons-reset-retail | reset=icons yours=smart | kept | reset |
| cdm-icons-reset-retail | reset=icons yours=rowlook | kept | reset |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a player clicking this Reset and Yes notices, and gets what the button says. Pinned: the Flash style and the page switch kept, Reset page unchanged. Not proven offline: nothing (the popup's OnAccept is the game's StaticPopup path, run as is).
