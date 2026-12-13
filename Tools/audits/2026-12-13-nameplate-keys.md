# Nameplate keys: on and off again in CineMode (fix card)
Fix: in CineMode the game's nameplate keys only ever said "Turned Off" and did nothing else.
Found by: the user, 2026-12-13 (in game, WoW Forever). Came in with 436d3031 (v2.1.55), card 2026-12-12-friend-plates-retake.md.
Code: Core.lua: ns.PlateKeyPressed, ns.PlateKeySettle, ns.PlateKeyUnheld, CineHoldChanged, CheckHeldCVar, WhoWroteCVar
Clients: both (retail's own key code not read: no export of it)
Base: 5d1a8b25

## Before / after
- Before: CineMode keeps the game's plates on and puts them back a frame after a key turns them off. So the key found
  them on every time, and said off every time. Your own setting was left as it was.
- After: a press turns your own setting over, as it does out of CineMode (All nameplates: both on -> off, else on), and
  the message says which way it went. CineMode still has the plates on: its rows decide what shows, and your setting
  applies as CineMode ends.
- Always show nameplates off: the message is the game's "on automatically" one, by your setting, not CineMode's.
- A fight that keeps ours from going back (a setting the game flags): yours goes the way the key said.
- The game's options, the console, a /run, a macro, another addon: as before.

## Who relies on the old behavior
- Players: one who pressed the key in CineMode and found their setting unchanged after it. It now follows the message.
- Other features: none read the press. Branch feature/plates-follow-game has its own version, behind its boxes: to be
  merged with this one.
- Tests that encode it: below.

## States (the matrix)
Each key, 1 to 4 presses, every own setting, friendly plates held on / not held / held off (a dungeon), Always show
nameplates on or off, in a fight or not: yours after, the message of each press, ours still on.
Test: Tools/offline/friendretakematrix.lua forever
Test: Tools/offline/friendretakematrix.lua retail
Also: heldcvarwho.lua (who pressed, the cost), platekeykit.lua (the in-game test, step 8 keyssay).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plates-keys | cine=on | * | * |
| plates-keys-said | client=forever | * | * |
| plates-keys-said | client=retail | * | * |
| friend-retake-login | change=key | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/friendretakematrix.lua | plates-keys in CineMode, friend-retake-login change=key | yours left as it was | yours turned over | the user 2026-12-13: "Yes, all four" |
| Tools/offline/heldcvarwho.lua | the key binding in CineMode | yours unchanged after | yours turned over after | the user 2026-12-13: "Yes, all four" |
| Tools/offline/heldcvarwho.lua | 500 unrelated settings | at most 18 steps each | at most 19 | the user 2026-12-13: "Yes, all four" |
| Dev/CVarTraceTest.lua | step 6, CineMode off after the presses | your own values as they were | turned over once a press | the user 2026-12-13: "Yes, all four" |

## Risk
Low: only a press of one of the three keys in CineMode. In game, WoW Forever: qa5a4, 22 pass (the real enemy key once,
each key's code twice). Not run in game: friendly plates held on by a group, a fight, retail.
