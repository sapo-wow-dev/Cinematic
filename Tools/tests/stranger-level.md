# A stranger levels up: test ledger
Goal: an Emote Vision card when someone near you, not in your group, levels up (Blu, Discord, 2026-12-29).
Code: Visions/EmoteVision.lua (NearLevel, nameLink.NearSeen / NearLevelChanged), Visions/EmotePage.lua; offline Tools/offline/emotenearlevel.lua. Test: Dev/StrangerLevelTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does UNIT_LEVEL come for a stranger with a nameplate, and with which token? | forever | YES, once, with the plate's token (nameplate1), plain | qdd62, rule forever.unit.stranger-level-event |
| Q2 | Does UnitLevel read plain for them and go up, at the event or later? | forever | YES, plain, the new level already in the event's handler | qdd62 |
| Q3 | Name, class and UnitIsVisible readable then, for the card? | forever | YES, all three (read 3 s after) | qdd62 |
| Q4 | What else comes at that moment (max health, an aura, a cast)? | forever | UNIT_MAXHEALTH and UNIT_HEALTH, no aura or cast; not needed | qdd62 |
| Q6 | Does the built card show for a real stranger, CineMode's own plates only? | forever | YES, name and level right (level 5) | q4890 |
| Q7 | Do its row and page read well in game? | forever | YES, two shots | q4890 |
| Q5 | The same on retail? | retail | not asked: Forever first | - |

## Plan tree
- Q1 yes -> the card goes by the event, the level kept per plate and forgotten as the plate goes.
- Q1 no, Q2 yes -> a look at the plates' levels every 2 s, only with the card on; Q4 may offer a cheaper sign.
- Q2 no (secret or never changes) -> can't be done; tell Blu.
- A level gained out of sight is logged apart: the card must not show for it.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-29 | strangerlevel (qdd62, Forever, 9/0) | Q1 to Q4: the event it is, no slow look needed | the card itself isn't built; retail (Q5) not asked |
| 2 | 2026-12-29 | strangerlevel page card (q4890, Forever, 7/0) | Q6, Q7: built card proven | retail (Q5) not asked; its buttons not pressed (the same as every other card's) |
