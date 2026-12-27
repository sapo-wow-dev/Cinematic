# Distance unit (yards or meters): test ledger

Settings > More > Distance unit, English only. Plan: Tools/distance-unit-plan.md. Offline: Tools/offline/distanceunit.lua.

## Questions

- Q1 The row is on screen under Language, with nothing colliding on the page: YES (run 1, forever: 16 looked at, 0 collide; shot)
- Q2 A click on Meters saves it and the reload popup shows: YES (run 1; shot)
- Q3 After the reload Auto Cams, Range Vision and Settings say meters, no line in yards: YES (run 2, forever; shots)

## Runs

1. q456f, forever, 2026-12-27: 6 pass, 1 fail, errors +0, blocked +0. The fail was the test's: the AFK camera's distances are
   under Movement, which it didn't open. Its Range Vision pass proved nothing: Range Vision was off, its page empty.
   Now: Movement opened, Range Vision turned on for the test and its spell list opened, a line in meters asked for on both.
   Tools/offline/distanceunit.lua runs this same step on the mock game, so a page with nothing to read fails there first.
2. q57b4, forever, 2026-12-27: 7 pass, 0 fail, errors +0, blocked +0. AFK camera "Zoom out up to 6 m", Range Vision's Range
   and spell list 35 m / 30 m, no yards on any of the three pages. All questions closed. Retail: offline only.
