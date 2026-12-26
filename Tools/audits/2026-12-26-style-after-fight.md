# Minimap and Personal Resources style: what a fight held back is done at its end (fix card)
Fix: a change the game refuses in a fight was skipped and never done after it.
Found by: a look at how other skinning addons guard themselves, 2026-12-26; the user: "build all four, including the masque change"
Code: Style/MinimapStyle.lua: DressParts, PlaceMap; Style/PersonalStyle.lua: PlaceForm
Clients: both
Base: b39bd657

## Before / after
- Before: the zone name, clock, minimap size or a druid's second mana bar stayed as they were until a loading screen or another change.
- After: they're done as the fight ends.

## Who relies on the old behavior
- Players: nobody
- Other features: the pages' refresh, run once more after such a fight
- Other addons: none
- Tests that encode it: none

## States (the matrix)
What (header in, header out, map size, second mana bar), in a fight or not, the frame protected or not.
Test: Tools/offline/afterfightstylematrix.lua forever
Test: Tools/offline/afterfightstylematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-after-fight | what=in fight=yes client=forever | outside / outside / quiet | outside / inside / quiet |
| style-after-fight | what=out fight=yes client=forever | inside / inside / quiet | inside / outside / quiet |
| style-after-fight | what=size fight=yes protected=yes | 1 / 1 / quiet | 1 / 1.5 / quiet |
| style-after-fight | what=mana fight=yes protected=yes | not / not / quiet | not / placed / quiet |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one refresh after a fight, only if something was held back. Retail's header isn't moved inside, as before. Seen in game (run q2223): the header. Not seen: a druid's bar.
