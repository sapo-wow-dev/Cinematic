# Frames: what the pass alone lets go of comes back as it rests (fix card)
Fix: switching to Blank Slate from a profile that fades (or every HUD row set to Always) left the chat windows' button strip and the personal resource display's power and class bars hidden till a reload
Found by: Tools/offline/switchreload.lua (a switch against a fresh login), 2026-12-12
Code: Frames.lua: ns.FramesPassWanted (its put back once)
Clients: both
Base: d7a5f79e

## Before / after
- Before: the main frames came back, but not the two things only the frames' pass puts back: the chat windows' button columns (ns.CHAT_BUTTON_COLUMNS) and the power and class bars held beside the display (personalPower.AfterFade). Nothing ran the pass any more, so they stayed hidden. Since the pass can rest at all, v2.1.40.
- After: both are put back once, with the frames, as the pass goes to rest.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FramesPassWanted CHAT_BUTTON_COLUMNS AfterFade`.)
- Players: none want them hidden: with nothing fading, the whole chat and display are meant to be up.
- Other features: the pass takes both again as it wakes (the matrix's when=back). With neither held, nothing is set (FadeRelative at 1, no bar held).
- Other addons: a column another addon hides itself isn't touched: only one we faded is given back its own alpha.
- Tests that encode it: inertframesmatrix (the rest), hiddenalphachatmatrix (the strip in the pass), prdaddonbars.

## States (the matrix)
Where nothing fades any more (Blank Slate, every row Always) and where rows still fade (Subtle), the game's display on or off, the three parts, after the change, after a fight, and hidden again on Balanced.
Test: Tools/offline/restletgomatrix.lua forever
Test: Tools/offline/restletgomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| rest-let-go | to=blank when=after | resting hidden/up | resting up/up |
| rest-let-go | to=blank when=fought | resting hidden/up | resting up/up |
| rest-let-go | to=always when=after | resting hidden/up | resting up/up |
| rest-let-go | to=always when=fought | resting hidden/up | resting up/up |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: runs once as the pass goes to rest, and only gives back what we hid.
Not proven: in game (the bench plays the game's own frames from the calibration).
