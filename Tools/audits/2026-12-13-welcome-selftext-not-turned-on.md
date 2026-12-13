# Welcome: the Cinematic layout and Shoulder Cam no longer turn Text on You on (fix card)
Fix: the welcome window turned Text on You on when the Cinematic layout and the Shoulder Cam were both on; it never does now
Found by: the user 2026-12-13 ("does cinematic layout turn on our combat text on you?", then "disable that")
Code: Profiles/Welcome.lua: OldSelfTextOff (was SelfTextWith), ApplyLayout
Clients: forever
Base: 2df0f15d

## Before / after
- Before: both switches on turned Text on You on, marked as the window's; either off turned it off again.
- After: neither switch turns it on. One an old version's window turned on (v2.1.49 to v2.1.55, marked) stays on, and goes off with either switch as it did; flipped back on, it stays off. One you turned on yourself is never touched.

## Who relies on the old behavior
- Players: WoW Forever, both switches on from the window since v2.1.49. Updating changes nothing for them; only flipping a switch does.
- Other features: none reads welcomeSelfTextOn but this window.
- Other addons: none.
- Tests that encode it: below.

## States (the matrix)
Text on You yours, off or an old version's window's x on Mine B or not x where the pair goes off and on again (the same profile, Mine B, Mine B and back). WoW Forever only (retail has no Text on You).
Test: Tools/offline/welcomeselftextmatrix.lua forever

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-selftext-profile | yours=off off=same | on > off > on | off > off > off |
| welcome-selftext-profile | yours=off off=back | on > off > on | off > off > off |
| welcome-selftext-profile | yours=off off=b b=on | on > on > on | off > on > on |
| welcome-selftext-profile | yours=off off=b b=off | on > off > off | off > off > off |
| welcome-selftext-profile | yours=window off=same | on > off > on | on > off > off |
| welcome-selftext-profile | yours=window off=back | on > off > on | on > off > off |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/welcomeforever.lua | layout: Text on You with both on (twice) | on | off | user 2026-12-13: "disable that" |
| Tools/offline/welcomeprdmatrix.lua | "text" with both on, forever | on | off | the same |
| Tools/offline/welcomeselftextmatrix.lua | yours=off | turned on by the pair | never turned on | the same |
| Dev/WelcomeWinTest.lua | step selftext | on with both | off with both | the same |

## Risk
low: a setting is no longer written. Not run in game.
