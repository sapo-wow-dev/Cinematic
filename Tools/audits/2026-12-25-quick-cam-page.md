# Quick Cams page: its texts can be translated (fix card)
Fix: every text of the page but the cams' names was written straight into the code, English in every language (B166).
Found by: cleanup v2.1.74
Code: Camera/QuickCams.lua: the page, CamSettings (the cams' rows, made with the page), EmoteName, the wheel's words, what's printed, the key bindings' names
Clients: both
Base: 2c4b218c

## Before / after
- Before: headings, tips, buttons, rows and key names in English, whatever the game's language.
- After: in the player's language where the words exist; the next release's translations add the rest.
- Before: with no key set, the wheel's button said "Set a key" in English only; in other languages, the menu's gray "Not bound".
- After: "Set a key" in every language.
- After: buttons and row names keep to their own room (a longer translation ends in "...").

## Who relies on the old behavior
- Players: in English nothing changes. An emote's name stays its own command (Wave, Flirt).
- Other features: the page is found by its name, "Quick Cams", as before; its title in the list is now the translated one.
- Other addons: none.
- Tests that encode it: quickcams.lua, in English: unchanged.

## States (the matrix)
A made-up language that marks every text looked up. Each cam, the wheel, adding one, a cam's emotes, moving one; a cam taken off or not; the wheel on your screen or not.
Test: Tools/offline/quickcampagematrix.lua forever
Test: Tools/offline/quickcampagematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quick-cam-page | client=forever | English left | all in your language |
| quick-cam-page | client=retail | English left | all in your language |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: words only, looked up as the page is drawn. Not seen in game. How the real translations fit is checked when they're written (Menu Lab).
