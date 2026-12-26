# Duel Vision page: test ledger
Goal: Duel Vision's page in the new style (a live picture, one card of three rows), nothing about real duels changed (the user, 2026-12-25).
Code: Visions/DuelPage.lua, Effects.lua (ns.MakeDuelPlates), Options.lua (the old page out)

## What changed on the page
- The paragraph, the status line, Pause and the Test button are gone; the picture's eye plays the duels.
- Instant spells and Spell names are one pick: Off, Icons, Icons and names. Same two settings, no migration; an old
  "instants off, names on" stays as it was.
- The Nameplates page's switch shows as a first row while that page is off (a new install's). Before, Duel Vision's own
  switch was only greyed.
- /cine debug duels still starts pretend duels on the players near you.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Each control changes its own setting only, and the picture follows the real duel's rules? | both | yes, 32 checks | Tools/offline/duelpage.lua |
| Q2 | Does it fit in long English, German, French, Russian, Chinese, Korean and with a gamepad? | forever | yes, no findings | Menu Lab 2026-12-25 |
| Q3 | The painting, class colors, spell icons and switches as drawn (the Menu Lab has stand-ins) | both | forever: good (on the monastery); retail open | qdbfe |
| Q4 | The crowd control swipe holds still in the still picture, and runs while the eye plays? | both | forever: the number holds at 2.0, 0.3 in the play; retail open | qdbfe |
| Q5 | The eye's play ends by itself, back to the still picture? | both | forever: yes; retail open | qdbfe |
| Q6 | The Ruins of Lordaeron (the user's pick, 2026-12-25) as drawn; does retail have the file? | both | retail: no such file (nil; the keep's is 131869), so it keeps Shadowfang Keep. Forever: the ruins look right | qdbfe retail, qe365 forever |
| Q7 | Every pretend spell has its name on this client? (Retail's Fire Blast had none: its id is another. RETAIL_ID in Effects.lua) | both | retail yes (qe365). Forever: no Wind Shear or Kill Shot; now Frost Shock and Arcane Shot (both named in past Forever logs), not run in game since | qe365 |

## Plan tree
Q3 no painting -> another of ns.PREVIEW_SCENES. Q4 no -> no swipe in the still picture, the number alone.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qdbfe forever | 2026-12-25 | vispreview duel | Q3-Q5, 8 pass, no errors | Q6: the background was picked after it |
| qdbfe retail | 2026-12-25 | vispreview duel | Q3-Q5 for retail, Q6's file; 8 pass, no errors | Q7: found in its third shot |
| qe365 both | 2026-12-25 | vispreview duel | Q6; Q7 for retail (9 pass); forever 8 pass, 1 fail | Q7 on forever: two spells it doesn't have, replaced after it |
