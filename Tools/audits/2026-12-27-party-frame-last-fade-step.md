# Raid-style party and raid frames: back up from a fade at their own alpha (fix card)
Fix: some party frames stayed faint, or hidden, after CineMode brought them up (B228, a player)
Found by: player case, 2026-12-27; reproduced offline, seen in run q911d's log
Code: Frames.lua: ApplyAlpha, TakeOwnAlpha, ns.RestoreTileAlpha (new), OnOwnSetAlpha, ns.OnOwnBoolAlpha; Visions/HealVisionFrames.lua: Scan
Clients: both
Base: HEAD

## Before / after
- Before: a member's alpha that reads secret was left alone at full, so our last fade step stayed on it (fade 0 s: hidden) till the game set it again.
- After: the alpha the game or an addon last set is kept as our fade starts, and as they set it while faded, and goes back once at full. None kept: the plain one, or 1.

## Who relies on the old behavior
- Out of range members' dimming: kept, now also when the change came while the frame was hidden.
- Heal Vision writes these frames too: let go while they're hidden, its alpha isn't put back.
- Other addons' raid frames in these rows go the same way; frames in other rows are unchanged.

## States (the matrix)
How the alpha reads, what was set, when (up, hidden, partway), the fade's time.
Test: Tools/offline/raidtilebackup.lua forever
Test: Tools/offline/raidtilebackup.lua retail

## Meant to change
Up again at the member's own alpha, not our last step (nor bright, for one out of range).

| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| raid-tile-back-up | read=plain write=secrethalf time=instant | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=plain write=secrethalf time=short | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=plain write=secrethalf time=default | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=plain write=secrethalf time=long | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=plain write=far time=instant | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=far time=short | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=far time=default | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=far time=long | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=both time=instant | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=both time=short | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=both time=default | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=plain write=both time=long | hidden=0.00 held=0.00 up=1.00 again=1.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=none time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=none time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=none time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=none time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=one time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=one time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=one time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=one time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=half time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=short when=up | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=default when=up | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=long when=up | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=short when=hidden | hidden=0.00 held=0.00 up=0.38 again=0.38 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=short when=partway | hidden=0.00 held=0.00 up=0.38 again=0.38 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=default when=hidden | hidden=0.00 held=0.00 up=0.46 again=0.46 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=default when=partway | hidden=0.00 held=0.00 up=0.46 again=0.46 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=long when=hidden | hidden=0.00 held=0.00 up=0.49 again=0.49 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=half time=long when=partway | hidden=0.00 held=0.00 up=0.49 again=0.49 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=secretone time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=secretone time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=secretone time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=secretone time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=secrethalf time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=secrethalf time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=secrethalf time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=secrethalf time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=0.50 again=0.50 |
| raid-tile-back-up | read=secret write=near time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=near time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=near time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=near time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=1.00 again=1.00 |
| raid-tile-back-up | read=secret write=far time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=far time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=far time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=far time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=both time=instant | hidden=0.00 held=0.00 up=0.00 again=0.00 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=both time=short | hidden=0.00 held=0.00 up=0.75 again=0.75 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=both time=default | hidden=0.00 held=0.00 up=0.92 again=0.92 | hidden=0.00 held=0.00 up=0.55 again=0.55 |
| raid-tile-back-up | read=secret write=both time=long | hidden=0.00 held=0.00 up=0.98 again=0.98 | hidden=0.00 held=0.00 up=0.55 again=0.55 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| raidtilewritematrix.lua | up= after a secret 0.5 set while faded | 1.00 | 0.50 | the user, 2026-12-27 (the fix as described) |

## Risk
low. Cost: one more alpha write per frame per fade in, a few field reads per fade step; no garbage, nothing at rest. In game: q9133 (retail, 8 PASS, 0 errors, 0 blocked). Not run on Forever.
