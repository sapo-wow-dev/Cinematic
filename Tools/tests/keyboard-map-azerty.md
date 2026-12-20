# Keyboard Map AZERTY: test ledger
Goal: a French (AZERTY) layout on the Keyboard Map.
Code: QoL/KeyboardMap.lua, Dev/AzertyKeysTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What key name does the game give each key of the four main rows on a French keyboard? | forever | ² 1-0 ) = / A-P ^ $ * / Q-M ù / W-N , ; : ! (number row: the digits) | run 1 |
| Q2 | In what form is a binding on those keys stored? | forever | as read: ² and ù (UTF-8, ù lowercase) | run 1 |
| Q3 | The ISO key right of left Shift (<) | forever | not on this keyboard: inferred "<", as German | run 1 |
| Q4 | The built layout on screen, ² and ù showing their bindings | forever | YES: ² Jump, ù Sit, no name cut | run 3 |

## Plan tree
Q1/Q2 read: build the "fr" layout from the stored forms. A dead key (^) that reads UNKNOWN or nothing: take the name from
"bound now" / ask a French player. Digits read "1".."0": labels & é " ' ( - è _ ç à are drawn, tokens stay the digits.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-20 | azertykeys | Q1, Q2 (q3e72, 5 pass) | Q3: no such key here |
| 2 | 2026-12-20 | azertykeys (only the map step) | nothing | the test didn't load Quality of Life, switched off there |
| 3 | 2026-12-20 | azertykeys (load + map) | Q4 (q4731, shot 092650) | |
