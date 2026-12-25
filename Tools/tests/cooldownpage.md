# Cooldown Manager, one page: test ledger
Goal: the one page draws right with real letters and art, every control works and undoes, the drawn bars are the player's own, the real icons follow, the old names lead there.
Code: Style/CooldownPage.lua, UI/CooldownGrid.lua, Style/RowKit.lua, Options.lua. Mock (OK'd by the user 2026-12-25, "Looks great, build"): Tools/cooldowns-three-ways-mock.src.html

## Known offline
- cooldownpage.lua (views, use, keep, cost, kit; both clients): every view fits in English and long words; every control changes a setting and Undo puts it back; every mix of page and tab switches keeps every other look; Reset page puts all back.
- keep: Show in for all bars: every mix of the other three bars with their own (ticks, a rule, following another row) by five kinds of change; Undo; Own's chips; a rule closed untouched writes nothing.
- kit: the in-game test itself, on a stand-in's bars, on a new install and on the player's own saved settings.
- No saved setting renamed, no default changed, nothing migrated.

## Questions for the game
1. Do the letters and the art show and fit? views, its shots
2. Are the drawn bars your own? match
3. Does each control work and undo there? controls
4. Do the real icons follow, and come back? live
5. Do the old names and each bar's Show in open here? names
6. Does Open CDM sit clear on the top line, the game's window beside ours? opencdm
7. What does it cost? cost
8. Show in on the first view (the user, 2026-12-25: "i dont see how to set a default show CQL value for CDM"): does it fit, set all four bars, leave one with its own alone, and take a rule from the real editor? allbars

## Plan tree
A view that scrolls or a cut name: its room, offline can't measure it. match wrong: which spells the game's lists give, its log names the bar. opencdm wrong: the gap is in the log.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q1702, both | Retail: 1-7 yes. 46 pass, 0 fail; 17 views fit, 24 icons drawn = 24 real, 137 controls and Undo, 5-15 ms a redraw, 0.04 ms a tick, 20 ms a changed setting. All 20 shots opened: match the mock. Forever: only 5 (names) counts | Forever 1-4, 6, 7: its Cooldown Manager was off, so the off card covered the page in all 16 shots and the checks passed under it. The test's fault: it now turns the option on (and off again at the end) and "the page is up" needs the page really seen (alpha). Rehearsed: cooldownpage.lua forever kit off |
| 2 | 2026-12-25 | q31fe, forever | Forever: 1-7 yes, on a level 16 warlock whose Cooldown Manager was on. 44 pass, 0 fail; 15 views fit, 9 icons drawn = 9 real, 130 controls and Undo, 3-10 ms a redraw, 0.02 ms a tick, 10 ms a changed setting. All 18 shots opened, no off card, match the mock | Nothing of 1-7. Not in the test: the Forever gamepad cursor over the stage's icons; the test's own turning the option on ran only offline (it was on already) |
| 3 | 2026-12-25 | qc0e8, both | Forever (level 43 druid): 8 yes. 11 pass, 0 fail, no errors; one click and one rule set all four bars, the buffs kept theirs, Own brought them in, Undo; first view redrawn in 13 ms. All 5 shots opened Retail (level 90 shaman): 8 yes, 11 pass, 0 fail, no errors, 4 ms; all 5 shots opened | Nothing |
