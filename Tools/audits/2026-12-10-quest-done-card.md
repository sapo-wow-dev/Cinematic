# Cards: an objective done replaces its count card, and keeps an Align picked on the Cards page (fix card)
Fix: with "done in the middle" on (new installs, a profile's Reset), the done card played in the top bar's middle while the count card stayed at the left end: both up at once, the done card muted (OthersUp), and it went to the middle even with Align "right" picked for Quest progress
Found by: checkup 2026-12-10 (3a67504a)
Code: Visions/CardMoments.lua: DoneLook (combatAlign), QuestLine (Cut before a done card in another spot)
Clients: both
Base: 87ea4a55

## Before / after
- Before: "Wolf Pelt: 8/8" then "Wolf Pelt (Complete)": the count at the left end and the done card in the middle, together; the done card's sound left out while the count's was up. Align "right" on the Cards page: the done card still in the middle.
- After: the count's card is put away as the done card comes, so one quest card at a time, with its sound. The middle only from the Ticker's left end (Quest progress's own); Align "right" or "center" picked: the done card plays there, bigger, replacing the count in its spot.

## Who relies on the old behavior
(`python -I Tools/audit.py refs DoneLook cardQuestDoneCenter CardQuestLine`, read every hit.)
- Players: only new installs and a profile's Reset have the middle (existing players migrated off, Migrations questDoneCenterOffV1). Nobody relies on two quest cards at once.
- Other features: CardSequences.questProgress (the Cards page's Test) uses DoneLook: centered from the left end as before; not through QuestLine, so no Cut there. Cards.lua SpotOf reads look.combatAlign: unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/questprogress.lua "8/8 then Complete: the count top left" and "...Complete top middle" pinned both on screen (the old rule, 2026-12-09). See Expectations changed.

## States (the matrix)
"done in the middle" on or off; the Cards page's Align for Quest progress left (the Ticker's own), center or right; a count card up or not when the done line comes. CineMode's letterbox up (the bar spots).
Test: Tools/offline/questdonematrix.lua forever
Test: Tools/offline/questdonematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-done | center=on align=left count=up | * | left=- center=Pelt:Complete right=- line=gone |
| quest-done | center=on align=right | * | left=- center=- right=Pelt:Complete line=gone |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

(Tools/offline/questprogress.lua's "8/8 then Complete: the count top left" still holds: it looks 0.2 s in, while the count fades out. A new check after it, "...then the count gone, Complete still top middle", pins the new rule; `audit.py oldtests` passes.)

## Risk
low: only players with "done in the middle" on (new installs, a profile's Reset), when an objective is done in CineMode. Pinned: done in the middle off unchanged in every Align; no count up unchanged. Not proven offline: the count's card fading out as the done card fades in, in game.
Performance: per done line one CardLook field read and, when the spots differ, one Cards.Cut (a walk of the spots, no tables); nothing per frame.
