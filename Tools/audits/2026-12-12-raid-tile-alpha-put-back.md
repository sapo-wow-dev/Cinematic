# Raid-style party and raid frames: one CineMode hides stays hidden when the game sets its alpha (fix card)
Fix: a hidden group member's raid-style frame flashed for a moment when a fight of theirs started or ended (B26, a player)
Found by: player case (Papyrus, 2026-12-12), proven by run qbe9b (retail follower dungeon)
Code: Frames.lua: ns.HookGameTile (new), HookOwnAlpha's two hooks (gameTile check), SortRaidPart
Clients: both
Base: HEAD

## Before / after
- Before: the game sets a member's alpha (1, or 0.5 out of range) on each change of their state (CompactUnitFrame.lua:1518, UNIT_FLAGS and more; :1884 at setup). One CineMode hid then showed till the next frames pass: 0.13 to 0.23 s in a fight, up to 4.2 s out of one. ns.FramesWatch skips these frames (ownAlpha), so nothing looked sooner.
- After: the member frame's SetAlpha and SetAlphaFromBoolean are followed straight away while Cinematic hides or dims it: the same ApplyAlpha the pass ran, only at once, nothing drawn between. Fully up: the hook returns, the frame is the game's as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs HookOwnAlpha raidplayers ownAlpha`, hits read.)
- Players: nobody wants the flash; no setting, default or profile changes.
- Heal Vision: its Reassert writes a member's alpha only when CineMode isn't fading the frame (Free: entry.alpha < 1), so the two hooks never answer each other.
- Other addons' raid frames (HealKit, EllesmereUI, FlareUI, DaylightUI...): added by AddFoundFrame, not SortRaidPart: not hooked by this, unchanged. DaylightUI's, hooked already, keep no gameTile: unchanged.
- BetterBlizzFrames writing these frames' alpha at range updates: followed the same way.
- RemoveFrame clears alphaHooked before it puts the alpha back: let go while hidden, it comes back up (gone= below).
- Tests that encode it: none.

## States (the matrix)
Whose frame, our fade (hidden, dimmed, up), what's written (1, 0.5, the same reading back secret), the call.
Test: Tools/offline/raidtilewritematrix.lua forever
Test: Tools/offline/raidtilewritematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| raid-tile-alpha-write | fade=hidden write=one | now=1.00 pass=0.00 up=1.00 ours=0 gone=1.00 | now=0.00 pass=0.00 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=hidden write=secretone | now=1.00 pass=0.00 up=1.00 ours=0 gone=1.00 | now=0.00 pass=0.00 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=hidden write=half call=alpha | now=0.50 pass=0.00 up=0.50 ours=0 gone=0.50 | now=0.00 pass=0.00 up=0.50 ours=1 gone=0.50 |
| raid-tile-alpha-write | fade=hidden write=half call=boolean | now=0.50 pass=0.00 up=1.00 ours=0 gone=1.00 | now=0.00 pass=0.00 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=hidden write=secrethalf | now=0.50 pass=0.00 up=1.00 ours=0 gone=1.00 | now=0.00 pass=0.00 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=dimmed write=one | now=1.00 pass=0.50 up=1.00 ours=0 gone=1.00 | now=0.50 pass=0.50 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=dimmed write=secretone | now=1.00 pass=0.50 up=1.00 ours=0 gone=1.00 | now=0.50 pass=0.50 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=dimmed write=half call=alpha | now=0.50 pass=0.50 up=1.00 ours=0 gone=1.00 | now=0.25 pass=0.25 up=0.50 ours=1 gone=0.50 |
| raid-tile-alpha-write | fade=dimmed write=half call=boolean | now=0.50 pass=0.50 up=1.00 ours=0 gone=1.00 | now=0.50 pass=0.50 up=1.00 ours=1 gone=1.00 |
| raid-tile-alpha-write | fade=dimmed write=secrethalf | now=0.50 pass=0.50 up=1.00 ours=0 gone=1.00 | now=0.50 pass=0.50 up=1.00 ours=1 gone=1.00 |

(fade=dimmed write=half call=alpha: 0.5 written over our own 0.5 was missed, as it read the same; now known as the member's own.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only the game's raid-style member frames while hidden or dimmed. Cost: two method hooks per member frame, run when its alpha is written (a few a fight per member); up: two table reads and a compare; hidden: one GetAlpha and SetAlpha, plus its loose parts. No garbage, nothing per frame. Secure frames: hooksecurefunc on their SetAlpha held in a retail fight by the test's own hook (qbe9b, 15 of 15, 0 errors, 0 blocked). The fix itself confirmed on retail (q797c: 111 writes, 0 errors, frames back up after). Not run on Forever (same game file, whole).
