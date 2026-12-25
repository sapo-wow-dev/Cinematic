# Action Bars > Style, one page: test ledger
Goal: the one-page Action Bar Style draws right with real letters and art, every control works and undoes, the drawn bar sits like the real one, and the six shapes cut and glow right on real buttons.
Code: Style/ActionBarPage.lua, Style/ActionBarStyle.lua, Style/RowKit.lua. Mock (OK'd by the user 2026-12-25): Tools/action-bars-one-page-mock.src.html

## Known offline
- actionpage.lua (views, use, cost, kit; both clients): every view fits in every shape and border; every control changes a setting and Undo puts it back; pointing at a choice saves nothing; page off and Masque grey it; a pick with the Overrides tab off turns on its Action bars part alone.
- cdmiconshape, cdmroundmatrix, cdmpandemicmatrix: Cooldown Manager icons follow Rounded and Hexagon as Round; Square and Cut square leave them the game's.
- Saved "square" is Cut square, drawn as before; the new Square is "sharp".

## Questions for the game
1. Do the letters and the art show and fit? views, its shots
2. Does the drawn bar sit where the real one does? match
3. Does each control work and undo there? controls
4. Do the new shapes cut the real buttons, their border over them? shapes, its shots
5. Does the band of sparks stay in its shape while it turns, and does the sweep reach the new shapes' edge? glows, its two shots
6. What does it cost? cost

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qf9f7) | 2026-12-25 | retail SHAMAN 90 and WoW Forever MAGE 7: every step | 42 and 38 pass, no errors; every shot looked at. The page looks as the mock, letters fit, every control undoes. The drawn bar sits within 1 px of the real one. All six shapes cut the real buttons on both. Sparks turn and stay in their shape; proc glows follow it. The page drawn again 3.0 ms at most, one shape picked 16.2 ms (every button dressed). | Forever's gryphon and band against the real ones: hidden in this player's Edit Mode (drawn from the game's own numbers). A thin light rim of the icon shows outside a sweep on Rounded, Round and Hexagon (the game's sweep sits 3 px in; Round's was so before). The hand poking past the hexagon was the test's own stand-in: real buttons draw none, fixed in the test. A real spell's proc and a charge spell's cooldown on the new shapes: not seen. |
| 2 (q1e59) | 2026-12-25 | Forever and retail: views | 11 and 12 pass, no errors in the test; every shot looked at. Button dividers Shown: 11 drawn, each piece in place, looking as the real retail bar's; Hidden: none. (Before: never drawn, the frame had no layoutType; run 1 only asked that the call ran.) | Forever's real dividers beside the drawn ones: its bar art is hidden in this player's Edit Mode. |
