# Shoulder Cam: the PRD waits for the first cast on retail only (fix card)
Fix: 78df936d made the personal resource display wait for the first cast before lining up under the cast bar on every client, for a retail bug (the bar at the screen's top left till then, run qe142); on WoW Forever the PRD then sat at its own place till the first cast and jumped under the bar in one step
Found by: checkup 2026-12-10 (Camera/ShoulderCam.lua:4729, from 78df936d); the user picked "retail only" the same day
Code: Camera/ShoulderCam.lua: the follower's castX (the cast bar's place the PRD lines up under)
Clients: both
Base: a07ecee8

## Before / after
- Before: with Frames follow you on, the PRD on WoW Forever slid from its own place till your first cast, then jumped under the cast bar.
- After: on WoW Forever (and Classic Era) under the cast bar from the start, as before 78df936d; retail unchanged (waits for the cast).

## Who relies on the old behavior
(`python -I Tools/audit.py refs castShown shoulderCamFollowPRD PlayerCastingBarFrame`.)
- Players: none saved.
- Other features: the welcome window's Cinematic layout + Shoulder Cam (Frames follow you on).
- Other addons: none.
- Tests that encode it: shoulderfollowmatrix.lua's "unplaced cast bar" check (ran on both clients: now retail only); Dev/WelcomeWinTest.lua prdplace (waited for a cast on any client: now retail only, and skipped offline, where it never ended).

## States (the matrix)
The cast bar unplaced (top left till the first cast) or placed, hidden till that cast; by client.
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| prd-cast-gate | client=forever bar=unplaced | before a cast own place, after under the bar | before a cast -1036, after under the bar |
| prd-cast-gate | client=forever bar=placed | before a cast own place, after under the bar | before a cast under the bar, after under the bar |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/shoulderfollowmatrix.lua | shoulder-follow unplaced cast bar | both clients: the PRD at its own place till the first cast | retail only | "Yes, OK both" (the user, 2026-12-10) |
| Dev/WelcomeWinTest.lua | prdplace | any client: waits for a cast, the PRD at its own place before it | retail only; skipped offline | "Yes, OK both" (the user, 2026-12-10) |

## Risk
low: retail unchanged (pinned). On Forever the old pre-78df936d behavior is back: the PRD under the cast bar where the game has it; if Forever also leaves its bar at the top left till a cast (not seen, not checked), the PRD would sit there till then. Not proven in game on Forever.
