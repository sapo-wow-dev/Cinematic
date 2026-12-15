# Names: a Max size, a 0.3 s hold on new plate measures, a fresh measure on every re-show (fix card)
Fix: the user's video (Cinematic Showcase/raw/2026-12-15 11-53-47.mp4, 470 frames at 60 fps, green-pixel box per frame): a service NPC's name blinks on and off; on two of its returns (frames 79 and 360) its FIRST frame is drawn about 1.5x its size, the next frame is normal. A one-frame size jump.
Found by: the user, 2026-12-15 ("a glitch in size change", "we need a max size", "no resize if it was just resized").
Code: Plates/PlateParts.lua (UpdateLook's Max size clamp, PlateNamePxPer's SIZE_HOLD, HidePlateOwnName's measure reset, DrawName text.maxPx, PlateNameWhyLines); Plates/NameRowLook.lua GAME.MaxPx; Options.lua and Style/Studio/Frames/Names.lua: the Max size slider
Clients: both
Base: b719f231

## Before / after
- Before: no ceiling (only the 3x cap); a name hidden and shown again kept its old measure (pxPer, px, scaleRatio) and was sized from it while its plate scaled in; every new measure was taken at once.
- After: Max size (px of letter height, 0 = off, the default) clamps a name; Min size wins if they cross. A hidden name forgets its measure, so a showing is measured before it is sized (the two-pass first draw). A new measure that replaces one is taken at most once per 0.3 s, except the first and the one correcting it.

## Who relies on the old behavior
- Players: none changes with the update: MaxPx starts 0 (off) and inherits like the other name settings; no saved setting is rewritten. Names scaling in with a plate step at most ~3 times a second instead of every frame (zoom, settings and far steps are untouched: they do not pass PlateNamePxPer).
- Other features / addons: none read MaxPx; Support/ has no hit.

## States (the matrix)
Max size (off, 6, crossed with Min 12) and the hold (first, correction, held, after 0.3 s) in Tools/offline/namescale.lua; Tools/offline/nameminpxmatrix.lua forever and retail unchanged (28 px cells the same).

## Meant to change
Nothing in nameminpxmatrix; namescale gains 5 checks (Max size x4, hold x1).

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low to medium. NOT PROVEN: the cause of the one-frame spike. The re-show measure reset and the hold are built on a reading of the code, not on a log; the video shows the spike but not the plate's scale. Needs one in-game run that hides and shows a service NPC's name several times and logs each draw's scaleRatio, pxPer and size, before this is called fixed. Max size works as a safety net whatever the cause, but is off by default.
