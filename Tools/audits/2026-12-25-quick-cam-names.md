# Quick Cams: the cams' names in your language (fix card)
Fix: the cams' names (Spin, Look back, Zoom out...) were shown as written in the code, English in every language.
Found by: cleanup v2.1.74
Code: Camera/QuickCams.lua: Name(), everywhere a cam's name is shown; the key bindings' names, set in ns.OnLanguage
Clients: both
Base: 0430c349

## Before / after
- Before: English names on the wheel, the page, the Key Bindings names and what's printed, whatever the game's language.
- After: the name in the player's language where it has one. Four have none yet (Look back, Turnaround, Hero shot, Side view): the next release's translations add them.

## Who relies on the old behavior
- Players: a macro already on a bar is found by its English name (QCam Spin): that name stays English (pinned).
- Other features: ns.QuickCamRunning is read by tests only; saved settings use the cams' ids, not their names.
- Other addons: none.
- Tests that encode it: quickcams.lua, in English: unchanged.

## States (the matrix)
English and German; the four cams German has a name for; each place a name is shown, and the macro.
Test: Tools/offline/quickcamnamesmatrix.lua forever
Test: Tools/offline/quickcamnamesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quick-cam-names | language=deDE place=page | English | German |
| quick-cam-names | language=deDE place=heading | English | German |
| quick-cam-names | language=deDE place=wheel | English | German |
| quick-cam-names | language=deDE place=keybinding | English | German |
| quick-cam-names | language=deDE place=running | English | German |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: words only, one table lookup as a name is shown. The page's other texts are still English (on the bug list). Some translations were made for another use of the word: Spanish has Spin as "turn without stopping". Not seen in game.
