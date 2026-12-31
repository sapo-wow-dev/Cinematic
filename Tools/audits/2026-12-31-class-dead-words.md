# Class themes: DEAD and UNCONSCIOUS on your target (fix card)
Fix: a dead or unconscious target, focus or target's target was an empty bar with no word
Found by: release review (v2.1.82's, 2026-12-30)
Code: Style/Class/ClassUnits.lua: Units.Fallen; Style/Class/ClassFrames.lua: Fallen, Parts, Aim, Look, PutOn
Clients: both
Base: c30b1389

## Before / after
- Before: an empty health bar.
- After: the game's own word in the middle of it, when the game shows it; gone with the Dead text and Health bar rows.

## Who relies on the old behavior
- Players: who hid the word with its row keeps it hidden.
- Other features: your own frame, pet, party and the Style page's samples get no words.
- Other addons: none found.
- Tests that encode it: none.

## States (the matrix)
Whose frame, how it is, the row that hides it.
Test: Tools/offline/themestwo.lua forever release
Test: Tools/offline/themestwo.lua retail release

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| class-dead-words | on=target is=dead hidden=nothing | no word | DEAD |
| class-dead-words | on=target is=unconscious hidden=nothing | no word | UNCONSCIOUS |
| class-dead-words | on=tot is=dead hidden=nothing | no word | DEAD |
| class-dead-words | on=tot is=unconscious hidden=nothing | no word | UNCONSCIOUS |
| class-dead-words | on=tot is=dead hidden=word | no word | DEAD |
| class-dead-words | on=tot is=unconscious hidden=word | no word | UNCONSCIOUS |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: our own texts only, no health is read. Not proven offline: how UNCONSCIOUS fits the small frame, and Retail's own texts.
Cost: two texts a class frame made; two looks as the game checks a target, 5 a second for a target's target; no garbage.
