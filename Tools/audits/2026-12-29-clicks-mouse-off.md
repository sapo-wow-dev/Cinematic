# Clicks given back: not to a frame another addon turned the mouse off on (fix card)
Fix: a fight's start gave clicks back to the game's bars that Controller Forever's Keyboard Mode keeps invisible (B301).
Found by: release audit v2.1.80
Code: Frames.lua: ns.EntryClicksBack (MouseTaken), ns.UpdateEntryClicks
Clients: both
Base: 21aee042

## Before / after
- Before: with Keyboard Mode turned on while CineMode hid the bars, the game's invisible action buttons took clicks from the fight's start to its end.
- After: they don't: EnableMouse(false) takes the mouse motion too, which ours never touches, so motion off since we took the clicks means someone else's doing.

## Who relies on the old behavior
- Players: nothing saved.
- Other features: every hidden frame's clicks (bars, unit frames, chat, quests): given back as ever while their motion is on, or was off to start with (entry.clicksStill).
- Other addons: one that turns a frame's mouse on again gets its clicks from its own EnableMouse(true).
- Tests that encode it: clicksfightmatrix, clickswalkmatrix (kept).

## States (the matrix)
The frame's mouse untouched, turned off, or off and on again; motion on or off to start with; given back at a fight's start or as the frame shows.
Test: Tools/offline/clicksfightmatrix.lua forever
Test: Tools/offline/clicksfightmatrix.lua retail

## Meant to change
Only these cells may change.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| clicksmouse | mouse=off still=no | on | off |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more read a frame as clicks are taken and given back (a fight's start and end), no garbage but a small table for a frame with no motion of its own. Not proven in the game: Keyboard Mode itself.
