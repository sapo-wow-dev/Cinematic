# Tooltip Style, one page: test ledger
Goal: the one-page layout draws right with real letters and art, every control works and undoes, a real tooltip follows it, and its back and border meet.
Code: Style/TooltipPage.lua, Style/TooltipStyle.lua (DressSkin, PlaceCenter, MakeTooltipSample), Style/RowKit.lua. Mock (OK'd by the user 2026-12-25): Tools/tooltips-one-page-mock.src.html

## Known offline
- tooltippage.lua: every view fits; every control changes a setting and Undo puts it back; a choice pointed at saves nothing; the back and the border meet in the page's own tooltips.

## Questions
- Do the real letters fit, and does the stage look like the mock and like real tooltips? (views, shots)
- Does a real tooltip's back stop inside the game's round border, and reach a line of ours? Does the game's look come back after? (live)
- What does a tooltip dressed cost? (cost)

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qb000 retail | 2026-12-25 | tooltipstylepage | 19 of 19: views fit, controls + Undo, back and border meet (four shots), cost 1.2 ms a view | the fifth live shot had no tooltip |
| qb000 forever | 2026-12-25 | tooltipstylepage | 19 of 19, same; cost 1.5 ms a view | the tooltip was gone from 4 of 5 live shots (crowded street), one showed only a name: the step didn't hold it up |
| qaa42 forever | 2026-12-25 | tooltipstylepage views live | 14 of 14: the real tooltip right in its looks, back and border meet; the stage's border even on every side | the first live shot is only the name: the Tooltips page's parts (short on first hover, full after a moment), not this page. The stage's scale wandered 74 to 77 % between views and 2 px flipped to 1: fixed after it, offline only |
