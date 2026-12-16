# Cards: no bar of their own with no letterbox, by default (fix card)
Fix: Ticker, Danger, Triumph and a battleground's result brought in a letterbox bar of their own for a player with no letterbox; they now fall to the lower third.
Found by: player case (the user, 2026-12-16)
Code: Visions/Cards.lua STYLES; Visions/CardMoments.lua RESULT_LOOK; Migrations.lua cardOwnBarKeptV1
Clients: both
Base: HEAD

## Before / after
- Before: no letterbox up, those cards drew a bar as tall as a letterbox's, in and out.
- After: new installs: the lower third. Players from before: the bar, as now (the update pins it).

## Who relies on the old behavior
- Players: anyone on the shipped look; kept by cardOwnBarKeptV1 (saved settings, profiles, reset points); their own picks untouched.
- Other features: Entering/Leaving combat and Error messages stay "none" (own settings). Offline checks that set "bar" themselves are unaffected.

## Test
Test: Tools/offline/cardownbarupdate.lua
Test: Tools/offline/cardsondefault.lua

## Meant to change
New installs only: the shipped look, no letterbox up. A player from before keeps "bar" (cardownbarupdate "player from before" cells do not change).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cardsondefault | shipped look event=attack | bar | third |
| cardownbarupdate | new install event=attack | bar | third |
| cardsondefault | shipped look event=reputation | bar | third |
| cardownbarupdate | new install event=reputation | bar | third |
| cardsondefault | shipped look event=collect | bar | third |
| cardownbarupdate | new install event=collect | bar | third |
| cardsondefault | shipped look event=explore | bar | third |
| cardownbarupdate | new install event=explore | bar | third |
| cardsondefault | shipped look event=almost | bar | third |
| cardownbarupdate | new install event=almost | bar | third |
| cardsondefault | shipped look event=step | bar | third |
| cardownbarupdate | new install event=step | bar | third |
| cardsondefault | shipped look event=profession | bar | third |
| cardownbarupdate | new install event=profession | bar | third |
| cardsondefault | shipped look event=rested | bar | third |
| cardownbarupdate | new install event=rested | bar | third |
| cardsondefault | shipped look event=sleepBag | bar | third |
| cardownbarupdate | new install event=sleepBag | bar | third |
| cardsondefault | shipped look event=questProgress | bar | third |
| cardownbarupdate | new install event=questProgress | bar | third |
| cardsondefault | shipped look event=streak | bar | third |
| cardownbarupdate | new install event=streak | bar | third |
| cardsondefault | shipped look event=bossDown | bar | third |
| cardownbarupdate | new install event=bossDown | bar | third |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a player from before sees no change; a new install sees the lower third. Not run in game.
