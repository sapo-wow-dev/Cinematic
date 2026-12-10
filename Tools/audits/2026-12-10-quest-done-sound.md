# Cards: a card fading out no longer mutes the next card's sound in another spot (fix card)
Fix: in the letterbox, the Quest progress done card ("done in the middle", Align left) was still silent after fbf4cd97: its count card, cut at the left end, stays its spot's current card till its fade ends, so OthersUp counted it as up and left the done card's sound out. Same for any card coming while another spot's card was being cut.
Found by: checkup 2026-12-10 (Tools/checkups.md, Visions/CardMoments.lua:~429, fbf4cd97)
Code: Visions/Cards.lua: OthersUp (used by Show for a card's sound)
Clients: both
Base: faf26119

## Before / after
- Before: "Wolf Pelt: 8/8" then "Wolf Pelt (Complete)" with done in the middle on: the count card faded and the done card showed in the middle, without its sound. Any card in a letterbox spot while another spot's card was fading out (cut short): no sound.
- After: the done card plays its sound. A card being cut (fading out) no longer counts as up for another spot's sound; one still up (not cut) still mutes it, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs OthersUp cutAt`, read every hit.)
- Players: nobody relies on the missing sound; it was the bug fbf4cd97 meant to fix.
- Other features: OthersUp's only caller is Show (Cards.lua). cue.cutAt is set only by cue.cut (CombatVision.lua Play, ns.CutCard) and cleared at each Play, so it marks only the card fading out now. The other hits (questFocusOthersUp, calmhealthymatrix's and VitalsRecoverTest's local cutAt) are other names.
- Other addons: none.
- Tests that encode it: none (no offline test pinned the done card's sound; questdonematrix.lua pins what's on screen, unchanged).

## States (the matrix)
Letterbox up or off (off: every card in the middle spot, one at a time); done in the middle on or off (Align left); the count card up, being cut, or none; another spot's card (Discovered, top right) up, being cut, or none; Quest progress's Sounds tab on or off. Outcome: the done card's sound played or not.
Test: Tools/offline/questdonesoundmatrix.lua forever
Test: Tools/offline/questdonesoundmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-done-sound | letterbox=up center=on count=up other=cut sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=on count=up other=none sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=on count=cut other=cut sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=on count=cut other=none sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=on count=none other=cut sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=off count=up other=cut sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=off count=cut other=cut sounds=on | silent | sound |
| quest-done-sound | letterbox=up center=off count=none other=cut sounds=on | silent | sound |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players with CineMode's letterbox and cards in its bars hear a card's sound where it was left out while another spot's card faded (about 0.3 s, CUT_OUT). Pinned: a card still up (not cut) in another spot still mutes it, the Sounds tab off still mutes, no letterbox unchanged. Not proven offline: the real sound's timing in game (the stub counts PlayCardCueSound calls); a card past its length in its bar's own fade (cut does nothing then, cutAt unset) still counts as up, as before.
Performance: OthersUp runs once per card shown, over the few spots (at most 7); the added check is two table reads per other spot with a card up, no garbage, no game API.
