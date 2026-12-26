# Enable Style only over the game's frames: test ledger
Goal: turning Enable Style off keeps names over heads, the Zones and the Visions' looks.
Code: Core.lua (OWN_LOOKS, MasterOf, NameStyleOn), Style/StylePages.lua, Style/StyleThemes.lua, Migrations.lua (styleOwnLooksV1). Card: Tools/audits/2026-12-25-style-only-the-games-frames.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every look x Style on/off x had it off before x Style left out | both | as pinned | styleownmatrix.lua, styleownlooks.lua |
| Q2 | Enable Style clicked off: names still drawn in ours, same size, far hold on | forever | YES (three titles the same width, height and place to the pixel, shots 202817 / 202827) | qe3a6 |
| Q3 | The zone tint still drawn with it off | forever | YES | qe3a6 |
| Q4 | Who had it off before: the game's names, their own zone colors not used, till Style is turned on | forever | YES (shot 202849: the game's small white text) | qe3a6 |
| Q5 | The same on retail, in game | retail | not run (both clients pass offline) | |

## Plan tree
All yes -> ask to commit. Q2 no with NameStyleOn true -> a redraw missing after the click (names redrawn by RefreshAll?). Q3 no -> tint gate or its tick. Q4 no -> the marker or its clearing.
Not covered: fights, a real Roll or Vitals card on screen (offline only), another addon's "Theirs".

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qb832) | 2026-12-25 | styleown (forever) | control: tint and bars drawn | Q2-Q4: the test's fault. Its reader wanted our name visible; an innkeeper shows the title alone (our name in use at alpha 0), so its control failed and steps 2-3 skipped. Reader fixed; only names now wait on names |
| 2 (qe3a6) | 2026-12-25 | styleown (forever) | Q2-Q4 YES: 22 PASS, 0 errors | Two FAILs, both the test's: a name's size read from its unseen text and kept by plate, and "no zone tint" wanted where the usual tint always stayed. Both checks corrected, not rerun |
