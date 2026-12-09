# Welcome: the layout and Shoulder Cam turn Text on You off only on the profile they turned it on (fix card)
Fix: the welcome window turned Text on You on with the Cinematic layout and Shoulder Cam on one profile; after a switch to another profile where you had turned Text on You on yourself, switching the layout or Shoulder Cam off turned yours off
Found by: audit 2026-12-09
Code: Profiles/Welcome.lua: SelfTextWith
Clients: forever
Base: b5e20432

## Before / after
- Before: welcomeSelfTextOn ("this window turned it on") is not a profile setting, Text on You (selfTextStyle) is. Window turns it on on profile A, you switch to profile B where you turned it on yourself, flip the layout or Shoulder Cam off: B's Text on You goes off.
- After: the profile it was turned on on is kept with the mark (welcomeSelfTextProfile, not in ns.DEFAULTS, so not a profile key). Off with the pair only on that profile; on any other the mark just goes and your Text on You stays. A mark saved before this (no profile with it) works as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SelfTextWith welcomeSelfTextOn selfTextStyle`, the Welcome and profile hits read.)
- Players: WoW Forever, the new welcome window (unreleased), Cinematic layout + Shoulder Cam with more than one profile.
- Other features: Profiles.lua's Snapshot/Load copy ns.DEFAULTS keys only: neither mark is one, so both stay out of profiles and shared codes.
- Other addons: none (Support/BattleTextForever, MikScrollingBattleText read selfTextStyle only).
- Tests that encode it: Tools/offline/welcomeforever.lua 834-865 (one profile: `welcomeSelfTextOn == true` / nil, unchanged, pass); Dev/WelcomeWinTest.lua 2292-2330 (one profile, same marks; unchanged).

## States (the matrix)
Text on You yours on the first profile or not x on Mine B or not x where the pair goes off (the same profile, Mine B, Mine B and back); WoW Forever only (retail has no Text on You: SelfTextWith returns).
Test: Tools/offline/welcomeselftextmatrix.lua forever

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-selftext-profile | yours=off b=on off=b | off | on |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with more than one profile and a switch between the pair going on and off. On the other profile the window's Text on You stays on on the first one (the mark's gone); flip the pair on and off there to clear it, or the page. Renaming that profile in between: the mark no longer matches, Text on You is left on (the safe side). Cost: one ns.ActiveProfile() read per flip, no garbage. Not proven offline: the window in game (Dev/WelcomeWinTest.lua's pair step is one profile).
