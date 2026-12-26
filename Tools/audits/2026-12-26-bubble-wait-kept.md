# Chat: a player who had "Not while its bubble shows" off keeps it (fix card)
Fix: that box went away with the Chat page's rework, and whoever had it off got its on
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: UI/Chat.lua: PeekUnlessBubble
Clients: both
Base: df5130cfdc352fc5e79408432bb072f259d6a0ed

## Before / after
- Before: every say and yell waited for its speech bubble, whatever the player had picked.
- After: off stays off: each line brings the chat up at once, as in v2.1.74. On, or never touched: as now.

## Who relies on the old behavior
- Players: the few with it off. The user, 2026-12-26: "Keep their choice"; still no switch on the page.
- Other features: your own lines (PeekOwnLine) never read it.
- Tests that encode it: chattabsmatrix and four more set it off already; unchanged.

## States (the matrix)
Its saved value, the game's bubbles on or off, the kind of line.
Test: Tools/offline/bubblewaitmatrix.lua forever
Test: Tools/offline/bubblewaitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bubble-wait-forever | saved=off bubbles=on | waits | peeks |
| bubble-wait-retail | saved=off bubbles=on | waits | peeks |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players who turned that box off before.
