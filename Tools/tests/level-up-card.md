# Level up card: test ledger
Goal: our Level up card never draws over the game's own level-up banner (it doesn't hide it; it moves under it)
Code: Visions/CardMoments.lua (fires it), Visions/CombatVision.lua (DodgeToast, ToastDepth), Visions/Cards.lua
Test: Dev/LevelUpCardTest.lua, `/cine debug levelupcard` (5: a real level up, alone)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does Cinematic hide or replace the game's level-up banner? | both | Was NO (the user's real level up in Dun Morogh: both showed). Now YES on Forever: ns.SkipLevelToast (CardMoments.lua) drops the LevelUp toast as DisplayToast shows it | code + run 3, 2026-12-01 |
| Q2 | Forever's level-up banner is EventToastManagerFrame (no LevelUpDisplay)? | forever | YES: frame there, LevelUpDisplay nil | run 1 step 1 |
| Q3 | What toast(s) does the game have for your level (type, title)? | forever | level 13: one NormalTitleAndSubTitle, "Level 13" / "You've Reached"; banner TOP -190, strata HIGH | run 1 step 1 |
| Q4 | Card started while the banner is up: clear of it? | forever | YES by boxes: banner T646-B600, card words top 490 (768-high units, UI scale 0.64): 91 apart, no push needed. Shot run 2: both on screen, clear gap | runs 1-2 step 3 |
| Q5 | Banner coming after the card: card slides clear? | forever | YES by boxes, same 91 gap, never pushed (the banner had gone by run 2's shot) | runs 1-2 step 4 |
| Q6 | Real level up: our card shows, the game's banner never does? | forever | YES: level 2 to 3, card up, banner up in 0 of 32 looks, "skipped for the Level up card" logged the moment of the level; no flash in the shot | run 3 step 5 |
| Q7 | Skip leaves a new-spell toast and card-off alone? | forever | YES: LevelUp skipped, LevelUpSpell left up, card off left up | run 4 step 6 |

## Plan tree
Q4/Q5 PASS -> nothing to fix; answer "both show, ours moves under". FAIL -> the log's boxes say by how much:
TOAST_GUESS/CardDepth wrong (parts unread) or TOAST_MOST cap too small; fix in DodgeToast, rerun 3-4.
Card not toastable (its place top/bottom/third or subtitle) -> step 1's look says so; a bar card is out of the banner's way by design, checked by its box.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-01 | queue q62bd (steps 1-4) | Q2, Q3; Q4-Q5 by boxes, 4 PASS, 0 errors | Q4-Q5's shots: the kit's HANDS OFF box sat over the banner (test's fault: now hidden for each shot). Q6: needs a real level up |
| 2 | 2026-12-01 | queue qa37d (steps 3-4) | Q4 shot (both shown, clear), Q5 again by boxes; 2 PASS, 0 errors | Q6: a real level up (/cine debug levelupcard 5) |
| 3 | 2026-12-01 | queue qdf32 (step 5, real level up) | Q1 now YES, Q6; 2 PASS, 0 errors | - |
| 4 | 2026-12-01 | queue qff2c (step 6) | Q7; 3 PASS, 0 errors | - (all answered) |
