# Gains: a line leaves chat only if the card shows it (fix card)
Fix: skill ups and bought items were in neither chat nor the card
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/GainsCard.lua: ChatFilter, SkillTaken, NoGain, SkillWorth
Clients: both
Base: 7cb91f07

## Before / after
- Before: "Keep these lines out of chat" hid every skill up and item; the card leaves out a skill up alone (not a milestone, up within 10 minutes) and what you buy or take from your bank.
- After: those lines stay in chat.

## Who relies on the old behavior
- Players: who ticked it (off to start with): a few skill lines more in chat
- Other features: Add uses the same NoGain and SkillWorth, its answers as before
- Other addons: none found.
- Tests that encode it: gainscard.lua passes as it was

## States (the matrix)
The line, a merchant or bank open, something else on the tally, which comes first (filter or card).
Test: Tools/offline/gainschatmatrix.lua forever
Test: Tools/offline/gainschatmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| gains-chat | line=skill-again with=nothing | chat=hidden card=no | chat=shown card=no |
| gains-chat | line=item window=merchant | chat=hidden card=no | chat=shown card=no |
| gains-chat | line=item window=bank | chat=hidden card=no | chat=shown card=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low. A skill line kept in chat can still be counted on the card if something else is gathered right after.
Cost: a table read or two a chat line of those kinds, with the row on; one gain a skill kept.
