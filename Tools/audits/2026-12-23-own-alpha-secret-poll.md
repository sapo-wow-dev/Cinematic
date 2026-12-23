# Frames: the own-alpha sync comes back to a hooked secret-alpha frame at the tick's pace (fix card)
Fix: With EllesmereUI loaded, the game's 3 party frames cost 3 SetAlpha writes and a FadeLooseParts walk every frame for nothing: their alpha reads secret on every pass, so every pass counted as a change.
Found by: player case (a Discord thread, 2026-12-23: "4x the CPU of my other mods") and the ownsync test, runs qe862 and q7a6e
Code: Frames.lua: SyncOwnAlpha, HookOwnAlpha (entry.ownHooked, entry.secretPollAt)
Clients: both
Base: 45416558

## Before / after
- Before: ns.SyncOwnAlphas (every frame with EllesmereUI or FlareUI, ns.syncEveryFrame) put our alpha back on each hooked frame whose alpha reads secret, every frame: 3 party frames, 3 writes a frame (0.277 ms a frame of the Update tick in a deep recording).
- After: the same, once the tick (0.2 s): the first read applies, the next ones within 0.2 s do nothing. What the game writes is followed at once by the frame's hooks (OnOwnSetAlpha, OnOwnBoolAlpha), as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeOwnAlpha SyncOwnAlpha secretOwn`, every hit read.)
- Players: EllesmereUI and FlareUI players (syncEveryFrame); the others' sync runs only at the frames pass, which is not slowed. Nothing saved or migrated.
- Other features: ApplyAlpha reads TakeOwnAlpha itself (unchanged: the throttle is in SyncOwnAlpha only, so a frame's own fade writes are never held). FadeLooseParts (raid frame parts) ran on every poll, now once a tick for a secret one.
- Other addons: Support/EllesmereUI.lua registers ns.SyncOwnAlphas as its visibility updater and edge callback: those calls inside the 0.2 s after a poll skip a secret hooked frame too; its alpha changes are caught by the hooks.
- Tests that encode it: addonfights, addonfightmatrix, methods (they sync a frame that is NOT hooked: unchanged), partyflicker, secretease, dockignore, gamepadxiv.

## States (the matrix)
The states this code reads: the alpha as the game gives it (secret or a number), hooked or not, faded or up, a pass a frame later or past the tick, the game writing its own alpha or not. Not in the matrix: the game's frames in the raidplayers group (the stand-in has none; the only difference is a frame fully up, which the fix does not touch).
Test: Tools/offline/ownalphasecretmatrix.lua forever
Test: Tools/offline/ownalphasecretmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ownalpha-secret | read=secret hook=on fade=faded gap=frame game=none | ours=5 drawn=0.00 | ours=1 drawn=0.00 |
| ownalpha-secret | read=secret hook=on fade=faded gap=frame game=writes | ours=6 drawn=0.00 | ours=2 drawn=0.00 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players with EllesmereUI or FlareUI and a hooked frame whose alpha reads secret (the game's party frames out of range, Forever and retail). A write the hooks miss (one that goes around SetAlpha and SetAlphaFromBoolean) would show for up to 0.2 s instead of one frame; the poll still comes back at the tick. Not proven offline: the stand-in's hooks stand for the game's, so the real hook coverage of those party frames (animations, other setters) is only in game. Next ownsync run: the same recording shows the writes dropping, and a flicker on a party frame would show in PartyFlickerTest.
