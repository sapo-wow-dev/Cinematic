# Damage Vision with another damage meter: test ledger

Goal: Damage Vision works for players whose meter addon turns the game's Damage Meter off (support B110).
Code: Visions/DamageVision.lua (MeterCVar / MeterOn), Options.lua (ns.GAME_OPTION_PAGES), Dev/MeterOffTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a meter addon turn the game's setting off? | forever | YES: EnhanceQoL 13.31.0 SuppressBlizzardDamageMeter, EllesmereUI, DaylightUI InfoPanel | their code |
| Q2 | With damageMeterEnabled 0 from login, does C_DamageMeter still count a fight? | forever | YES: your total 2744, 198 events | run 1 (q1825) |
| Q3 | What Damage Vision and its page say at 0 | forever | the page shows only "The game's Damage Meter is off"; its reads work (#1 of 1) | run 1 log + shot |
| Q4 | Setting back to 1: is the fight fought at 0 there? | forever | YES: same 2744 in the game's window | run 1 |
| Q5 | Same on retail? | retail | open (not asked: the report is Forever) | |

## Plan tree
Q2 yes -> MeterOn and the off card stop treating 0 as "keeps nothing" when the meter still has data or another meter turned it off; nothing else needed.
Q2 no -> Damage Vision can't work beside such a meter unless the setting is on; say so on the card and in the reply. Then need: does that meter addon turn it back off at each login (its code says yes).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-21 | /cine debug meteroff | Q2, Q3, Q4 | |
| 2 | 2026-12-21 | /cine debug meteroff shows | the page has no off card, the meter counts as on | shows in a fight: the test's fault, its Show in row is instances only by default |
| 3 | 2026-12-21 | /cine debug meteroff shows | the fix confirmed: shows #1 in a fight with the setting off (q8279) | |
