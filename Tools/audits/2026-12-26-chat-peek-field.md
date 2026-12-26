# Chat page: Show just those messages with another addon's chat (fix card)
Fix: the switch showed with DaylightUI, Chattynator or another addon's chat, where it does nothing, and hid the window's parts there
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/ShowPagesMore.lua: the "A message shows" line
Clients: both
Base: b81665bb75fd403a9dd3d9ef1740cb0ef7a33a1a

## Before / after
- Before: the switch was there and did nothing; Background, Tabs and Buttons were away though the window comes up.
- After: as in v2.1.74: the switch is there only with the game's own chat; with another's, the window's parts can be picked.

## Who relies on the old behavior
- Players: none; no saved setting changes.
- Other features: ns.ChatPeekLinesOnly reads the same answer.
- Tests that encode it: chatdefaultkit (it failed on this).

## States (the matrix)
Whose chat it is, the switch, the line on or off.
Test: Tools/offline/chatpeekfieldmatrix.lua forever
Test: Tools/offline/chatpeekfieldmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| chat-peek-field-forever | chat=addon lines=on | switch=there parts=away | switch=away parts=there |
| chat-peek-field-retail | chat=addon lines=on | switch=there parts=away | switch=away parts=there |
| chat-peek-field-forever | chat=addon lines=off | switch=there parts=there | switch=away parts=there |
| chat-peek-field-retail | chat=addon lines=off | switch=there parts=there | switch=away parts=there |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one line of the Chat page, only with another addon's chat.
