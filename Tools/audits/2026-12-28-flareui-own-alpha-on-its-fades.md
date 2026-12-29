# Frames: FlareUI's writes followed as it makes them, not looked for every frame (fix card)
Fix: With FlareUI loaded, Cinematic read the alpha of every own-alpha frame it follows (about 90) every frame and its update tick could never sleep; and a bar CineMode holds, which FlareUI wants shown with a Fast or Slow Show Speed, kept both addons' loops running and came back faint.
Found by: the user's cost comparison of the UI suites (2026-12-28); the tug-of-war offline, with FlareUI's real fader (Tools/offline/flaresyncreal.lua)
Code: Support/FlareUI.lua: FollowWrites, ns.FlareWatchMeter; Frames.lua: ns.SyncFrameAlpha, ns.SetOwnAlpha, Fresh; Core.lua: idleTick.SyncAlways
Clients: both (FlareUI itself is Forever's only)
Base: f51b2fc9

## Before / after
- Before: ns.syncEveryFrame and ns.syncAllFrames set: every own-alpha frame checked every frame, for as long as you play. FlareUI steps a fade from the alpha it reads back, our share in it: a bar CineMode hides never arrived, its loop never slept, and our record of the alpha it wants stuck at one step (0.04 to 0.12). With an opacity while hidden the bar was drawn at 0.02 to 0.04 instead of 0.3, and it was faint for a moment as CineMode let go.
- After: hooks on its four writers (the fader's run, Visibility:Refresh, Chat:SetChatFrameAlpha, and DamageMeter.FadeSpeed for the meter's own fade). Only the frames in a fade are looked at, right after its write, before they're drawn. The Gamepad UI's chat (held by an animation, no write) is checked every frame while one plays, those windows only. A held bar goes straight to the alpha FlareUI wants for it (its Show Speed 0 till we let go), so its fade ends and both rest.
- Not reachable (a newer FlareUI): as before, and /cine log says so. ns.perfOld.flareSync: as before, for a test.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SyncOwnAlphas syncEveryFrame syncAllFrames`)
- Players: FlareUI's only. Nothing saved or migrated.
- Other features: the frames pass still checks every own-alpha frame at its pace; hooked frames by their hooks.
- Other addons: EllesmereUI with FlareUI: its own list every frame, as with EllesmereUI alone, and FlareUI's frames by these hooks (it was all of them every frame).
- Tests that encode it: ownalphasubsetmatrix sets ns.syncAllFrames itself (the fallback): unchanged.

## States (the matrix)
Who writes (fader, Refresh, chat, damage meter, a frame of nobody's), up or down, held by us or not, EllesmereUI too or not.
Test: Tools/offline/flaresyncmatrix.lua forever
Test: Tools/offline/flaresyncmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| flare-sync | goes=down | drawn=0.00 own=0.00 checks=every frame | drawn=0.00 own=0.00 checks=none |
| flare-sync | goes=up held=no | drawn=1.00 own=1.00 checks=every frame | drawn=1.00 own=1.00 checks=none |
| flare-sync | writer=chat goes=up held=yes | drawn=0.30 own=1.00 checks=every frame | drawn=0.30 own=1.00 checks=none |
| flare-sync | writer=refresh goes=up held=yes | drawn=0.30 own=1.00 checks=every frame | drawn=0.30 own=1.00 checks=none |
| flare-sync | writer=fader goes=up held=yes | drawn=0.04 own=0.12 checks=every frame | drawn=0.30 own=1.00 checks=none |
| flare-sync | writer=meter goes=up held=yes | drawn=0.04 own=0.12 checks=every frame | drawn=0.04 own=0.12 checks=one |
| flare-sync | writer=other goes=up held=yes | drawn=0.30 own=1.00 checks=every frame | drawn=0.30 own=1.00 FLASH checks=none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: FlareUI players. (The FLASH row: a frame of another addon, which no hook of ours follows: seen by the frames pass, as for a player without FlareUI.) A write by a fifth place would show at its own alpha till the next frames pass (about 0.2 s). Proven in the game (q7f54, Forever, 2026-12-28): no flicker in 629 frames, and 0.466 -> 0.201 ms a frame with its fades set, 0.344 -> 0.166 as the user has it. Not proven: its chat in the Gamepad UI itself. Left as it was: the damage meter, held by CineMode with a Fast or Slow Show Speed, steps in a loop we can't reach and never arrives (that one frame is checked every frame).
